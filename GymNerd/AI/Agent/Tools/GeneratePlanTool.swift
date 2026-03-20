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
    }
}

private extension GeneratePlanTool {
    func generatePlan(arguments: [String: Any], context: AgentContext, reason: String) async throws -> (title: String, id: UUID) {
        guard let router = context.router, router.primaryProvider != nil else {
            return try await fallbackRuleBasedGenerate(context: context, reason: reason)
        }

        do {
            let plan = try await generateWithLLM(router: router, context: context, reason: reason)
            return (plan.title, plan.id)
        } catch {
            NSLog("[GeneratePlanTool] LLM generation failed, fallback to heuristic: \(error)")
            return try await fallbackRuleBasedGenerate(context: context, reason: reason)
        }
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

    func generateWithLLM(router: LLMRouter, context: AgentContext, reason: String) async throws -> Plan {
        let profileSummary = buildProfileSummary(context: context, reason: reason)
        var jsonOutput = ""
        for try await event in router.chat(
            messages: [
                ChatMessage(role: .system, content: PlanGenerationPrompts.systemPrompt),
                ChatMessage(role: .user, content: profileSummary)
            ],
            config: ChatConfig(temperature: 0.4, maxTokens: 4000, stream: false)
        ) {
            if case .text(let text) = event {
                jsonOutput += text
            }
        }

        let payload = try parsePlanJSON(jsonOutput)
        return try await MainActor.run {
            try persist(planPayload: payload, context: context, reason: reason, modelName: router.primaryProvider?.name ?? "LLM Planner")
        }
    }

    func buildProfileSummary(context: AgentContext, reason: String) -> String {
        let profile = context.userProfile
        let equipment = profile?.availableEquipment.map(\.displayName).joined(separator: "、") ?? ""
        let restrictions = profile?.dietaryRestrictions
            .map(\.displayName)
            .filter { $0 != "无限制" }
            .joined(separator: "、") ?? ""

        return [
            "生成原因：\(reason)",
            "目标：\(profile?.primaryGoal.displayName ?? "维持")",
            "训练场地：\(profile?.trainingVenue.displayName ?? "徒手 / 户外")",
            "可用器材：\(equipment.isEmpty ? "徒手或未填写" : equipment)",
            "每周训练天数：\(profile?.trainingDaysPerWeek ?? 3)",
            "单次训练时长：\(profile?.sessionDurationMin ?? 45) 分钟",
            "活动水平：\(profile?.activityLevel.displayName ?? "中等活动")",
            "身高：\(formatted(profile?.heightCm)) cm",
            "当前体重：\(formatted(profile?.targetWeightKg)) kg",
            "目标体重：\(formatted(profile?.targetWeightKg)) kg",
            "饮食限制：\(restrictions.isEmpty ? "无" : restrictions)",
            "伤病/限制：\((profile?.injuriesOrLimitations ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "无" : (profile?.injuriesOrLimitations ?? "无"))",
            "今日摘要：热量 \(Int(context.todaySummary.totalCalories))/\(Int(context.todaySummary.caloriesTarget)) kcal，蛋白 \(Int(context.todaySummary.proteinG)) g"
        ].joined(separator: "\n")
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

        let payload = try JSONDecoder().decode(LLMPlanPayload.self, from: data)
        guard payload.days.count == 7 else {
            throw LLMError.invalidResponse("计划天数不足 7 天")
        }
        return payload
    }

    func persist(planPayload: LLMPlanPayload, context: AgentContext, reason: String, modelName: String) throws -> Plan {
        let existingPlans = try? context.modelContext.fetch(FetchDescriptor<Plan>())
        existingPlans?.forEach { $0.isActive = false }

        let snapshot = (try? JSONEncoder().encode(PlanReasonSnapshot(reason: reason))) ?? Data()
        let plan = Plan(
            type: .combined,
            title: planPayload.title.isEmpty ? "AI 生成计划" : planPayload.title,
            generatedAt: .now,
            validFrom: .now,
            validUntil: Calendar.current.date(byAdding: .day, value: 7, to: .now),
            isActive: true,
            aiModel: modelName,
            baseProfileSnapshot: snapshot
        )

        var mealCards: [MealCard] = []
        var workoutCards: [WorkoutCard] = []

        for day in planPayload.days.sorted(by: { $0.weekday < $1.weekday }) {
            let weekday = weekdayValue(day.weekday)
            mealCards.append(contentsOf: day.meals.enumerated().map { index, meal in
                MealCard(
                    planId: plan.id,
                    weekday: weekday,
                    mealType: meal.mealType,
                    title: meal.name,
                    mealDescription: meal.description ?? "",
                    targetCalories: meal.calories,
                    targetProteinG: meal.proteinG,
                    targetCarbsG: meal.carbsG,
                    targetFatG: meal.fatG,
                    tags: meal.tags ?? [],
                    sortOrder: (day.weekday - 1) * 10 + index
                )
            })
            workoutCards.append(contentsOf: day.workouts.enumerated().map { index, workout in
                WorkoutCard(
                    planId: plan.id,
                    weekday: weekday,
                    sessionTitle: workout.name,
                    workoutType: workout.workoutType,
                    isRestDay: workout.workoutType == .rest || workout.exercises.isEmpty,
                    plannedDurationMin: workout.durationMin,
                    exercises: workout.exercises.map { exercise in
                        ExerciseTemplate(name: exercise.name, sets: exercise.sets, reps: exercise.reps)
                    },
                    notes: workout.notes ?? "",
                    tags: workout.tags ?? [],
                    sortOrder: (day.weekday - 1) * 10 + index
                )
            })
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

private struct LLMPlanPayload: Codable {
    let title: String
    let weeklyCaloriesTarget: Double?
    let days: [LLMPlanDay]
}

private struct LLMPlanDay: Codable {
    let weekday: Int
    let meals: [LLMPlanMeal]
    let workouts: [LLMPlanWorkout]
}

private struct LLMPlanMeal: Codable {
    let mealType: MealType
    let name: String
    let calories: Double
    let proteinG: Double?
    let carbsG: Double?
    let fatG: Double?
    let description: String?
    let tags: [String]?
}

private struct LLMPlanWorkout: Codable {
    let name: String
    let workoutType: WorkoutType
    let durationMin: Int
    let caloriesBurned: Double?
    let notes: String?
    let tags: [String]?
    let exercises: [LLMPlanExercise]
}

private struct LLMPlanExercise: Codable {
    let name: String
    let sets: Int
    let reps: String
    let equipment: String?
}
