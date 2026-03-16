// GymNerd · Data · 训练日志模型
import Foundation
import SwiftData

@Model
final class WorkoutLog {
    var date: Date
    var workoutType: WorkoutType
    var durationMin: Int
    var exercisesData: Data
    var notes: String
    var source: DataSource
    var caloriesBurned: Double?

    var exercises: [ExerciseRecord] {
        get { ModelValueCoder.decode([ExerciseRecord].self, from: exercisesData, fallback: []) }
        set { exercisesData = ModelValueCoder.encode(newValue) }
    }

    init(
        date: Date = .now,
        workoutType: WorkoutType = .strength,
        durationMin: Int = 0,
        exercises: [ExerciseRecord] = [],
        notes: String = "",
        source: DataSource = .manual,
        caloriesBurned: Double? = nil
    ) {
        self.date = date
        self.workoutType = workoutType
        self.durationMin = durationMin
        self.exercisesData = ModelValueCoder.encode(exercises)
        self.notes = notes
        self.source = source
        self.caloriesBurned = caloriesBurned
    }
}
