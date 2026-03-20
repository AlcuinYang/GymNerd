// GymNerd · Domain · 热量预算计算
import Foundation

struct CalorieBudget {
    let tdee: Double
    let targetCalories: Double
    let deficitOrSurplus: Double
    let proteinTargetG: Double
    let carbsTargetG: Double
    let fatTargetG: Double

    static func calculate(from profile: UserProfile, currentWeightKg: Double?) -> CalorieBudget {
        let weightKg = resolvedWeight(profile: profile, currentWeightKg: currentWeightKg)
        let heightCm = max(profile.heightCm, 150)
        let age = max(ageFromBirthDate(profile.birthDate), 18)

        let bmr = harrisBenedictBMR(
            gender: profile.gender,
            weightKg: weightKg,
            heightCm: heightCm,
            age: age
        )
        let tdee = bmr * activityFactor(for: profile.activityLevel)
        let adjustment = calorieAdjustment(for: profile.primaryGoal)
        let targetCalories = max(1_200, tdee + adjustment)

        let proteinMultiplier = proteinMultiplier(for: profile.primaryGoal)
        let proteinTargetG = max(90, weightKg * proteinMultiplier)

        let fatRatio = fatRatio(for: profile.primaryGoal)
        let fatTargetG = max(35, (targetCalories * fatRatio) / 9)

        let remainingCalories = max(0, targetCalories - (proteinTargetG * 4) - (fatTargetG * 9))
        let carbsTargetG = remainingCalories / 4

        return CalorieBudget(
            tdee: tdee,
            targetCalories: targetCalories,
            deficitOrSurplus: adjustment,
            proteinTargetG: proteinTargetG,
            carbsTargetG: carbsTargetG,
            fatTargetG: fatTargetG
        )
    }
}

private func resolvedWeight(profile: UserProfile, currentWeightKg: Double?) -> Double {
    if let currentWeightKg, currentWeightKg > 0 {
        return currentWeightKg
    }
    if let targetWeightKg = profile.targetWeightKg, targetWeightKg > 0 {
        return targetWeightKg
    }
    return 70
}

private func ageFromBirthDate(_ birthDate: Date) -> Int {
    Calendar.current.dateComponents([.year], from: birthDate, to: .now).year ?? 25
}

private func harrisBenedictBMR(gender: Gender, weightKg: Double, heightCm: Double, age: Int) -> Double {
    let age = Double(age)

    switch gender {
    case .male:
        return 66.47 + (13.75 * weightKg) + (5.003 * heightCm) - (6.755 * age)
    case .female:
        return 655.1 + (9.563 * weightKg) + (1.850 * heightCm) - (4.676 * age)
    case .other:
        let maleEstimate = 66.47 + (13.75 * weightKg) + (5.003 * heightCm) - (6.755 * age)
        let femaleEstimate = 655.1 + (9.563 * weightKg) + (1.850 * heightCm) - (4.676 * age)
        return (maleEstimate + femaleEstimate) / 2
    }
}

private func activityFactor(for level: ActivityLevel) -> Double {
    switch level {
    case .sedentary: 1.2
    case .light: 1.375
    case .moderate: 1.55
    case .active: 1.725
    case .veryActive: 1.9
    }
}

private func calorieAdjustment(for goal: Goal) -> Double {
    switch goal {
    case .loseWeight: -500
    case .gainMuscle: 300
    case .recomposition, .maintain: 0
    }
}

private func proteinMultiplier(for goal: Goal) -> Double {
    switch goal {
    case .loseWeight: 2.0
    case .gainMuscle: 1.8
    case .recomposition, .maintain: 1.5
    }
}

private func fatRatio(for goal: Goal) -> Double {
    switch goal {
    case .loseWeight: 0.25
    case .gainMuscle: 0.27
    case .recomposition: 0.28
    case .maintain: 0.30
    }
}
