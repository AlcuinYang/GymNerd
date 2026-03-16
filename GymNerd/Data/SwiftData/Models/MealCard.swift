// GymNerd · Data · 饮食计划卡片模型
import Foundation
import SwiftData

@Model
final class MealCard {
    var id: UUID
    var planId: UUID
    var weekday: Weekday
    var mealType: MealType
    var title: String
    var mealDescription: String
    var targetCalories: Double
    var targetProteinG: Double?
    var targetCarbsG: Double?
    var targetFatG: Double?
    var tagsData: Data
    var isCompleted: Bool
    var linkedMealLogId: UUID?
    var temporaryReplacementTitle: String
    var temporaryReplacementReason: String
    var temporaryReplacementDate: Date?
    var alternativesData: Data
    var sortOrder: Int

    var tags: [String] {
        get { ModelValueCoder.decode([String].self, from: tagsData, fallback: []) }
        set { tagsData = ModelValueCoder.encode(newValue) }
    }

    var alternatives: [CardAlternative] {
        get { ModelValueCoder.decode([CardAlternative].self, from: alternativesData, fallback: []) }
        set { alternativesData = ModelValueCoder.encode(newValue) }
    }

    init(
        id: UUID = UUID(),
        planId: UUID = UUID(),
        weekday: Weekday = .monday,
        mealType: MealType = .breakfast,
        title: String = "",
        mealDescription: String = "",
        targetCalories: Double = 0,
        targetProteinG: Double? = nil,
        targetCarbsG: Double? = nil,
        targetFatG: Double? = nil,
        tags: [String] = [],
        isCompleted: Bool = false,
        linkedMealLogId: UUID? = nil,
        temporaryReplacementTitle: String = "",
        temporaryReplacementReason: String = "",
        temporaryReplacementDate: Date? = nil,
        alternatives: [CardAlternative] = [],
        sortOrder: Int = 0
    ) {
        self.id = id
        self.planId = planId
        self.weekday = weekday
        self.mealType = mealType
        self.title = title
        self.mealDescription = mealDescription
        self.targetCalories = targetCalories
        self.targetProteinG = targetProteinG
        self.targetCarbsG = targetCarbsG
        self.targetFatG = targetFatG
        self.tagsData = ModelValueCoder.encode(tags)
        self.isCompleted = isCompleted
        self.linkedMealLogId = linkedMealLogId
        self.temporaryReplacementTitle = temporaryReplacementTitle
        self.temporaryReplacementReason = temporaryReplacementReason
        self.temporaryReplacementDate = temporaryReplacementDate
        self.alternativesData = ModelValueCoder.encode(alternatives)
        self.sortOrder = sortOrder
    }
}
