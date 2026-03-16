// GymNerd · Data · 训练动作记录值类型
import Foundation

struct ExerciseRecord: Codable, Hashable {
    var name: String
    var sets: [SetRecord]
}
