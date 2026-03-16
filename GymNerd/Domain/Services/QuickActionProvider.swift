// GymNerd · Domain · 快捷操作生成器
import Foundation

struct QuickActionProvider {
    func actions(context: AgentContext, currentHour: Int) -> [QuickAction] {
        var actions: [QuickAction] = []

        switch currentHour {
        case 7..<10:
            actions.append(QuickAction(label: "记录早餐", systemImage: "sunrise.fill", behavior: .preFillMessage("我要记录今天的早餐")))
            actions.append(QuickAction(label: "记录体重", systemImage: "scalemass", behavior: .preFillMessage("我要记录今天的体重")))
        case 11..<14:
            actions.append(QuickAction(label: "记录午餐", systemImage: "fork.knife", behavior: .preFillMessage("我要记录今天的午餐")))
        case 17..<21:
            actions.append(QuickAction(label: "记录晚餐", systemImage: "moon.stars.fill", behavior: .preFillMessage("我要记录今天的晚餐")))
            actions.append(QuickAction(label: "记录训练", systemImage: "figure.strengthtraining.traditional", behavior: .preFillMessage("我要记录今天的训练")))
        default:
            break
        }

        actions.append(QuickAction(label: "喝水 +200ml", systemImage: "drop.fill", behavior: .callTool("log_water", ["amountMl": "200"])))

        if let workout = context.activePlan?.workoutCards.first(where: { $0.weekday == Weekday(date: context.currentDate) && $0.isRestDay == false }) {
            actions.append(QuickAction(label: "今日训练：\(workout.sessionTitle)", systemImage: "calendar", behavior: .preFillMessage("按计划记录今天的训练")))
        }

        actions.append(QuickAction(label: "今日进度", systemImage: "chart.bar.fill", behavior: .preFillMessage("看看我今天的进度")))
        actions.append(QuickAction(label: "问个问题", systemImage: "bubble.left.and.text.bubble.right.fill", behavior: .preFillMessage("")))

        var seen = Set<String>()
        return actions.filter { seen.insert($0.label).inserted }.prefix(6).map { $0 }
    }
}
