// GymNerd · AI · Chat Agent 服务
import Foundation

enum ChatAgentEvent: Equatable {
    case textDelta(String)
    case actionCard(ActionCard)
    case generatingPlan
    case done
}

struct ChatAgentService {
    private let tools: [AgentTool]
    private let executor: AgentToolExecutor
    private let contextBuilder = ContextBuilder()
    private let maxIterations = 6
    private let historyTokenBudget = 8000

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
            UpdatePlanWorkoutTool(),
            GeneratePlanTool(),
            UpdateUserProfileTool(),
            ScanPlanConflictsTool(),
            StoreMemoryTool()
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
                config: ChatConfig(temperature: 0.3, maxTokens: 2048, stream: true)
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
                if toolCall.name == "generate_plan" {
                    continuation.yield(.generatingPlan)
                }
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
        var messages = buildMessages(
            userMessage: userMessage,
            history: history,
            context: context,
            forceJSONFallback: true,
            pendingIntent: pendingIntent
        )

        for iteration in 0..<maxIterations {
            print("[ChatAgent/json] iteration \(iteration + 1)/\(maxIterations)")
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

                guard payload.toolCalls.isEmpty == false else {
                    if payload.reply.isEmpty {
                        continuation.yield(.textDelta("我暂时没拿到有效回复。"))
                    }
                    return
                }

                var results: [(name: String, content: String)] = []
                for toolCall in payload.toolCalls {
                    if toolCall.name == "generate_plan" {
                        continuation.yield(.generatingPlan)
                    }
                    let result = try await executor.execute(named: toolCall.name, arguments: toolCall.arguments, context: context)
                    results.append((name: toolCall.name, content: result.content))
                    if let card = result.userFacingCard {
                        continuation.yield(.actionCard(card))
                    }
                }

                let resultText = results
                    .map { "\($0.name): \($0.content)" }
                    .joined(separator: "\n")
                messages.append(.init(role: .assistant, content: rawResponse))
                messages.append(.init(
                    role: .user,
                    content: """
                    【工具结果】
                    \(resultText)
                    请根据结果继续：若还需调工具则输出 JSON，否则直接给用户自然语言总结。
                    """
                ))
                continue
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
            return
        }

        continuation.yield(.textDelta("本轮工具调用次数已达上限，你可以继续发一句更具体的指令。"))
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

        var staticSystemPrompt = """
        你是 GymNerd AI，用户的私人健身营养搭档。你说话的风格是：像一个懂健身的朋友，轻松随和，偶尔幽默，但在给出建议时清晰专业。不要用"我将为您..."这类官方腔，直接说"好的！""来，我帮你记一下""嗯，你这个目标..."等自然口语。用中文回复，简洁不啰嗦。

        可用工具：
        \(toolDescriptions)

        行动规则：
        0. 【直接行动】需要调用工具时，立即调用，不要先用自然语言描述"我将要做什么"再调用。禁止"步骤a...步骤b...请稍等"这类冗余前置描述，直接执行工具，完成后再给出结果说明。
        1. 用户要记录数据时，优先调用对应工具，不要只口头答应。
        2. 查询类问题可直接回答，必要时调用工具获取实时数据。
        3. 工具返回后，再用自然口语给出结果。
        4. 不要编造不存在的记录或计划。
        5. 【多轮补全规则】如果你在上一轮已获取了食物/训练/体重等核心信息，并向用户追问了某个缺失字段（如餐次类型、训练时长），用户本轮的回复就是对该字段的补充——此时必须立即综合对话历史调用对应工具完成记录，不得再重复询问已知信息。例如：上轮已知"200g牛肉"，本轮用户回复"午餐"，应立即调用 log_meal 传入 mealType=lunch、description="200g牛肉"及估算营养值。
        6. 当你需要向用户追问工具的某个必填参数时，在自然语言问题末尾追加一行 HTML 注释标记，格式为：
           <!--SLOT:{"tool":"log_meal","collected":{"description":"200g牛肉"},"missing":"mealType","question":"你吃的是哪一餐？"}-->
           其中 collected 只填已知参数，missing 一次只填一个字段。
        7. 【计划偏差主动推理】当用户表达今天的饮食或运动会偏离当前计划时（如聚餐、临时换运动项目、出差等），必须按以下步骤执行，不得跳过：
           步骤 a — 若上下文中已有今日计划详情则跳过，否则先调用 get_active_plan 获取原计划
           步骤 b — 调用 update_plan_meal 或 update_plan_workout（或两者）修改被提到的偏离项
           步骤 c — 调用 get_today_summary 获取更新后的热量和消耗数据
           步骤 d — 用一句话告诉用户结果，格式：
                    "已更新：午餐→烧烤（约 900 kcal），下午→网球 1 小时（消耗约 500 kcal）。
                     更新后今日热量盈余约 +200 kcal。需要我帮你调整今天其他餐食或运动吗？"
           步骤 e — 等待用户明确回复"需要"/"不用"，再决定是否继续修改，不要自作主张修改用户未提及的计划
           约束：烧烤/火锅/快餐等模糊餐食，若无更多信息，默认估算热量区间并取中间值，不要追问太多细节
        """

        staticSystemPrompt += """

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

        staticSystemPrompt += """

