// GymNerd · AI · 生成计划工具
import Foundation
import SwiftData

struct GeneratePlanTool: AgentTool {
    let name = "generate_plan"
    let description = "触发生成新计划。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "reason": ["type": "string", "description": "生成计划的原因或额外要求"]
        ]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let reason = arguments["reason"] as? String ?? "用户请求"
        do {
            let planInfo = try await generatePlan(arguments: arguments, context: context, reason: reason)
            return ToolResult(
                content: "已生成并启用新计划：\(planInfo.title)。你现在可以去计划页查看本周饮食和训练安排。",
                userFacingCard: ActionCard(
                    type: .planUpdated,
                    title: "新计划已生成",
                    detail: "\(planInfo.title) · 原因：\(reason)",
                    relatedId: planInfo.id,
                    canUndo: false,
                    undoAction: nil,
                    editSuggestion: "帮我重新生成计划：\(reason)"
                )
            )
        } catch {
            let errorMessage: String
            if let llmError = error as? LLMError, case .networkError = llmError {
                errorMessage = "网络超时，计划生成失败。原有计划未改变，请检查网络后重试。"
            } else if let llmError = error as? LLMError, case .invalidResponse(let detail) = llmError {
                errorMessage = "计划解析失败（\(detail)），原有计划未改变，请重试。"
            } else {
                errorMessage = "计划生成失败：\(error.localizedDescription)。原有计划未改变，请重试。"
            }
            NSLog("[GeneratePlanTool] returning error to agent: \(errorMessage)")
            return ToolResult(content: errorMessage, userFacingCard: nil)
        }
    }
}

private extension GeneratePlanTool {
    func generatePlan(arguments: [String: Any], context: AgentContext, reason: String) async throws -> (title: String, id: UUID) {
        guard let router = context.router, router.primaryProvider != nil else {
            // No LLM configured — fallback is acceptable, first-time onboarding scenario
            return try await fallbackRuleBasedGenerate(context: context, reason: reason)
        }
        // LLM is available — don't silently fall back on failure, let execute() handle the error
        return try await generateWithLLM(router: router, context: context, reason: reason)
    }

    func fallbackRuleBasedGenerate(context: AgentContext, reason: String) async throws -> (title: String, id: UUID) {
        try await MainActor.run {
            let plan = try PlanGenerationService().generateAndPersist(
                profile: context.userProfile,
                modelContext: context.modelContext,
                reason: reason
            )
            return (plan.title, plan.id)
        }
    }

    func generateWithLLM(router: LLMRouter, context: AgentContext, reason: String) async throws -> (title: String, id: UUID) {
        let profileSummary = buildProfileSummary(context: context, reason: reason)
        var jsonOutput = ""
        for try await event in router.chat(
            messages: [
                ChatMessage(role: .system, content: PlanGenerationPrompts.systemPrompt),
                ChatMessage(role: .user, content: profileSummary)
            ],
            config: ChatConfig(temperature: 0.4, maxTokens: 8000, stream: true)
        ) {
            if case .text(let text) = event {
                jsonOutput += text
            }
        }

        #if DEBUG
        DebugLogger.shared.log(.llmResponse(
            rawText: "GeneratePlanTool raw output (\(jsonOutput.count) chars): \(String(jsonOutput.prefix(500)))",
            parseOk: true,
            parseError: nil
        ))
        #endif
        let payload = try parsePlanJSON(jsonOutput)
        return try await MainActor.run {
            let plan = try persist(planPayload: payload, context: context, reason: reason, modelName: router.primaryProvider?.name ?? "LLM Planner")
            return (plan.title, plan.id)
        }
    }

