// GymNerd · AI · 统一管理主要模型与视觉模型路由
import Foundation

struct LLMRouter {
    var primaryProvider: LLMProvider?
    var visionProvider: LLMProvider?

    init(primaryProvider: LLMProvider? = nil, visionProvider: LLMProvider? = nil) {
        self.primaryProvider = primaryProvider
        self.visionProvider = visionProvider
    }

    func chat(
        messages: [ChatMessage],
        config: ChatConfig = ChatConfig()
    ) -> AsyncThrowingStream<LLMStreamEvent, Error> {
        guard let primaryProvider else {
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: LLMError.invalidResponse("尚未配置主要模型"))
            }
        }

        return primaryProvider.chat(messages: messages, config: config)
    }

    func chatWithTools(
        messages: [ChatMessage],
        tools: [AgentToolDefinition],
        config: ChatConfig = ChatConfig()
    ) -> AsyncThrowingStream<LLMStreamEvent, Error> {
        guard let primaryProvider else {
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: LLMError.invalidResponse("尚未配置主要模型"))
            }
        }

        return primaryProvider.chatWithTools(messages: messages, tools: tools, config: config)
    }

    func analyzeImage(_ imageData: Data, prompt: String) async throws -> String {
        guard let visionProvider else {
            throw LLMError.invalidResponse("尚未配置视觉模型")
        }

        guard visionProvider.supportsVision else {
            throw LLMError.modelNotSupported(model: visionProvider.defaultModel)
        }

        return try await visionProvider.analyzeImage(imageData, prompt: prompt)
    }
}
