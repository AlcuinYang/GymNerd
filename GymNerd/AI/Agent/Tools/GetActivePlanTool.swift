// GymNerd · AI · 获取当前计划工具
import Foundation

struct GetActivePlanTool: AgentTool {
    let name = "get_active_plan"
    let description = "获取当前有效计划。不传 weekday 时返回全周概览；传入 today/tomorrow/monday...sunday 时返回指定那天的详情。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "weekday": ["type": "string", "description": "可选。today/tomorrow 或 monday...sunday；不传则返回全周"]
        ]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        guard let plan = context.activePlan else {
            return ToolResult(content: "当前没有活跃计划。", userFacingCard: nil)
        }

        let rawWeekday = arguments["weekday"] as? String
        if let rawWeekday, rawWeekday.isEmpty == false {
            let weekday = resolvedWeekday(rawWeekday, now: context.currentDate)
            let meals = plan.mealCards.filter { $0.weekday == weekday }.map(\.title)
            let workouts = plan.workoutCards.filter { $0.weekday == weekday }.map {
                $0.isRestDay ? "休息日" : $0.sessionTitle
            }
            return ToolResult(
                content: "\(weekday.chineseLabel)计划：饮食 \(meals.isEmpty ? "未安排" : meals.joined(separator: "、"))；训练 \(workouts.isEmpty ? "未安排" : workouts.joined(separator: "、"))。",
                userFacingCard: nil
            )
        }

        // 全周概览
        let ordered: [Weekday] = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]
        let lines = ordered.map { weekday -> String in
            let meals = plan.mealCards.filter { $0.weekday == weekday }.map(\.title)
            let workouts = plan.workoutCards.filter { $0.weekday == weekday }.map {
                $0.isRestDay ? "休息" : $0.sessionTitle
            }
            let mealText = meals.isEmpty ? "未安排" : meals.joined(separator: "、")
            let workoutText = workouts.isEmpty ? "未安排" : workouts.joined(separator: "、")
            return "\(weekday.chineseLabel)：饮食 \(mealText)；训练 \(workoutText)"
        }
        return ToolResult(content: "【\(plan.title)】全周计划：\n\(lines.joined(separator: "\n"))", userFacingCard: nil)
    }

    private func resolvedWeekday(_ raw: String, now: Date) -> Weekday {
        switch raw {
        case "today": Weekday(date: now)
        case "tomorrow": Weekday(date: Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now)
        default: Weekday(rawValue: raw) ?? Weekday(date: now)
        }
    }
}
