// GymNerd · Domain · 心率区间拆解
import Foundation

struct HRZoneBreakdown {
    let zone1Minutes: Double
    let zone2Minutes: Double
    let zone3Minutes: Double
    let zone4Minutes: Double
    let peakMinutes: Double

    var totalMinutes: Double {
        zone1Minutes + zone2Minutes + zone3Minutes + zone4Minutes + peakMinutes
    }

    static func calculate(from samples: [(date: Date, bpm: Double)], maxHR: Double) -> HRZoneBreakdown {
        guard samples.count > 1, maxHR > 0 else {
            return HRZoneBreakdown(zone1Minutes: 0, zone2Minutes: 0, zone3Minutes: 0, zone4Minutes: 0, peakMinutes: 0)
        }

        var zone1 = 0.0
        var zone2 = 0.0
        var zone3 = 0.0
        var zone4 = 0.0
        var peak = 0.0

        for index in 0..<(samples.count - 1) {
            let current = samples[index]
            let next = samples[index + 1]
            let minutes = max(0, next.date.timeIntervalSince(current.date) / 60)
            let ratio = current.bpm / maxHR

            switch ratio {
            case ..<0.6:
                zone1 += minutes
            case ..<0.7:
                zone2 += minutes
            case ..<0.8:
                zone3 += minutes
            case ..<0.9:
                zone4 += minutes
            default:
                peak += minutes
            }
        }

        return HRZoneBreakdown(
            zone1Minutes: zone1,
            zone2Minutes: zone2,
            zone3Minutes: zone3,
            zone4Minutes: zone4,
            peakMinutes: peak
        )
    }
}
