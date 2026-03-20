// GymNerd · Domain · HealthKit 服务骨架
import Foundation
import SwiftData
#if canImport(HealthKit)
import HealthKit
#endif

struct LastNightVitals {
    var sleepHours: Double?
    var sleepHeartRateBpm: Double?
    var wristTempOffset: Double?   // appleSleepingWristTemperature 偏差值（°C）
}

struct HealthSyncSnapshot {
    var birthDate: Date?
    var gender: Gender?
    var heightCm: Double?
    var weightKg: Double?
    var bodyFatPercent: Double?
    var averageSleepHours7d: Double?
    var restingHeartRateBpm: Double?
    var averageSteps7d: Double?
    var averageActiveCalories7d: Double?
    var recentWorkouts: [WorkoutLog]

    var syncedItemCount: Int {
        [
            birthDate != nil,
            gender != nil,
            heightCm != nil,
            weightKg != nil,
            bodyFatPercent != nil,
            averageSleepHours7d != nil,
            restingHeartRateBpm != nil,
            averageSteps7d != nil,
            averageActiveCalories7d != nil,
            recentWorkouts.isEmpty == false
        ]
        .filter { $0 }
        .count
    }
}

final class HealthKitService {
#if canImport(HealthKit)
    private let healthStore = HKHealthStore()
#endif

    var isAvailable: Bool {
#if canImport(HealthKit)
        HKHealthStore.isHealthDataAvailable()
#else
        false
#endif
    }

    func requestAuthorization() async throws {
#if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else { return }

        let readTypes = Set([
            HKObjectType.quantityType(forIdentifier: .height),
            HKObjectType.quantityType(forIdentifier: .bodyMass),
            HKObjectType.quantityType(forIdentifier: .bodyFatPercentage),
            HKObjectType.quantityType(forIdentifier: .stepCount),
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
            HKObjectType.quantityType(forIdentifier: .restingHeartRate),
            HKObjectType.quantityType(forIdentifier: .heartRate),
            HKObjectType.quantityType(forIdentifier: .appleSleepingWristTemperature),
            HKObjectType.quantityType(forIdentifier: .respiratoryRate),
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
            HKObjectType.workoutType()
        ].compactMap { $0 })

        let shareTypes = Set([
            HKObjectType.quantityType(forIdentifier: .bodyMass),
            HKObjectType.quantityType(forIdentifier: .dietaryEnergyConsumed),
            HKObjectType.quantityType(forIdentifier: .dietaryWater)
        ].compactMap { $0 })

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            healthStore.requestAuthorization(toShare: shareTypes, read: readTypes) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: LLMError.invalidResponse("HealthKit 授权失败"))
                }
            }
        }
#endif
    }

    func fetchSyncSnapshot() async throws -> HealthSyncSnapshot {
#if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else {
            throw LLMError.invalidResponse("当前设备不支持 Apple 健康")
        }

        async let birthDate = fetchBirthDate()
        async let gender = fetchBiologicalSex()
        async let heightCm = fetchLatestQuantity(identifier: .height, unit: .meterUnit(with: .centi))
        async let weightKg = fetchLatestQuantity(identifier: .bodyMass, unit: .gramUnit(with: .kilo))
        async let bodyFat = fetchLatestQuantity(identifier: .bodyFatPercentage, unit: .percent())
        async let averageSleep = fetchAverageSleepHours(days: 7)
        async let restingHeartRate = fetchLatestQuantity(identifier: .restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute()))
        async let averageSteps = fetchAverageDailySum(identifier: .stepCount, days: 7, unit: .count())
        async let averageActiveCalories = fetchAverageDailySum(identifier: .activeEnergyBurned, days: 7, unit: .kilocalorie())
        async let workouts = fetchRecentWorkouts(days: 14)

        return try await HealthSyncSnapshot(
            birthDate: birthDate,
            gender: gender,
            heightCm: heightCm,
            weightKg: weightKg,
            bodyFatPercent: bodyFat.map { $0 * 100 },
            averageSleepHours7d: averageSleep,
            restingHeartRateBpm: restingHeartRate,
            averageSteps7d: averageSteps,
            averageActiveCalories7d: averageActiveCalories,
            recentWorkouts: workouts
        )
#else
        throw LLMError.invalidResponse("当前设备不支持 Apple 健康")
