// GymNerd · Domain · 快捷操作模型
import Foundation

struct QuickAction: Identifiable, Hashable {
    let id = UUID()
    let label: String
    let systemImage: String
    let behavior: NudgeAction
}
