// GymNerd · Domain · 计划生成服务
import Foundation
import SwiftData

@MainActor
struct PlanGenerationService {
    func generateAndPersist(
        profile: UserProfile?,
        modelContext: ModelContext,
        reason: String,
        modelName: String = "GymNerd Heuristic Planner"
    ) throws -> Plan {
        let existingPlans = try? modelContext.fetch(FetchDescriptor<Plan>())
        existingPlans?.forEach { $0.isActive = false }

        let snapshot = (try? JSONEncoder().encode(ProfileSnapshot(profile: profile, reason: reason))) ?? Data()
        let plan = Plan(
            type: .combined,
            title: inferredPlanTitle(profile: profile, reason: reason),
            generatedAt: .now,
            validFrom: .now,
            validUntil: Calendar.current.date(byAdding: .day, value: 7, to: .now),
            isActive: true,
            aiModel: modelName,
            baseProfileSnapshot: snapshot
        )

        let generated = makePlan(profile: profile, planId: plan.id)
        plan.mealCards = generated.mealCards
        plan.workoutCards = generated.workoutCards

        modelContext.insert(plan)
        try modelContext.save()
        return plan
    }

    private func makePlan(profile: UserProfile?, planId: UUID) -> (mealCards: [MealCard], workoutCards: [WorkoutCard]) {
        let days = Weekday.allCases
        let mealBaseline = calorieBaseline(for: profile)
        let breakfast = max(320, Int(Double(mealBaseline) * 0.25))
        let lunch = max(520, Int(Double(mealBaseline) * 0.37))
        let dinner = max(460, Int(Double(mealBaseline) * 0.33))
        let proteinPerMeal = max(24, Int(Double(proteinTarget(for: profile)) / 3.0))

        let mealCards = days.enumerated().flatMap { index, day in
            [
                MealCard(
                    planId: planId,
                    weekday: day,
                    mealType: .breakfast,
                    title: breakfastTitle(for: profile, day: day),
                    mealDescription: "高蛋白早餐，适合 \(lifestyleHint(for: profile))。",
                    targetCalories: Double(breakfast),
                    targetProteinG: Double(proteinPerMeal),
                    targetCarbsG: Double(max(30, breakfast / 10)),
                    targetFatG: Double(max(10, breakfast / 18)),
                    tags: breakfastTags(for: profile),
                    alternatives: [
                        CardAlternative(title: "全麦三明治 + 无糖酸奶", reason: "通勤日更省时间"),
                        CardAlternative(title: "鸡蛋豆浆 + 香蕉", reason: "更偏中式口味")
                    ],
                    sortOrder: index * 3
                ),
                MealCard(
                    planId: planId,
                    weekday: day,
                    mealType: .lunch,
                    title: lunchTitle(for: profile, day: day),
                    mealDescription: "优质蛋白 + 主食 + 蔬菜，兼顾饱腹和恢复。",
                    targetCalories: Double(lunch),
                    targetProteinG: Double(proteinPerMeal + 6),
                    targetCarbsG: Double(max(45, lunch / 10)),
                    targetFatG: Double(max(12, lunch / 20)),
                    tags: lunchTags(for: profile),
                    alternatives: [
                        CardAlternative(title: "轻食碗", reason: "外卖环境更容易执行"),
                        CardAlternative(title: "食堂双拼减油版", reason: "预算更稳")
                    ],
                    sortOrder: index * 3 + 1
                ),
                MealCard(
                    planId: planId,
                    weekday: day,
                    mealType: .dinner,
                    title: dinnerTitle(for: profile, day: day),
                    mealDescription: "晚餐控制油脂，训练日保留恢复碳水。",
                    targetCalories: Double(dinner),
                    targetProteinG: Double(proteinPerMeal + 4),
                    targetCarbsG: Double(max(32, dinner / 12)),
                    targetFatG: Double(max(10, dinner / 22)),
                    tags: dinnerTags(for: profile),
                    alternatives: [
                        CardAlternative(title: "番茄牛肉面", reason: "更容易坚持"),
                        CardAlternative(title: "鱼肉豆腐锅", reason: "提高饱腹感")
                    ],
                    sortOrder: index * 3 + 2
                )
            ]
        }

        let trainingDays = max(2, min(profile?.trainingDaysPerWeek ?? 3, 6))
        let sessionDuration = max(20, profile?.sessionDurationMin ?? 45)
        let workoutCards = days.enumerated().map { index, day in
            let isTrainingDay = index < trainingDays || day == .saturday
            if isTrainingDay == false {
                return WorkoutCard(
                    planId: planId,
                    weekday: day,
                    sessionTitle: "主动恢复",
                    workoutType: .rest,
                    isRestDay: true,
                    plannedDurationMin: 20,
                    exercises: [],
                    notes: "以轻松散步、拉伸和补水为主。",
                    tags: ["恢复", "低压力"],
                    sortOrder: index
                )
            }

            let strengthDay = index.isMultiple(of: 2)
            return WorkoutCard(
                planId: planId,
                weekday: day,
                sessionTitle: strengthDay ? "全身力量" : "有氧 + 核心",
                workoutType: strengthDay ? .strength : .cardio,
                isRestDay: false,
                plannedDurationMin: sessionDuration,
                exercises: strengthDay ? strengthTemplates(for: profile) : cardioTemplates(),
                notes: workoutNotes(for: profile, strengthDay: strengthDay),
                tags: strengthDay ? ["力量", "渐进"] : ["心肺", "核心"],
                sortOrder: index
            )
        }

        return (mealCards, workoutCards)
    }

