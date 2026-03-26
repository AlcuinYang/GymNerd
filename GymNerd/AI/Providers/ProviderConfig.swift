// GymNerd · AI · 定义 Provider 配置模型
import Foundation

struct ProviderConfig: Codable, Hashable {
    var providerType: ProviderType
    var name: String
    var baseURL: URL
    var apiKey: String
    var model: String
    var visionModel: String?
    var supportsToolUse: Bool
    var supportsVision: Bool
    /// 若不为 nil，则忽略 ChatConfig.temperature，强制使用此值（如 Kimi 只允许 temperature=1）
    var fixedTemperature: Double? = nil
}

extension ProviderConfig {
    static func preset(for type: ProviderType) -> ProviderConfig {
        switch type {
        case .kimi:
            ProviderConfig(
                providerType: .kimi,
                name: "Kimi",
                baseURL: URL(string: "https://api.moonshot.cn/v1")!,
                apiKey: "",
                model: "kimi-k2-turbo-preview",
                visionModel: "moonshot-v1-vision",
                supportsToolUse: true,
                supportsVision: true,
                fixedTemperature: 1.0
            )
        case .deepseek:
            ProviderConfig(
                providerType: .deepseek,
                name: "DeepSeek",
                baseURL: URL(string: "https://api.deepseek.com/v1")!,
                apiKey: "",
                model: "deepseek-chat",
                visionModel: nil,
                supportsToolUse: true,
                supportsVision: false
            )
        case .qwen:
            ProviderConfig(
                providerType: .qwen,
                name: "Qwen",
                baseURL: URL(string: "https://dashscope.aliyuncs.com/compatible-mode/v1")!,
                apiKey: "",
                model: "qwen-turbo",
                visionModel: "qwen-vl-plus",
                supportsToolUse: true,
                supportsVision: true
            )
        case .glm:
            ProviderConfig(
                providerType: .glm,
                name: "GLM",
                baseURL: URL(string: "https://open.bigmodel.cn/api/paas/v4")!,
                apiKey: "",
                model: "glm-4-flash",
                visionModel: "glm-4v",
                supportsToolUse: true,
                supportsVision: true
            )
        case .doubao:
            ProviderConfig(
                providerType: .doubao,
                name: "Doubao",
                baseURL: URL(string: "https://ark.cn-beijing.volces.com/api/v3")!,
                apiKey: "",
                model: "doubao-seed-2-0-lite-260215",
                visionModel: nil,
                supportsToolUse: true,
                supportsVision: false
            )
        case .openai:
            ProviderConfig(
                providerType: .openai,
                name: "OpenAI",
                baseURL: URL(string: "https://api.openai.com/v1")!,
                apiKey: "",
                model: "gpt-4o-mini",
                visionModel: "gpt-4o-mini",
                supportsToolUse: true,
                supportsVision: true
            )
        case .anthropic:
            ProviderConfig(
                providerType: .anthropic,
                name: "Anthropic",
                baseURL: URL(string: "https://api.anthropic.com/v1")!,
                apiKey: "",
                model: "claude-sonnet-4-0",
                visionModel: "claude-sonnet-4-0",
                supportsToolUse: true,
                supportsVision: true
            )
        case .ollama:
            ProviderConfig(
                providerType: .ollama,
                name: "Ollama",
                baseURL: URL(string: "http://localhost:11434/v1")!,
                apiKey: "",
                model: "llama3.1",
                visionModel: nil,
                supportsToolUse: false,
                supportsVision: false
            )
        case .custom:
            ProviderConfig(
                providerType: .custom,
                name: "Custom",
                baseURL: URL(string: "https://api.openai.com/v1")!,
                apiKey: "",
                model: "gpt-4o-mini",
                visionModel: nil,
                supportsToolUse: true,
                supportsVision: false
            )
        }
    }

    var keychainKey: String {
        "llm.provider.\(providerType.rawValue).apiKey"
    }
}

enum ProviderType: String, Codable, Hashable, CaseIterable {
    case openai
    case anthropic
    case kimi
    case deepseek
    case qwen
    case glm
    case doubao
    case ollama
    case custom
}
