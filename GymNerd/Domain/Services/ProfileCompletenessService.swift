// GymNerd · Domain · 用户画像完整度服务
import Foundation

struct ProfileCompletenessService {
    func missingFields(profile: UserProfile?) -> [ProfileField] {
        guard let profile else {
            return [.heightCm, .birthDate, .gender, .primaryGoal, .activityLevel, .availableEquipment, .trainingDaysPerWeek]
        }

        var fields: [ProfileField] = []
        if profile.heightCm <= 0 { fields.append(.heightCm) }
        if Calendar.current.isDateInToday(profile.birthDate) { fields.append(.birthDate) }
        if profile.nickname.isEmpty { fields.append(.nickname) }
        if profile.trainingVenue == .homeGym, profile.availableEquipment.isEmpty { fields.append(.availableEquipment) }
        if profile.trainingDaysPerWeek <= 0 { fields.append(.trainingDaysPerWeek) }
        if profile.sessionDurationMin <= 0 { fields.append(.sessionDurationMin) }
        if profile.injuriesOrLimitations.isEmpty { fields.append(.injuriesOrLimitations) }
        return fields
    }

    func score(profile: UserProfile?) -> Int {
        let missing = Set(missingFields(profile: profile))
        let weighted: [(ProfileField, Int)] = [
            (.heightCm, 15), (.birthDate, 15), (.gender, 15), (.primaryGoal, 15),
            (.activityLevel, 6), (.availableEquipment, 6), (.trainingDaysPerWeek, 6),
            (.nickname, 2), (.sessionDurationMin, 2), (.injuriesOrLimitations, 2)
        ]
        let deducted = weighted.reduce(0) { partial, pair in
            partial + (missing.contains(pair.0) ? pair.1 : 0)
        }
        return max(0, 100 - deducted)
    }
}
