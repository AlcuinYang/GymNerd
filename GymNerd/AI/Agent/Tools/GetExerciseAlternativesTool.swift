// GymNerd · AI · 获取替代动作工具
import Foundation

struct GetExerciseAlternativesTool: AgentTool {
    let name = "get_exercise_alternatives"
    let description = "根据目标肌群和可用器材，返回替代动作列表。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "targetMuscle": [
                "type": "string",
                "description": "目标肌群，如 chest/back/legs/shoulders/arms/core"
            ],
            "availableEquipment": [
                "type": "array",
                "items": ["type": "string"],
                "description": "可用器材 rawValue 列表，空数组表示徒手"
            ],
            "exclude": [
                "type": "string",
                "description": "要排除的动作名称（用户刚说没有的那个）"
            ]
        ],
        "required": ["targetMuscle"]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let targetMuscle = arguments["targetMuscle"] as? String ?? "core"
        let requestedEquipment = (arguments["availableEquipment"] as? [String] ?? [])
            .compactMap(Equipment.init(rawValue:))
        let availableEquipment = requestedEquipment.isEmpty ? context.userProfile?.availableEquipment ?? [] : requestedEquipment
        let trainingVenue = context.userProfile?.trainingVenue
        let exclude = arguments["exclude"] as? String
        let result = ExerciseLibrary.alternatives(
            targetMuscle: targetMuscle,
            availableEquipment: availableEquipment,
            trainingVenue: trainingVenue,
            exclude: exclude
        )

        let content: String
        if result.items.isEmpty {
            content = "\(result.title)：\n1. 先改为徒手基础动作\n2. 降低动作难度或缩短活动范围\n3. 如需长期替换，建议更新器材设置后重新生成计划"
        } else {
            content = ([result.title + "："] + result.items.enumerated().map { index, option in
                if let note = option.note, note.isEmpty == false {
                    return "\(index + 1). \(option.name)（\(note)）"
                }
                return "\(index + 1). \(option.name)"
            }).joined(separator: "\n")
        }

        return ToolResult(content: content, userFacingCard: nil)
    }
}
