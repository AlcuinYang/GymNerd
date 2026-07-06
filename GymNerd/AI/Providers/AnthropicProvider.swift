// GymNerd · AI · Claude 原生 API Provider 实现
import Foundation

final class AnthropicProvider: LLMProvider {
    let name: String
    let baseURL: URL
    let defaultModel: String
    let supportsVision: Bool
    let supportsToolUse: Bool

    private let apiKey: String
    private let visionModel: String?
    private let urlSession: URLSession

    init(config: ProviderConfig, urlSession: URLSession = .shared) {
        self.name = config.name
        self.baseURL = config.baseURL
        self.defaultModel = config.model
        self.supportsVision = config.supportsVision
        self.supportsToolUse = config.supportsToolUse
        self.apiKey = config.apiKey
        self.visionModel = config.visionModel
        self.urlSession = urlSession
    }

    convenience init(
        baseURL: URL = URL(string: "https://api.anthropic.com/v1")!,
        apiKey: String = "",
        defaultModel: String = "claude-sonnet-4-0",
        visionModel: String? = nil,
        supportsVision: Bool = true,
        supportsToolUse: Bool = true,
        urlSession: URLSession = .shared
    ) {
        self.init(
            config: ProviderConfig(
                providerType: .anthropic,
                name: "Anthropic",
                baseURL: baseURL,
                apiKey: apiKey,
                model: defaultModel,
                visionModel: visionModel,
                supportsToolUse: supportsToolUse,
                supportsVision: supportsVision
            ),
            urlSession: urlSession
        )
    }

    func chat(messages: [ChatMessage], config: ChatConfig) -> AsyncThrowingStream<LLMStreamEvent, Error> {
        streamMessages(messages, tools: nil, model: defaultModel, config: config)
    }