    func buildProfileSummary(context: AgentContext, reason: String) -> String {
        let profile = context.userProfile
        let equipment = profile?.availableEquipment.map(\.displayName).joined(separator: "、") ?? ""
        let restrictions = profile?.dietaryRestrictions
            .map(\.displayName)
            .filter { $0 != "无限制" }
            .joined(separator: "、") ?? ""

        // 从 BodyMetric 取最近体重
        let descriptor = FetchDescriptor<BodyMetric>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        let latestMetric = (try? context.modelContext.fetch(descriptor))?.first
        let currentWeightKg = latestMetric?.weightKg

        // 计算年龄
        let ageText: String = {
            guard let birthDate = profile?.birthDate else { return "未知" }
            let years = Calendar.current.dateComponents([.year], from: birthDate, to: context.currentDate).year ?? 0
            return "\(max(0, years))岁"
        }()

        let injuriesText = (profile?.injuriesOrLimitations ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let freeformText = (profile?.freeformNotes ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        return [
            "生成原因：\(reason)",
            "姓名/昵称：\(profile?.nickname.isEmpty == false ? (profile?.nickname ?? "未填写") : "未填写")",
            "性别：\(profile?.gender.displayName ?? "未知")",
            "年龄：\(ageText)",
            "身高：\(formatted(profile?.heightCm)) cm",
            "当前体重：\(formatted(currentWeightKg)) kg",
            "目标体重：\(formatted(profile?.targetWeightKg)) kg",
            "目标：\(profile?.primaryGoal.displayName ?? "维持")",
            "职业：\(profile?.occupation.displayName ?? "未知")",
            "活动水平：\(profile?.activityLevel.displayName ?? "中等活动")",
            "烹饪能力：\(profile?.cookingAbility.displayName ?? "未知")",
            "训练经验：\(profile?.trainingExperience.displayName ?? "未知")",
            "训练场地：\(profile?.trainingVenue.displayName ?? "徒手 / 户外")",
            "可用器材：\(equipment.isEmpty ? "徒手或未填写" : equipment)",
            "每周训练天数：\(profile?.trainingDaysPerWeek ?? 3)",
            "单次训练时长：\(profile?.sessionDurationMin ?? 45) 分钟",
            "饮食限制：\(restrictions.isEmpty ? "无" : restrictions)",
            "伤病/限制：\(injuriesText.isEmpty ? "无" : injuriesText)",
            "指定训练日：\(preferredDaysText(profile?.preferredTrainingDays ?? []))",
            "补充信息（Phase4对话）：\(freeformText.isEmpty ? "无" : freeformText)",
            "今日摘要：热量 \(Int(context.todaySummary.totalCalories))/\(Int(context.todaySummary.caloriesTarget)) kcal，蛋白 \(Int(context.todaySummary.proteinG)) g"
        ].joined(separator: "\n")
    }

    func preferredDaysText(_ days: [Weekday]) -> String {
        guard days.isEmpty == false else { return "未指定（由LLM决定）" }
        let ordered: [Weekday] = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]
        let labels = ordered.filter { days.contains($0) }.map(\.chineseLabel)
        return labels.joined(separator: "、") + "（休息日：" + ordered.filter { !days.contains($0) }.map(\.chineseLabel).joined(separator: "、") + "）"
    }

    func formatted(_ value: Double?) -> String {
        guard let value else { return "未知" }
        if value.rounded() == value {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }

    func parsePlanJSON(_ raw: String) throws -> LLMPlanPayload {
        let cleaned = raw
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let json = firstJSONObject(in: cleaned),
              let data = json.data(using: .utf8) else {
            throw LLMError.invalidResponse("未提取到计划 JSON")
        }

        let payload: LLMPlanPayload
        do {
            payload = try JSONDecoder().decode(LLMPlanPayload.self, from: data)
        } catch {
            #if DEBUG
            NSLog("[GeneratePlanTool] decode error: \(error)")
            #endif
            throw LLMError.invalidResponse("计划 JSON 解码失败：\(error.localizedDescription)")
        }
        let weekdaysCovered = Set(payload.workoutPlan.map { $0.weekday.lowercased() })
        guard weekdaysCovered.count >= 7 else {
            throw LLMError.invalidResponse("训练计划天数不足 7 天，实际 \(weekdaysCovered.count) 天")
        }
        return payload
    }

    func persist(planPayload: LLMPlanPayload, context: AgentContext, reason: String, modelName: String) throws -> Plan {
        let existingPlans = try? context.modelContext.fetch(FetchDescriptor<Plan>())
        existingPlans?.forEach { $0.isActive = false }

        let snapshot = (try? JSONEncoder().encode(PlanReasonSnapshot(reason: reason))) ?? Data()
        let plan = Plan(
            type: .combined,
            title: planPayload.resolvedTitle,
            generatedAt: .now,
            validFrom: .now,
            validUntil: Calendar.current.date(byAdding: .day, value: 7, to: .now),
            isActive: true,
            aiModel: modelName,
            baseProfileSnapshot: snapshot
        )

        let weekdayOrder: [Weekday] = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]
        let mealCards: [MealCard] = planPayload.mealPlan.enumerated().map { index, meal in
            MealCard(
                planId: plan.id,
                weekday: meal.resolvedWeekday,
                mealType: meal.resolvedMealType,
                title: meal.title,
                mealDescription: meal.description ?? "",
                targetCalories: meal.calories,
                targetProteinG: meal.proteinG,
                targetCarbsG: meal.carbsG,
                targetFatG: meal.fatG,
                tags: meal.tags ?? [],
                sortOrder: (weekdayOrder.firstIndex(of: meal.resolvedWeekday) ?? 0) * 10 + index
            )
        }
        let workoutCards: [WorkoutCard] = planPayload.workoutPlan.enumerated().map { index, workout in
            let wType = workout.resolvedWorkoutType
            let isRest = workout.isRestDay ?? (wType == .rest)
            return WorkoutCard(
                planId: plan.id,
                weekday: workout.resolvedWeekday,
                sessionTitle: workout.sessionTitle,
                workoutType: wType,
                isRestDay: isRest,
                plannedDurationMin: workout.plannedDurationMin,
                exercises: workout.exercises.map { ExerciseTemplate(name: $0.name, sets: $0.sets, reps: $0.reps) },
                notes: workout.notes ?? "",
                tags: workout.tags ?? [],
                sortOrder: (weekdayOrder.firstIndex(of: workout.resolvedWeekday) ?? 0) * 10 + index
            )
        }

        plan.mealCards = mealCards
        plan.workoutCards = workoutCards
        context.modelContext.insert(plan)
        try context.modelContext.save()
        return plan
    }

    func weekdayValue(_ value: Int) -> Weekday {
        switch value {
        case 1: .monday
        case 2: .tuesday
        case 3: .wednesday
        case 4: .thursday
        case 5: .friday
        case 6: .saturday
        default: .sunday
        }
    }

    func firstJSONObject(in text: String) -> String? {
        var started = false
        var depth = 0
        var inString = false
        var escaping = false
        var buffer = ""

        for character in text {
            if started { buffer.append(character) }

            if character == "\"" && escaping == false {
                inString.toggle()
            }

            if inString == false {
                if character == "{" {
                    if started == false {
                        started = true
                        buffer = "{"
                    }
                    depth += 1
                } else if character == "}" {
                    depth -= 1
                    if started && depth == 0 {
                        return buffer
                    }
                }
            }

            escaping = character == "\\" && escaping == false
            if character != "\\" {
                escaping = false
            }
        }

        return nil
    }
}

private struct PlanReasonSnapshot: Codable {
    let reason: String
}

// LLM 实际输出格式（平铺 mealPlan + workoutPlan，weekday 为字符串）
private struct LLMPlanPayload: Codable {
    let title: String?
    let analysis: String?
    let weeklyCalorieTarget: Double?
    let weeklyCaloriesTarget: Double?   // 兼容两种 key 写法
    let weeklyProteinTarget: Double?
    let mealPlan: [LLMFlatMeal]
    let workoutPlan: [LLMFlatWorkout]

