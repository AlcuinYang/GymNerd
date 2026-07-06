import Foundation
import SwiftData
import Testing
@testable import GymNerd

struct NudgeEngineTests {
    @Test("午餐时间后未记录午餐，触发 missedMeal 午餐 Nudge")
    func lunchMissedNudge() throws {
        let (_, context) = try makeContext()
        let agent = makeAgentContext(modelContext: context, waterMl: 1200, currentHour: 14)
        let result = NudgeEngine().evaluate(context: agent, currentHour: 14)
        #expect(result.contains { $0.type == .missedMeal(.lunch) })
    }

    @Test("午餐已记录，不触发 missedMeal 午餐 Nudge")
    func lunchLoggedNoMissedNudge() throws {
        let (_, context) = try makeContext()
        context.insert(MealLog(date: .now, mealType: .lunch, mealDescription: "午餐"))
        try context.save()
        let agent = makeAgentContext(modelContext: context, waterMl: 1200, currentHour: 14)
        let result = NudgeEngine().evaluate(context: agent, currentHour: 14)
        #expect(result.contains { $0.type == .missedMeal(.lunch) } == false)
    }

    @Test("下午3点饮水不足目标40%，触发 waterBehind Nudge")
    func waterBehindNudge() throws {
        let (_, context) = try makeContext()
        let agent = makeAgentContext(modelContext: context, waterMl: 600, waterTargetMl: 2000, currentHour: 15)
        let result = NudgeEngine().evaluate(context: agent, currentHour: 15)
        #expect(result.contains { $0.type == .waterBehind })
    }

    @Test("同时满足多个条件时，最多返回2条 Nudge")
    func nudgeLimit() throws {
        let (_, context) = try makeContext()
        context.insert(BodyMetric(date: Calendar.current.date(byAdding: .day, value: -4, to: .now)!, weightKg: 70))
        try context.save()
        let agent = makeAgentContext(modelContext: context, waterMl: 200, waterTargetMl: 2000, currentHour: 19, includePlan: true)
        let result = NudgeEngine().evaluate(context: agent, currentHour: 19)
        #expect(result.count <= 2)
    }

    private func makeContext() throws -> (ModelContainer, ModelContext) {
        let configuration = ModelConfiguration(schema: gymNerdSchema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: gymNerdSchema, configurations: configuration)
        return (container, ModelContext(container))
    }

    private func makeAgentContext(modelContext: ModelContext, waterMl: Int, waterTargetMl: Int = 2000, currentHour: Int, includePlan: Bool = false) -> AgentContext {
        let now = Calendar.current.date(bySettingHour: currentHour, minute: 0, second: 0, of: .now) ?? .now
        let plan = includePlan ? Plan(title: "test", isActive: true, mealCards: [], workoutCards: [WorkoutCard(weekday: Weekday(date: now), sessionTitle: "上肢", isRestDay: false)]) : nil
        return AgentContext(
            modelContext: modelContext,
            userProfile: UserProfile(dailyWaterGoalMl: waterTargetMl),
            todaySummary: TodaySummary(totalCalories: 0, caloriesTarget: 1800, proteinG: 0, workoutCompleted: false, waterMl: waterMl, waterTargetMl: waterTargetMl),
            activePlan: plan,
            currentDate: now,
            pendingNudges: [],
            profileGaps: [],
            memories: []
        )
    }
}