    func chatWithTools(
        messages: [ChatMessage],
        tools: [AgentToolDefinition],
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error> {
        streamMessages(messages, tools: tools, model: defaultModel, config: config)
    }

    func analyzeImage(_ imageData: Data, prompt: String) async throws -> String {
        guard supportsVision else {
            throw LLMError.modelNotSupported(model: defaultModel)
        }

        let request = AnthropicRequest(
            model: visionModel ?? defaultModel,
            system: nil,
            messages: [
                .init(
                    role: "user",
                    content: [
                        .text(.init(text: prompt)),
                        .image(
                            .init(
                                source: .init(
                                    type: "base64",
                                    mediaType: "image/jpeg",
                                    data: imageData.base64EncodedString()
                                )
                            )
                        )
                    ]
                )
            ],
            maxTokens: 2048,
            temperature: 0.2,
            stream: false,
            tools: nil
        )

        let urlRequest = try makeRequest(body: request)
        let (data, response): (Data, URLResponse)

        do {
            (data, response) = try await urlSession.data(for: urlRequest)
        } catch {
            throw mapTransportError(error)
        }

        try validateResponse(response, data: data)

        let decoded = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        let text = decoded.content.compactMap { block -> String? in
            guard case .text(let value) = block else { return nil }
            return value.text
        }.joined()

        guard text.isEmpty == false else {
            throw LLMError.invalidResponse("未获取到 Claude 图像分析结果")
        }

        return text
    }

    private func streamMessages(
        _ messages: [ChatMessage],
        tools: [AgentToolDefinition]?,
        model: String,
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let payload = makeAnthropicRequest(
                        from: messages,
                        tools: tools,
                        model: model,
                        config: config
                    )
                    let request = try makeRequest(body: payload)

                    if config.stream == false {
                        let (data, response) = try await urlSession.data(for: request)
                        try validateResponse(response, data: data)
                        let decoded = try JSONDecoder().decode(AnthropicResponse.self, from: data)
                        let text = decoded.content.compactMap { block -> String? in
                            guard case .text(let value) = block else { return nil }
                            return value.text
                        }.joined()
                        if text.isEmpty == false {
                            continuation.yield(.text(text))
                        }
                        continuation.yield(.done)
                        continuation.finish()
                        return
                    }

                    let (bytes, response) = try await urlSession.bytes(for: request)
                    try validateResponse(response, data: nil)

                    var currentEvent: String?
                    var toolStates: [Int: AnthropicToolState] = [:]

                    for try await rawLine in bytes.lines {
                        if rawLine.hasPrefix("event: ") {
                            currentEvent = String(rawLine.dropFirst(7))
                            continue
                        }

                        guard rawLine.hasPrefix("data: ") else { continue }
                        let payloadLine = String(rawLine.dropFirst(6))

                        if payloadLine == "[DONE]" {
                            continuation.yield(.done)
                            continuation.finish()
                            return
                        }

                        guard let data = payloadLine.data(using: .utf8) else { continue }
                        switch currentEvent {
                        case "content_block_start":
                            let event = try JSONDecoder().decode(AnthropicContentBlockStart.self, from: data)
                            guard event.contentBlock.type == "tool_use" else { continue }
                            let toolID = event.contentBlock.id ?? "\(event.index)"
                            let toolName = event.contentBlock.name ?? ""
                            toolStates[event.index] = AnthropicToolState(id: toolID, name: toolName)
                            continuation.yield(.toolCall(id: toolID, name: toolName, arguments: ""))
                        case "content_block_delta":
                            let event = try JSONDecoder().decode(AnthropicContentBlockDelta.self, from: data)
                            switch event.delta.type {
                            case "text_delta":
                                if let text = event.delta.text, text.isEmpty == false {
                                    continuation.yield(.text(text))
                                }
                            case "input_json_delta":
                                guard let partialJSON = event.delta.partialJSON,
                                      partialJSON.isEmpty == false,
                                      let state = toolStates[event.index] else {
                                    continue
                                }
                                continuation.yield(.toolCallDelta(id: state.id, delta: partialJSON))
                            default:
                                continue
                            }
                        case "message_stop":
                            continuation.yield(.done)
                            continuation.finish()
                            return
                        default:
                            continue
                        }
                    }

                    continuation.finish(throwing: LLMError.invalidResponse("Claude 流式响应提前结束"))
                } catch {
                    continuation.finish(throwing: mapError(error))
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func makeAnthropicRequest(
        from messages: [ChatMessage],
        tools: [AgentToolDefinition]?,
        model: String,
        config: ChatConfig
    ) -> AnthropicRequest {
        let systemMessages = messages
            .filter { $0.role == .system }
            .map(\.content)
            .filter { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
        let system = systemMessages.enumerated().map { index, content in
            AnthropicSystemBlock(
                text: content,
                cacheControl: index == 0 ? AnthropicCacheControl(type: "ephemeral") : nil
            )
        }

        let anthropicMessages = messages.compactMap { message -> AnthropicMessage? in
            switch message.role {
            case .system:
                return nil
            case .user:
                return AnthropicMessage(role: "user", content: [.text(.init(text: message.content))])
            case .assistant:
                var blocks: [AnthropicContentBlock] = []
                if message.content.isEmpty == false {
                    blocks.append(.text(.init(text: message.content)))
                }
                if let toolCalls = message.toolCalls {
                    blocks.append(contentsOf: toolCalls.map { call in
                        .toolUse(.init(
                            id: call.id,
                            name: call.name,
                            input: parseJSONObject(call.arguments)
                        ))
                    })
                }
                if blocks.isEmpty {
                    blocks.append(.text(.init(text: "")))
                }
                return AnthropicMessage(role: "assistant", content: blocks)
            case .tool:
                guard let toolCallID = message.toolCallId else {
                    return AnthropicMessage(role: "user", content: [.text(.init(text: message.content))])
                }
                return AnthropicMessage(
                    role: "user",
                    content: [
                        .toolResult(
                            .init(
                                toolUseID: toolCallID,
                                content: message.content,
                                isError: false
                            )
                        )
                    ]
                )
            }
        }

        return AnthropicRequest(
            model: model,
            system: system.isEmpty ? nil : system,
            messages: anthropicMessages,
            maxTokens: config.maxTokens,
            temperature: config.temperature,
            stream: config.stream,
            tools: tools?.map(AnthropicToolDefinition.init)
        )
    }

    private func parseJSONObject(_ raw: String) -> [String: Any] {
        guard let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return object
    }

    private func makeRequest<T: Encodable>(body: T) throws -> URLRequest {
        let endpoint = baseURL.appendingPathComponent("messages")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        if apiKey.isEmpty == false {
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        }
        request.httpBody = try JSONEncoder().encode(body)
        return request
    }

    private func validateResponse(_ response: URLResponse, data: Data?) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse("缺少 HTTP 响应")
        }

        switch httpResponse.statusCode {
        case 200...299:
            return
        case 401:
            throw LLMError.invalidAPIKey
        case 429:
            throw LLMError.rateLimited
        default:
            let message = data.flatMap { String(data: $0, encoding: .utf8) } ?? "HTTP \(httpResponse.statusCode)"
            throw LLMError.invalidResponse(message)
        }
    }

    private func mapTransportError(_ error: Error) -> Error {
        LLMError.networkError(underlying: error)
    }

    private func mapError(_ error: Error) -> Error {
        if let llmError = error as? LLMError {
            return llmError
        }
        return mapTransportError(error)
    }
}

private struct AnthropicToolState {
    let id: String
    let name: String
}

private struct AnthropicRequest: Encodable {
    let model: String
    let system: [AnthropicSystemBlock]?
    let messages: [AnthropicMessage]
    let maxTokens: Int
    let temperature: Double
    let stream: Bool
    let tools: [AnthropicToolDefinition]?

