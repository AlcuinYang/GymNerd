// GymNerd · AI · 记录身体指标工具
import Foundation
import SwiftData

struct LogBodyMetricTool: AgentTool {
    let name = "log_body_metric"
    let description = "记录体重、体脂等身体数据。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "weightKg": [
                "type": "number",
                "description": "体重（kg，可选）"
            ],
            "bodyFatPercent": [
                "type": "number",
                "description": "体脂率（%，可选）"
            ],
            "muscleMassKg": [
                "type": "number",
                "description": "肌肉量（kg，可选）"
            ],
            "waistCm": [
                "type": "number",
                "description": "腰围（cm，可选）"
            ]
        ]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let metric = BodyMetric(
            date: context.currentDate,
            weightKg: arguments["weightKg"] as? Double,
            bodyFatPercent: arguments["bodyFatPercent"] as? Double,
            muscleMassKg: arguments["muscleMassKg"] as? Double,
            source: .chat,
            waistCm: arguments["waistCm"] as? Double
        )
        context.modelContext.insert(metric)
        try context.modelContext.save()
        if let weight = metric.weightKg {
            try? await HealthKitService().writeWeight(weight, date: context.currentDate)
        }
        return ToolResult(
            content: "身体数据已更新。",
            userFacingCard: ActionCard(
                type: .metricLogged,
                title: "已记录身体数据",
                detail: metric.weightKg.map { "体重 \($0.formatted()) kg" } ?? "已更新",
                relatedId: UUID(),
                canUndo: true,
                undoAction: .metric(
                    date: context.currentDate,
                    weightKg: metric.weightKg,
                    bodyFatPercent: metric.bodyFatPercent
                ),
                editSuggestion: "把刚才那条身体数据改一下"
            )
        )
    }
}
