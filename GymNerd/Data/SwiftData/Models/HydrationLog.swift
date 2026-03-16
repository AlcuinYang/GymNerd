// GymNerd · Data · 饮水记录模型
import Foundation
import SwiftData

@Model
final class HydrationLog {
    var date: Date
    var amountMl: Int
    var source: DataSource

    init(
        date: Date = .now,
        amountMl: Int = 0,
        source: DataSource = .manual
    ) {
        self.date = date
        self.amountMl = amountMl
        self.source = source
    }
}
