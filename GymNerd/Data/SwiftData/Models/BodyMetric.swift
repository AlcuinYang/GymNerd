// GymNerd · Data · 身体指标模型
import Foundation
import SwiftData

@Model
final class BodyMetric {
    var date: Date
    var weightKg: Double?
    var bodyFatPercent: Double?
    var muscleMassKg: Double?
    var bmi: Double?
    var source: DataSource
    var waistCm: Double?
    var hipCm: Double?
    var chestCm: Double?
    var armCm: Double?
    var thighCm: Double?

    init(
        date: Date = .now,
        weightKg: Double? = nil,
        bodyFatPercent: Double? = nil,
        muscleMassKg: Double? = nil,
        bmi: Double? = nil,
        source: DataSource = .manual,
        waistCm: Double? = nil,
        hipCm: Double? = nil,
        chestCm: Double? = nil,
        armCm: Double? = nil,
        thighCm: Double? = nil
    ) {
        self.date = date
        self.weightKg = weightKg
        self.bodyFatPercent = bodyFatPercent
        self.muscleMassKg = muscleMassKg
        self.bmi = bmi
        self.source = source
        self.waistCm = waistCm
        self.hipCm = hipCm
        self.chestCm = chestCm
        self.armCm = armCm
        self.thighCm = thighCm
    }
}
