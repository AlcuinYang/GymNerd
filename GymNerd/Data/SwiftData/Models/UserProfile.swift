// GymNerd · Data · 用户画像模型
import Foundation
import SwiftData

@Model
final class UserProfile {
    var nickname: String
    var birthDate: Date
    var gender: Gender
    var heightCm: Double
    var occupation: OccupationType
    var occupationDetail: String
    var activityLevel: ActivityLevel
    var sleepHoursPerDay: Double
    var primaryGoal: Goal
    var targetWeightKg: Double?
    var targetBodyFatPercent: Double?
    var targetDate: Date?
    var dietaryRestrictionsData: Data
    var cuisinePreferencesData: Data
    var cookingAbility: CookingAbility
    var dailyBudget: Double?
    var trainingExperience: TrainingLevel
    var availableEquipmentData: Data
    var trainingDaysPerWeek: Int
    var sessionDurationMin: Int
    var injuriesOrLimitations: String
    var freeformNotes: String?
    var preferredTrainingDaysData: Data
    var onboardingCompleted: Bool
    var onboardingPhase: OnboardingPhase
    var dailyWaterGoalMl: Int
    var dailyStepGoal: Int
    var hydrationReminderEnabled: Bool
    var hydrationReminderIntervalMin: Int
    var hydrationReminderStartHour: Int
    var hydrationReminderEndHour: Int
    var healthKitConnected: Bool?
    var lastHealthSyncAt: Date?
    var averageSleepHours7d: Double?
    var restingHeartRateBpm: Double?
    var averageSteps7d: Double?
    var averageActiveCalories7d: Double?
    var workoutCount14d: Int?
    var createdAt: Date
    var updatedAt: Date

    var dietaryRestrictions: [DietaryRestriction] {
        get { ModelValueCoder.decode([DietaryRestriction].self, from: dietaryRestrictionsData, fallback: []) }
        set { dietaryRestrictionsData = ModelValueCoder.encode(newValue) }
    }

    var cuisinePreferences: [String] {
        get { ModelValueCoder.decode([String].self, from: cuisinePreferencesData, fallback: []) }
        set { cuisinePreferencesData = ModelValueCoder.encode(newValue) }
    }

    var preferredTrainingDays: [Weekday] {
        get { ModelValueCoder.decode([Weekday].self, from: preferredTrainingDaysData, fallback: []) }
        set { preferredTrainingDaysData = ModelValueCoder.encode(newValue) }
    }

    @Transient
    var availableEquipment: [Equipment] {
        get { equipmentPayload.availableEquipment }
        set {
            var payload = equipmentPayload
            payload.availableEquipment = newValue
            availableEquipmentData = encodeEquipmentPayload(payload)
        }
    }

    @Transient
    var trainingVenue: TrainingVenue {
        get { equipmentPayload.trainingVenue }
        set {
            var payload = equipmentPayload
            payload.trainingVenue = newValue
            availableEquipmentData = encodeEquipmentPayload(payload)
        }
    }

