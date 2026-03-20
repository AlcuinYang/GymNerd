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

    @Published var bubbles: [Bubble] = []
    @Published var actionCards: [ActionCard] = []
    @Published var inputText = ""
    @Published var nudges: [Nudge] = []
    @Published var quickActions: [QuickAction] = []
    @Published var pendingIntent: PendingSlotIntent?
    @Published var isSending = false

    private let chatService = ChatAgentService()
    private let contextBuilder = ContextBuilder()
    private let memoryService = ConversationMemoryService()
    private var hasLoadedPersistedConversation = false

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
        bubbles.append(Bubble(role: .user, text: message))
        #if DEBUG
        DebugLogger.shared.log(.chatTurn(role: "user", content: message))
        #endif
        bubbles.append(Bubble(role: .assistant, text: ""))
        isSending = true

        let context = await contextBuilder.buildContext(modelContext: modelContext, router: router)
        let session = try? memoryService.loadOrCreateSession(modelContext: modelContext)
        let history: [ChatMessage]
        if let session {
            history = await memoryService.preparedHistory(for: session, router: router)
            NSLog("[ChatViewModel] preparedHistory count=\(history.count) roles=[\(history.map(\.role.rawValue).joined(separator: ","))]")
        } else {
            history = []
            NSLog("[ChatViewModel] preparedHistory count=0 roles=[]")
        }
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
                    bubbles[bubbles.count - 1].text += delta
                case .actionCard(let card):
                    actionCards.append(card)
                    didCompleteToolCall = true
                    clearPendingIntent()
                case .done:
                    break
                }
            }

            let cleanedAssistantText = stripPendingIntentMarker(from: bubbles[bubbles.count - 1].text)
            bubbles[bubbles.count - 1].text = cleanedAssistantText
            #if DEBUG
            DebugLogger.shared.log(.chatTurn(role: "assistant", content: cleanedAssistantText))
            #endif

            if didCompleteToolCall == false {
                pendingIntent = extractPendingIntent(from: assistantRawText)
            }
        } catch let llmError as LLMError {
            print("[ChatViewModel] LLMError: \(llmError)")
            bubbles.removeLast()
            appContainer?.present(error: llmError)
        } catch {
            bubbles[bubbles.count - 1].text = "处理失败：\(error.localizedDescription)"
        }

        if
            let session,
            let assistantMessage = bubbles.last.flatMap({ $0.role == .assistant ? $0.text : nil })
        {
            memoryService.appendTurn(
                session: session,
                userMessage: message,
                assistantMessage: assistantMessage
            )
        }

        await refresh(modelContext: modelContext, router: router)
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
        }

        try? modelContext.save()
        actionCards.removeAll { $0.id == card.id }
    }

    func edit(card: ActionCard) {
        inputText = card.editSuggestion ?? card.detail
    }

    private func restoreConversationIfNeeded(modelContext: ModelContext) {
        guard hasLoadedPersistedConversation == false else { return }
        hasLoadedPersistedConversation = true

        guard let session = try? memoryService.loadOrCreateSession(modelContext: modelContext) else { return }
        NSLog("[ChatViewModel] restoring persisted session messages=\(session.messages.count)")

        bubbles = session.messages.compactMap { message in
            switch message.role {
            case .user:
                Bubble(role: .user, text: message.content)
            case .assistant:
                Bubble(role: .assistant, text: message.content)
            default:
                nil
            }
        }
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
