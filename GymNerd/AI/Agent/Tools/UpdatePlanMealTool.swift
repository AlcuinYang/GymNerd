// GymNerd · AI · 更新计划卡片工具
import Foundation

struct UpdatePlanMealTool: AgentTool {
    let name = "update_plan_meal"
    let description = "修改计划中某餐的内容。"
    let parametersSchema: [String: Any] = ["type": "object"]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        guard let plan = context.activePlan else {
            return ToolResult(content: "当前没有活跃计划。", userFacingCard: nil)
        }
        let weekday = resolvedWeekday(arguments["weekday"] as? String, now: context.currentDate)
        let mealType = MealType(rawValue: arguments["mealType"] as? String ?? "") ?? .lunch
        let instruction = arguments["instruction"] as? String ?? "按新要求调整"
        guard let card = plan.mealCards.first(where: { $0.weekday == weekday && $0.mealType == mealType }) else {
            return ToolResult(content: "没找到对应的计划餐卡。", userFacingCard: nil)
        }
        let previousTitle = card.title
        let previousCalories = card.targetCalories
        card.title = instruction
        if let calories = arguments["targetCalories"] as? Double {
            card.targetCalories = calories
        }
        try context.modelContext.save()
        return ToolResult(
            content: "已更新 \(weekday.chineseLabel) \(mealType.displayName) 计划。",
            userFacingCard: ActionCard(
                type: .planUpdated,
                title: "计划已更新",
                detail: "\(weekday.chineseLabel) · \(mealType.displayName) → \(instruction)",
                relatedId: card.id,
                canUndo: true,
                undoAction: .planMeal(cardId: card.id, previousTitle: previousTitle, previousCalories: previousCalories),
                editSuggestion: "把\(weekday.chineseLabel)的\(mealType.displayName)再调整一下"
            )
        )
    }

    private func resolvedWeekday(_ raw: String?, now: Date) -> Weekday {
        switch raw {
        case "today", nil: Weekday(date: now)
        case "tomorrow":
            Weekday(date: Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now)
        default:
            Weekday(rawValue: raw ?? "") ?? Weekday(date: now)
        }
    }
}
