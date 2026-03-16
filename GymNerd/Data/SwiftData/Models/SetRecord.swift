// GymNerd · Data · 单组训练记录值类型
import Foundation

struct SetRecord: Codable, Hashable {
    var reps: Int?
    var weightKg: Double?
    var durationSec: Int?
    var distanceKm: Double?
}
