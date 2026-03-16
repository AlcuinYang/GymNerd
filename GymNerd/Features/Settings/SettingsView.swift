import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appContainer: AppContainer
    @State private var restartHint: String?
    @State private var draftConfig = ProviderConfig.preset(for: .kimi)
    @State private var visionDraftConfig = ProviderConfig.preset(for: .kimi)
    @State private var useSeparateVisionProvider = false
    @State private var saveHint: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: .spacingLG) {
                    providerHero
                    providerConfigCard
                    visionConfigCard

                    GNCard {
                        VStack(alignment: .leading, spacing: .spacingMD) {
                            Text("数据同步")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.textPrimary)

                            Toggle(isOn: Binding(
                                get: { appContainer.cloudSyncEnabled },
                                set: { newValue in
                                    if appContainer.setCloudSyncEnabled(newValue) == false {
                                        restartHint = "未检测到 iCloud 登录状态，请先在系统设置中登录 Apple ID。"
                                    } else {
                                        restartHint = "同步设置已更新。若当前页面数据未立即刷新，重新启动 App 即可。"
                                    }
                                }
                            )) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("开启 iCloud 同步")
                                        .foregroundStyle(Color.textPrimary)
                                    Text(appContainer.cloudAccountAvailable ? "使用 CloudKit 自动同步数据" : "请先在系统设置中登录 Apple ID")
                                        .font(.footnote)
                                        .foregroundStyle(Color.textSecondary)
                                }
                            }
                            .disabled(appContainer.cloudAccountAvailable == false)
                            .tint(Color.brandPrimary)

                            if let restartHint {
                                Text(restartHint)
                                    .font(.footnote)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                    }
                }
                .padding(.horizontal, .spacingLG)
                .padding(.vertical, .spacingLG)
            }
            .background(
                LinearGradient(
                    colors: [Color.brandLight, Color.backgroundSecondary, Color.backgroundPrimary],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("设置")
            .onAppear {
                appContainer.refreshCloudAccountStatus()
                draftConfig = appContainer.primaryProviderConfig
                useSeparateVisionProvider = appContainer.separateVisionProviderEnabled
                visionDraftConfig = appContainer.visionProviderConfig ?? appContainer.primaryProviderConfig
            }
        }
    }

    private var providerHero: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        GNChip(title: "模型中心", tint: Color.white.opacity(0.18), foreground: .white)
                        Text("模型连接")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("默认预设已切到 Kimi，填入 API Key 后即可直接测试 Chat 和识图。")
                            .foregroundStyle(Color.white.opacity(0.8))
                    }
                    Spacer()
                    Image(systemName: draftConfig.providerType == .kimi ? "sparkles.rectangle.stack.fill" : "network")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.86))
                }

                HStack(spacing: .spacingSM) {
                    capsule(title: "当前 Provider", value: draftConfig.name)
                    capsule(title: "主模型", value: draftConfig.model)
                }

                if let saveHint {
                    Text(saveHint)
                        .font(.footnote)
                        .foregroundStyle(Color.white.opacity(0.82))
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: .radiusMD, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.brandPrimary, Color.brandAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    private var providerConfigCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                Text("Provider 配置")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)

                VStack(alignment: .leading, spacing: .spacingSM) {
                    Text("服务商")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.textSecondary)
                    Picker("服务商", selection: Binding(
                        get: { draftConfig.providerType },
                        set: { newType in
                            let storedKey = appContainer.storedAPIKey(for: newType)
                            var config = ProviderConfig.preset(for: newType)
                            config.apiKey = storedKey
                            draftConfig = config
                        }
                    )) {
                        ForEach([ProviderType.kimi, .deepseek, .qwen, .glm, .doubao, .openai, .anthropic, .ollama, .custom], id: \.self) { type in
                            Text(label(for: type)).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }

                settingsGroup(title: "连接参数") {
                    providerField("Base URL", text: Binding(
                        get: { draftConfig.baseURL.absoluteString },
                        set: { newValue in
                            if let url = URL(string: newValue), newValue.isEmpty == false {
                                draftConfig.baseURL = url
                            }
                        }
                    ))

                    providerField("主模型", text: $draftConfig.model)
                    providerField("Vision 模型", text: Binding(
                        get: { draftConfig.visionModel ?? "" },
                        set: { draftConfig.visionModel = $0.isEmpty ? nil : $0 }
                    ))
                    providerField("API Key", text: $draftConfig.apiKey, prompt: "sk-... 或 moonshot key", privacy: true)
                }

                settingsGroup(title: "能力开关") {
                    Toggle("启用工具调用", isOn: $draftConfig.supportsToolUse)
                        .tint(Color.brandPrimary)
                    Toggle("启用视觉模型", isOn: $draftConfig.supportsVision)
                        .tint(Color.brandPrimary)
                }

                GNButton(title: "保存并应用") {
                    appContainer.updatePrimaryProviderConfig(draftConfig)
                    appContainer.configureVisionProvider(
                        useSeparateVisionProvider ? visionDraftConfig : nil,
                        enabled: useSeparateVisionProvider
                    )
                    saveHint = draftConfig.apiKey.isEmpty
                        ? "Provider 已保存。当前未填 API Key，Chat 会回退到本地规则。"
                        : "\(draftConfig.name) 已保存并设为主 Provider。"
                }
            }
        }
    }

    private var visionConfigCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingLG) {
                Text("Vision Provider")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)

                Toggle("使用独立视觉 Provider", isOn: $useSeparateVisionProvider)
                    .tint(Color.brandPrimary)

                if useSeparateVisionProvider {
                    settingsGroup(title: "视觉连接参数") {
                        VStack(alignment: .leading, spacing: .spacingSM) {
                            Text("视觉服务商")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.textSecondary)
                            Picker("视觉服务商", selection: Binding(
                                get: { visionDraftConfig.providerType },
                                set: { newType in
                                    let storedKey = appContainer.storedVisionAPIKey(for: newType)
                                    var config = ProviderConfig.preset(for: newType)
                                    config.apiKey = storedKey
                                    config.supportsVision = true
                                    config.model = config.visionModel ?? config.model
                                    visionDraftConfig = config
                                }
                            )) {
                                ForEach([ProviderType.kimi, .qwen, .glm, .openai, .anthropic, .custom], id: \.self) { type in
                                    Text(label(for: type)).tag(type)
                                }
                            }
                            .pickerStyle(.menu)
                        }

                        providerField("Vision Base URL", text: Binding(
                            get: { visionDraftConfig.baseURL.absoluteString },
                            set: { newValue in
                                if let url = URL(string: newValue), newValue.isEmpty == false {
                                    visionDraftConfig.baseURL = url
                                }
                            }
                        ))
                        providerField("Vision 模型", text: Binding(
                            get: { visionDraftConfig.visionModel ?? visionDraftConfig.model },
                            set: {
                                visionDraftConfig.visionModel = $0.isEmpty ? nil : $0
                                if $0.isEmpty == false {
                                    visionDraftConfig.model = $0
                                }
                            }
                        ))
                        providerField("Vision API Key", text: $visionDraftConfig.apiKey, prompt: "vision key", privacy: true)
                    }
                } else {
                    Text("关闭后，视觉能力会直接复用主 Provider 的 `visionModel`。")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
    }

    private func providerField(
        _ title: String,
        text: Binding<String>,
        prompt: String = "",
        privacy: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: .spacingSM) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.textSecondary)

            Group {
                if privacy {
                    SecureField(prompt.isEmpty ? title : prompt, text: text)
                } else {
                    TextField(prompt.isEmpty ? title : prompt, text: text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .padding(.horizontal, .spacingMD)
            .padding(.vertical, 14)
            .background(Color.backgroundSecondary.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: .radiusMD, style: .continuous))
        }
    }

    private func capsule(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.white.opacity(0.68))
            Text(value)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, .spacingMD)
        .padding(.vertical, .spacingSM)
        .background(Color.white.opacity(0.12))
        .clipShape(Capsule())
    }

    private func settingsGroup<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: .spacingMD) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.textSecondary)
            VStack(alignment: .leading, spacing: .spacingMD) {
                content()
            }
            .padding(.spacingMD)
            .background(Color.backgroundPrimary.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: .radiusLG, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.72), lineWidth: 1)
            )
        }
    }

    private func label(for type: ProviderType) -> String {
        switch type {
        case .kimi: "Kimi"
        case .deepseek: "DeepSeek"
        case .qwen: "Qwen"
        case .glm: "GLM"
        case .doubao: "Doubao"
        case .openai: "OpenAI"
        case .anthropic: "Anthropic"
        case .ollama: "Ollama"
        case .custom: "Custom"
        }
    }
}
