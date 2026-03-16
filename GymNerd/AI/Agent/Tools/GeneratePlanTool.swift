// GymNerd · AI · 生成计划工具
import Foundation

struct GeneratePlanTool: AgentTool {
    let name = "generate_plan"
    let description = "触发生成新计划。"
    let parametersSchema: [String: Any] = ["type": "object"]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let reason = arguments["reason"] as? String ?? "用户请求"
        let plan = try await MainActor.run {
            try PlanGenerationService().generateAndPersist(
                profile: context.userProfile,
                modelContext: context.modelContext,
                reason: reason
            )
        }
        return ToolResult(
            content: "已生成并启用新计划：\(plan.title)。你现在可以去计划页查看本周饮食和训练安排。",
            userFacingCard: ActionCard(
                type: .planUpdated,
                title: "新计划已生成",
                detail: "\(plan.title) · 原因：\(reason)",
                relatedId: plan.id,
                canUndo: false,
                undoAction: nil,
                editSuggestion: "帮我重新生成计划：\(reason)"
            )
        )
    }
}
