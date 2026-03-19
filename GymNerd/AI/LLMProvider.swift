// GymNerd · AI · 定义 LLM Provider 抽象协议与通用数据结构
import Foundation

struct ChatMessage: Codable, Hashable {
    enum Role: String, Codable {
        case system
        case user
        case assistant
        case tool
    }

    struct ToolCallInfo: Codable, Hashable {
        var id: String
        var name: String
        var arguments: String
    }

    var role: Role
    var content: String
    var toolCallId: String?
    var toolName: String?
    /// assistant 发出的 tool_calls（需写回历史让下一轮请求找到 tool_call_id）
    var toolCalls: [ToolCallInfo]?
}

struct ChatConfig {
    var temperature: Double = 0.7
    var maxTokens: Int = 2048
    var stream: Bool = true
}

struct AgentToolDefinition {
    var name: String
    var description: String
    var parametersSchema: [String: Any]
}

enum LLMStreamEvent: Equatable {
    case text(String)
    case toolCall(id: String, name: String, arguments: String)
    case toolCallDelta(id: String, delta: String)
    case done
}

enum LLMError: LocalizedError {
    case networkError(underlying: Error)
    case invalidAPIKey
    case modelNotSupported(model: String)
    case rateLimited
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .networkError(let underlying):
            return "网络错误：\(underlying.localizedDescription)"
        case .invalidAPIKey:
            return "API Key 无效"
        case .modelNotSupported(let model):
            return "当前 Provider 不支持模型：\(model)"
        case .rateLimited:
            return "请求过于频繁，请稍后再试"
        case .invalidResponse(let message):
            return "响应格式无效：\(message)"
        }
    }
}

protocol LLMProvider {
    var name: String { get }
    var baseURL: URL { get }
    var defaultModel: String { get }
    var supportsVision: Bool { get }
    var supportsToolUse: Bool { get }

    func chat(
        messages: [ChatMessage],
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error>

    func chatWithTools(
        messages: [ChatMessage],
        tools: [AgentToolDefinition],
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error>

    func analyzeImage(
        _ imageData: Data,
        prompt: String
    ) async throws -> String
}
