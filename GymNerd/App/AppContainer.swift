// GymNerd · App · 管理全局服务与基础依赖
import Foundation
import Combine
import SwiftData

enum AppTab: String, CaseIterable, Identifiable {
    case today
    case plan
    case chat
    case progress
    case settings

    var id: String { rawValue }
}

struct AppBannerState: Identifiable {
    let id = UUID()
    let error: LLMError
}

@MainActor
final class AppContainer: ObservableObject {
    static let iCloudSyncEnabledKey = "iCloudSyncEnabled"
    static let primaryProviderConfigKey = "PrimaryProviderConfig"
    static let visionProviderConfigKey = "VisionProviderConfig"
    static let separateVisionProviderEnabledKey = "SeparateVisionProviderEnabled"

    @Published var modelContainer: ModelContainer
    @Published var llmRouter: LLMRouter
    @Published var cloudSyncEnabled: Bool
    @Published private(set) var cloudAccountAvailable: Bool
    @Published private(set) var primaryProviderConfig: ProviderConfig
    @Published private(set) var visionProviderConfig: ProviderConfig?
    @Published private(set) var separateVisionProviderEnabled: Bool
    @Published var selectedTab: AppTab = .today
    @Published var activeBanner: AppBannerState?

    init() {
        let initialCloudSyncEnabled = UserDefaults.standard.object(forKey: Self.iCloudSyncEnabledKey) as? Bool ?? true
        let initialCloudAccountAvailable = FileManager.default.ubiquityIdentityToken != nil
        let initialProviderConfig = Self.loadStoredPrimaryProviderConfig()
        let initialSeparateVisionProviderEnabled = UserDefaults.standard.object(forKey: Self.separateVisionProviderEnabledKey) as? Bool ?? false
        let initialVisionProviderConfig = initialSeparateVisionProviderEnabled ? Self.loadStoredVisionProviderConfig() : nil
        cloudSyncEnabled = initialCloudSyncEnabled
        cloudAccountAvailable = initialCloudAccountAvailable
        primaryProviderConfig = initialProviderConfig
        visionProviderConfig = initialVisionProviderConfig
        separateVisionProviderEnabled = initialSeparateVisionProviderEnabled
        let bootstrapResult = Self.bootstrapModelContainer(preferredCloudSyncEnabled: initialCloudSyncEnabled)
        modelContainer = bootstrapResult.container
        if bootstrapResult.cloudSyncEnabled != initialCloudSyncEnabled {
            cloudSyncEnabled = bootstrapResult.cloudSyncEnabled
            UserDefaults.standard.set(bootstrapResult.cloudSyncEnabled, forKey: Self.iCloudSyncEnabledKey)
        }

        llmRouter = LLMRouter()
        configurePrimaryProvider(initialProviderConfig, persist: false)
        configureVisionProvider(initialVisionProviderConfig, enabled: initialSeparateVisionProviderEnabled, persist: false)
    }

    static func makeModelContainer(cloudSyncEnabled: Bool) throws -> ModelContainer {
        let config: ModelConfiguration
        if cloudSyncEnabled {
            config = ModelConfiguration(schema: gymNerdSchema, cloudKitDatabase: .automatic)
        } else {
            config = ModelConfiguration(schema: gymNerdSchema, isStoredInMemoryOnly: false)
        }

        return try ModelContainer(for: gymNerdSchema, configurations: config)
    }

    private static func bootstrapModelContainer(preferredCloudSyncEnabled: Bool) -> (container: ModelContainer, cloudSyncEnabled: Bool) {
        do {
            return (try makeModelContainer(cloudSyncEnabled: preferredCloudSyncEnabled), preferredCloudSyncEnabled)
        } catch {
            NSLog("GymNerd SwiftData bootstrap failed with cloudSyncEnabled=%@ error=%@", String(preferredCloudSyncEnabled), error.localizedDescription)
        }

        if preferredCloudSyncEnabled {
            do {
                return (try makeModelContainer(cloudSyncEnabled: false), false)
            } catch {
                NSLog("GymNerd SwiftData local fallback failed error=%@", error.localizedDescription)
            }
        }

        purgePersistentStoreFiles()

        do {
            return (try makeModelContainer(cloudSyncEnabled: false), false)
        } catch {
            fatalError("无法创建 ModelContainer: \(error.localizedDescription)")
        }
    }

    private static func purgePersistentStoreFiles() {
        let fileManager = FileManager.default
        guard let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return
        }

        let rootURL = appSupportURL.appendingPathComponent(Bundle.main.bundleIdentifier ?? "GymNerd", isDirectory: true)
        let fallbackURL = appSupportURL
        let candidateDirectories = [rootURL, fallbackURL]