    private func calorieBaseline(for profile: UserProfile?) -> Int {
        switch profile?.primaryGoal {
        case .some(.loseWeight): 1800
        case .some(.gainMuscle): 2400
        case .some(.recomposition): 2100
        default: 2000
        }
    }

    private func proteinTarget(for profile: UserProfile?) -> Int {
        switch profile?.primaryGoal {
        case .some(.gainMuscle): 150
        case .some(.loseWeight): 135
        case .some(.recomposition): 145
        default: 125
        }
    }

    private func inferredPlanTitle(profile: UserProfile?, reason: String) -> String {
        let goalText: String
        switch profile?.primaryGoal {
        case .some(.loseWeight): goalText = "减脂"
        case .some(.gainMuscle): goalText = "增肌"
        case .some(.recomposition): goalText = "体态重组"
        default: goalText = "维持"
        }
        return "【模板】\(goalText)首周计划"
    }

    private func lifestyleHint(for profile: UserProfile?) -> String {
        switch profile?.occupation {
        case .some(.office): "工作日"
        case .some(.student): "上课日"
        case .some(.physical): "高活动量日"
        default: "日常节奏"
        }
    }

    private func breakfastTitle(for profile: UserProfile?, day: Weekday) -> String {
        profile?.cookingAbility == .advanced ? "\(day.displayName) 热早餐" : "\(day.displayName) 快手早餐"
    }

    private func lunchTitle(for profile: UserProfile?, day: Weekday) -> String {
        profile?.dailyBudget ?? 0 < 40 ? "\(day.displayName) 高性价比午餐" : "\(day.displayName) 均衡午餐碗"
    }

    private func dinnerTitle(for profile: UserProfile?, day: Weekday) -> String {
        day == .friday || day == .saturday ? "\(day.displayName) 灵活晚餐" : "\(day.displayName) 恢复晚餐"
    }

    private func breakfastTags(for profile: UserProfile?) -> [String] {
        profile?.cookingAbility == .advanced ? ["热食", "高蛋白"] : ["快手", "高蛋白"]
    }

    private func lunchTags(for profile: UserProfile?) -> [String] {
        profile?.dailyBudget ?? 0 < 40 ? ["预算友好", "均衡"] : ["均衡", "外卖可替代"]
    }

    private func dinnerTags(for profile: UserProfile?) -> [String] {
        switch profile?.primaryGoal {
        case .some(.loseWeight): ["控脂", "高饱腹"]
        case .some(.gainMuscle): ["恢复", "补碳"]
        default: ["恢复", "稳定执行"]
        }
    }

    private func strengthTemplates(for profile: UserProfile?) -> [ExerciseTemplate] {
        let bodyweightOnly = switch profile?.trainingVenue {
        case .some(.commercial):
            false
        case .some(.homeGym):
            profile?.availableEquipment.isEmpty ?? true
        case .some(.bodyweight), .none:
            true
        }
        if bodyweightOnly {
            return [
                ExerciseTemplate(name: "深蹲", sets: 4, reps: "10-12"),
                ExerciseTemplate(name: "俯卧撑", sets: 4, reps: "8-12"),
                ExerciseTemplate(name: "弓步", sets: 3, reps: "10/侧")
            ]
        }

        return [
            ExerciseTemplate(name: "深蹲", sets: 4, reps: "8-10"),
            ExerciseTemplate(name: "卧推/俯卧撑", sets: 4, reps: "8-10"),
            ExerciseTemplate(name: "划船", sets: 3, reps: "10-12")
        ]
    }

    private func cardioTemplates() -> [ExerciseTemplate] {
        [
            ExerciseTemplate(name: "快走/慢跑", sets: 1, reps: "25分钟"),
            ExerciseTemplate(name: "平板支撑", sets: 3, reps: "45秒"),
            ExerciseTemplate(name: "死虫", sets: 3, reps: "12次")
        ]
    }

    private func workoutNotes(for profile: UserProfile?, strengthDay: Bool) -> String {
        let limitation = profile?.injuriesOrLimitations.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let base = strengthDay ? "先热身 8 分钟，再做主训练。" : "有氧保持可持续强度，结尾补 5 分钟拉伸。"
        return limitation.isEmpty ? base : "\(base) 注意限制：\(limitation)"
    }
}

private struct ProfileSnapshot: Codable {
    let nickname: String
    let primaryGoal: Goal
    let trainingDaysPerWeek: Int
    let sessionDurationMin: Int
    let reason: String

    init(profile: UserProfile?, reason: String) {
        self.nickname = profile?.nickname ?? ""
        self.primaryGoal = profile?.primaryGoal ?? .maintain
        self.trainingDaysPerWeek = profile?.trainingDaysPerWeek ?? 3
        self.sessionDurationMin = profile?.sessionDurationMin ?? 45
        self.reason = reason
    }
}

private extension Weekday {
    var displayName: String {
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
}
