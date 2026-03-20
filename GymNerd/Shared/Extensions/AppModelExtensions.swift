import Foundation
import SwiftData

extension Weekday {
    init(date: Date) {
        let weekday = Calendar.current.component(.weekday, from: date)
        switch weekday {
        case 1: self = .sunday
        case 2: self = .monday
        case 3: self = .tuesday
        case 4: self = .wednesday
        case 5: self = .thursday
        case 6: self = .friday
        default: self = .saturday
        }
    }

    var chineseLabel: String {
        switch self {
        case .monday: "周一"
        case .tuesday: "周二"
        case .wednesday: "周三"
        case .thursday: "周四"
        case .friday: "周五"
        case .saturday: "周六"
        case .sunday: "周日"
        }
    }

    var shortLabel: String {
        switch self {
        case .monday: "Mon"
        case .tuesday: "Tue"
        case .wednesday: "Wed"
        case .thursday: "Thu"
        case .friday: "Fri"
        case .saturday: "Sat"
        case .sunday: "Sun"
        }
    }
}

extension MealType {
    var displayName: String {
        switch self {
        case .breakfast: "早餐"
        case .lunch: "午餐"
        case .dinner: "晚餐"
        case .snack: "加餐"
        }
    }
}

extension WorkoutType {
    var displayName: String {
        switch self {
        case .strength: "力量"
        case .cardio: "有氧"
        case .flexibility: "灵活性"
        case .sport: "专项"
        case .rest: "休息"
        }
    }
}

extension DataSource {
    var displayName: String {
        switch self {
        case .manual: "手动"
        case .healthKit: "HealthKit"
        case .photo: "照片"
        case .chat: "对话"
        case .reminder: "提醒"
        case .import: "导入"
        }
    }
}

extension Goal {
    var displayName: String {
        switch self {
        case .loseWeight: "减脂"
        case .gainMuscle: "增肌"
        case .maintain: "维持"
        case .recomposition: "体态重塑"
        }
    }
}

extension Gender {
    var displayName: String {
        switch self {
        case .male: "男"
        case .female: "女"
        case .other: "其他"
        }
    }
}

extension OccupationType {
    var displayName: String {
        switch self {
        case .student: "学生"
        case .office: "久坐办公"
        case .physical: "体力工作"
        case .freelance: "自由职业"
        case .other: "其他"
        }
    }
}

extension ActivityLevel {
    var displayName: String {
        switch self {
        case .sedentary: "久坐"
        case .light: "轻量活动"
        case .moderate: "中等活动"
        case .active: "活跃"
        case .veryActive: "高强度活跃"
        }
    }
}

extension CookingAbility {
    var displayName: String {
        switch self {
        case .none: "不会做饭"
        case .basic: "简单料理"
        case .intermediate: "日常熟练"
        case .advanced: "进阶烹饪"
        }
    }
}

extension TrainingLevel {
    var displayName: String {
        switch self {
        case .beginner: "新手"
        case .intermediate: "进阶"
        case .advanced: "高级"
        }
    }
}

extension Equipment {
    var displayName: String {
        switch self {
        case .dumbbells: "哑铃"
        case .barbell: "杠铃 + 深蹲架"
        case .resistanceBand: "弹力带"
        case .kettlebell: "壶铃"
        case .pullupBar: "单杠"
        case .treadmill: "跑步机"
        case .machine: "固定器械"
        }
    }
}

extension TrainingVenue {
    var displayName: String {
        switch self {
        case .commercial: "商业健身房"
        case .homeGym: "居家有器材"
        case .bodyweight: "徒手 / 户外"
        }
    }
}

extension DietaryRestriction {
    var displayName: String {
        switch self {
        case .other: "无限制"
        case .vegetarian: "素食"
        case .vegan: "纯素"
        case .halal: "清真"
        case .lactoseFree: "无乳糖"
        case .glutenFree: "无麸质"
        case .nutFree: "坚果过敏"
        case .lowSugar: "控糖"
        case .lowSodium: "低钠"
        case .seafoodFree: "不吃海鲜"
        }
    }
}

extension Calendar {
    func startOfWeek(for date: Date) -> Date? {
        dateInterval(of: .weekOfYear, for: date)?.start
    }
}

extension ModelContext {
    func fetchActivePlan() -> Plan? {
        let descriptor = FetchDescriptor<Plan>(sortBy: [SortDescriptor(\.generatedAt, order: .reverse)])
        let plans = try? fetch(descriptor)
        return plans?.first(where: \.isActive)
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        guard indices.contains(index) else { return nil }
        return self[index]
    }
}

extension UserProfile {
    func resetForOnboarding() {
        nickname = ""
        birthDate = .now
        gender = .male
        heightCm = 0
        occupation = .student
        occupationDetail = ""
        activityLevel = .sedentary
        sleepHoursPerDay = 8
        primaryGoal = .maintain
        targetWeightKg = nil
        targetBodyFatPercent = nil
        targetDate = nil
        dietaryRestrictions = [.other]
        cuisinePreferences = []
        cookingAbility = .none
        dailyBudget = nil
        trainingExperience = .beginner
        trainingVenue = .commercial
        availableEquipment = []
        trainingDaysPerWeek = 3
        sessionDurationMin = 60
        injuriesOrLimitations = ""
        onboardingCompleted = false
        onboardingPhase = .phase0
        dailyWaterGoalMl = 2000
        dailyStepGoal = 10_000
        hydrationReminderEnabled = false
        hydrationReminderIntervalMin = 60
        hydrationReminderStartHour = 8
        hydrationReminderEndHour = 22
        healthKitConnected = false
        lastHealthSyncAt = nil
        averageSleepHours7d = nil
        restingHeartRateBpm = nil
        averageSteps7d = nil
        averageActiveCalories7d = nil
        workoutCount14d = 0
        updatedAt = .now
    }
}
