import Foundation
import SwiftData

extension Weekday {
    init(date: Date) {
        let weekday = Calendar.current.component(.weekday, from: date)
        switch weekday {
        case 1: self = .sunday
        case 2: self = .monday
        case 3: self = .tuesday
        case 4: self = .wednesday
        case 5: self = .thursday
        case 6: self = .friday
        default: self = .saturday
        }
    }

    var chineseLabel: String {
        switch self {
        case .monday: "周一"
        case .tuesday: "周二"
        case .wednesday: "周三"
        case .thursday: "周四"
        case .friday: "周五"
        case .saturday: "周六"
        case .sunday: "周日"
        }
    }

    var shortLabel: String {
        switch self {
        case .monday: "Mon"
        case .tuesday: "Tue"
        case .wednesday: "Wed"
        case .thursday: "Thu"
        case .friday: "Fri"
        case .saturday: "Sat"
        case .sunday: "Sun"
        }
    }
}

extension MealType {
    var displayName: String {
        switch self {
        case .breakfast: "早餐"
        case .lunch: "午餐"
        case .dinner: "晚餐"
        case .snack: "加餐"
        }
    }
}

extension WorkoutType {
    var displayName: String {
        switch self {
        case .strength: "力量"
        case .cardio: "有氧"
        case .flexibility: "灵活性"
        case .sport: "专项"
        case .rest: "休息"
        }
    }
}

extension DataSource {
    var displayName: String {
        switch self {
        case .manual: "手动"
        case .healthKit: "HealthKit"
        case .photo: "照片"
        case .chat: "对话"
        case .reminder: "提醒"
        case .import: "导入"
        }
    }
}

extension Calendar {
    func startOfWeek(for date: Date) -> Date? {
        dateInterval(of: .weekOfYear, for: date)?.start
    }
}

extension ModelContext {
    func fetchActivePlan() -> Plan? {
        let descriptor = FetchDescriptor<Plan>(sortBy: [SortDescriptor(\.generatedAt, order: .reverse)])
        let plans = try? fetch(descriptor)
        return plans?.first(where: \.isActive)
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        guard indices.contains(index) else { return nil }
        return self[index]
    }
}
