// GymNerd · AI · 获取当前计划工具
import Foundation

struct GetActivePlanTool: AgentTool {
    let name = "get_active_plan"
    let description = "获取当前有效计划。"
    let parametersSchema: [String: Any] = ["type": "object"]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        guard let plan = context.activePlan else {
            return ToolResult(content: "当前没有活跃计划。", userFacingCard: nil)
        }
        let weekday = Weekday(date: context.currentDate)
        let meals = plan.mealCards.filter { $0.weekday == weekday }.map(\.title)
        let workouts = plan.workoutCards.filter { $0.weekday == weekday }.map(\.sessionTitle)
        return ToolResult(content: "今日计划：饮食 \(meals.joined(separator: "、"))；训练 \(workouts.joined(separator: "、"))。", userFacingCard: nil)
    }
}