#endif
    }

    func fetchRecentWeights(days: Int) async throws -> [BodyMetric] {
#if canImport(HealthKit)
        guard let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return [] }
        let samples = try await fetchQuantitySamples(type: type, days: days)
        return samples.map {
            BodyMetric(
                date: $0.startDate,
                weightKg: $0.quantity.doubleValue(for: .gramUnit(with: .kilo)),
                source: .healthKit
            )
        }
#else
        return []
#endif
    }

    func fetchRecentWorkouts(days: Int) async throws -> [WorkoutLog] {
#if canImport(HealthKit)
        try await fetchRecentHKWorkouts(days: days).map(workoutLog(from:))
#else
        return []
#endif
    }

#if canImport(HealthKit)
    func fetchRecentHKWorkouts(days: Int) async throws -> [HKWorkout] {
        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .now
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: .now)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKWorkout], Error>) in
            let query = HKSampleQuery(
                sampleType: .workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                continuation.resume(returning: (samples as? [HKWorkout]) ?? [])
            }

            healthStore.execute(query)
        }
    }

    func fetchHeartRateSamples(during workout: HKWorkout) async throws -> [(date: Date, bpm: Double)] {
        guard let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return [] }
        let predicate = HKQuery.predicateForSamples(
            withStart: workout.startDate,
            end: workout.endDate,
            options: .strictStartDate
        )
        let samples: [HKQuantitySample] = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKQuantitySample], Error>) in
            let query = HKSampleQuery(
                sampleType: hrType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: (samples as? [HKQuantitySample]) ?? [])
            }
            healthStore.execute(query)
        }

        return samples.map {
            (
                date: $0.startDate,
                bpm: $0.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            )
        }
    }

    func fetchWorkoutMilestone(type: HKWorkoutActivityType, workout: HKWorkout) async throws -> (monthCount: Int, yearCount: Int) {
        let calendar = Calendar.current
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: workout.endDate)) ?? workout.startDate
        let yearStart = calendar.date(from: calendar.dateComponents([.year], from: workout.endDate)) ?? workout.startDate

        async let monthCount = fetchWorkoutCount(type: type, start: monthStart, end: workout.endDate)
        async let yearCount = fetchWorkoutCount(type: type, start: yearStart, end: workout.endDate)
        return try await (monthCount, yearCount)
    }
#endif

    func fetchSleepHours(for date: Date) async throws -> Double? {
#if canImport(HealthKit)
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        let samples = try await fetchCategorySamples(type: type, on: date)
        let seconds = samples.reduce(0.0) { partial, sample in
            partial + sample.endDate.timeIntervalSince(sample.startDate)
        }
        return seconds == 0 ? nil : seconds / 3600
#else
        return nil
#endif
    }

    func fetchStepCount(for date: Date) async throws -> Double? {
#if canImport(HealthKit)
        return try await fetchStatisticsSum(identifier: .stepCount, date: date)
#else
        return nil
#endif
    }

    func fetchActiveCalories(for date: Date) async throws -> Double? {
#if canImport(HealthKit)
        return try await fetchStatisticsSum(identifier: .activeEnergyBurned, date: date, unit: .kilocalorie())
#else
        return nil
#endif
    }

    /// 今日步数（从今天 00:00 到现在的累计）
    func fetchTodayStepCount() async -> Int? {
#if canImport(HealthKit)
        guard let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date())
        let result = try? await fetchSum(type: type, predicate: predicate, unit: .count())
        return result.map { Int($0) }
#else
        return nil
#endif
    }

    /// 今日主动消耗热量（kcal）
    func fetchTodayActiveCalories() async -> Double? {
#if canImport(HealthKit)
        guard let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date())
        return try? await fetchSum(type: type, predicate: predicate, unit: .kilocalorie())
#else
        return nil
#endif
    }

    func writeWeight(_ kg: Double, date: Date) async throws {
#if canImport(HealthKit)
        guard let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return }
        let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg), start: date, end: date)
        try await save(sample: sample)
#endif
    }

    func writeDietaryCalories(_ kcal: Double, date: Date) async throws {
#if canImport(HealthKit)
        guard let type = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed) else { return }
        let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal), start: date, end: date)
        try await save(sample: sample)
#endif
    }

    func writeDietaryWater(_ ml: Double, date: Date) async throws {
#if canImport(HealthKit)
        guard let type = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else { return }
        let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: ml), start: date, end: date)
        try await save(sample: sample)
