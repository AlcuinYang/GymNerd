// GymNerd · Data · 训练计划卡片模型
import Foundation
import SwiftData

@Model
final class WorkoutCard {
    var id: UUID
    var planId: UUID
    var weekday: Weekday
    var sessionTitle: String
    var workoutType: WorkoutType
    var isRestDay: Bool
    var plannedDurationMin: Int
    var exercisesData: Data
    var notes: String
    var tagsData: Data
    var isCompleted: Bool
    var linkedWorkoutLogId: UUID?
    var alternativesData: Data
    var sortOrder: Int

    var exercises: [ExerciseTemplate] {
        get { ModelValueCoder.decode([ExerciseTemplate].self, from: exercisesData, fallback: []) }
        set { exercisesData = ModelValueCoder.encode(newValue) }
    }

    var tags: [String] {
        get { ModelValueCoder.decode([String].self, from: tagsData, fallback: []) }
        set { tagsData = ModelValueCoder.encode(newValue) }
    }

    var alternatives: [CardAlternative] {
        get { ModelValueCoder.decode([CardAlternative].self, from: alternativesData, fallback: []) }
        set { alternativesData = ModelValueCoder.encode(newValue) }
    }

    init(
        id: UUID = UUID(),
        planId: UUID = UUID(),
        weekday: Weekday = .monday,
        sessionTitle: String = "",
        workoutType: WorkoutType = .strength,
        isRestDay: Bool = false,
        plannedDurationMin: Int = 0,
        exercises: [ExerciseTemplate] = [],
        notes: String = "",
        tags: [String] = [],
        isCompleted: Bool = false,
        linkedWorkoutLogId: UUID? = nil,
        alternatives: [CardAlternative] = [],
        sortOrder: Int = 0
    ) {
        self.id = id
        self.planId = planId
        self.weekday = weekday
        self.sessionTitle = sessionTitle
        self.workoutType = workoutType
        self.isRestDay = isRestDay
        self.plannedDurationMin = plannedDurationMin
        self.exercisesData = ModelValueCoder.encode(exercises)
        self.notes = notes
        self.tagsData = ModelValueCoder.encode(tags)
        self.isCompleted = isCompleted
        self.linkedWorkoutLogId = linkedWorkoutLogId
        self.alternativesData = ModelValueCoder.encode(alternatives)
        self.sortOrder = sortOrder
    }
}
