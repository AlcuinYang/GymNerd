// GymNerd · AI · 获取近期记录工具
import Foundation
import SwiftData

struct GetRecentLogsTool: AgentTool {
    let name = "get_recent_logs"
    let description = "查询近期饮食、训练或身体数据。"
    let parametersSchema: [String: Any] = ["type": "object"]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let days = arguments["days"] as? Int ?? 7
        let type = arguments["type"] as? String ?? "all"
        let start = Calendar.current.date(byAdding: .day, value: -max(0, days - 1), to: context.currentDate) ?? context.currentDate

        let content: String
        switch type {
        case "meal":
            let logs = try context.modelContext.fetch(FetchDescriptor<MealLog>())
                .filter { $0.date >= start }
            content = "近 \(days) 天共有 \(logs.count) 条饮食记录。"
        case "workout":
            let logs = try context.modelContext.fetch(FetchDescriptor<WorkoutLog>())
                .filter { $0.date >= start }
            content = "近 \(days) 天共有 \(logs.count) 条训练记录。"
        case "metric":
            let logs = try context.modelContext.fetch(FetchDescriptor<BodyMetric>())
                .filter { $0.date >= start }
            content = "近 \(days) 天共有 \(logs.count) 条身体指标记录。"
        default:
            let mealCount = try context.modelContext.fetch(FetchDescriptor<MealLog>()).filter { $0.date >= start }.count
            let workoutCount = try context.modelContext.fetch(FetchDescriptor<WorkoutLog>()).filter { $0.date >= start }.count
            let metricCount = try context.modelContext.fetch(FetchDescriptor<BodyMetric>()).filter { $0.date >= start }.count
            content = "近 \(days) 天饮食 \(mealCount) 条，训练 \(workoutCount) 条，身体指标 \(metricCount) 条。"
        }
        return ToolResult(content: content, userFacingCard: nil)
    }
}