#endif
    }

    func writeWorkoutSession(
        workoutType: WorkoutType,
        durationMin: Int,
        caloriesBurned: Double?,
        date: Date
    ) async throws {
#if canImport(HealthKit)
        let startDate = Calendar.current.date(byAdding: .minute, value: -max(0, durationMin), to: date) ?? date
        let endDate = date
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = hkWorkoutType(for: workoutType)

        let builder = HKWorkoutBuilder(healthStore: healthStore, configuration: configuration, device: .local())

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.beginCollection(withStart: startDate) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: LLMError.invalidResponse("无法开始训练采集"))
                }
            }
        }

        if let caloriesBurned,
           let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            let energySample = HKQuantitySample(
                type: energyType,
                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: caloriesBurned),
                start: startDate,
                end: endDate
            )
            try await addSamples([energySample], to: builder)
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.endCollection(withEnd: endDate) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: LLMError.invalidResponse("无法结束训练采集"))
                }
            }
        }

        _ = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<HKWorkout, Error>) in
            builder.finishWorkout { workout, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let workout {
                    continuation.resume(returning: workout)
                } else {
                    continuation.resume(throwing: LLMError.invalidResponse("训练写入失败"))
                }
            }
        }
#endif
    }

    /// 获取昨晚生命体征，容错：任何字段缺失时返回 nil，不抛错
    func fetchLastNightVitals() async -> LastNightVitals {
#if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else { return LastNightVitals() }

        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: .now)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart),
              let sleepWindowStart = calendar.date(byAdding: .hour, value: 20, to: yesterday),
              let sleepWindowEnd = calendar.date(byAdding: .hour, value: 10, to: todayStart) else {
            return LastNightVitals()
        }

        async let sleepHours = (try? fetchSleepHours(for: yesterday)) ?? nil
        async let sleepHR = (try? fetchAverageHeartRate(from: sleepWindowStart, to: sleepWindowEnd)) ?? nil
        async let wristTemp = (try? fetchLatestQuantitySince(identifier: .appleSleepingWristTemperature, since: sleepWindowStart, unit: .degreeCelsius())) ?? nil

        return await LastNightVitals(
            sleepHours: sleepHours,
            sleepHeartRateBpm: sleepHR,
            wristTempOffset: wristTemp
        )
#else
        return LastNightVitals()
#endif
    }

    func startWorkoutObserver(onWorkoutEnd: @escaping () -> Void) {
#if canImport(HealthKit)
        let type = HKObjectType.workoutType()
        let query = HKObserverQuery(sampleType: type, predicate: nil) { _, _, error in
            guard error == nil else { return }
            DispatchQueue.main.async {
                onWorkoutEnd()
            }
        }
        healthStore.execute(query)
#endif
    }
}

