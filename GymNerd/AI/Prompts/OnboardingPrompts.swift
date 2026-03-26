// GymNerd · AI · 引导流程 Prompt
import Foundation

struct UserProfileDraft: Codable, Equatable {
    var nickname: String?
    var primaryGoal: Goal?
    var gender: Gender? = .male
    var birthDate: Date?
    var heightCm: Double?
    var currentWeightKg: Double?
    var targetWeightKg: Double?
    var targetDate: Date?
    var occupation: OccupationType? = .student
    var cookingAbility: CookingAbility? = .none
    var dietaryRestrictions: [DietaryRestriction] = [.other]
    var dietaryRestrictionOther: String?
    var dailyBudget: Double?
    var trainingExperience: TrainingLevel? = .beginner
    var trainingVenue: TrainingVenue = .commercial
    var availableEquipment: [Equipment] = []
    var trainingDaysPerWeek: Int?
    var sessionDurationMin: Int?
    var preferredTrainingDays: [Weekday] = []
    var injuriesOrLimitations: String?
    var freeformNotes: String?
}

enum OnboardingPrompts {
    static func phase4SystemPrompt(draft: UserProfileDraft) -> String {
        """
        你是 GymNerd 的健康助理。用户刚完成了基础信息问卷，现在进入可选的自由补充环节。

        用户信息摘要：
        \(phase4Summary(draft))

        规则：
        1. 用友好轻松的中文开场，明确告诉用户这一步是可选的，只是补充问卷没覆盖到的细节。
        2. 开场白必须结合用户资料做个性化表达，不要模板化。
        3. 每轮只问 1 个问题，语气自然，不要连续追问。
        4. 如果用户表示“没了”“跳过”“不用了”等，礼貌结束，并单独输出特殊标记 <!--PHASE4_DONE-->。
        5. 只有在你确实从用户输入中提取到新的结构化信息时，才在回复末尾追加：
           <!--PROFILE_UPDATE: {"freeformNotes":"Q：你提的问题\nA：用户的回答","injuriesOrLimitations":"..."} -->
           freeformNotes 必须以"Q：…\nA：…"问答对格式记录，每轮一对，多轮用换行拼接。
           不得只写用户答案，必须带上对应的问题，否则上下文传递到计划生成阶段时会丢失语义。
        6. 不要解释这些 HTML 注释，也不要告诉用户你在输出隐藏标记。
        """
    }

    static func phase6PlanGenerationPrompt(
        draft: UserProfileDraft,
        healthKitSummary: String?,
        freeformNotes: String?
    ) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let profileJSON = (try? String(data: encoder.encode(draft), encoding: .utf8)) ?? "{}"

        let venueEquipmentNote: String = {
            switch draft.trainingVenue {
            case .commercial:
                return "训练场地：商业健身房（默认具备杠铃、哑铃、器械、跑步机、划船机等完整设备，可安排分化训练）"
            case .homeGym:
                let eq = draft.availableEquipment.map(\.rawValue).joined(separator: "、")
                return "训练场地：家庭健身房，可用器材：\(eq.isEmpty ? "无（仅自重）" : eq)"
            case .bodyweight:
                return "训练场地：无器材，仅自重训练"
            }
        }()

