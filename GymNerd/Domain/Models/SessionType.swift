// GymNerd · Domain · 会话类型枚举
import Foundation

enum SessionType: String, Codable, CaseIterable {
    case onboarding
    case dailyChat
    case planGeneration
    case mealAnalysis
}
