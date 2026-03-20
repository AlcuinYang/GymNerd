// GymNerd · Domain · Agent 上下文构建器
import Foundation
import SwiftData

struct ContextBuilder {
    private let completenessService = ProfileCompletenessService()

    @MainActor
    func buildContext(modelContext: ModelContext, router: LLMRouter? = nil) async -> AgentContext {
        let profile = try? modelContext.fetch(FetchDescriptor<UserProfile>()).first
        let meals = (try? modelContext.fetch(FetchDescriptor<MealLog>())) ?? []
        let workouts = (try? modelContext.fetch(FetchDescriptor<WorkoutLog>())) ?? []
        let hydration = (try? modelContext.fetch(FetchDescriptor<HydrationLog>())) ?? []
        let plans = (try? modelContext.fetch(FetchDescriptor<Plan>(sortBy: [SortDescriptor(\.generatedAt, order: .reverse)]))) ?? []
        let now = Date.now
        let calendar = Calendar.current

        let todayMeals = meals.filter { calendar.isDateInToday($0.date) }
        let todayWorkouts = workouts.filter { calendar.isDateInToday($0.date) }
        let todayWater = hydration.filter { calendar.isDateInToday($0.date) }.reduce(0) { $0 + $1.amountMl }
        let caloriesTarget = inferredCaloriesTarget(profile: profile)
        let summary = TodaySummary(
            totalCalories: todayMeals.reduce(0) { $0 + ($1.totalCalories ?? 0) },
            caloriesTarget: caloriesTarget,
            proteinG: todayMeals.reduce(0) { $0 + ($1.proteinG ?? 0) },
            workoutCompleted: todayWorkouts.isEmpty == false,
            waterMl: todayWater,
            waterTargetMl: profile?.dailyWaterGoalMl ?? 2000
        )
        let activePlan = plans.first(where: \.isActive)
        let base = AgentContext(
            modelContext: modelContext,
            userProfile: profile,
            todaySummary: summary,
            activePlan: activePlan,
            currentDate: now,
            pendingNudges: [],
            profileGaps: completenessService.missingFields(profile: profile),
            router: router
        )
        let nudges = NudgeEngine().evaluate(context: base, currentHour: calendar.component(.hour, from: now))
        return AgentContext(
            modelContext: modelContext,
            userProfile: profile,
            todaySummary: summary,
            activePlan: activePlan,
            currentDate: now,
            pendingNudges: nudges,
            profileGaps: completenessService.missingFields(profile: profile),
            router: router
        )
    }

    func buildSystemPromptInjection(_ context: AgentContext) -> String {
        var sections = [
            "今天是 \(Weekday(date: context.currentDate).chineseLabel)",
            "今日热量：\(Int(context.todaySummary.totalCalories)) / \(Int(context.todaySummary.caloriesTarget)) kcal",
            "今日蛋白质：\(Int(context.todaySummary.proteinG)) g",
            "今日饮水：\(context.todaySummary.waterMl) / \(context.todaySummary.waterTargetMl) ml",
            "今日训练：\(context.todaySummary.workoutCompleted ? "已完成" : "未完成")"
        ]

        if let profile = context.userProfile {
            sections.append("用户目标：\(profile.primaryGoal.displayName)")
            sections.append("训练场地：\(profile.trainingVenue.displayName)")
            switch profile.trainingVenue {
            case .commercial:
                sections.append("器材：商业健身房全套器械")
            case .homeGym:
                let names = profile.availableEquipment.map(\.displayName)
                sections.append("家用器材：\(names.isEmpty ? "未指定" : names.joined(separator: "、"))")
            case .bodyweight:
                sections.append("器材：徒手，无额外器械")
            }
            if let sleep = profile.averageSleepHours7d {
                sections.append("近 7 天平均睡眠：\(sleep.formatted(.number.precision(.fractionLength(1)))) 小时")
            }
            if let restingHeartRate = profile.restingHeartRateBpm {
                sections.append("最近静息心率：\(restingHeartRate.formatted(.number.precision(.fractionLength(0)))) bpm")
            }
            if let steps = profile.averageSteps7d {
                sections.append("近 7 天平均步数：\(steps.formatted(.number.precision(.fractionLength(0)))) 步")
            }
            if let activeCalories = profile.averageActiveCalories7d {
                sections.append("近 7 天平均活动热量：\(activeCalories.formatted(.number.precision(.fractionLength(0)))) kcal")
            }
            if let workoutCount = profile.workoutCount14d, workoutCount > 0 {
                sections.append("近 14 天训练次数：\(workoutCount)")
            }
        }

        if context.pendingNudges.isEmpty == false {
            sections.append("用户刚刚触发的引导：\(context.pendingNudges.map(\.title).joined(separator: "；"))")
        }

        if context.profileGaps.isEmpty == false {
            sections.append("待补全字段：\(context.profileGaps.map(\.displayName).joined(separator: "、"))")
        }

        return sections.joined(separator: "\n")
    }

    private func inferredCaloriesTarget(profile: UserProfile?) -> Double {
        switch profile?.primaryGoal {
        case .some(.loseWeight): 1800
        case .some(.gainMuscle): 2400
        case .some(.recomposition): 2100
        default: 2000
        }
    }
}
