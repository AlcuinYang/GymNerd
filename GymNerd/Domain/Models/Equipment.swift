// GymNerd · Domain · 可用器材枚举
import Foundation

enum Equipment: String, Codable, CaseIterable {
    case gym
    case dumbbells
    case barbell
    case bodyweight
    case resistanceBand
    case kettlebell
    case machine
    case treadmill
    case bicycle
    case other
}
