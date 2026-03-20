// GymNerd · Progress · 训练会话卡片
import SwiftUI
#if canImport(HealthKit)
import HealthKit

struct WorkoutSessionCard: View {
    let workout: HKWorkout

    var body: some View {
        HStack(spacing: .spacingMD) {
            Text(activityEmoji)
                .font(.system(size: 28))
                .frame(width: 38)

            VStack(alignment: .leading, spacing: 6) {
                Text(activityName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(timeRangeText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.textSecondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                Text("\(Int(workout.duration / 60)) 分钟")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                if let calories = workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()) {
                    Text("\(Int(calories.rounded())) kcal")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                }
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.textTertiary)
        }
        .padding(.vertical, 2)
    }

    private var activityEmoji: String {
        switch workout.workoutActivityType {
        case .running, .walking, .cycling:
            "🏃"
        case .yoga, .cooldown:
            "🧘"
        case .traditionalStrengthTraining, .functionalStrengthTraining:
            "🏋️"
        default:
            "🔥"
        }
    }

    private var activityName: String {
        switch workout.workoutActivityType {
        case .running:
            "跑步"
        case .walking:
            "步行"
        case .cycling:
            "骑行"
        case .yoga:
            "瑜伽"
        case .traditionalStrengthTraining, .functionalStrengthTraining:
            "力量训练"
        case .cooldown:
            "恢复训练"
        default:
            "运动记录"
        }
    }

    private var timeRangeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日  HH:mm"
        let start = formatter.string(from: workout.startDate)

        formatter.dateFormat = "HH:mm"
        let end = formatter.string(from: workout.endDate)
        return "\(start)–\(end)"
    }
}
#endif
