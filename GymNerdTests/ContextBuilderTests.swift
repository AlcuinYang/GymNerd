import Foundation
import SwiftData
import Testing
@testable import GymNerd

struct ContextBuilderTests {
    @Test("注入文本包含今日热量数据")
    func injectionContainsCalories() throws {
        let configuration = ModelConfiguration(schema: gymNerdSchema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: gymNerdSchema, configurations: configuration)
        let modelContext = ModelContext(container)
        let context = AgentContext(
            modelContext: modelContext,
            userProfile: UserProfile(),
            todaySummary: TodaySummary(totalCalories: 1200, caloriesTarget: 1800, proteinG: 100, workoutCompleted: false, waterMl: 800, waterTargetMl: 2000),
            activePlan: nil,
            currentDate: .now,
            pendingNudges: [],
            profileGaps: [],
            memories: []
        )
        let text = ContextBuilder().buildSystemPromptInjection(context)
        #expect(text.contains("1200"))
        #expect(text.contains("1800"))
    }

    @Test("有 pendingNudges 时注入文本包含引导上下文")
    func injectionContainsNudges() throws {
        let configuration = ModelConfiguration(schema: gymNerdSchema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: gymNerdSchema, configurations: configuration)
        let modelContext = ModelContext(container)
        let context = AgentContext(
            modelContext: modelContext,
            userProfile: UserProfile(),
            todaySummary: TodaySummary(totalCalories: 1200, caloriesTarget: 1800, proteinG: 100, workoutCompleted: false, waterMl: 800, waterTargetMl: 2000),
            activePlan: nil,
            currentDate: .now,
            pendingNudges: [Nudge(type: .waterBehind, title: "饮水不足", subtitle: "", primaryActionLabel: "", primaryActionBehavior: .preFillMessage(""), dismissActionLabel: nil)],
            profileGaps: [],
            memories: []
        )
        let text = ContextBuilder().buildSystemPromptInjection(context)
        #expect(text.contains("用户刚刚触发的引导"))
    }

    @Test("有 profileGaps 时注入文本包含待补全字段")
    func injectionContainsGaps() throws {
        let configuration = ModelConfiguration(schema: gymNerdSchema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: gymNerdSchema, configurations: configuration)
        let modelContext = ModelContext(container)
        let context = AgentContext(
            modelContext: modelContext,
            userProfile: UserProfile(),
            todaySummary: TodaySummary(totalCalories: 1200, caloriesTarget: 1800, proteinG: 100, workoutCompleted: false, waterMl: 800, waterTargetMl: 2000),
            activePlan: nil,
            currentDate: .now,
            pendingNudges: [],
            profileGaps: [.availableEquipment],
            memories: []
        )
        let text = ContextBuilder().buildSystemPromptInjection(context)
        #expect(text.contains("训练器材"))
    }
}

struct GetRecentLogsToolTests {
    @Test("meal 类型返回记录明细和营养摘要")
    func mealLogsIncludeDetails() async throws {
        let fixture = try makeFixture(now: Date(timeIntervalSince1970: 1_710_864_000))
        fixture.context.insert(
            MealLog(
                date: fixture.daysAgo(1),
                mealType: .lunch,
                mealDescription: "鸡胸肉沙拉",
                totalCalories: 500,
                proteinG: 45
            )
        )
        fixture.context.insert(
            MealLog(
                date: fixture.daysAgo(2),
                mealType: .breakfast,
                mealDescription: "燕麦粥",
                totalCalories: 350,
                proteinG: 18
            )
        )
        try fixture.context.save()

        let result = try await GetRecentLogsTool().execute(
            arguments: ["type": "meal", "days": 7, "limit": 10],
            context: fixture.agentContext
        )

        #expect(result.content.contains("近7天饮食记录（共2条）："))
        #expect(result.content.contains("午餐：鸡胸肉沙拉，约500kcal，蛋白45g"))
        #expect(result.content.contains("早餐：燕麦粥，约350kcal，蛋白18g"))
    }

    @Test("workout 类型遵守 limit 并按时间倒序")
    func workoutLogsRespectLimit() async throws {
        let fixture = try makeFixture(now: Date(timeIntervalSince1970: 1_710_864_000))
        fixture.context.insert(
            WorkoutLog(date: fixture.daysAgo(1), workoutType: .strength, durationMin: 53, notes: "", caloriesBurned: 338)
        )
        fixture.context.insert(
            WorkoutLog(date: fixture.daysAgo(2), workoutType: .cardio, durationMin: 30, notes: "", caloriesBurned: nil)
        )
        fixture.context.insert(
            WorkoutLog(date: fixture.daysAgo(3), workoutType: .strength, durationMin: 77, notes: "", caloriesBurned: 476)
        )
        try fixture.context.save()

        let result = try await GetRecentLogsTool().execute(
            arguments: ["type": "workout", "days": 7, "limit": 2],
            context: fixture.agentContext
        )

        #expect(result.content.contains("近7天训练记录（共3条）："))
        #expect(result.content.contains("力量训练 53分钟，消耗338kcal"))
        #expect(result.content.contains("有氧 30分钟"))
        #expect(result.content.contains("力量训练 77分钟") == false)
    }

    @Test("all 类型返回分组摘要")
    func allLogsReturnGroupedSections() async throws {
        let fixture = try makeFixture(now: Date(timeIntervalSince1970: 1_710_864_000))
        fixture.context.insert(MealLog(date: fixture.daysAgo(1), mealType: .dinner, mealDescription: "牛肉饭", totalCalories: 680, proteinG: 32))
        fixture.context.insert(WorkoutLog(date: fixture.daysAgo(1), workoutType: .strength, durationMin: 45, notes: "", caloriesBurned: 260))
        fixture.context.insert(BodyMetric(date: fixture.daysAgo(1), weightKg: 72.5, bodyFatPercent: 18.2, bmi: 23.1))
        try fixture.context.save()

        let result = try await GetRecentLogsTool().execute(
            arguments: ["type": "all", "days": 7, "limit": 10],
            context: fixture.agentContext
        )

        #expect(result.content.contains("近7天饮食记录（共1条）："))
        #expect(result.content.contains("近7天训练记录（共1条）："))
        #expect(result.content.contains("近7天身体指标记录（共1条）："))
        #expect(result.content.contains("体重72.5kg"))
        #expect(result.content.contains("体脂18.2%"))
    }

    private func makeFixture(now: Date) throws -> (context: ModelContext, agentContext: AgentContext, daysAgo: (Int) -> Date) {
        let configuration = ModelConfiguration(schema: gymNerdSchema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: gymNerdSchema, configurations: configuration)
        let context = ModelContext(container)
        let calendar = Calendar(identifier: .gregorian)

        let agentContext = AgentContext(
            modelContext: context,
            userProfile: nil,
            todaySummary: TodaySummary(totalCalories: 0, caloriesTarget: 1800, proteinG: 0, workoutCompleted: false, waterMl: 0, waterTargetMl: 2000),
            activePlan: nil,
            currentDate: now,
            pendingNudges: [],
            profileGaps: [],
            memories: []
        )

        return (
            context,
            agentContext,
            { days in
                calendar.date(byAdding: .day, value: -days, to: now) ?? now
            }
        )
    }
}
