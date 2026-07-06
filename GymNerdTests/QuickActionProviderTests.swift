import Foundation
import SwiftData
import Testing
@testable import GymNerd

struct QuickActionProviderTests {
    @Test("早上8点返回记录早餐和记录体重 Chip")
    func morningActions() throws {
        let context = try makeAgentContext(hour: 8)
        let actions = QuickActionProvider().actions(context: context, currentHour: 8)
        #expect(actions.map(\.label).contains("记录早餐"))
        #expect(actions.map(\.label).contains("记录体重"))
    }

    @Test("下午6点返回记录晚餐和记录训练 Chip")
    func eveningActions() throws {
        let context = try makeAgentContext(hour: 18)
        let actions = QuickActionProvider().actions(context: context, currentHour: 18)
        #expect(actions.map(\.label).contains("记录晚餐"))
        #expect(actions.map(\.label).contains("记录训练"))
    }

    @Test("任何时间都包含兜底 Chip")
    func fallbackActions() throws {
        let context = try makeAgentContext(hour: 3)
        let actions = QuickActionProvider().actions(context: context, currentHour: 3)
        #expect(actions.map(\.label).contains("今日进度"))
    }

    @Test("返回数量不超过6个")
    func actionLimit() throws {
        let context = try makeAgentContext(hour: 18)
        let actions = QuickActionProvider().actions(context: context, currentHour: 18)
        #expect(actions.count <= 6)
    }

    private func makeAgentContext(hour: Int) throws -> AgentContext {
        let configuration = ModelConfiguration(schema: gymNerdSchema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: gymNerdSchema, configurations: configuration)
        let modelContext = ModelContext(container)
        let now = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return AgentContext(
            modelContext: modelContext,
            userProfile: UserProfile(),
            todaySummary: TodaySummary(totalCalories: 0, caloriesTarget: 1800, proteinG: 0, workoutCompleted: false, waterMl: 0, waterTargetMl: 2000),
            activePlan: nil,
            currentDate: now,
            pendingNudges: [],
            profileGaps: [],
            memories: []
        )
    }
}
