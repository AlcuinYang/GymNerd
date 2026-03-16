// GymNerd · Domain · 训练类型枚举
import Foundation

enum WorkoutType: String, Codable, CaseIterable {
    case strength
    case cardio
    case flexibility
    case sport
    case rest
}
