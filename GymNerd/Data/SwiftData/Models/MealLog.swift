// GymNerd · Data · 饮食记录模型
import Foundation
import SwiftData

@Model
final class MealLog {
    var date: Date
    var mealType: MealType
    var mealDescription: String
    var imageData: Data?
    var parsedFoodsData: Data
    var totalCalories: Double?
    var proteinG: Double?
    var carbsG: Double?
    var fatG: Double?
    var aiAnalysisRaw: String
    var source: DataSource

    var parsedFoods: [FoodItem] {
        get { ModelValueCoder.decode([FoodItem].self, from: parsedFoodsData, fallback: []) }
        set { parsedFoodsData = ModelValueCoder.encode(newValue) }
    }

    init(
        date: Date = .now,
        mealType: MealType = .breakfast,
        mealDescription: String = "",
        imageData: Data? = nil,
        parsedFoods: [FoodItem] = [],
        totalCalories: Double? = nil,
        proteinG: Double? = nil,
        carbsG: Double? = nil,
        fatG: Double? = nil,
        aiAnalysisRaw: String = "",
        source: DataSource = .manual
    ) {
        self.date = date
        self.mealType = mealType
        self.mealDescription = mealDescription
        self.imageData = imageData
        self.parsedFoodsData = ModelValueCoder.encode(parsedFoods)
        self.totalCalories = totalCalories
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
        self.aiAnalysisRaw = aiAnalysisRaw
        self.source = source
    }
}
