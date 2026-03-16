// GymNerd · AI · 记录训练工具
import Foundation
import SwiftData

struct LogWorkoutTool: AgentTool {
    let name = "log_workout"
    let description = "记录用户已完成的训练。"
    let parametersSchema: [String: Any] = ["type": "object"]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let type = WorkoutType(rawValue: arguments["workoutType"] as? String ?? "") ?? .strength
        let duration = arguments["durationMin"] as? Int ?? Int(arguments["durationMin"] as? String ?? "") ?? 30
        let calories = arguments["caloriesBurned"] as? Double
        let workout = WorkoutLog(
            date: context.currentDate,
            workoutType: type,
            durationMin: duration,
            exercises: [],
            notes: arguments["notes"] as? String ?? "",
            source: .chat,
            caloriesBurned: calories
        )
        context.modelContext.insert(workout)
        try context.modelContext.save()
        try? await HealthKitService().writeWorkoutSession(workoutType: type, durationMin: duration, caloriesBurned: calories, date: context.currentDate)
        return ToolResult(
            content: "已记录训练 \(type.displayName) \(duration) 分钟。",
            userFacingCard: ActionCard(
                type: .workoutLogged,
                title: "已记录训练",
                detail: "\(type.displayName) · \(duration) 分钟",
                relatedId: UUID(),
                canUndo: true,
                undoAction: .workout(date: context.currentDate, workoutType: type, durationMin: duration),
                editSuggestion: "把刚才那条训练改成 \(type.displayName) \(duration) 分钟"
            )
        )
    }
}
