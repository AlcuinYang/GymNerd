// GymNerd · AI · 获取今日汇总工具
import Foundation

struct GetTodaySummaryTool: AgentTool {
    let name = "get_today_summary"
    let description = "读取今日数据摘要。"
    let parametersSchema: [String: Any] = ["type": "object", "properties": [:]]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        ToolResult(
            content: "今日已摄入 \(Int(context.todaySummary.totalCalories)) / \(Int(context.todaySummary.caloriesTarget)) kcal，蛋白质 \(Int(context.todaySummary.proteinG))g，饮水 \(context.todaySummary.waterMl) / \(context.todaySummary.waterTargetMl) ml，训练\(context.todaySummary.workoutCompleted ? "已完成" : "未完成")。",
            userFacingCard: nil
        )
    }
}
