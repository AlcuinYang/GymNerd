// GymNerd · Data · LLM 驱动的自由格式记忆条目
import Foundation
import SwiftData

@Model
final class AIMemoryEntry {
    /// 记忆唯一标识，如 "bench_press_1rm"、"prefers_morning_workout"
    var key: String
    /// 记忆值，如 "80kg（2026-03-26）"、"喜欢，训练效率更高"
    var value: String
    /// 分类：pr / preference / health / lifestyle / goal / note
    var category: String
    /// 可选上下文，如 "用户聊天时提到卧推新 PR"
    var context: String?
    var createdAt: Date
    var updatedAt: Date

    init(key: String, value: String, category: String, context: String? = nil) {
        self.key = key
        self.value = value
        self.category = category
        self.context = context
        self.createdAt = .now
        self.updatedAt = .now
    }
}

extension AIMemoryEntry {
    var categoryDisplayName: String {
        switch category {
        case "pr":         return "训练 PR"
        case "preference": return "偏好"
        case "health":     return "健康"
        case "lifestyle":  return "生活"
        case "goal":       return "目标"
        default:           return "备注"
        }
    }
}