#if canImport(HealthKit)
private extension HealthKitService {
    func fetchWorkoutCount(type: HKWorkoutActivityType, start: Date, end: Date) async throws -> Int {
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: start, end: end),
            HKQuery.predicateForWorkouts(with: type)
        ])

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int, Error>) in
            let query = HKSampleQuery(
                sampleType: .workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                continuation.resume(returning: (samples as? [HKWorkout])?.count ?? 0)
            }
            healthStore.execute(query)
        }
    }

    func fetchAverageHeartRate(from start: Date, to end: Date) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Double?, Error>) in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .discreteAverage
            ) { _, statistics, error in
                if let error { continuation.resume(throwing: error); return }
                let unit = HKUnit.count().unitDivided(by: .minute())
                continuation.resume(returning: statistics?.averageQuantity()?.doubleValue(for: unit))
            }
            healthStore.execute(query)
        }
    }

    func fetchLatestQuantitySince(identifier: HKQuantityTypeIdentifier, since: Date, unit: HKUnit) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: since, end: .now)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Double?, Error>) in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: 1,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, samples, error in
                if let error { continuation.resume(throwing: error); return }
                let sample = (samples as? [HKQuantitySample])?.first
                continuation.resume(returning: sample?.quantity.doubleValue(for: unit))
            }
            healthStore.execute(query)
        }
    }

    func fetchBirthDate() async throws -> Date? {
        do {
            let components = try healthStore.dateOfBirthComponents()
            return Calendar.current.date(from: components)
        } catch {
            return nil
        }
    }

    func fetchBiologicalSex() async throws -> Gender? {
        do {
            switch try healthStore.biologicalSex().biologicalSex {
            case .male: return .male
            case .female: return .female
            default: return .other
            }
        } catch {
            return nil
        }
    }

    func save(sample: HKSample) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            healthStore.save(sample) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: LLMError.invalidResponse("HealthKit 写入失败"))
                }
            }
        }
    }

    func addSamples(_ samples: [HKSample], to builder: HKWorkoutBuilder) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.add(samples) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: LLMError.invalidResponse("训练样本写入失败"))
                }
            }
        }
    }

    func fetchQuantitySamples(type: HKQuantityType, days: Int) async throws -> [HKQuantitySample] {
        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .now
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: .now)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKQuantitySample], Error>) in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [
                NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            ]) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                continuation.resume(returning: (samples as? [HKQuantitySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    func fetchLatestQuantity(identifier: HKQuantityTypeIdentifier, unit: HKUnit) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Double?, Error>) in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: nil,
                limit: 1,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let sample = (samples as? [HKQuantitySample])?.first
                continuation.resume(returning: sample?.quantity.doubleValue(for: unit))
            }
            healthStore.execute(query)
        }
    }

    func fetchCategorySamples(type: HKCategoryType, on date: Date) async throws -> [HKCategorySample] {
        let start = Calendar.current.startOfDay(for: date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKCategorySample], Error>) in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                continuation.resume(returning: (samples as? [HKCategorySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    func fetchCategorySamples(type: HKCategoryType, days: Int) async throws -> [HKCategorySample] {
        let start = Calendar.current.date(byAdding: .day, value: -days + 1, to: Calendar.current.startOfDay(for: .now)) ?? .now
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKCategorySample], Error>) in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                continuation.resume(returning: (samples as? [HKCategorySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    func fetchStatisticsSum(
        identifier: HKQuantityTypeIdentifier,
        date: Date,
        unit: HKUnit = .count()
    ) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let start = Calendar.current.startOfDay(for: date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)

        return try await fetchSum(type: type, predicate: predicate, unit: unit)
    }

    func fetchSum(type: HKQuantityType, predicate: NSPredicate, unit: HKUnit) async throws -> Double? {
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Double?, Error>) in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: statistics?.sumQuantity()?.doubleValue(for: unit))
            }
            healthStore.execute(query)
        }
    }

    func fetchAverageSleepHours(days: Int) async throws -> Double? {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        let samples = try await fetchCategorySamples(type: type, days: days)
        let validValues: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue,
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
        ]
        let durations = samples
            .filter { validValues.contains($0.value) }
            .reduce(into: [Date: TimeInterval]()) { partial, sample in
                let day = Calendar.current.startOfDay(for: sample.endDate)
                partial[day, default: 0] += sample.endDate.timeIntervalSince(sample.startDate)
            }

        guard durations.isEmpty == false else { return nil }
        let total = durations.values.reduce(0, +) / 3600
        return total / Double(durations.count)
    }

    func fetchAverageDailySum(
        identifier: HKQuantityTypeIdentifier,
        days: Int,
        unit: HKUnit
    ) async throws -> Double? {
        guard days > 0 else { return nil }
        let calendar = Calendar.current
        var collected: [Double] = []

        for offset in 0..<days {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: .now),
                  let value = try await fetchStatisticsSum(identifier: identifier, date: date, unit: unit) else {
                continue
            }
            collected.append(value)
        }

        guard collected.isEmpty == false else { return nil }
        return collected.reduce(0, +) / Double(collected.count)
    }

    func workoutLog(from workout: HKWorkout) -> WorkoutLog {
        let workoutType: WorkoutType
        switch workout.workoutActivityType {
        case .running, .walking, .cycling:
            workoutType = .cardio
        case .yoga, .cooldown:
            workoutType = .flexibility
        default:
            workoutType = .strength
        }

        let calories = workout.totalEnergyBurned?.doubleValue(for: .kilocalorie())
        return WorkoutLog(
            date: workout.endDate,
            workoutType: workoutType,
            durationMin: Int(workout.duration / 60),
            notes: workout.workoutActivityType.name,
            source: .healthKit,
            caloriesBurned: calories
        )
    }

    func hkWorkoutType(for workoutType: WorkoutType) -> HKWorkoutActivityType {
        switch workoutType {
        case .cardio:
            .running
        case .flexibility:
            .yoga
        case .sport:
            .traditionalStrengthTraining
        case .rest:
            .cooldown
        case .strength:
            .traditionalStrengthTraining
        }
    }
}

private extension HKWorkoutActivityType {
    var name: String {
        switch self {
        case .running: "跑步"
        case .walking: "步行"
        case .cycling: "骑行"
        case .traditionalStrengthTraining: "力量训练"
        default: "训练"
        }
    }
}
#endif
