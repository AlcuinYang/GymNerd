// GymNerd · AI · 更新用户画像工具
import Foundation

struct UpdateUserProfileTool: AgentTool {
    let name = "update_user_profile"
    let description = "更新用户画像字段。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "field": [
                "type": "string",
                "enum": ["injuriesOrLimitations", "dietaryRestrictions", "availableEquipment", "trainingVenue", "nickname"],
                "description": "要更新的字段名"
            ],
            "value": [
                "description": "新值。字符串或字符串数组，视 field 类型而定"
            ],
            "mode": [
                "type": "string",
                "enum": ["overwrite", "append"],
                "description": "overwrite 替换整个字段，append 追加到数组。默认 overwrite"
            ]
        ],
        "required": ["field", "value"]
    ]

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
            } else if let raws = value as? [String] {
                profile.dietaryRestrictions = raws.compactMap(DietaryRestriction.init(rawValue:))
            } else if let raw = value as? String, let restriction = DietaryRestriction(rawValue: raw) {
                profile.dietaryRestrictions = [restriction]
            }
        case "availableEquipment":
            if mode == "append", let raw = value as? String, let equipment = Equipment(rawValue: raw) {
                var list = profile.availableEquipment
                if list.contains(equipment) == false { list.append(equipment) }
                profile.availableEquipment = list
            } else if let raws = value as? [String] {
                profile.availableEquipment = raws.compactMap(Equipment.init(rawValue:))
            } else if let raw = value as? String, let equipment = Equipment(rawValue: raw) {
                profile.availableEquipment = [equipment]
            }
        case "trainingVenue":
            profile.trainingVenue = TrainingVenue(rawValue: value as? String ?? "") ?? profile.trainingVenue
        case "nickname":
            profile.nickname = value as? String ?? profile.nickname
        default:
            break
        }
        profile.updatedAt = context.currentDate
        try context.modelContext.save()
        return ToolResult(content: "用户画像已更新：\(field)。", userFacingCard: nil)
    }
}
