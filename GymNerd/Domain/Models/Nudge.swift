// GymNerd · Domain · 今日洞察模型
import Foundation

enum NudgeAction: Hashable {
    case preFillMessage(String)
    case callTool(String, [String: String])
    case openPlanGeneration
    case openWeeklyReview
}

struct Nudge: Identifiable, Hashable {
    enum NudgeType: Hashable {
        case missedMeal(MealType)
        case plannedWorkout
        case weightStale
        case waterBehind
        case profileGap
        case planExpiring
        case weeklyReview
    }

    let id = UUID()
    let type: NudgeType
    let title: String
    let subtitle: String
    let primaryActionLabel: String
    let primaryActionBehavior: NudgeAction
    let dismissActionLabel: String?
}