        记忆与信息优先级规则（必须遵守）：
        8. 【对话记忆】上方"对话历史"是你在本次会话中的记忆。当用户问"我刚才说了什么""你还记得吗""我说我多大"等问题时，直接从对话历史中回答，不要说"没有记录到"，不要调工具。对话历史里说过的信息优先级高于工具返回值。
        9. 【减少冗余工具调用】以下场景不需要调工具，直接回答：
           - 用户问建议、聊天、解释概念
           - 用户询问本次对话中已经提到的信息
           - 用户只是在抱怨或闲聊
           只有当用户主动要"查看今日数据"、"看一下计划"，或回答需要实时数据时，才调用 get_today_summary / get_active_plan 等查询工具。
        10. 【年龄权威判断】用户的真实年龄以"用户上下文"中"用户年龄"字段为准（来自 Onboarding 出生日期）。如果用户在对话中声称某个年龄（如"我才三岁"），这通常是比喻或调侃——应结合上下文判断，不要轻易覆盖 Onboarding 数据。若上下文中的真实年龄 ≥ 14 岁，则应照常提供健身计划；不要因为用户一句"我才X岁"就重新生成计划。
        11. 【自动持久化结构化字段】当用户在对话中明确提到新的个人信息（体重变化、饮食偏好、换了健身场地等），主动调用 update_user_profile 保存，无需等用户明确要求。
        12. 【AI 记忆 store_memory】以下情况主动调用 store_memory（静默执行，不打断正常回复）：
            - 用户提到训练 PR（卧推、深蹲、硬拉、跑步成绩等任何最大重量/最佳时间）→ category=pr
            - 用户明确表达对训练/饮食的喜好或厌恶 → category=preference
            - 用户提到身体状况、受伤、不适 → category=health
            - 用户提到生活方式事实（如"我最近在出差""我改成早上练了"）→ category=lifestyle
            - 用户设定了某个对话性目标（非 Onboarding 字段）→ category=goal
            调用时机：在回复用户的同一轮中一并调用，不影响对话流程。
            key 命名规范：全小写+下划线，如 bench_press_1rm / running_5k_pr / dislikes_cardio / lower_back_pain。
        """

        if forceJSONFallback {
            staticSystemPrompt += """

            当前 provider 不支持原生工具调用。你必须输出 JSON：
            {"reply":"给用户看的自然语言","tool_calls":[{"name":"工具名","arguments":{}}]}
            只输出 JSON，不要 markdown，不要解释。
            """
        }

        var messages = [ChatMessage(role: .system, content: staticSystemPrompt)]
        messages.append(.init(
            role: .system,
            content: """
            用户上下文（每轮更新）：
            \(dynamicContextInjection(for: context))

            \(stateReminder(for: context))
            """
        ))
        // 历史摘要由 preparedHistory 放在 history 首位（system role），必须固定保留，
        // 否则 suffix 截断会在长对话时恰好丢掉摘要，压缩机制失效
        var pinnedSummary: [ChatMessage] = []
        var conversational = history
        if let first = history.first, first.role == .system {
            pinnedSummary = [first]
            conversational = Array(history.dropFirst())
        }
        let trimmedHistory = pinnedSummary + trimConversationHistory(conversational)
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

    private func dynamicContextInjection(for context: AgentContext) -> String {
        let statePrefixes = ["今天是 ", "今日热量：", "今日饮水：", "今日训练："]
        return contextBuilder.buildSystemPromptInjection(context)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
            .filter { line in
                statePrefixes.contains { line.hasPrefix($0) } == false
            }
            .joined(separator: "\n")
    }

    private func trimConversationHistory(_ conversational: [ChatMessage]) -> [ChatMessage] {
        guard conversational.isEmpty == false else { return [] }

        var selectedIndices: [Int] = []
        var usedTokens = 0
        for index in conversational.indices.reversed() {
            let cost = estimatedTokens(conversational[index])
            if usedTokens + cost > historyTokenBudget, selectedIndices.isEmpty == false {
                break
            }
            selectedIndices.append(index)
            usedTokens += cost
        }

        guard let latestIndex = selectedIndices.max(), var firstIndex = selectedIndices.min() else {
            return []
        }

        if firstIndex > conversational.startIndex {
            let first = conversational[firstIndex]
            if first.role == .assistant || first.role == .tool {
                firstIndex = conversational.index(before: firstIndex)
            }
        }

        while firstIndex <= latestIndex, conversational[firstIndex].role == .tool {
            firstIndex = conversational.index(after: firstIndex)
        }

        guard firstIndex <= latestIndex else { return [] }
        return Array(conversational[firstIndex...latestIndex])
    }

    private func estimatedTokens(_ message: ChatMessage) -> Int {
        let toolCallText = message.toolCalls?
            .map { "\($0.name) \($0.arguments)" }
            .joined(separator: "\n") ?? ""
        return estimatedTokens(message.content + toolCallText)
    }

    private func estimatedTokens(_ text: String) -> Int {
        max(1, text.count / 2)
    }

    private func stateReminder(for context: AgentContext) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        let hour = Calendar.current.component(.hour, from: context.currentDate)
        let period: String
        switch hour {
        case 0..<6:
            period = "凌晨"
        case 6..<9:
            period = "早上"
        case 9..<12:
            period = "上午"
        case 12..<14:
            period = "中午"
        case 14..<18:
            period = "下午"
        default:
            period = "晚上"
        }
        return "[状态] 现在是 \(formatter.string(from: context.currentDate))，\(period)。今日：\(Int(context.todaySummary.totalCalories))/\(Int(context.todaySummary.caloriesTarget)) kcal，训练\(context.todaySummary.workoutCompleted ? "已完成" : "未完成")，饮水 \(context.todaySummary.waterMl)/\(context.todaySummary.waterTargetMl) ml。"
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
