// GymNerd · Data · 导出管理器
import Foundation
import SwiftData

struct ExportManager {
    func exportAllJSON(context: ModelContext) throws -> Data {
        let payload = ExportPayload(
            exportedAt: .now,
            userProfile: try context.fetch(FetchDescriptor<UserProfile>()).first.map(UserProfileExport.init),
            mealLogs: try context.fetch(FetchDescriptor<MealLog>(sortBy: [SortDescriptor(\.date)])).map(MealLogExport.init),
            workoutLogs: try context.fetch(FetchDescriptor<WorkoutLog>(sortBy: [SortDescriptor(\.date)])).map(WorkoutLogExport.init),
            hydrationLogs: try context.fetch(FetchDescriptor<HydrationLog>(sortBy: [SortDescriptor(\.date)])).map(HydrationLogExport.init),
            bodyMetrics: try context.fetch(FetchDescriptor<BodyMetric>(sortBy: [SortDescriptor(\.date)])).map(BodyMetricExport.init),
            plans: try context.fetch(FetchDescriptor<Plan>(sortBy: [SortDescriptor(\.generatedAt)])).map(PlanExport.init)
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    func exportMealLogsCSV(context: ModelContext) throws -> Data {
        let logs = try context.fetch(FetchDescriptor<MealLog>(sortBy: [SortDescriptor(\.date)]))
        let header = "date,mealType,description,calories,protein(g),carbs(g),fat(g)"
        let rows: [String] = logs.map { log in
            let fields: [String] = [
                iso8601.string(from: log.date),
                log.mealType.rawValue,
                log.mealDescription,
                log.totalCalories.map { "\($0)" } ?? "",
                log.proteinG.map { "\($0)" } ?? "",
                log.carbsG.map { "\($0)" } ?? "",
                log.fatG.map { "\($0)" } ?? ""
            ]
            return csvRow(fields)
        }
        return Data(([header] + rows).joined(separator: "\n").utf8)
    }

    func exportWorkoutLogsCSV(context: ModelContext) throws -> Data {
        let logs = try context.fetch(FetchDescriptor<WorkoutLog>(sortBy: [SortDescriptor(\.date)]))
        let header = "date,workoutType,durationMin,exerciseCount,caloriesBurned,notes"
        let rows: [String] = logs.map { log in
            let fields: [String] = [
                iso8601.string(from: log.date),
                log.workoutType.rawValue,
                "\(log.durationMin)",
                "\(log.exercises.count)",
                log.caloriesBurned.map { "\($0)" } ?? "",
                log.notes
            ]
            return csvRow(fields)
        }
        return Data(([header] + rows).joined(separator: "\n").utf8)
    }

    private func csvRow(_ fields: [String]) -> String {
        fields.map { field in
            if field.contains(",") || field.contains("\"") || field.contains("\n") {
                return "\"\(field.replacingOccurrences(of: "\"", with: "\"\""))\""
            }
            return field
        }.joined(separator: ",")
    }

    private var iso8601: ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }
}

private struct ExportPayload: Encodable {
    let exportedAt: Date
    let userProfile: UserProfileExport?
    let mealLogs: [MealLogExport]
    let workoutLogs: [WorkoutLogExport]
    let hydrationLogs: [HydrationLogExport]
    let bodyMetrics: [BodyMetricExport]
    let plans: [PlanExport]

    enum CodingKeys: String, CodingKey {
        case exportedAt
        case userProfile
        case mealLogs
        case workoutLogs
        case hydrationLogs
        case bodyMetrics
        case plans
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(exportedAt, forKey: .exportedAt)
        if let userProfile {
            try container.encode(userProfile, forKey: .userProfile)
        } else {
            try container.encodeNil(forKey: .userProfile)
        }
        try container.encode(mealLogs, forKey: .mealLogs)
        try container.encode(workoutLogs, forKey: .workoutLogs)
        try container.encode(hydrationLogs, forKey: .hydrationLogs)
        try container.encode(bodyMetrics, forKey: .bodyMetrics)
        try container.encode(plans, forKey: .plans)
    }
}

private struct UserProfileExport: Codable {
    let nickname: String
    let primaryGoal: String
    let heightCm: Double
    let trainingDaysPerWeek: Int
    let sessionDurationMin: Int
    let dailyWaterGoalMl: Int

    init(_ profile: UserProfile) {
        nickname = profile.nickname
        primaryGoal = profile.primaryGoal.rawValue
        heightCm = profile.heightCm
        trainingDaysPerWeek = profile.trainingDaysPerWeek
        sessionDurationMin = profile.sessionDurationMin
        dailyWaterGoalMl = profile.dailyWaterGoalMl
    }
}

private struct MealLogExport: Codable {
    let date: Date
    let mealType: String
    let description: String
    let calories: Double?
    let proteinG: Double?
    let carbsG: Double?
    let fatG: Double?
    let foods: [FoodItem]

    init(_ log: MealLog) {
        date = log.date
        mealType = log.mealType.rawValue
        description = log.mealDescription
        calories = log.totalCalories
        proteinG = log.proteinG
        carbsG = log.carbsG
        fatG = log.fatG
        foods = log.parsedFoods
    }
}

private struct WorkoutLogExport: Codable {
    let date: Date
    let workoutType: String
    let durationMin: Int
    let exercises: [ExerciseRecord]
    let notes: String
    let caloriesBurned: Double?

    init(_ log: WorkoutLog) {
        date = log.date
        workoutType = log.workoutType.rawValue
        durationMin = log.durationMin
        exercises = log.exercises
        notes = log.notes
        caloriesBurned = log.caloriesBurned
    }
}

private struct HydrationLogExport: Codable {
    let date: Date
    let amountMl: Int
    let source: String

    init(_ log: HydrationLog) {
        date = log.date
        amountMl = log.amountMl
        source = log.source.rawValue
    }
}

private struct BodyMetricExport: Codable {
    let date: Date
    let weightKg: Double?
    let bodyFatPercent: Double?
    let bmi: Double?

    init(_ metric: BodyMetric) {
        date = metric.date
        weightKg = metric.weightKg
        bodyFatPercent = metric.bodyFatPercent
        bmi = metric.bmi
    }
}

private struct PlanExport: Codable {
    let title: String
    let validFrom: Date
    let validUntil: Date?
    let isActive: Bool
    let mealCards: [MealCardExport]
    let workoutCards: [WorkoutCardExport]

    init(_ plan: Plan) {
        title = plan.title
        validFrom = plan.validFrom
        validUntil = plan.validUntil
        isActive = plan.isActive
        mealCards = plan.mealCards.map(MealCardExport.init)
        workoutCards = plan.workoutCards.map(WorkoutCardExport.init)
    }
}

private struct MealCardExport: Codable {
    let weekday: String
    let mealType: String
    let title: String
    let calories: Double
    let tags: [String]

    init(_ card: MealCard) {
        weekday = card.weekday.rawValue
        mealType = card.mealType.rawValue
        title = card.title
        calories = card.targetCalories
        tags = card.tags
    }
}

private struct WorkoutCardExport: Codable {
    let weekday: String
    let sessionTitle: String
    let workoutType: String
    let plannedDurationMin: Int
    let isRestDay: Bool

    init(_ card: WorkoutCard) {
        weekday = card.weekday.rawValue
        sessionTitle = card.sessionTitle
        workoutType = card.workoutType.rawValue
        plannedDurationMin = card.plannedDurationMin
        isRestDay = card.isRestDay
    }
}
