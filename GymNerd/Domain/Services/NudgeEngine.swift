// GymNerd · Domain · 今日洞察引擎
import Foundation
import SwiftData

struct NudgeEngine {
    func evaluate(context: AgentContext, currentHour: Int) -> [Nudge] {
        var nudges: [Nudge] = []
        let calendar = Calendar.current
        let meals = (try? context.modelContext.fetch(FetchDescriptor<MealLog>())) ?? []
        let metrics = (try? context.modelContext.fetch(FetchDescriptor<BodyMetric>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        let todayMeals = meals.filter { calendar.isDateInToday($0.date) }

        if currentHour >= 12 && currentHour < 16 && todayMeals.contains(where: { $0.mealType == .lunch }) == false {
            nudges.append(
                Nudge(
                    type: .missedMeal(.lunch),
                    title: "午餐还没记录",
                    subtitle: "如果已经吃了，顺手补一下记录。",
                    primaryActionLabel: "记录午餐",
                    primaryActionBehavior: .preFillMessage("我要记录今天的午餐"),
                    dismissActionLabel: "稍后"
                )
            )
        }

        if currentHour >= 15 && context.todaySummary.waterMl < Int(Double(context.todaySummary.waterTargetMl) * 0.4) {
            nudges.append(
                Nudge(
                    type: .waterBehind,
                    title: "饮水进度偏慢",
                    subtitle: "今天还没到目标的 40%。",
                    primaryActionLabel: "快速 +300ml",
                    primaryActionBehavior: .callTool("log_water", ["amountMl": "300"]),
                    dismissActionLabel: nil
                )
            )
        }

        if let workout = context.activePlan?.workoutCards.first(where: { $0.weekday == Weekday(date: context.currentDate) && $0.isRestDay == false }),
           currentHour >= 18,
           context.todaySummary.workoutCompleted == false {
            nudges.append(
                Nudge(
                    type: .plannedWorkout,
                    title: "今天还有训练计划",
                    subtitle: workout.sessionTitle,
                    primaryActionLabel: "记录训练",
                    primaryActionBehavior: .preFillMessage("我已经完成今天的训练"),
                    dismissActionLabel: "今天休息"
                )
            )
        }

        if let lastMetric = metrics.first,
           let diff = calendar.dateComponents([.day], from: lastMetric.date, to: context.currentDate).day,
           diff > 3 {
            nudges.append(
                Nudge(
                    type: .weightStale,
                    title: "体重数据有点旧了",
                    subtitle: "上次记录已超过 3 天。",
                    primaryActionLabel: "记录体重",
                    primaryActionBehavior: .preFillMessage("我要记录今天的体重"),
                    dismissActionLabel: "稍后"
                )
            )
        }

        if context.profileGaps.isEmpty == false {
            nudges.append(
                Nudge(
                    type: .profileGap,
                    title: "还有信息可以补全",
                    subtitle: "补全后建议会更准。",
                    primaryActionLabel: "完善信息",
                    primaryActionBehavior: .preFillMessage("帮我补全资料"),
                    dismissActionLabel: "暂不"
                )
            )
        }

        return Array(nudges.prefix(2))
    }
}