    enum CodingKeys: String, CodingKey {
        case model
        case system
        case messages
        case maxTokens = "max_tokens"
        case temperature
        case stream
        case tools
    }
}

private struct AnthropicSystemBlock: Encodable {
    let type = "text"
    let text: String
    let cacheControl: AnthropicCacheControl?

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case cacheControl = "cache_control"
    }
}

private struct AnthropicCacheControl: Encodable {
    let type: String
}

private struct AnthropicMessage: Encodable {
    let role: String
    let content: [AnthropicContentBlock]
}

private enum AnthropicContentBlock: Encodable, Decodable {
    case text(AnthropicTextBlock)
    case image(AnthropicImageBlock)
    case toolUse(AnthropicToolUseBlock)
    case toolResult(AnthropicToolResultBlock)
    case unknown

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case source
        case id
        case name
        case input
        case toolUseID = "tool_use_id"
        case content
        case isError = "is_error"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "text":
            self = .text(try AnthropicTextBlock(from: decoder))
        case "image":
            self = .image(try AnthropicImageBlock(from: decoder))
        case "tool_use":
            self = .unknown
        case "tool_result":
            self = .toolResult(try AnthropicToolResultBlock(from: decoder))
        default:
            self = .unknown
        }
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case .text(let value):
            try value.encode(to: encoder)
        case .image(let value):
            try value.encode(to: encoder)
        case .toolUse(let value):
            try value.encode(to: encoder)
        case .toolResult(let value):
            try value.encode(to: encoder)
        case .unknown:
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode("text", forKey: .type)
            try container.encode("", forKey: .text)
        }
    }
}

private struct AnthropicToolUseBlock: Encodable {
    let type = "tool_use"
    let id: String
    let name: String
    let input: [String: Any]

    enum CodingKeys: String, CodingKey {
        case type
        case id
        case name
        case input
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try AnthropicAnyEncodable(input).encode(to: container.superEncoder(forKey: .input))
    }
}

private struct AnthropicTextBlock: Encodable, Decodable {
    let type: String = "text"
    let text: String
}

private struct AnthropicImageBlock: Encodable, Decodable {
    let type: String = "image"
    let source: AnthropicImageSource
}

private struct AnthropicImageSource: Encodable, Decodable {
    let type: String
    let mediaType: String
    let data: String

    enum CodingKeys: String, CodingKey {
        case type
        case mediaType = "media_type"
        case data
    }
}

private struct AnthropicToolResultBlock: Encodable, Decodable {
    let type: String = "tool_result"
    let toolUseID: String
    let content: String
    let isError: Bool

    enum CodingKeys: String, CodingKey {
        case type
        case toolUseID = "tool_use_id"
        case content
        case isError = "is_error"
    }
}

private struct AnthropicToolDefinition: Encodable {
    let name: String
    let description: String
    let inputSchema: [String: Any]

    init(_ tool: AgentToolDefinition) {
        name = tool.name
        description = tool.description
        inputSchema = tool.parametersSchema
    }

    enum CodingKeys: String, CodingKey {
        case name
        case description
        case inputSchema = "input_schema"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: AnthropicDynamicCodingKey.self)
        try container.encode(name, forKey: AnthropicDynamicCodingKey("name"))
        try container.encode(description, forKey: AnthropicDynamicCodingKey("description"))
        try AnthropicAnyEncodable(inputSchema).encode(to: container.superEncoder(forKey: AnthropicDynamicCodingKey("input_schema")))
    }
}

private struct AnthropicResponse: Decodable {
    let content: [AnthropicContentBlock]
}

private struct AnthropicContentBlockStart: Decodable {
    let index: Int
    let contentBlock: AnthropicStartedContentBlock

    enum CodingKeys: String, CodingKey {
        case index
        case contentBlock = "content_block"
    }
}

private struct AnthropicStartedContentBlock: Decodable {
    let type: String
    let id: String?
    let name: String?
}

private struct AnthropicContentBlockDelta: Decodable {
    let index: Int
    let delta: AnthropicDelta
}

private struct AnthropicDelta: Decodable {
    let type: String
    let text: String?
    let partialJSON: String?

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case partialJSON = "partial_json"
    }
}

private struct AnthropicDynamicCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init(_ stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = "\(intValue)"
        self.intValue = intValue
    }
}

private struct AnthropicAnyEncodable: Encodable {
    private let value: Any

    init(_ value: Any) {
        self.value = value
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let string as String:
            try container.encode(string)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let bool as Bool:
            try container.encode(bool)
        case let array as [Any]:
            try container.encode(array.map(AnthropicAnyEncodable.init))
        case let dictionary as [String: Any]:
            try container.encode(dictionary.mapValues(AnthropicAnyEncodable.init))
        case Optional<Any>.none:
            try container.encodeNil()
        default:
            throw EncodingError.invalidValue(value, .init(codingPath: encoder.codingPath, debugDescription: "不支持的 JSON 值"))
        }
    }
}
