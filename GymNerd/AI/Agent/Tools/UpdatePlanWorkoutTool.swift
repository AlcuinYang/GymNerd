// GymNerd · AI · 更新训练计划工具
import Foundation
import SwiftData

struct UpdatePlanWorkoutTool: AgentTool {
    let name = "update_plan_workout"
    let description = "修改计划中某天尚未完成的训练安排。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "weekday": ["type": "string", "description": "today/tomorrow 或 monday...sunday"],
            "instruction": ["type": "string", "description": "用户希望如何调整这次训练"],
            "workoutType": ["type": "string", "enum": ["strength", "cardio", "flexibility", "sport", "rest"]],
            "durationMin": ["type": "number", "description": "可选，计划训练时长（分钟）"]
        ]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        guard let plan = context.activePlan else {
            return ToolResult(content: "当前没有活跃计划。", userFacingCard: nil)
        }

        let rawWeekday = arguments["weekday"] as? String
        let weekday = resolvedWeekday(rawWeekday, now: context.currentDate)
        let targetDate = resolvedDate(rawWeekday, weekday: weekday, now: context.currentDate)
        let instruction = (arguments["instruction"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard instruction.isEmpty == false else {
            return ToolResult(content: "请告诉我要改成什么训练安排。", userFacingCard: nil)
        }

        guard let card = plan.workoutCards.first(where: { $0.weekday == weekday }) else {
            return ToolResult(content: "该日没有计划中的运动。如需记录已完成的运动，请用 log_workout。", userFacingCard: nil)
        }

        if card.isCompleted || card.linkedWorkoutLogId != nil || hasHealthKitWorkout(on: targetDate, context: context) {
            return ToolResult(
                content: """
                这次运动已从 Apple Fitness 同步，记录不可修改。
                如果你还做了其他运动，可以告诉我，我帮你单独记录。
                """,
                userFacingCard: nil
            )
        }

        let previousTitle = card.sessionTitle
        let previousWorkoutType = card.workoutType
        let previousDurationMin = card.plannedDurationMin
        let previousNotes = card.notes

        card.notes = instruction

        let explicitWorkoutType = (arguments["workoutType"] as? String).flatMap(WorkoutType.init(rawValue:))
        let inferredWorkoutType = inferWorkoutType(from: instruction)
        let resolvedWorkoutType = explicitWorkoutType ?? inferredWorkoutType ?? card.workoutType
        card.workoutType = resolvedWorkoutType
        card.isRestDay = resolvedWorkoutType == .rest

        if let duration = positiveDuration(arguments["durationMin"]) {
            card.plannedDurationMin = duration
        }

        if card.isRestDay {
            card.exercises = []
        }

        if card.plannedDurationMin > 0 {
            card.sessionTitle = "\(resolvedWorkoutType.displayName) \(card.plannedDurationMin)分钟"
        } else {
            card.sessionTitle = truncatedTitle(from: instruction)
        }

        try context.modelContext.save()

        return ToolResult(
            content: "已将 \(weekday.chineseLabel) 的运动计划更新为：\(card.sessionTitle)。",
            userFacingCard: ActionCard(
                type: .planUpdated,
                title: "运动计划已更新",
                detail: "\(weekday.chineseLabel) · \(card.sessionTitle)",
                relatedId: card.id,
                canUndo: true,
                undoAction: .planWorkout(
                    cardId: card.id,
                    previousTitle: previousTitle,
                    previousWorkoutType: previousWorkoutType,
                    previousDurationMin: previousDurationMin,
                    previousNotes: previousNotes
                ),
                editSuggestion: "把\(weekday.chineseLabel)的运动改成：\(instruction)"
            )
        )
    }

    private func resolvedWeekday(_ raw: String?, now: Date) -> Weekday {
        switch raw {
        case "today", nil: Weekday(date: now)
        case "tomorrow":
            Weekday(date: Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now)
        default:
            Weekday(rawValue: raw ?? "") ?? Weekday(date: now)
        }
    }

    private func resolvedDate(_ raw: String?, weekday: Weekday, now: Date) -> Date {
        let calendar = Calendar.current
        switch raw {
        case "today", nil:
            return now
        case "tomorrow":
            return calendar.date(byAdding: .day, value: 1, to: now) ?? now
        default:
            let weekdayMap: [Weekday: Int] = [
                .sunday: 1,
                .monday: 2,
                .tuesday: 3,
                .wednesday: 4,
                .thursday: 5,
                .friday: 6,
                .saturday: 7
            ]
            let components = DateComponents(weekday: weekdayMap[weekday])
            return calendar.nextDate(
                after: calendar.startOfDay(for: now).addingTimeInterval(-1),
                matching: components,
                matchingPolicy: .nextTimePreservingSmallerComponents,
                direction: .forward
            ) ?? now
        }
    }

    private func hasHealthKitWorkout(on date: Date, context: AgentContext) -> Bool {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        let descriptor = FetchDescriptor<WorkoutLog>(
            predicate: #Predicate { log in
                log.date >= start && log.date < end
            }
        )
        let logs = (try? context.modelContext.fetch(descriptor)) ?? []
        return logs.contains { $0.source == .healthKit }
    }

    private func inferWorkoutType(from instruction: String) -> WorkoutType? {
        if matchesAny(instruction, keywords: ["跑步", "慢跑", "骑行"]) {
            return .cardio
        }
        if matchesAny(instruction, keywords: ["瑜伽", "拉伸"]) {
            return .flexibility
        }
        if matchesAny(instruction, keywords: ["网球", "篮球", "足球"]) {
            return .sport
        }
        if matchesAny(instruction, keywords: ["休息", "休息日"]) {
            return .rest
        }
        return nil
    }

    private func matchesAny(_ text: String, keywords: [String]) -> Bool {
        keywords.contains { text.localizedCaseInsensitiveContains($0) }
    }

    private func positiveDuration(_ value: Any?) -> Int? {
        if let number = value as? Double, number > 0 {
            return Int(number)
        }
        if let number = value as? Int, number > 0 {
            return number
        }
        if let text = value as? String, let number = Double(text), number > 0 {
            return Int(number)
        }
        return nil
    }

    private func truncatedTitle(from instruction: String) -> String {
        let normalized = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.count > 20 else { return normalized }
        return String(normalized.prefix(20))
    }
}