        for directoryURL in candidateDirectories {
            guard let contents = try? fileManager.contentsOfDirectory(at: directoryURL, includingPropertiesForKeys: nil) else {
                continue
            }

            for fileURL in contents where shouldPurgePersistentStoreFile(fileURL) {
                try? fileManager.removeItem(at: fileURL)
            }
        }
    }

    private static func shouldPurgePersistentStoreFile(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        let removableNames = [
            "default.store",
            "default.store-wal",
            "default.store-shm",
            "default.sqlite",
            "default.sqlite-wal",
            "default.sqlite-shm"
        ]
        return removableNames.contains(name) || name.hasPrefix("gymnerd") && (name.hasSuffix(".store") || name.hasSuffix(".sqlite"))
    }

    func configurePrimaryProvider(_ config: ProviderConfig, persist: Bool = true) {
        let provider = makeProvider(config: config)
        llmRouter.primaryProvider = provider
        primaryProviderConfig = config
        if separateVisionProviderEnabled == false {
            llmRouter.visionProvider = config.supportsVision ? provider : nil
        }
        if persist {
            Self.persistPrimaryProviderConfig(config)
        }
    }

    func updatePrimaryProviderConfig(_ config: ProviderConfig) {
        configurePrimaryProvider(config)
    }

    func storedAPIKey(for type: ProviderType) -> String {
        Keychain.load(key: Self.primaryAPIKeyKey(for: type)) ?? ""
    }

    func storedVisionAPIKey(for type: ProviderType) -> String {
        Keychain.load(key: Self.visionAPIKeyKey(for: type)) ?? ""
    }

    func replacePrimaryProviderType(_ type: ProviderType) {
        var config = ProviderConfig.preset(for: type)
        config.apiKey = storedAPIKey(for: type)
        configurePrimaryProvider(config)
    }

    func clearProviders() {
        llmRouter = LLMRouter()
    }

    func configureVisionProvider(_ config: ProviderConfig?, enabled: Bool, persist: Bool = true) {
        separateVisionProviderEnabled = enabled
        visionProviderConfig = enabled ? config : nil

        if enabled, let config {
            llmRouter.visionProvider = config.supportsVision ? makeProvider(config: config) : nil
        } else {
            llmRouter.visionProvider = primaryProviderConfig.supportsVision ? makeProvider(config: primaryProviderConfig) : nil
        }

        if persist {
            UserDefaults.standard.set(enabled, forKey: Self.separateVisionProviderEnabledKey)
            Self.persistVisionProviderConfig(enabled ? config : nil)
        }
    }

    func refreshCloudAccountStatus() {
        cloudAccountAvailable = FileManager.default.ubiquityIdentityToken != nil
    }

    func present(error: LLMError) {
        activeBanner = AppBannerState(error: error)
        AppTheme.hapticError()
    }

    func dismissBanner(id: UUID? = nil) {
        guard let id else {
            activeBanner = nil
            return
        }

        guard activeBanner?.id == id else { return }
        activeBanner = nil
    }

    @discardableResult
    func setCloudSyncEnabled(_ enabled: Bool) -> Bool {
        refreshCloudAccountStatus()
        guard enabled == false || cloudAccountAvailable else { return false }

        cloudSyncEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.iCloudSyncEnabledKey)

        do {
            modelContainer = try Self.makeModelContainer(cloudSyncEnabled: enabled)
            return true
        } catch {
            return false
        }
    }

    private static func loadStoredPrimaryProviderConfig() -> ProviderConfig {
        let defaults = UserDefaults.standard
        guard let data = defaults.data(forKey: primaryProviderConfigKey),
              var config = try? JSONDecoder().decode(ProviderConfig.self, from: data) else {
            return ProviderConfig.preset(for: .kimi)
        }

        config.apiKey = Keychain.load(key: primaryAPIKeyKey(for: config.providerType)) ?? ""
        return config
    }

    private static func persistPrimaryProviderConfig(_ config: ProviderConfig) {
        var redacted = config
        let apiKey = redacted.apiKey
        redacted.apiKey = ""
        if let data = try? JSONEncoder().encode(redacted) {
            UserDefaults.standard.set(data, forKey: primaryProviderConfigKey)
        }

        if apiKey.isEmpty {
            Keychain.delete(key: primaryAPIKeyKey(for: config.providerType))
        } else {
            Keychain.save(key: primaryAPIKeyKey(for: config.providerType), value: apiKey)
        }
    }

    private static func loadStoredVisionProviderConfig() -> ProviderConfig? {
        let defaults = UserDefaults.standard
        guard let data = defaults.data(forKey: visionProviderConfigKey),
              var config = try? JSONDecoder().decode(ProviderConfig.self, from: data) else {
            return nil
        }

        config.apiKey = Keychain.load(key: visionAPIKeyKey(for: config.providerType)) ?? ""
        return config
    }

    private static func persistVisionProviderConfig(_ config: ProviderConfig?) {
        guard let config else {
            UserDefaults.standard.removeObject(forKey: visionProviderConfigKey)
            return
        }

        var redacted = config
        let apiKey = redacted.apiKey
        redacted.apiKey = ""
        if let data = try? JSONEncoder().encode(redacted) {
            UserDefaults.standard.set(data, forKey: visionProviderConfigKey)
        }

        if apiKey.isEmpty {
            Keychain.delete(key: visionAPIKeyKey(for: config.providerType))
        } else {
            Keychain.save(key: visionAPIKeyKey(for: config.providerType), value: apiKey)
        }
    }

    private func makeProvider(config: ProviderConfig) -> LLMProvider {
        switch config.providerType {
        case .anthropic:
            AnthropicProvider(config: config)
        default:
            OpenAICompatibleProvider(config: config)
        }
    }

    private static func primaryAPIKeyKey(for type: ProviderType) -> String {
        "llm.primary.\(type.rawValue).apiKey"
    }

    private static func visionAPIKeyKey(for type: ProviderType) -> String {
        "llm.vision.\(type.rawValue).apiKey"
    }
}