    init(
        nickname: String = "",
        birthDate: Date = .now,
        gender: Gender = .male,
        heightCm: Double = 0,
        occupation: OccupationType = .student,
        occupationDetail: String = "",
        activityLevel: ActivityLevel = .sedentary,
        sleepHoursPerDay: Double = 8,
        primaryGoal: Goal = .maintain,
        targetWeightKg: Double? = nil,
        targetBodyFatPercent: Double? = nil,
        targetDate: Date? = nil,
        dietaryRestrictions: [DietaryRestriction] = [.other],
        cuisinePreferences: [String] = [],
        cookingAbility: CookingAbility = .none,
        dailyBudget: Double? = nil,
        trainingExperience: TrainingLevel = .beginner,
        trainingVenue: TrainingVenue = .commercial,
        availableEquipment: [Equipment] = [],
        trainingDaysPerWeek: Int = 3,
        sessionDurationMin: Int = 60,
        preferredTrainingDays: [Weekday] = [],
        injuriesOrLimitations: String = "",
        onboardingCompleted: Bool = false,
        onboardingPhase: OnboardingPhase = .phase0,
        dailyWaterGoalMl: Int = 2000,
        dailyStepGoal: Int = 10_000,
        hydrationReminderEnabled: Bool = false,
        hydrationReminderIntervalMin: Int = 60,
        hydrationReminderStartHour: Int = 8,
        hydrationReminderEndHour: Int = 22,
        healthKitConnected: Bool? = nil,
        lastHealthSyncAt: Date? = nil,
        averageSleepHours7d: Double? = nil,
        restingHeartRateBpm: Double? = nil,
        averageSteps7d: Double? = nil,
        averageActiveCalories7d: Double? = nil,
        workoutCount14d: Int? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.nickname = nickname
        self.birthDate = birthDate
        self.gender = gender
        self.heightCm = heightCm
        self.occupation = occupation
        self.occupationDetail = occupationDetail
        self.activityLevel = activityLevel
        self.sleepHoursPerDay = sleepHoursPerDay
        self.primaryGoal = primaryGoal
        self.targetWeightKg = targetWeightKg
        self.targetBodyFatPercent = targetBodyFatPercent
        self.targetDate = targetDate
        self.dietaryRestrictionsData = ModelValueCoder.encode(dietaryRestrictions)
        self.cuisinePreferencesData = ModelValueCoder.encode(cuisinePreferences)
        self.cookingAbility = cookingAbility
        self.dailyBudget = dailyBudget
        self.trainingExperience = trainingExperience
        self.availableEquipmentData = Self.makeEquipmentPayloadData(
            trainingVenue: trainingVenue,
            availableEquipment: availableEquipment
        )
        self.trainingDaysPerWeek = trainingDaysPerWeek
        self.sessionDurationMin = sessionDurationMin
        self.preferredTrainingDaysData = ModelValueCoder.encode(preferredTrainingDays)
        self.injuriesOrLimitations = injuriesOrLimitations
        self.onboardingCompleted = onboardingCompleted
        self.onboardingPhase = onboardingPhase
        self.dailyWaterGoalMl = dailyWaterGoalMl
        self.dailyStepGoal = dailyStepGoal
        self.hydrationReminderEnabled = hydrationReminderEnabled
        self.hydrationReminderIntervalMin = hydrationReminderIntervalMin
        self.hydrationReminderStartHour = hydrationReminderStartHour
        self.hydrationReminderEndHour = hydrationReminderEndHour
        self.healthKitConnected = healthKitConnected
        self.lastHealthSyncAt = lastHealthSyncAt
        self.averageSleepHours7d = averageSleepHours7d
        self.restingHeartRateBpm = restingHeartRateBpm
        self.averageSteps7d = averageSteps7d
        self.averageActiveCalories7d = averageActiveCalories7d
        self.workoutCount14d = workoutCount14d
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    private var equipmentPayload: UserProfileEquipmentPayload {
        Self.decodeEquipmentPayload(from: availableEquipmentData)
    }

    private func encodeEquipmentPayload(_ payload: UserProfileEquipmentPayload) -> Data {
        Self.encodeEquipmentPayload(payload)
    }

    private static func makeEquipmentPayloadData(trainingVenue: TrainingVenue, availableEquipment: [Equipment]) -> Data {
        encodeEquipmentPayload(UserProfileEquipmentPayload(trainingVenue: trainingVenue, availableEquipment: availableEquipment))
    }

    private static func encodeEquipmentPayload(_ payload: UserProfileEquipmentPayload) -> Data {
        ModelValueCoder.encode(payload)
    }

    private static func decodeEquipmentPayload(from data: Data) -> UserProfileEquipmentPayload {
        guard data.isEmpty == false else {
            return UserProfileEquipmentPayload(trainingVenue: .bodyweight, availableEquipment: [])
        }

        if let payload = try? JSONDecoder().decode(UserProfileEquipmentPayload.self, from: data) {
            return payload
        }

        if let legacyRawValues = try? JSONDecoder().decode([String].self, from: data) {
            return legacyPayload(from: legacyRawValues)
        }

        if let legacyEquipment = try? JSONDecoder().decode([Equipment].self, from: data) {
            return UserProfileEquipmentPayload(trainingVenue: legacyEquipment.isEmpty ? .bodyweight : .homeGym, availableEquipment: legacyEquipment)
        }

        return UserProfileEquipmentPayload(trainingVenue: .bodyweight, availableEquipment: [])
    }

    private static func legacyPayload(from rawValues: [String]) -> UserProfileEquipmentPayload {
        var venue: TrainingVenue = .bodyweight
        var equipment: [Equipment] = []

        for rawValue in rawValues {
            switch rawValue {
            case "gym":
                venue = .commercial
            case "bodyweight":
                venue = .bodyweight
            case "dumbbells":
                equipment.append(.dumbbells)
            case "barbell":
                equipment.append(.barbell)
            case "resistanceBand":
                equipment.append(.resistanceBand)
            case "kettlebell":
                equipment.append(.kettlebell)
            case "machine":
                equipment.append(.machine)
            case "treadmill":
                equipment.append(.treadmill)
            default:
                break
            }
        }

        if venue == .bodyweight, equipment.isEmpty == false {
            venue = .homeGym
        }

        return UserProfileEquipmentPayload(
            trainingVenue: venue,
            availableEquipment: Array(Set(equipment)).sorted { $0.rawValue < $1.rawValue }
        )
    }
}

private struct UserProfileEquipmentPayload: Codable {
    var trainingVenue: TrainingVenue
    var availableEquipment: [Equipment]
}
