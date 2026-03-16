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
    var onboardingCompleted: Bool
    var onboardingPhase: OnboardingPhase
    var dailyWaterGoalMl: Int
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

    var availableEquipment: [Equipment] {
        get { ModelValueCoder.decode([Equipment].self, from: availableEquipmentData, fallback: []) }
        set { availableEquipmentData = ModelValueCoder.encode(newValue) }
    }

    init(
        nickname: String = "",
        birthDate: Date = .now,
        gender: Gender = .other,
        heightCm: Double = 0,
        occupation: OccupationType = .other,
        occupationDetail: String = "",
        activityLevel: ActivityLevel = .sedentary,
        sleepHoursPerDay: Double = 8,
        primaryGoal: Goal = .maintain,
        targetWeightKg: Double? = nil,
        targetBodyFatPercent: Double? = nil,
        targetDate: Date? = nil,
        dietaryRestrictions: [DietaryRestriction] = [],
        cuisinePreferences: [String] = [],
        cookingAbility: CookingAbility = .basic,
        dailyBudget: Double? = nil,
        trainingExperience: TrainingLevel = .beginner,
        availableEquipment: [Equipment] = [],
        trainingDaysPerWeek: Int = 3,
        sessionDurationMin: Int = 60,
        injuriesOrLimitations: String = "",
        onboardingCompleted: Bool = false,
        onboardingPhase: OnboardingPhase = .phase0,
        dailyWaterGoalMl: Int = 2000,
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
        self.availableEquipmentData = ModelValueCoder.encode(availableEquipment)
        self.trainingDaysPerWeek = trainingDaysPerWeek
        self.sessionDurationMin = sessionDurationMin
        self.injuriesOrLimitations = injuriesOrLimitations
        self.onboardingCompleted = onboardingCompleted
        self.onboardingPhase = onboardingPhase
        self.dailyWaterGoalMl = dailyWaterGoalMl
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
}