        return """
        你是专业的个人健康规划师，基于用户完整档案生成首周计划。

        用户完整档案：
        \(profileJSON)

        器材说明（优先于 availableEquipment 字段）：
        \(venueEquipmentNote)

        HealthKit 数据摘要（如有）：
        \(healthKitSummary ?? "无")

        Phase 4 对话补充信息：
        \(freeformNotes ?? draft.freeformNotes ?? "无")

        输出格式要求：
        1. 先输出一个严格合法的 JSON 对象，不要使用 Markdown 代码块包裹。
        2. JSON Schema 必须为：
        {
          "analysis": "现状简析（100字以内）",
          "weeklyCalorieTarget": 1800,
          "weeklyProteinTarget": 140,
          "mealPlan": [
            {
              "weekday": "monday",
              "mealType": "breakfast",
              "title": "...",
              "calories": 380,
              "proteinG": 24,
              "carbsG": 48,
              "fatG": 8,
              "description": "...",
              "tags": ["快手", "高蛋白"],
              "alternatives": [
                {"title": "...", "reason": "..."}
              ]
            }
          ],
          "workoutPlan": [
            {
              "weekday": "monday",
              "sessionTitle": "...",
              "workoutType": "strength",
              "isRestDay": false,
              "plannedDurationMin": 60,
              "exercises": [
                {"name": "...", "sets": 4, "reps": "8-10"}
              ],
              "notes": "...",
              "tags": ["力量", "上肢"]
            }
          ]
        }
        3. mealPlan 必须覆盖 7 天，每天 3-4 餐；是否包含 snack 由用户需求决定。
        4. workoutPlan 必须覆盖 7 天；休息日必须设置 isRestDay=true 且 exercises=[]。
        5. workoutType 只能是以下枚举值之一：strength | cardio | flexibility | sport | rest，禁止使用 mixed / mobility / hiit 等其他字符串。
        6. 每张 meal card 提供 1 个 alternative。
        7. JSON 所有 key 必须为英文（schema 中给出的原样字符串），严禁使用中文 key（如 "原因" 必须写成 "reason"）。
        8. 每个 { 必须有对应的 }，alternatives 数组格式为 [{"title":"...","reason":"..."}]，对象必须在 } 之后才能用 ] 关闭数组。
        9. JSON 输出完成后，再追加一段 100 字以内的中文简析。
        """
    }

    private static func phase4Summary(_ draft: UserProfileDraft) -> String {
        [
            "目标：\(goalLabel(draft.primaryGoal))",
            "性别：\(genderLabel(draft.gender))",
            "年龄：\(ageLabel(draft.birthDate))",
            "身高：\(numberLabel(draft.heightCm, suffix: "cm"))",
            "体重：\(numberLabel(draft.currentWeightKg, suffix: "kg"))",
            "职业：\(occupationLabel(draft.occupation))",
            "烹饪：\(cookingLabel(draft.cookingAbility))",
            "饮食限制：\(dietaryLabel(draft))",
            "训练经验：\(trainingLabel(draft.trainingExperience))",
            "训练场地：\(draft.trainingVenue.displayName)",
            "器材：\(equipmentLabel(venue: draft.trainingVenue, items: draft.availableEquipment))",
            "频率：\(frequencyLabel(draft))"
        ].joined(separator: "\n")
    }

    private static func goalLabel(_ goal: Goal?) -> String {
        switch goal {
        case .loseWeight: "减脂"
        case .gainMuscle: "增肌"
        case .maintain: "维持"
        case .recomposition: "体型重组"
        case nil: "未填写"
        }
    }

    private static func genderLabel(_ gender: Gender?) -> String {
        switch gender {
        case .male: "男"
        case .female: "女"
        case .other: "其他"
        case nil: "未填写"
        }
    }

    private static func occupationLabel(_ occupation: OccupationType?) -> String {
        switch occupation {
        case .student: "学生"
        case .office: "久坐上班族"
        case .physical: "体力劳动"
        case .freelance: "自由职业"
        case .other, nil: "未填写"
        }
    }

    private static func cookingLabel(_ ability: CookingAbility?) -> String {
        switch ability {
        case .some(.none): "完全不会"
        case .some(.basic): "简单料理"
        case .some(.intermediate): "家常菜"
        case .some(.advanced): "厨艺不错"
        case nil: "未填写"
        }
    }

    private static func trainingLabel(_ level: TrainingLevel?) -> String {
        switch level {
        case .beginner: "健身小白"
        case .intermediate: "断续训练"
        case .advanced: "坚持训练较久"
        case nil: "未填写"
        }
    }

    private static func dietaryLabel(_ draft: UserProfileDraft) -> String {
        let mapped = draft.dietaryRestrictions.map {
            switch $0 {
            case .vegetarian: "素食"
            case .halal: "清真"
            case .lactoseFree: "乳糖不耐"
            case .lowSugar: "低碳/控糖"
            case .glutenFree: "无麸质"
            case .nutFree: "坚果过敏"
            case .lowSodium: "低脂/低钠"
            case .seafoodFree: "海鲜过敏"
            case .vegan: "纯素"
            case .other: "其他"
            }
        }
        let extras = [draft.dietaryRestrictionOther].compactMap { $0 }.filter { $0.isEmpty == false }
        let labels = mapped + extras
        return labels.isEmpty ? "无限制" : labels.joined(separator: "、")
    }

    private static func equipmentLabel(venue: TrainingVenue, items: [Equipment]) -> String {
        switch venue {
        case .commercial:
            return "商业健身房全套器械"
        case .bodyweight:
            return "徒手，无额外器械"
        case .homeGym:
            guard items.isEmpty == false else { return "未指定" }
        }
        return items.map {
            switch $0 {
            case .dumbbells: "哑铃"
            case .barbell: "杠铃 + 深蹲架"
            case .resistanceBand: "弹力带"
            case .kettlebell: "壶铃"
            case .pullupBar: "单杠"
            case .treadmill: "跑步机"
            case .machine: "固定器械"
            }
        }.joined(separator: "、")
    }

    private static func frequencyLabel(_ draft: UserProfileDraft) -> String {
        guard let days = draft.trainingDaysPerWeek, let duration = draft.sessionDurationMin else {
            return "未填写"
        }
        return "\(days)天/周 × \(duration)分钟"
    }

    private static func ageLabel(_ birthDate: Date?) -> String {
        guard let birthDate else { return "未填写" }
        let years = Calendar.current.dateComponents([.year], from: birthDate, to: .now).year ?? 0
        // 年龄 < 5 说明用户把生日填成了最近的日期，视为无效
        guard years >= 5 else { return "未填写（生日日期可能有误，请校准）" }
        return "\(years)岁"
    }

    private static func numberLabel(_ value: Double?, suffix: String) -> String {
        guard let value else { return "未填写" }
        return "\(value.formatted(.number.precision(.fractionLength(0...1))))\(suffix)"
    }
}
