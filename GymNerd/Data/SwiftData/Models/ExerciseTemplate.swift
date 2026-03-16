// GymNerd · Data · 计划动作模板值类型
import Foundation

struct ExerciseTemplate: Codable, Hashable {
    var name: String
    var sets: Int
    var reps: String
    var weightNote: String?
    var restSec: Int?
    var durationSec: Int?
}
