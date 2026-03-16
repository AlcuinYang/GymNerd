// GymNerd · Domain · 活动量等级枚举
import Foundation

enum ActivityLevel: String, Codable, CaseIterable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive
}
