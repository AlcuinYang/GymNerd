import Foundation
import SwiftData
import Testing
@testable import GymNerd

struct ExportManagerTests {
    @Test("JSON 导出包含所有顶层字段")
    func exportJSONContainsTopLevelFields() throws {
        let (container, context) = try makeContext()
        _ = container
        context.insert(
            MealLog(
                mealType: .lunch,
                mealDescription: "鸡胸肉沙拉",
                totalCalories: 520,
                proteinG: 42,
                carbsG: 35,
                fatG: 18
            )
        )
        try context.save()

        let data = try ExportManager().exportAllJSON(context: context)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(object["exportedAt"] != nil)
        #expect(object["userProfile"] != nil || object["userProfile"] is NSNull)
        #expect(object["mealLogs"] != nil)
        #expect(object["workoutLogs"] != nil)
    }

    @Test("饮食 CSV 第一行是正确的表头")
    func mealCSVHeaderMatches() throws {
        let (_, context) = try makeContext()
        let data = try ExportManager().exportMealLogsCSV(context: context)
        let firstLine = try #require(String(data: data, encoding: .utf8)?.split(separator: "\n").first.map(String.init))
        #expect(firstLine == "date,mealType,description,calories,protein(g),carbs(g),fat(g)")
    }

    @Test("饮食 CSV 行数等于 MealLog 数量加1（表头）")
    func mealCSVLineCountMatchesLogs() throws {
        let (_, context) = try makeContext()
        for index in 0..<3 {
            context.insert(
                MealLog(
                    mealType: .lunch,
                    mealDescription: "Meal \(index)",
                    totalCalories: Double(400 + index)
                )
            )
        }
        try context.save()

        let data = try ExportManager().exportMealLogsCSV(context: context)
        let lines = try #require(String(data: data, encoding: .utf8)?.split(separator: "\n"))
        #expect(lines.count == 4)
    }

    @Test("空数据库导出 JSON 不崩溃")
    func emptyDatabaseJSONExportDoesNotCrash() throws {
        let (_, context) = try makeContext()
        let data = try ExportManager().exportAllJSON(context: context)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let mealLogs = try #require(object["mealLogs"] as? [Any])
        #expect(mealLogs.isEmpty)
    }

    private func makeContext() throws -> (ModelContainer, ModelContext) {
        let configuration = ModelConfiguration(schema: gymNerdSchema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: gymNerdSchema, configurations: configuration)
        return (container, ModelContext(container))
    }
}
