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
            GetExerciseAlternativesTool(),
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
        router: LLMRouter?,
        pendingIntent: PendingSlotIntent?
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
                            pendingIntent: pendingIntent,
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
        pendingIntent: PendingSlotIntent?,
        continuation: AsyncThrowingStream<ChatAgentEvent, Error>.Continuation
    ) async throws {
        if router.primaryProvider?.supportsToolUse == true {
            NSLog("[ChatAgent] → runNativeToolLoop")
            try await runNativeToolLoop(
                userMessage: userMessage,
                history: history,
                context: context,
                router: router,
                pendingIntent: pendingIntent,
                continuation: continuation
            )
        } else {
            NSLog("[ChatAgent] → runJSONFallbackLoop (provider does not support native tools)")
            try await runJSONFallbackLoop(
                userMessage: userMessage,
                history: history,
                context: context,
                router: router,
                pendingIntent: pendingIntent,
                continuation: continuation
            )
        }
    }

    private func runNativeToolLoop(
        userMessage: String,
        history: [ChatMessage],
        context: AgentContext,
        router: LLMRouter,
        pendingIntent: PendingSlotIntent?,
        continuation: AsyncThrowingStream<ChatAgentEvent, Error>.Continuation
    ) async throws {
        var messages = buildMessages(
            userMessage: userMessage,
            history: history,
            context: context,
            pendingIntent: pendingIntent
        )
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
        pendingIntent: PendingSlotIntent?,
        continuation: AsyncThrowingStream<ChatAgentEvent, Error>.Continuation
    ) async throws {
        let messages = buildMessages(
            userMessage: userMessage,
            history: history,
            context: context,
            forceJSONFallback: true,
            pendingIntent: pendingIntent
        )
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
        forceJSONFallback: Bool = false,
        pendingIntent: PendingSlotIntent? = nil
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
        5. 【多轮补全规则】如果你在上一轮已获取了食物/训练/体重等核心信息，并向用户追问了某个缺失字段（如餐次类型、训练时长），用户本轮的回复就是对该字段的补充——此时必须立即综合对话历史调用对应工具完成记录，不得再重复询问已知信息。例如：上轮已知"200g牛肉"，本轮用户回复"午餐"，应立即调用 log_meal 传入 mealType=lunch、description="200g牛肉"及估算营养值。
        6. 当你需要向用户追问工具的某个必填参数时，在自然语言问题末尾追加一行 HTML 注释标记，格式为：
           <!--SLOT:{"tool":"log_meal","collected":{"description":"200g牛肉"},"missing":"mealType","question":"你吃的是哪一餐？"}-->
           其中 collected 只填已知参数，missing 一次只填一个字段。
        """

        systemPrompt += """

        器材与场地规则（必须遵守）：
        1. 用户说"到健身房了"/"在家练"/"换地方练"时：
           主动问"你目前在哪里训练？和之前设置的一样吗？"
           确认后调用 update_user_profile(field: "trainingVenue", value: "commercial/homeGym/bodyweight")

        2. 用户说"没有XX器械"/"换个动作"时：
           先问："只改今天，还是以后都换掉？"
           - 只改今天 → 口头建议替代动作，不调用工具修改 Plan
           - 以后都换 → 调用 update_user_profile 更新器材 + 询问是否重新生成计划

        3. 替代动作选择优先级：同肌群徒手动作 > 用现有器材的变式 > 其他

        4. 用户说"我买了XX"/"新买的XX"时：
           调用 update_user_profile(field: "availableEquipment", value: "器材rawValue", mode: "append")
           回复："好的，已经把XX加入你的可用器材，下次生成计划会用上。"

        5. 商业健身房场地下，不要询问"你有没有XX器械"，默认可用。
        """

        if forceJSONFallback {
            systemPrompt += """

            当前 provider 不支持原生工具调用。你必须输出 JSON：
            {"reply":"给用户看的自然语言","tool_calls":[{"name":"工具名","arguments":{}}]}
            只输出 JSON，不要 markdown，不要解释。
            """
        }

        var messages = [ChatMessage(role: .system, content: systemPrompt)]
        let trimmedHistory = Array(history.suffix(10))
        let roleSequence = trimmedHistory.map(\.role.rawValue).joined(separator: ",")
        NSLog("[ChatAgent] buildMessages historyTrimmedCount=\(trimmedHistory.count) roles=[\(roleSequence)]")
        messages.append(contentsOf: trimmedHistory)
        if let pendingIntent {
            let collected = pendingIntent.collectedArgs
                .sorted { $0.key < $1.key }
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: ", ")
            messages.append(.init(
                role: .system,
                content: """
                [上下文] 你上一轮正在执行 \(pendingIntent.toolName)，已收集参数：\(collected)。
                还缺 \(pendingIntent.missingSlot)（你问的是："\(pendingIntent.questionAsked)"）。
                用户当前这条消息优先视为对该问题的回答，请直接补全参数后调用 \(pendingIntent.toolName)，不要重复询问已知信息。
                """
            ))
        }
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
