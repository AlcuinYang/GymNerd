// GymNerd · AI · 兼容 OpenAI Chat Completions 的通用 Provider
import Foundation

final class OpenAICompatibleProvider: LLMProvider {
    let name: String
    let baseURL: URL
    let defaultModel: String
    let supportsVision: Bool
    let supportsToolUse: Bool

    private let apiKey: String
    private let visionModel: String?
    private let fixedTemperature: Double?
    private let urlSession: URLSession

    init(config: ProviderConfig, urlSession: URLSession = .shared) {
        self.name = config.name
        self.baseURL = config.baseURL
        self.defaultModel = config.model
        self.supportsVision = config.supportsVision
        self.supportsToolUse = config.supportsToolUse
        self.apiKey = config.apiKey
        self.visionModel = config.visionModel
        self.fixedTemperature = config.fixedTemperature
        self.urlSession = urlSession
    }

    func chat(
        messages: [ChatMessage],
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error> {
        streamChat(messages: messages, tools: nil, model: defaultModel, config: config)
    }

    func chatWithTools(
        messages: [ChatMessage],
        tools: [AgentToolDefinition],
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error> {
        streamChat(messages: messages, tools: tools, model: defaultModel, config: config)
    }

    func analyzeImage(_ imageData: Data, prompt: String) async throws -> String {
        guard supportsVision else {
            throw LLMError.modelNotSupported(model: defaultModel)
        }

        let model = visionModel ?? defaultModel
        let payload = ChatCompletionRequest(
            model: model,
            messages: [
                .init(
                    role: "user",
                    content: [
                        .text(.init(text: prompt)),
                        .imageURL(.init(imageURL: .init(url: "data:image/jpeg;base64,\(imageData.base64EncodedString())")))
                    ],
                    toolCallID: nil,
                    name: nil
                )
            ],
            temperature: fixedTemperature ?? 0.2,
            maxTokens: 2048,
            stream: false,
            tools: nil
        )

        let request = try makeRequest(path: "chat/completions", body: payload)
        let (data, response): (Data, URLResponse)

        do {
            (data, response) = try await urlSession.data(for: request)
        } catch {
            throw mapTransportError(error)
        }

        try validateResponse(response, data: data)

        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content, content.isEmpty == false else {
            throw LLMError.invalidResponse("未获取到图像分析结果")
        }

        return content
    }

    private func streamChat(
        messages: [ChatMessage],
        tools: [AgentToolDefinition]?,
        model: String,
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    NSLog("[OpenAI] ▶ streamChat model=\(model) tools=\(tools?.map(\.name) ?? []) messages=\(messages.count) stream=\(config.stream)")
                    let payload = ChatCompletionRequest(
                        model: model,
                        messages: messages.map { msg in
                            ChatRequestMessage(
                                role: msg.role.rawValue,
                                content: msg.toolCalls == nil ? [.text(.init(text: msg.content))] : [],
                                toolCallID: msg.toolCallId,
                                name: msg.toolName,
                                toolCalls: msg.toolCalls?.map {
                                    ChatRequestToolCall(id: $0.id, name: $0.name, arguments: $0.arguments)
                                }
                            )
                        },
                        temperature: fixedTemperature ?? config.temperature,
                        maxTokens: config.maxTokens,
                        stream: config.stream,
                        tools: tools?.map { ChatToolDefinition(from: $0) }
                    )

                    let timeout: TimeInterval = config.stream ? 60 : 180
                    let request = try makeRequest(path: "chat/completions", body: payload, timeout: timeout)
                    NSLog("[OpenAI] → POST \(request.url?.absoluteString ?? "nil")")

                    if config.stream == false {
                        let (data, response) = try await urlSession.data(for: request)
                        if let http = response as? HTTPURLResponse {
                            NSLog("[OpenAI] ← HTTP \(http.statusCode)")
                        }
                        try validateResponse(response, data: data)
                        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
                        if let content = decoded.choices.first?.message.content, content.isEmpty == false {
                            continuation.yield(.text(content))
                        }
                        continuation.yield(.done)
                        continuation.finish()
                        return
                    }

                    let (bytes, response) = try await urlSession.bytes(for: request)
                    if let http = response as? HTTPURLResponse {
                        NSLog("[OpenAI] ← HTTP \(http.statusCode)")
                    }
                    // 流式接口 400 时需要先读 body 才能获得错误详情
                    if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                        var errorBody = ""
                        for try await line in bytes.lines { errorBody += line }
                        NSLog("[OpenAI] ❌ error body: \(errorBody.prefix(300))")
                        try validateResponse(response, data: errorBody.data(using: .utf8))
                    }

                    var toolState: [String: ToolAccumulator] = [:]
                    // index → real id 映射：OpenAI SSE 规范中 id 只在首个 chunk 出现
                    var indexToId: [Int: String] = [:]

                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let dataLine = String(line.dropFirst(6))

                        if dataLine == "[DONE]" {
                            continuation.yield(.done)
                            continuation.finish()
                            return
                        }

                        guard let data = dataLine.data(using: .utf8) else {
                            continue
                        }

                        let chunk = try JSONDecoder().decode(StreamChunk.self, from: data)
                        guard let choice = chunk.choices.first else { continue }

                        if let content = choice.delta.content, content.isEmpty == false {
                            continuation.yield(.text(content))
                        }

                        guard let toolCalls = choice.delta.toolCalls else { continue }
                        for toolCall in toolCalls {
                            // 首个 chunk 带真实 id，后续 chunk id=nil，用 index 反查
                            if let realId = toolCall.id {
                                indexToId[toolCall.index] = realId
                            }
                            let id = indexToId[toolCall.index] ?? toolCall.index.description
                            let delta = toolCall.function?.arguments ?? ""
                            let name = toolCall.function?.name

                            if var accumulator = toolState[id] {
                                if let name {
                                    accumulator.name = name
                                }
                                accumulator.arguments += delta
                                toolState[id] = accumulator
                                if delta.isEmpty == false {
                                    continuation.yield(.toolCallDelta(id: id, delta: delta))
                                }
                            } else {
                                let accumulator = ToolAccumulator(name: name ?? "", arguments: delta)
                                toolState[id] = accumulator
                                continuation.yield(.toolCall(id: id, name: accumulator.name, arguments: ""))
                                if delta.isEmpty == false {
                                    continuation.yield(.toolCallDelta(id: id, delta: delta))
                                }
                            }
                        }
                    }

                    continuation.finish(throwing: LLMError.invalidResponse("流式响应提前结束"))
                } catch {
                    continuation.finish(throwing: mapError(error))
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func makeRequest<T: Encodable>(path: String, body: T, timeout: TimeInterval = 60) throws -> URLRequest {
        let endpoint = baseURL.appendingPathComponent(path)
        var request = URLRequest(url: endpoint, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if apiKey.isEmpty == false {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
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

private struct ToolAccumulator {
    var name: String
    var arguments: String
}

private struct ChatCompletionRequest: Encodable {
    let model: String
    let messages: [ChatRequestMessage]
    let temperature: Double
    let maxTokens: Int
    let stream: Bool
    let tools: [ChatToolDefinition]?

    enum CodingKeys: String, CodingKey {
        case model
        case messages
        case temperature
        case maxTokens = "max_tokens"
        case stream
        case tools
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(model, forKey: .model)
        try container.encode(messages, forKey: .messages)
        try container.encode(temperature, forKey: .temperature)
        try container.encode(maxTokens, forKey: .maxTokens)
        try container.encode(stream, forKey: .stream)
        try container.encodeIfPresent(tools, forKey: .tools)
    }
}

private struct ChatRequestMessage: Encodable {
    let role: String
    let content: [ContentPart]
    let toolCallID: String?
    let name: String?
    let toolCalls: [ChatRequestToolCall]?

    init(role: String, content: [ContentPart], toolCallID: String? = nil, name: String? = nil, toolCalls: [ChatRequestToolCall]? = nil) {
        self.role = role
        self.content = content
        self.toolCallID = toolCallID
        self.name = name
        self.toolCalls = toolCalls
    }

    enum CodingKeys: String, CodingKey {
        case role
        case content
        case toolCallID = "tool_call_id"
        case name
        case toolCalls = "tool_calls"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(role, forKey: .role)
        if let toolCalls, toolCalls.isEmpty == false {
            // assistant tool_calls 消息：content 为 null，附带 tool_calls 数组
            try container.encodeNil(forKey: .content)
            try container.encode(toolCalls, forKey: .toolCalls)
        } else if content.count == 1, case .text(let t) = content[0] {
            // 纯文本消息使用字符串格式，兼容 DeepSeek / Kimi 等不支持数组 content 的 provider
            try container.encode(t.text, forKey: .content)
        } else {
            try container.encode(content, forKey: .content)
        }
        try container.encodeIfPresent(toolCallID, forKey: .toolCallID)
        try container.encodeIfPresent(name, forKey: .name)
    }
}

private struct ChatRequestToolCall: Encodable {
    let id: String
    let type: String = "function"
    let function: ChatRequestToolCallFunction

    init(id: String, name: String, arguments: String) {
        self.id = id
        self.function = ChatRequestToolCallFunction(name: name, arguments: arguments)
    }
}

private struct ChatRequestToolCallFunction: Encodable {
    let name: String
    let arguments: String
}

private enum ContentPart: Encodable {
    case text(TextContent)
    case imageURL(ImageContent)

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .imageURL(let image):
            try container.encode("image_url", forKey: .type)
            try container.encode(image.imageURL, forKey: .imageURL)
        }
    }

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case imageURL = "image_url"
    }
}

private struct TextContent: Encodable {
    let text: String
}

private struct ImageContent: Encodable {
    let imageURL: ImageURLPayload

    enum CodingKeys: String, CodingKey {
        case imageURL = "image_url"
    }
}

private struct ImageURLPayload: Encodable {
    let url: String
}

private struct ChatToolDefinition: Encodable {
    let type: String = "function"
    let function: ChatToolFunction

    init(from tool: AgentToolDefinition) {
        function = ChatToolFunction(
            name: tool.name,
            description: tool.description,
            parameters: tool.parametersSchema
        )
    }
}

private struct ChatToolFunction: Encodable {
    let name: String
    let description: String
    let parameters: [String: Any]

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicCodingKey.self)
        try container.encode(name, forKey: DynamicCodingKey("name"))
        try container.encode(description, forKey: DynamicCodingKey("description"))
        try AnyEncodable(parameters).encode(to: container.superEncoder(forKey: DynamicCodingKey("parameters")))
    }
}

