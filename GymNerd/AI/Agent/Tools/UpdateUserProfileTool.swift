// GymNerd · AI · 更新用户画像工具
import Foundation

struct UpdateUserProfileTool: AgentTool {
    let name = "update_user_profile"
    let description = "更新用户画像字段。"
    let parametersSchema: [String: Any] = ["type": "object"]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        guard let profile = context.userProfile else {
            return ToolResult(content: "当前没有用户画像。", userFacingCard: nil)
        }
        let field = arguments["field"] as? String ?? ""
        let value = arguments["value"]
        let mode = arguments["mode"] as? String ?? "overwrite"

        switch field {
        case "injuriesOrLimitations":
            profile.injuriesOrLimitations = value as? String ?? profile.injuriesOrLimitations
        case "dietaryRestrictions":
            if mode == "append", let raw = value as? String, let restriction = DietaryRestriction(rawValue: raw) {
                var list = profile.dietaryRestrictions
                if list.contains(restriction) == false { list.append(restriction) }
                profile.dietaryRestrictions = list
            }
        case "availableEquipment":
            if mode == "append", let raw = value as? String, let equipment = Equipment(rawValue: raw) {
                var list = profile.availableEquipment
                if list.contains(equipment) == false { list.append(equipment) }
                profile.availableEquipment = list
            }
        default:
            break
        }
        profile.updatedAt = context.currentDate
        try context.modelContext.save()
        return ToolResult(content: "用户画像已更新：\(field)。", userFacingCard: nil)
    }
}
