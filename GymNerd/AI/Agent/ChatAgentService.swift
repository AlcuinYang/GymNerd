// GymNerd · AI · Chat Agent 服务
import Foundation

enum ChatAgentEvent: Equatable {
    case textDelta(String)
    case actionCard(ActionCard)
    case done
}

struct ChatAgentService {
    private let tools: [AgentTool]
    private let executor: AgentToolExecutor
    private let contextBuilder = ContextBuilder()
    private let maxIterations = 4

    init(tools: [AgentTool]? = nil) {
        let resolvedTools = tools ?? [
            LogMealTool(),
            LogWorkoutTool(),
            LogBodyMetricTool(),
            LogWaterTool(),
            GetTodaySummaryTool(),
            GetRecentLogsTool(),
            GetActivePlanTool(),
            UpdatePlanMealTool(),
            GeneratePlanTool(),
            UpdateUserProfileTool(),
            ScanPlanConflictsTool()
        ]
        self.tools = resolvedTools
        self.executor = AgentToolExecutor(tools: resolvedTools)
    }

    func send(
        userMessage: String,
        history: [ChatMessage],
        context: AgentContext,
        router: LLMRouter?
    ) -> AsyncThrowingStream<ChatAgentEvent, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    if let router, router.primaryProvider != nil {
                        let providerName = router.primaryProvider?.name ?? "unknown"
                        let supportsTools = router.primaryProvider?.supportsToolUse == true
                        NSLog("[ChatAgent] ▶ send — provider=\(providerName) supportsToolUse=\(supportsTools) historyCount=\(history.count)")
                        NSLog("[ChatAgent] userMessage: \(userMessage.prefix(120))")
                        try await runAgentLoop(
                            userMessage: userMessage,
                            history: history,
                            context: context,
                            router: router,
                            continuation: continuation
                        )
                    } else {
                        NSLog("[ChatAgent] ⚠️ no primaryProvider — falling back to keyword route")
                        let lowered = userMessage.lowercased()
                        let result = try await route(userMessage: userMessage, lowered: lowered, context: context)
                        if let card = result.userFacingCard {
                            continuation.yield(.actionCard(card))
                        }
                        continuation.yield(.textDelta(result.content))
                    }
                    continuation.yield(.done)
                    continuation.finish()
                } catch {
                    NSLog("[ChatAgent] ❌ error: \(error)")
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func runAgentLoop(
        userMessage: String,
        history: [ChatMessage],
        context: AgentContext,
        router: LLMRouter,
        continuation: AsyncThrowingStream<ChatAgentEvent, Error>.Continuation
    ) async throws {
        if router.primaryProvider?.supportsToolUse == true {
            NSLog("[ChatAgent] → runNativeToolLoop")
            try await runNativeToolLoop(
                userMessage: userMessage,
                history: history,
                context: context,
                router: router,
                continuation: continuation
            )
        } else {
            NSLog("[ChatAgent] → runJSONFallbackLoop (provider does not support native tools)")
            try await runJSONFallbackLoop(
                userMessage: userMessage,
                history: history,
                context: context,
                router: router,
                continuation: continuation
            )
        }
    }

    private func runNativeToolLoop(
        userMessage: String,
        history: [ChatMessage],
        context: AgentContext,
        router: LLMRouter,
        continuation: AsyncThrowingStream<ChatAgentEvent, Error>.Continuation
    ) async throws {
        var messages = buildMessages(userMessage: userMessage, history: history, context: context)
        print("[ChatAgent/native] sending \(messages.count) messages to chatWithTools")

        for iteration in 0..<maxIterations {
            print("[ChatAgent/native] iteration \(iteration + 1)/\(maxIterations)")
            var assistantText = ""
            var toolCalls: [String: ToolCallAccumulator] = [:]
            var bufferedArguments: [String: String] = [:]

            for try await event in router.chatWithTools(
                messages: messages,
                tools: executor.definitions,
                config: ChatConfig(temperature: 0.3, maxTokens: 900, stream: true)
            ) {
                switch event {
                case .text(let text):
                    assistantText += text
                    continuation.yield(.textDelta(text))
                case .toolCall(let id, let name, let arguments):
                    print("[ChatAgent/native] toolCall id=\(id) name=\(name) args=\(arguments.prefix(80))")
                    toolCalls[id] = ToolCallAccumulator(
                        id: id,
                        name: name,
                        arguments: arguments + (bufferedArguments.removeValue(forKey: id) ?? "")
                    )
                case .toolCallDelta(let id, let delta):
                    if var existing = toolCalls[id] {
                        existing.arguments += delta
                        toolCalls[id] = existing
                    } else {
                        bufferedArguments[id, default: ""] += delta
                    }
                case .done:
                    print("[ChatAgent/native] stream done — assistantText.count=\(assistantText.count) toolCalls.count=\(toolCalls.count)")
                    break
                }
            }

            let resolvedCalls = toolCalls.values.filter { $0.name.isEmpty == false }

            // 把 assistant 消息（含 tool_calls）追加到历史，否则下一轮请求报 tool_call_id not found
            let toolCallInfos: [ChatMessage.ToolCallInfo]? = resolvedCalls.isEmpty ? nil : resolvedCalls.map {
                ChatMessage.ToolCallInfo(id: $0.id, name: $0.name, arguments: $0.arguments)
            }
            messages.append(.init(role: .assistant, content: assistantText, toolCalls: toolCallInfos))

            if resolvedCalls.isEmpty {
                if assistantText.isEmpty {
                    print("[ChatAgent/native] ⚠️ no text and no tool calls — returning fallback")
                    continuation.yield(.textDelta("我暂时没拿到有效回复。"))
                }
                return
            }

            for toolCall in resolvedCalls {
                let arguments = parseArguments(toolCall.arguments)
                print("[ChatAgent/native] executing tool \(toolCall.name) args=\(arguments)")
                do {
                    let result = try await executor.execute(named: toolCall.name, arguments: arguments, context: context)
                    print("[ChatAgent/native] tool result: \(result.content.prefix(120))")
                    if let card = result.userFacingCard {
                        continuation.yield(.actionCard(card))
                    }
                    messages.append(.init(role: .tool, content: result.content, toolCallId: toolCall.id, toolName: toolCall.name))
                } catch {
                    print("[ChatAgent/native] ❌ tool execution error: \(error)")
                    throw error
                }
            }
        }

        continuation.yield(.textDelta("本轮工具调用次数已达上限，你可以继续发一句更具体的指令。"))
    }

    private func runJSONFallbackLoop(
        userMessage: String,
        history: [ChatMessage],
        context: AgentContext,
        router: LLMRouter,
        continuation: AsyncThrowingStream<ChatAgentEvent, Error>.Continuation
    ) async throws {
        let messages = buildMessages(userMessage: userMessage, history: history, context: context, forceJSONFallback: true)
        var rawResponse = ""

        for try await event in router.chat(messages: messages, config: ChatConfig(temperature: 0.2, maxTokens: 900, stream: true)) {
            if case .text(let text) = event {
                rawResponse += text
            }
        }

        if let payload = parseFallbackPayload(from: rawResponse) {
            if payload.reply.isEmpty == false {
                continuation.yield(.textDelta(payload.reply))
            }

            for toolCall in payload.toolCalls {
                let result = try await executor.execute(named: toolCall.name, arguments: toolCall.arguments, context: context)
                if let card = result.userFacingCard {
                    continuation.yield(.actionCard(card))
                }
                if payload.reply.isEmpty {
                    continuation.yield(.textDelta(result.content))
                }
            }
            return
        }

        let cleaned = rawResponse.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty == false {
            continuation.yield(.textDelta(cleaned))
            return
        }

        let lowered = userMessage.lowercased()
        let result = try await route(userMessage: userMessage, lowered: lowered, context: context)
        if let card = result.userFacingCard {
            continuation.yield(.actionCard(card))
        }
        continuation.yield(.textDelta(result.content))
    }

    private func route(userMessage: String, lowered: String, context: AgentContext) async throws -> ToolResult {
        if lowered.contains("喝") && lowered.contains("水") {
            return try await executor.execute(named: "log_water", arguments: ["amountMl": inferredWaterAmount(from: userMessage)], context: context)
        }
        if lowered.contains("早餐") || lowered.contains("午餐") || lowered.contains("晚餐") || lowered.contains("吃") {
            return try await executor.execute(
                named: "log_meal",
                arguments: [
                    "mealType": inferredMealType(from: userMessage).rawValue,
                    "description": userMessage,
                    "estimatedCalories": inferredCalories(from: userMessage) as Any
                ],
                context: context
            )
        }
        if lowered.contains("训练") || lowered.contains("跑") || lowered.contains("健身") {
            return try await executor.execute(
                named: "log_workout",
                arguments: [
                    "workoutType": inferredWorkoutType(from: userMessage).rawValue,
                    "durationMin": inferredDuration(from: userMessage) ?? 30,
                    "notes": userMessage
                ],
                context: context
            )
        }
        if lowered.contains("体重") || lowered.contains("体脂") {
            return try await executor.execute(
                named: "log_body_metric",
                arguments: ["weightKg": inferredWeight(from: userMessage) as Any],
                context: context
            )
        }
        if lowered.contains("进度") || lowered.contains("今天") && lowered.contains("怎么样") {
            return try await executor.execute(named: "get_today_summary", arguments: [:], context: context)
        }
        if lowered.contains("计划") {
            return try await executor.execute(named: "get_active_plan", arguments: [:], context: context)
        }
        return ToolResult(content: "我先记下你的问题。当前最直接的是：记录饮食、训练、饮水，或者查看今日进度。", userFacingCard: nil)
    }

    private func buildMessages(
        userMessage: String,
        history: [ChatMessage],
        context: AgentContext,
        forceJSONFallback: Bool = false
    ) -> [ChatMessage] {
        let toolDescriptions = tools.map { tool in
            "\(tool.name): \(tool.description)"
        }.joined(separator: "\n")

        var systemPrompt = """
        你是 GymNerd 的健身与营养助理。回答使用简洁中文，优先帮助用户记录、查询和调整计划。

        当前用户上下文：
        \(contextBuilder.buildSystemPromptInjection(context))

        可用工具：
        \(toolDescriptions)

        规则：
        1. 用户要记录数据时，优先调用对应工具，不要只口头答应。
        2. 查询类问题可直接回答，必要时调用工具获取实时数据。
        3. 工具返回后，再用自然中文给出结果。
        4. 不要编造不存在的记录或计划。
        """

        if forceJSONFallback {
            systemPrompt += """

            当前 provider 不支持原生工具调用。你必须输出 JSON：
            {"reply":"给用户看的自然语言","tool_calls":[{"name":"工具名","arguments":{}}]}
            只输出 JSON，不要 markdown，不要解释。
            """
        }

        var messages = [ChatMessage(role: .system, content: systemPrompt)]
        messages.append(contentsOf: history.suffix(10))
        messages.append(.init(role: .user, content: userMessage))
        return messages
    }

    private func parseArguments(_ raw: String) -> [String: Any] {
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return json
    }

    private func parseFallbackPayload(from raw: String) -> FallbackPayload? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let jsonData = extractJSONObject(from: trimmed)?.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            return nil
        }

        let reply = object["reply"] as? String ?? ""
        let toolCalls = (object["tool_calls"] as? [[String: Any]] ?? []).compactMap { item -> FallbackToolCall? in
            guard let name = item["name"] as? String else { return nil }
            return FallbackToolCall(name: name, arguments: item["arguments"] as? [String: Any] ?? [:])
        }

        return FallbackPayload(reply: reply, toolCalls: toolCalls)
    }

    private func extractJSONObject(from text: String) -> String? {
        var started = false
        var depth = 0
        var inString = false
        var escaping = false
        var buffer = ""

        for character in text {
            if started {
                buffer.append(character)
            }

            if character == "\"" && escaping == false {
                inString.toggle()
            }

            if inString == false {
                if character == "{" {
                    if started == false {
                        started = true
                        buffer = "{"
                    }
                    depth += 1
                } else if character == "}" {
                    depth -= 1
                    if started && depth == 0 {
                        return buffer
                    }
                }
            }

            escaping = character == "\\" && escaping == false
            if character != "\\" {
                escaping = false
            }
        }

        return nil
    }

    private func inferredMealType(from text: String) -> MealType {
        if text.contains("早餐") { return .breakfast }
        if text.contains("晚餐") { return .dinner }
        if text.contains("加餐") || text.contains("零食") { return .snack }
        return .lunch
    }

    private func inferredWorkoutType(from text: String) -> WorkoutType {
        if text.contains("跑") || text.contains("骑") { return .cardio }
        if text.contains("拉伸") || text.contains("瑜伽") { return .flexibility }
        return .strength
    }

    private func inferredCalories(from text: String) -> Double? {
        firstNumber(in: text)
    }

    private func inferredDuration(from text: String) -> Int? {
        Int(firstNumber(in: text) ?? 0)
    }

    private func inferredWeight(from text: String) -> Double? {
        firstNumber(in: text)
    }

    private func inferredWaterAmount(from text: String) -> Int {
        if text.contains("一瓶") { return 500 }
        if text.contains("一杯") { return 250 }
        return Int(firstNumber(in: text) ?? 300)
    }

    private func firstNumber(in text: String) -> Double? {
        let pattern = #"\d+(\.\d+)?"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range, in: text) else {
            return nil
        }
        return Double(String(text[range]))
    }
}

private struct ToolCallAccumulator {
    var id: String
    var name: String
    var arguments: String

    init(id: String = UUID().uuidString, name: String, arguments: String) {
        self.id = id
        self.name = name
        self.arguments = arguments
    }
}

private struct FallbackPayload {
    let reply: String
    let toolCalls: [FallbackToolCall]
}

private struct FallbackToolCall {
    let name: String
    let arguments: [String: Any]
}
