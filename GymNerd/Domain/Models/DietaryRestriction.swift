// GymNerd · Domain · 饮食限制枚举
import Foundation

enum DietaryRestriction: String, Codable, CaseIterable {
    case vegetarian
    case vegan
    case halal
    case lactoseFree
    case glutenFree
    case nutFree
    case lowSugar
    case lowSodium
    case seafoodFree
    case other
}