private struct ChatCompletionResponse: Decodable {
    let choices: [CompletionChoice]
}

private struct CompletionChoice: Decodable {
    let message: CompletionMessage
}

private struct CompletionMessage: Decodable {
    let content: String?
}

private struct StreamChunk: Decodable {
    let choices: [StreamChoice]
}

private struct StreamChoice: Decodable {
    let delta: StreamDelta
}

private struct StreamDelta: Decodable {
    let content: String?
    let toolCalls: [StreamToolCall]?

    enum CodingKeys: String, CodingKey {
        case content
        case toolCalls = "tool_calls"
    }
}

private struct StreamToolCall: Decodable {
    let index: Int
    let id: String?
    let function: StreamToolFunction?
}

private struct StreamToolFunction: Decodable {
    let name: String?
    let arguments: String?
}

private struct DynamicCodingKey: CodingKey {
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

private struct AnyEncodable: Encodable {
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
            try container.encode(array.map(AnyEncodable.init))
        case let dictionary as [String: Any]:
            try container.encode(dictionary.mapValues(AnyEncodable.init))
        case Optional<Any>.none:
            try container.encodeNil()
        default:
            throw EncodingError.invalidValue(value, .init(codingPath: encoder.codingPath, debugDescription: "不支持的 JSON 值"))
        }
    }
}
