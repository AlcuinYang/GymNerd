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
            profileGaps: []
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
            profileGaps: []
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
            profileGaps: [.availableEquipment]
        )
        let text = ContextBuilder().buildSystemPromptInjection(context)
        #expect(text.contains("训练器材"))
    }
}
