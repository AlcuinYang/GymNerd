// GymNerd · Chat · 对话视图模型
import Foundation
import SwiftData

@MainActor
final class ChatViewModel: ObservableObject {
    struct Bubble: Identifiable, Equatable {
        enum Role: Equatable { case user, assistant }
        let id = UUID()
        let role: Role
        var text: String
    }

    enum Item: Identifiable, Equatable {
        case bubble(Bubble)
        case card(ActionCard)

        var id: UUID {
            switch self {
            case .bubble(let b): b.id
            case .card(let c): c.id
            }
        }
    }

    @Published var items: [Item] = []
    @Published var inputText = ""
    @Published var nudges: [Nudge] = []
    @Published var quickActions: [QuickAction] = []
    @Published var pendingIntent: PendingSlotIntent?
    @Published var isSending = false
    @Published var isGeneratingPlan = false

    private let chatService = ChatAgentService()
    private let contextBuilder = ContextBuilder()
    private let memoryService = ConversationMemoryService()
    private var memoryExtractor: MemoryExtractor?
    private var hasLoadedPersistedConversation = false
    // 缓存当前会话，避免每次 send() 重新 fetch 导致 SwiftData 谓词失败时创建新会话
    private var cachedSession: ConversationSession?

    func configure(memoryExtractor: MemoryExtractor) {
        self.memoryExtractor = memoryExtractor
    }

    // MARK: - Computed helpers

    var hasBubbles: Bool {
        items.contains { if case .bubble = $0 { return true }; return false }
    }

    func refresh(modelContext: ModelContext, router: LLMRouter? = nil) async {
        restoreConversationIfNeeded(modelContext: modelContext)
        let context = await contextBuilder.buildContext(modelContext: modelContext, router: router)
        nudges = context.pendingNudges
        quickActions = QuickActionProvider().actions(context: context, currentHour: Calendar.current.component(.hour, from: context.currentDate))
    }

