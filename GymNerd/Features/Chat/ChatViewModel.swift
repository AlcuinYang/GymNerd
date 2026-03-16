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
    @Published var isSending = false

    private let chatService = ChatAgentService()
    private let contextBuilder = ContextBuilder()
    private let memoryService = ConversationMemoryService()

    func refresh(modelContext: ModelContext) async {
        let context = await contextBuilder.buildContext(modelContext: modelContext)
        nudges = context.pendingNudges
        quickActions = QuickActionProvider().actions(context: context, currentHour: Calendar.current.component(.hour, from: context.currentDate))
    }

    func send(
        modelContext: ModelContext,
        router: LLMRouter?,
        appContainer: AppContainer?,
        text: String? = nil
    ) async {
        let message = (text ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard message.isEmpty == false else { return }
        inputText = ""
        bubbles.append(Bubble(role: .user, text: message))
        bubbles.append(Bubble(role: .assistant, text: ""))
        isSending = true

        let context = await contextBuilder.buildContext(modelContext: modelContext)
        let session = try? memoryService.loadOrCreateSession(modelContext: modelContext)
        let history: [ChatMessage]
        if let session {
            history = await memoryService.preparedHistory(for: session, router: router)
        } else {
            history = []
        }
        do {
            for try await event in chatService.send(userMessage: message, history: history, context: context, router: router) {
                switch event {
                case .textDelta(let delta):
                    bubbles[bubbles.count - 1].text += delta
                case .actionCard(let card):
                    actionCards.append(card)
                case .done:
                    break
                }
            }
        } catch let llmError as LLMError {
            print("[ChatViewModel] LLMError: \(llmError)")
            bubbles.removeLast()
            appContainer?.present(error: llmError)
        } catch {
            bubbles[bubbles.count - 1].text = "处理失败：\(error.localizedDescription)"
        }

        if let session {
            memoryService.appendTurn(
                session: session,
                userMessage: message,
                assistantMessage: bubbles.last?.text ?? ""
            )
        }

        await refresh(modelContext: modelContext)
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
}
