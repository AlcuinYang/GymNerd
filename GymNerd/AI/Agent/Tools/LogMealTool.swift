// GymNerd · AI · 记录饮食工具
import Foundation
import SwiftData

struct LogMealTool: AgentTool {
    let name = "log_meal"
    let description = "记录用户已吃的一餐。"
    let parametersSchema: [String: Any] = ["type": "object"]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let mealType = MealType(rawValue: arguments["mealType"] as? String ?? "") ?? .lunch
        let description = arguments["description"] as? String ?? "未命名餐食"
        let calories = arguments["estimatedCalories"] as? Double ?? Double(arguments["estimatedCalories"] as? Int ?? 0)
        let log = MealLog(
            date: context.currentDate,
            mealType: mealType,
            mealDescription: description,
            totalCalories: calories == 0 ? nil : calories,
            proteinG: arguments["estimatedProteinG"] as? Double,
            carbsG: arguments["estimatedCarbsG"] as? Double,
            fatG: arguments["estimatedFatG"] as? Double,
            source: .chat
        )
        context.modelContext.insert(log)
        try context.modelContext.save()
        if let calories = log.totalCalories {
            try? await HealthKitService().writeDietaryCalories(calories, date: context.currentDate)
        }
        return ToolResult(
            content: "已记录\(mealType.displayName)：\(description)。",
            userFacingCard: ActionCard(
                type: .mealLogged,
                title: "已记录\(mealType.displayName)",
                detail: "\(description) · \(Int(calories)) kcal",
                relatedId: UUID(),
                canUndo: true,
                undoAction: .meal(date: context.currentDate, mealType: mealType, description: description),
                editSuggestion: "把刚才那条\(mealType.displayName)改成：\(description)"
            )
        )
    }
}
