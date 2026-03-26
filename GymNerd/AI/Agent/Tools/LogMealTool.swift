// GymNerd · AI · 记录饮食工具
import Foundation
import SwiftData

struct LogMealTool: AgentTool {
    let name = "log_meal"
    let description = "记录用户已吃的一餐。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "mealType": [
                "type": "string",
                "enum": ["breakfast", "lunch", "dinner", "snack"],
                "description": "餐次"
            ],
            "description": [
                "type": "string",
                "description": "食物描述，例如鸡胸肉沙拉 + 米饭"
            ],
            "estimatedCalories": [
                "type": "number",
                "description": "估算总热量（kcal），不确定可省略"
            ],
            "estimatedProteinG": [
                "type": "number",
                "description": "蛋白质克数（可选）"
            ],
            "estimatedCarbsG": [
                "type": "number",
                "description": "碳水克数（可选）"
            ],
            "estimatedFatG": [
                "type": "number",
                "description": "脂肪克数（可选）"
            ]
        ],
        "required": ["mealType", "description"]
    ]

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
                detail: calories > 0 ? "\(description) · \(Int(calories)) kcal" : description,
                relatedId: UUID(),
                canUndo: true,
                undoAction: .meal(date: context.currentDate, mealType: mealType, description: description),
                editSuggestion: "把刚才那条\(mealType.displayName)改成：\(description)"
            )
        )
    }
}