    func send(
        modelContext: ModelContext,
        router: LLMRouter?,
        appContainer: AppContainer?,
        text: String? = nil
    ) async {
        guard isSending == false else { return }
        let message = (text ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard message.isEmpty == false else { return }
        inputText = ""
        items.append(.bubble(Bubble(role: .user, text: message)))
        #if DEBUG
        DebugLogger.shared.log(.chatTurn(role: "user", content: message))
        #endif
        items.append(.bubble(Bubble(role: .assistant, text: "")))
        isSending = true

        let context = await contextBuilder.buildContext(modelContext: modelContext, router: router)
        // 优先使用缓存的会话，避免每次 fetch 时 SwiftData 谓词失败导致新建空会话
        if cachedSession == nil {
            cachedSession = try? memoryService.loadOrCreateSession(modelContext: modelContext)
        }
        let session = cachedSession
        let history: [ChatMessage]
        if let session {
            history = await memoryService.preparedHistory(for: session, router: router)
            NSLog("[ChatViewModel] preparedHistory count=\(history.count) roles=[\(history.map(\.role.rawValue).joined(separator: ","))]")
        } else {
            history = []
            NSLog("[ChatViewModel] preparedHistory count=0 roles=[]")
        }
        var turnSucceeded = false
        do {
            var assistantRawText = ""
            var didCompleteToolCall = false

            for try await event in chatService.send(
                userMessage: message,
                history: history,
                context: context,
                router: router,
                pendingIntent: pendingIntent
            ) {
                switch event {
                case .textDelta(let delta):
                    assistantRawText += delta
                    updateLastAssistantBubble { $0.text += delta }
                case .actionCard(let card):
                    isGeneratingPlan = false
                    items.append(.card(card))
                    didCompleteToolCall = true
                    clearPendingIntent()
                case .generatingPlan:
                    isGeneratingPlan = true
                case .done:
                    break
                }
            }

            updateLastAssistantBubble { bubble in
                let cleaned = self.stripPendingIntentMarker(from: bubble.text)
                bubble.text = cleaned
                #if DEBUG
                DebugLogger.shared.log(.chatTurn(role: "assistant", content: cleaned))
                #endif
            }

            if didCompleteToolCall == false {
                pendingIntent = extractPendingIntent(from: assistantRawText)
            }
            turnSucceeded = true
        } catch let llmError as LLMError {
            print("[ChatViewModel] LLMError: \(llmError)")
            // 移除末尾的空 assistant bubble
            if case .bubble(let b) = items.last, b.role == .assistant {
                items.removeLast()
            }
            appContainer?.present(error: llmError)
        } catch {
            updateLastAssistantBubble { $0.text = "处理失败：\(error.localizedDescription)" }
        }

        // 只记录成功的回合：失败时气泡是错误占位文本（或已被移除，取到的是上一条旧回复），
        // 写入会话记忆或触发记忆提取都会污染数据
        if turnSucceeded, let session, let assistantMessage = lastAssistantText() {
            memoryService.appendTurn(
                session: session,
                userMessage: message,
                assistantMessage: assistantMessage
            )

            if let memoryExtractor {
                Task { @MainActor in
                    await memoryExtractor.extractAndSave(
                        userMessage: message,
                        assistantReply: assistantMessage,
                        modelContext: modelContext
                    )
                }
            }
        }

        await refresh(modelContext: modelContext, router: router)
        isGeneratingPlan = false
        isSending = false
    }

    func apply(
        action: NudgeAction,
        modelContext: ModelContext,
        router: LLMRouter?,
        appContainer: AppContainer?
    ) async {
        switch action {
        case .preFillMessage(let text):
            if text.isEmpty {
                inputText = ""
            } else {
                await send(modelContext: modelContext, router: router, appContainer: appContainer, text: text)
            }
        case .callTool(let name, let args):
            if name == "log_water", let amount = args["amountMl"] {
                await send(modelContext: modelContext, router: router, appContainer: appContainer, text: "我刚喝了\(amount)ml水")
            }
        case .openPlanGeneration:
            inputText = "帮我生成新计划"
        case .openWeeklyReview:
            await send(modelContext: modelContext, router: router, appContainer: appContainer, text: "帮我看一下本周总结")
        }
    }

    func undo(card: ActionCard, modelContext: ModelContext) {
        guard let undoAction = card.undoAction else { return }

        switch undoAction {
        case .water(let date, let amountMl):
            let logs = (try? modelContext.fetch(FetchDescriptor<HydrationLog>())) ?? []
            if let target = logs.last(where: { Calendar.current.isDate($0.date, inSameDayAs: date) && $0.amountMl == amountMl }) {
                modelContext.delete(target)
            }
        case .meal(let date, let mealType, let description):
            let logs = (try? modelContext.fetch(FetchDescriptor<MealLog>())) ?? []
            if let target = logs.last(where: { Calendar.current.isDate($0.date, inSameDayAs: date) && $0.mealType == mealType && $0.mealDescription == description }) {
                modelContext.delete(target)
            }
        case .workout(let date, let workoutType, let durationMin):
            let logs = (try? modelContext.fetch(FetchDescriptor<WorkoutLog>())) ?? []
            if let target = logs.last(where: { Calendar.current.isDate($0.date, inSameDayAs: date) && $0.workoutType == workoutType && $0.durationMin == durationMin }) {
                modelContext.delete(target)
            }
        case .metric(let date, let weightKg, let bodyFatPercent):
            let logs = (try? modelContext.fetch(FetchDescriptor<BodyMetric>())) ?? []
            if let target = logs.last(where: {
                Calendar.current.isDate($0.date, inSameDayAs: date) &&
                $0.weightKg == weightKg &&
                $0.bodyFatPercent == bodyFatPercent
            }) {
                modelContext.delete(target)
            }
        case .planMeal(let cardId, let previousTitle, let previousCalories):
            let plans = (try? modelContext.fetch(FetchDescriptor<Plan>())) ?? []
            if let mealCard = plans.flatMap(\.mealCards).first(where: { $0.id == cardId }) {
                mealCard.title = previousTitle
                mealCard.targetCalories = previousCalories ?? mealCard.targetCalories
            }
        case .planWorkout(let cardId, let previousTitle, let previousWorkoutType, let previousDurationMin, let previousNotes):
            let plans = (try? modelContext.fetch(FetchDescriptor<Plan>())) ?? []
            if let workoutCard = plans.flatMap(\.workoutCards).first(where: { $0.id == cardId }) {
                workoutCard.sessionTitle = previousTitle
                workoutCard.workoutType = previousWorkoutType
                workoutCard.plannedDurationMin = previousDurationMin
                workoutCard.notes = previousNotes
                workoutCard.isRestDay = previousWorkoutType == .rest
            }
        }

        try? modelContext.save()
        items.removeAll { if case .card(let c) = $0 { return c.id == card.id }; return false }
    }

    func edit(card: ActionCard) {
        inputText = card.editSuggestion ?? card.detail
    }

    private func restoreConversationIfNeeded(modelContext: ModelContext) {
        guard hasLoadedPersistedConversation == false else { return }
        hasLoadedPersistedConversation = true

        let session = try? memoryService.loadOrCreateSession(modelContext: modelContext)
        cachedSession = session  // 缓存起来，send() 直接复用同一个对象
        guard let session else { return }
        NSLog("[ChatViewModel] restoring persisted session messages=\(session.messages.count)")

        items = session.messages.compactMap { message in
            switch message.role {
            case .user:
                    .bubble(Bubble(role: .user, text: message.content))
            case .assistant:
                    .bubble(Bubble(role: .assistant, text: message.content))
            default:
                nil
            }
        }
    }

    // MARK: - Private helpers

    private func updateLastAssistantBubble(_ update: (inout Bubble) -> Void) {
        guard let idx = items.indices.reversed().first(where: {
            if case .bubble(let b) = items[$0] { return b.role == .assistant }
            return false
        }) else { return }
        if case .bubble(var b) = items[idx] {
            update(&b)
            items[idx] = .bubble(b)
        }
    }

    private func lastAssistantText() -> String? {
        for item in items.reversed() {
            if case .bubble(let b) = item, b.role == .assistant {
                return b.text.isEmpty ? nil : b.text
            }
        }
        return nil
    }

    private func extractPendingIntent(from text: String) -> PendingSlotIntent? {
        guard
            let match = text.range(of: #"<!--SLOT:\{.*?\}-->"#, options: .regularExpression),
            let jsonRange = text.range(of: #"\{.*\}"#, options: .regularExpression, range: match),
            let data = String(text[jsonRange]).data(using: .utf8)
        else {
            return nil
        }

        return try? JSONDecoder().decode(PendingSlotIntent.self, from: data)
    }

    private func stripPendingIntentMarker(from text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: #"<!--SLOT:\{.*?\}-->"#) else {
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let range = NSRange(text.startIndex..., in: text)
        let stripped = regex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
        return stripped.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func clearPendingIntent() {
        pendingIntent = nil
    }
}
