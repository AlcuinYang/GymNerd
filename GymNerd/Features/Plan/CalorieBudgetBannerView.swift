// GymNerd · Plan · 热量预算横幅
import SwiftUI

struct CalorieBudgetBannerView: View {
    let profile: UserProfile
    let todayCaloriesConsumed: Double
    let todayCaloriesBurned: Double
    let todayProteinConsumed: Double
    let todayCarbsConsumed: Double
    let todayFatConsumed: Double
    let currentWeightKg: Double?

    private var budget: CalorieBudget {
        CalorieBudget.calculate(from: profile, currentWeightKg: currentWeightKg)
    }

    private var consumedRatio: Double {
        guard budget.targetCalories > 0 else { return 0 }
        return min(max(todayCaloriesConsumed / budget.targetCalories, 0), 1.2)
    }

    private var remainingCalories: Double {
        budget.targetCalories - todayCaloriesConsumed
    }

    var body: some View {
        GNCard {
            HStack(alignment: .center, spacing: .spacingLG) {
                CircularBudgetRing(progress: consumedRatio, centerText: "\(Int(todayCaloriesConsumed.rounded()))")

                VStack(alignment: .leading, spacing: .spacingSM) {
                    GNChip(
                        title: goalTitle,
                        tint: Color.brandLight,
                        foreground: Color.brandPrimary
                    )

                    Text("目标每日摄入 \(Int(budget.targetCalories.rounded())) kcal")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.textPrimary)

                    Text(remainingText)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(remainingCalories >= 0 ? Color.brandPrimary : Color.warning)

                    Text("估算消耗 \(Int(todayCaloriesBurned.rounded())) · TDEE \(Int(budget.tdee.rounded())) · 调整 \(adjustmentText)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                }
            }

            HStack(spacing: .spacingMD) {
                macroCell(
                    icon: "🥩",
                    title: "蛋白质",
                    consumed: todayProteinConsumed,
                    target: budget.proteinTargetG,
                    tint: Color.brandPrimary
                )
                macroCell(
                    icon: "🍚",
                    title: "碳水",
                    consumed: todayCarbsConsumed,
                    target: budget.carbsTargetG,
                    tint: Color.brandAccent
                )
                macroCell(
                    icon: "🥑",
                    title: "脂肪",
                    consumed: todayFatConsumed,
                    target: budget.fatTargetG,
                    tint: Color.warning
                )
            }
        }
    }

    private var goalTitle: String {
        switch profile.primaryGoal {
        case .loseWeight: "减脂缺口计划"
        case .gainMuscle: "增肌盈余计划"
        case .recomposition: "体态重组计划"
        case .maintain: "维持计划"
        }
    }

    private var remainingText: String {
        if remainingCalories > 0 {
            return "还剩 \(Int(remainingCalories.rounded())) kcal"
        }
        if remainingCalories < 0 {
            return "已超 +\(Int(abs(remainingCalories).rounded())) kcal"
        }
        return "刚好达到目标"
    }

    private var adjustmentText: String {
        let value = Int(budget.deficitOrSurplus.rounded())
        return value > 0 ? "+\(value)" : "\(value)"
    }

    private func macroCell(icon: String, title: String, consumed: Double, target: Double, tint: Color) -> some View {
        let progress = target > 0 ? min(max(consumed / target, 0), 1) : 0

        return VStack(alignment: .leading, spacing: .spacingSM) {
            HStack(spacing: 6) {
                Text(icon)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.textSecondary)
            }

            Text("\(Int(target.rounded()))g 目标")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(Color.textPrimary)

            Text("已摄入 \(Int(consumed.rounded()))g")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.textSecondary)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.backgroundSecondary)
                    Capsule()
                        .fill(tint)
                        .frame(width: proxy.size.width * progress)
                }
            }
            .frame(height: 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.spacingMD)
        .background(Color.backgroundSecondary.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
    }
}

private struct CircularBudgetRing: View {
    let progress: Double
    let centerText: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.backgroundSecondary, lineWidth: 12)

            Circle()
                .trim(from: 0, to: min(progress, 1))
                .stroke(
                    LinearGradient(
                        colors: [Color.brandPrimary, Color.brandAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            VStack(spacing: 2) {
                Text("已摄入")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.textSecondary)
                Text(centerText)
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(Color.textPrimary)
                Text("kcal")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .frame(width: 92, height: 92)
    }
}
