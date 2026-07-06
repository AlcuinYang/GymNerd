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
        let memories = (try? modelContext.fetch(FetchDescriptor<AIMemoryEntry>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]))) ?? []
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
            memories: memories,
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
            memories: memories,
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
            // 基本信息
            if profile.nickname.isEmpty == false {
                sections.append("用户昵称：\(profile.nickname)")
            }
            let age = Calendar.current.dateComponents([.year], from: profile.birthDate, to: context.currentDate).year ?? 0
            sections.append("用户年龄：\(age) 岁（权威，来自 Onboarding 出生日期，不因对话中的调侃/比喻而改变）")
            sections.append("性别：\(profile.gender.displayName)")
            sections.append("身高：\(Int(profile.heightCm)) cm")

            // 目标
            sections.append("主要目标：\(profile.primaryGoal.displayName)")
            if let targetWeight = profile.targetWeightKg {
                sections.append("目标体重：\(targetWeight.formatted(.number.precision(.fractionLength(1)))) kg")
            }
            if let targetDate = profile.targetDate {
                let formatter = DateFormatter()
                formatter.dateStyle = .medium
                formatter.locale = Locale(identifier: "zh_CN")
                sections.append("目标日期：\(formatter.string(from: targetDate))")
            }

            // 训练
            sections.append("训练经验：\(profile.trainingExperience.displayName)")
            sections.append("每周训练天数：\(profile.trainingDaysPerWeek) 天")
            sections.append("每次训练时长：\(profile.sessionDurationMin) 分钟")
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
            if profile.injuriesOrLimitations.isEmpty == false {
                sections.append("伤病/限制：\(profile.injuriesOrLimitations)")
            }

            // 饮食
            let restrictions = profile.dietaryRestrictions
            if restrictions.isEmpty == false {
                sections.append("饮食限制：\(restrictions.map(\.displayName).joined(separator: "、"))")
            }
            let cuisines = profile.cuisinePreferences
            if cuisines.isEmpty == false {
                sections.append("偏好菜系：\(cuisines.joined(separator: "、"))")
            }
            sections.append("烹饪能力：\(profile.cookingAbility.displayName)")
            if let budget = profile.dailyBudget, budget > 0 {
                sections.append("每日餐饮预算：\(Int(budget)) 元")
            }

            // 职业与生活
            sections.append("职业类型：\(profile.occupation.displayName)")
            sections.append("活动水平：\(profile.activityLevel.displayName)")

            // HealthKit 数据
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

        // AI 动态记忆（store_memory 工具写入，按分类分组展示）
        let injectableMemories = injectableMemories(from: context.memories, now: context.currentDate)
        if injectableMemories.isEmpty == false {
            let grouped = Dictionary(grouping: injectableMemories, by: \.category)
            let categoryOrder = ["pr", "preference", "health", "lifestyle", "goal", "note"]
            var memoryLines = ["--- AI 记忆（历史对话中学到的事实）---"]
            for cat in categoryOrder {
                guard let entries = grouped[cat], entries.isEmpty == false else { continue }
                let label = entries[0].categoryDisplayName
                for entry in entries {
                    let ctxSuffix = entry.context.map { "（\($0)）" } ?? ""
                    let timePrefix = memoryTimePrefix(for: entry, now: context.currentDate)
                    memoryLines.append("[\(label)] \(entry.key): \(timePrefix)\(entry.value)\(ctxSuffix)")
                }
            }
            // 捡漏：不在预设分类中的条目
            let knownCats = Set(categoryOrder)
            for entry in injectableMemories where knownCats.contains(entry.category) == false {
                let timePrefix = memoryTimePrefix(for: entry, now: context.currentDate)
                memoryLines.append("[备注] \(entry.key): \(timePrefix)\(entry.value)")
            }
            memoryLines.append("---")
            sections.append(memoryLines.joined(separator: "\n"))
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

    private func injectableMemories(from memories: [AIMemoryEntry], now: Date) -> [AIMemoryEntry] {
        let longLivedCategories = Set(["pr", "health", "goal", "preference"])
        let shortLivedCategories = Set(["lifestyle", "note"])
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: now) ?? now

        return memories
            .filter { memory in
                if longLivedCategories.contains(memory.category) {
                    return true
                }
                if shortLivedCategories.contains(memory.category) || memory.category.isEmpty {
                    return memory.updatedAt >= cutoff
                }
                return memory.updatedAt >= cutoff
            }
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(20)
            .map { $0 }
    }

    private func memoryTimePrefix(for memory: AIMemoryEntry, now: Date) -> String {
        guard memory.category == "lifestyle" || memory.category == "note" else {
            return ""
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = Calendar.current.isDate(memory.updatedAt, equalTo: now, toGranularity: .year)
            ? "M月d日"
            : "yyyy年M月d日"
        return "（\(formatter.string(from: memory.updatedAt))提到）"
    }
}
