// GymNerd · AI · 扫描计划冲突工具
import Foundation

struct ScanPlanConflictsTool: AgentTool {
    let name = "scan_plan_conflicts"
    let description = "扫描当前计划与最新用户画像的冲突。"
    let parametersSchema: [String: Any] = ["type": "object"]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        guard let plan = context.activePlan, let profile = context.userProfile else {
            return ToolResult(content: "{\"conflicts\":[],\"totalConflicts\":0}", userFacingCard: nil)
        }

        var conflicts: [[String: String]] = []
        let restrictions = Set(profile.dietaryRestrictions.map(\.rawValue))
        for card in plan.mealCards {
            if restrictions.contains("vegetarian"), card.title.contains("牛") || card.title.contains("鸡") || card.title.contains("鱼") {
                conflicts.append([
                    "cardId": card.id.uuidString,
                    "weekday": card.weekday.rawValue,
                    "mealType": card.mealType.rawValue,
                    "title": card.title,
                    "conflictReason": "当前餐卡与素食限制冲突"
                ])
            }
        }

        let data = try JSONSerialization.data(withJSONObject: ["conflicts": conflicts, "totalConflicts": conflicts.count], options: [])
        return ToolResult(content: String(decoding: data, as: UTF8.self), userFacingCard: nil)
    }
}
