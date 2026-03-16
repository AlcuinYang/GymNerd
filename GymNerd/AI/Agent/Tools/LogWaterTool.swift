// GymNerd · AI · 记录饮水工具
import Foundation
import SwiftData

struct LogWaterTool: AgentTool {
    let name = "log_water"
    let description = "记录用户一次饮水。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": ["amountMl": ["type": "integer"]],
        "required": ["amountMl"]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let amount = (arguments["amountMl"] as? Int) ?? Int(arguments["amountMl"] as? String ?? "") ?? 250
        let log = HydrationLog(date: context.currentDate, amountMl: amount, source: .chat)
        context.modelContext.insert(log)
        try context.modelContext.save()
        try? await HealthKitService().writeDietaryWater(Double(amount), date: context.currentDate)
        return ToolResult(
            content: "已记录饮水 \(amount)ml。",
            userFacingCard: ActionCard(
                type: .waterLogged,
                title: "已记录饮水",
                detail: "\(amount) ml",
                relatedId: UUID(),
                canUndo: true,
                undoAction: .water(date: context.currentDate, amountMl: amount),
                editSuggestion: "我刚喝了\(amount)ml水，帮我改一下"
            )
        )
    }
}
