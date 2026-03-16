// GymNerd · Data · 卡片替换选项值类型
import Foundation

struct CardAlternative: Codable, Hashable {
    var title: String
    var reason: String
    var targetCalories: Double?
    var exercises: [ExerciseTemplate]?
}
