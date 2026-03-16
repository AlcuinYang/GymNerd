// GymNerd · Domain · 用户画像字段定义
import Foundation

enum ProfileField: String, CaseIterable, Hashable {
    case nickname
    case heightCm
    case birthDate
    case gender
    case primaryGoal
    case activityLevel
    case availableEquipment
    case trainingDaysPerWeek
    case sessionDurationMin
    case injuriesOrLimitations

    var displayName: String {
        switch self {
        case .nickname: "昵称"
        case .heightCm: "身高"
        case .birthDate: "生日"
        case .gender: "性别"
        case .primaryGoal: "目标"
        case .activityLevel: "活动水平"
        case .availableEquipment: "训练器材"
        case .trainingDaysPerWeek: "每周训练天数"
        case .sessionDurationMin: "单次时长"
        case .injuriesOrLimitations: "伤病限制"
        }
    }
}
