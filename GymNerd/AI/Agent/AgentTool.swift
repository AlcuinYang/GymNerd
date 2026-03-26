// GymNerd · AI · Agent 工具协议与结果模型
import Foundation
import SwiftData

protocol AgentTool {
    var name: String { get }
    var description: String { get }
    var parametersSchema: [String: Any] { get }
    var definition: AgentToolDefinition { get }

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult
}

extension AgentTool {
    var definition: AgentToolDefinition {
        AgentToolDefinition(name: name, description: description, parametersSchema: parametersSchema)
    }
}

struct ToolResult {
    let content: String
    let userFacingCard: ActionCard?
}

struct ActionCard: Identifiable, Equatable {
    enum CardType: Equatable {
        case mealLogged
        case workoutLogged
        case metricLogged
        case waterLogged
        case planUpdated
    }

    let type: CardType
    let title: String
    let detail: String
    let relatedId: UUID
    let canUndo: Bool
    let undoAction: UndoAction?
    let editSuggestion: String?

    var id: UUID { relatedId }

    enum UndoAction: Equatable {
        case meal(date: Date, mealType: MealType, description: String)
        case workout(date: Date, workoutType: WorkoutType, durationMin: Int)
        case metric(date: Date, weightKg: Double?, bodyFatPercent: Double?)
        case water(date: Date, amountMl: Int)
        case planMeal(cardId: UUID, previousTitle: String, previousCalories: Double?)
        case planWorkout(
            cardId: UUID,
            previousTitle: String,
            previousWorkoutType: WorkoutType,
            previousDurationMin: Int,
            previousNotes: String
        )
    }
}

struct TodaySummary: Equatable {
    var totalCalories: Double
    var caloriesTarget: Double
    var proteinG: Double
    var workoutCompleted: Bool
    var waterMl: Int
    var waterTargetMl: Int
}
