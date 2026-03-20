// GymNerd · Debug · NDJSON event logger for development builds
#if DEBUG
import Foundation

struct DebugLogger {
    static let shared = DebugLogger()

    private let fileURL: URL = {
        FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("gymnerd_debug.json")
    }()

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private init() {}

    func log(_ event: DebugEvent) {
        do {
            let directoryURL = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

            let encoded = try Self.encoder.encode(event)
            var line = Data()
            line.append(encoded)
            line.append(0x0A)

            if FileManager.default.fileExists(atPath: fileURL.path) == false {
                FileManager.default.createFile(atPath: fileURL.path, contents: nil)
            }

            let handle = try FileHandle(forWritingTo: fileURL)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
        } catch {
            NSLog("[DebugLogger] Failed to write debug log: %@", error.localizedDescription)
        }
    }
}

enum DebugEvent: Codable {
    case llmRequest(timestamp: Date = .now, model: String, provider: String, messages: [ChatMessage], config: LLMRequestConfig)
    case llmResponse(timestamp: Date = .now, rawText: String, parseOk: Bool, parseError: String?)
    case chatTurn(timestamp: Date = .now, role: String, content: String)

    enum CodingKeys: String, CodingKey {
        case type
        case timestamp
        case model
        case provider
        case messages
        case config
        case rawText = "raw_text"
        case parseOk = "parse_ok"
        case parseError = "parse_error"
        case role
        case content
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)

        switch type {
        case "llm_request":
            self = .llmRequest(
                timestamp: try container.decode(Date.self, forKey: .timestamp),
                model: try container.decode(String.self, forKey: .model),
                provider: try container.decode(String.self, forKey: .provider),
                messages: try container.decode([ChatMessage].self, forKey: .messages),
                config: try container.decode(LLMRequestConfig.self, forKey: .config)
            )
        case "llm_response":
            self = .llmResponse(
                timestamp: try container.decode(Date.self, forKey: .timestamp),
                rawText: try container.decode(String.self, forKey: .rawText),
                parseOk: try container.decode(Bool.self, forKey: .parseOk),
                parseError: try container.decodeIfPresent(String.self, forKey: .parseError)
            )
        case "chat_turn":
            self = .chatTurn(
                timestamp: try container.decode(Date.self, forKey: .timestamp),
                role: try container.decode(String.self, forKey: .role),
                content: try container.decode(String.self, forKey: .content)
            )
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown debug event type: \(type)")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .llmRequest(let timestamp, let model, let provider, let messages, let config):
            try container.encode("llm_request", forKey: .type)
            try container.encode(timestamp, forKey: .timestamp)
            try container.encode(model, forKey: .model)
            try container.encode(provider, forKey: .provider)
            try container.encode(messages, forKey: .messages)
            try container.encode(config, forKey: .config)
        case .llmResponse(let timestamp, let rawText, let parseOk, let parseError):
            try container.encode("llm_response", forKey: .type)
            try container.encode(timestamp, forKey: .timestamp)
            try container.encode(rawText, forKey: .rawText)
            try container.encode(parseOk, forKey: .parseOk)
            try container.encodeIfPresent(parseError, forKey: .parseError)
        case .chatTurn(let timestamp, let role, let content):
            try container.encode("chat_turn", forKey: .type)
            try container.encode(timestamp, forKey: .timestamp)
            try container.encode(role, forKey: .role)
            try container.encode(content, forKey: .content)
        }
    }
}

struct LLMRequestConfig: Codable {
    let temperature: Double
    let maxTokens: Int
    let stream: Bool

    enum CodingKeys: String, CodingKey {
        case temperature
        case maxTokens = "maxTokens"
        case stream
    }
}
#endif
