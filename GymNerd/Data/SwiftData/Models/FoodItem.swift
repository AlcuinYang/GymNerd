// GymNerd · Data · 饮食识别结果值类型
import Foundation

struct FoodItem: Codable, Hashable {
    var name: String
    var quantity: String
    var calories: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?
}
