// GymNerd · Data · 计划容器模型
import Foundation
import SwiftData

@Model
final class Plan {
    var id: UUID
    var type: PlanType
    var title: String
    var generatedAt: Date
    var validFrom: Date
    var validUntil: Date?
    var isActive: Bool
    var aiModel: String
    var baseProfileSnapshot: Data
    @Relationship(deleteRule: .cascade) var mealCards: [MealCard]
    @Relationship(deleteRule: .cascade) var workoutCards: [WorkoutCard]

    init(
        id: UUID = UUID(),
        type: PlanType = .combined,
        title: String = "",
        generatedAt: Date = .now,
        validFrom: Date = .now,
        validUntil: Date? = nil,
        isActive: Bool = false,
        aiModel: String = "",
        baseProfileSnapshot: Data = Data(),
        mealCards: [MealCard] = [],
        workoutCards: [WorkoutCard] = []
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.generatedAt = generatedAt
        self.validFrom = validFrom
        self.validUntil = validUntil
        self.isActive = isActive
        self.aiModel = aiModel
        self.baseProfileSnapshot = baseProfileSnapshot
        self.mealCards = mealCards
        self.workoutCards = workoutCards
    }
}
