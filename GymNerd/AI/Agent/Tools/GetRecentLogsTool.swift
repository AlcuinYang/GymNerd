// GymNerd · AI · 获取近期记录工具
import Foundation
import SwiftData

struct GetRecentLogsTool: AgentTool {
    let name = "get_recent_logs"
    let description = "查询近期饮食、训练或身体数据。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "days": [
                "type": "integer",
                "description": "查询最近几天，默认7"
            ],
            "type": [
                "type": "string",
                "enum": ["meal", "workout", "metric", "all"],
                "description": "记录类型"
            ],
            "limit": [
                "type": "integer",
                "description": "最多返回条数，默认10，防止 token 爆炸"
            ]
        ]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let days = arguments["days"] as? Int ?? 7
        let type = arguments["type"] as? String ?? "all"
        let limit = min(max(arguments["limit"] as? Int ?? 10, 1), 20)
        let start = Calendar.current.date(byAdding: .day, value: -max(0, days - 1), to: context.currentDate) ?? context.currentDate

        let content: String
        switch type {
        case "meal":
            let logs = try fetchMealLogs(from: start, context: context)
            content = formatMealLogs(logs, days: days, limit: limit)
        case "workout":
            let logs = try fetchWorkoutLogs(from: start, context: context)
            content = formatWorkoutLogs(logs, days: days, limit: limit)
        case "metric":
            let logs = try fetchMetricLogs(from: start, context: context)
            content = formatMetricLogs(logs, days: days, limit: limit)
        default:
            let mealLogs = try fetchMealLogs(from: start, context: context)
            let workoutLogs = try fetchWorkoutLogs(from: start, context: context)
            let metricLogs = try fetchMetricLogs(from: start, context: context)
            content = [
                formatMealLogs(mealLogs, days: days, limit: limit),
                formatWorkoutLogs(workoutLogs, days: days, limit: limit),
                formatMetricLogs(metricLogs, days: days, limit: limit)
            ].joined(separator: "\n\n")
        }
        return ToolResult(content: content, userFacingCard: nil)
    }
}

private extension GetRecentLogsTool {
    func fetchMealLogs(from start: Date, context: AgentContext) throws -> [MealLog] {
        let descriptor = FetchDescriptor<MealLog>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        return try context.modelContext.fetch(descriptor).filter { $0.date >= start }
    }

    func fetchWorkoutLogs(from start: Date, context: AgentContext) throws -> [WorkoutLog] {
        let descriptor = FetchDescriptor<WorkoutLog>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        return try context.modelContext.fetch(descriptor).filter { $0.date >= start }
    }

    func fetchMetricLogs(from start: Date, context: AgentContext) throws -> [BodyMetric] {
        let descriptor = FetchDescriptor<BodyMetric>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        return try context.modelContext.fetch(descriptor).filter { $0.date >= start }
    }

    func formatMealLogs(_ logs: [MealLog], days: Int, limit: Int) -> String {
        let lines = logs.prefix(limit).map { log in
            var line = "- \(shortDate(log.date)) \(log.mealType.displayName)：\(trimmed(log.mealDescription, fallback: "未命名餐食"))"
            if let calories = log.totalCalories {
                line += "，约\(Int(calories.rounded()))kcal"
            }
            if let protein = log.proteinG {
                line += "，蛋白\(Int(protein.rounded()))g"
            }
            return line
        }

        return formatSection(
            title: "近\(days)天饮食记录",
            count: logs.count,
            lines: lines,
            emptyText: "近\(days)天暂无饮食记录。"
        )
    }

    func formatWorkoutLogs(_ logs: [WorkoutLog], days: Int, limit: Int) -> String {
        let lines = logs.prefix(limit).map { log in
            var parts = ["- \(shortDate(log.date)) \(workoutSummaryName(log.workoutType))"]
            if log.durationMin > 0 {
                parts[0] += " \(log.durationMin)分钟"
            }
            if let calories = log.caloriesBurned {
                parts.append("消耗\(Int(calories.rounded()))kcal")
            }
            if log.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                parts.append(trimmed(log.notes, maxLength: 24, fallback: ""))
            }
            return parts.joined(separator: "，")
        }

        return formatSection(
            title: "近\(days)天训练记录",
            count: logs.count,
            lines: lines,
            emptyText: "近\(days)天暂无训练记录。"
        )
    }

    func formatMetricLogs(_ logs: [BodyMetric], days: Int, limit: Int) -> String {
        let lines = logs.prefix(limit).map { log in
            var parts = ["- \(shortDate(log.date))"]
            if let weight = log.weightKg {
                parts.append("体重\(number(weight))kg")
            }
            if let bodyFat = log.bodyFatPercent {
                parts.append("体脂\(number(bodyFat))%")
            }
            if let bmi = log.bmi {
                parts.append("BMI \(number(bmi))")
            }
            if let muscle = log.muscleMassKg {
                parts.append("肌肉量\(number(muscle))kg")
            }
            return parts.joined(separator: "，")
        }

        return formatSection(
            title: "近\(days)天身体指标记录",
            count: logs.count,
            lines: lines,
            emptyText: "近\(days)天暂无身体指标记录。"
        )
    }

    func formatSection(title: String, count: Int, lines: [String], emptyText: String) -> String {
        guard count > 0 else { return emptyText }
        return ([ "\(title)（共\(count)条）：" ] + lines).joined(separator: "\n")
    }

    func workoutSummaryName(_ type: WorkoutType) -> String {
        switch type {
        case .strength:
            return "力量训练"
        default:
            return type.displayName
        }
    }

    func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M/d"
        return formatter.string(from: date)
    }

    func trimmed(_ text: String, maxLength: Int = 30, fallback: String) -> String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.isEmpty == false else { return fallback }
        guard value.count > maxLength else { return value }
        return String(value.prefix(maxLength)) + "..."
    }

    func number(_ value: Double) -> String {
        if value.rounded() == value {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}