    var resolvedTitle: String {
        if let t = title, t.isEmpty == false { return t }
        return "AI 生成计划"
    }
}

private struct LLMFlatMeal: Codable {
    let weekday: String
    let mealType: String
    let title: String
    let calories: Double
    let proteinG: Double?
    let carbsG: Double?
    let fatG: Double?
    let description: String?
    let tags: [String]?

    var resolvedWeekday: Weekday { Weekday(rawValue: weekday.lowercased()) ?? .monday }
    var resolvedMealType: MealType { MealType(rawValue: mealType) ?? .lunch }
}

private struct LLMFlatWorkout: Codable {
    let weekday: String
    let sessionTitle: String
    let workoutType: String
    let isRestDay: Bool?
    let plannedDurationMin: Int
    let exercises: [LLMPlanExercise]
    let notes: String?
    let tags: [String]?

    var resolvedWeekday: Weekday { Weekday(rawValue: weekday.lowercased()) ?? .monday }
    var resolvedWorkoutType: WorkoutType {
        switch workoutType {
        case "strength":    return .strength
        case "cardio":      return .cardio
        case "flexibility": return .flexibility
        case "sport":       return .sport
        case "rest":        return .rest
        case "hiit", "interval": return .cardio
        case "mobility", "yoga", "stretch": return .flexibility
        case "mixed", "functional": return .strength
        default:            return .strength
        }
    }
}

private struct LLMPlanExercise: Codable {
    let name: String
    let sets: Int
    let reps: String
    let equipment: String?
}
