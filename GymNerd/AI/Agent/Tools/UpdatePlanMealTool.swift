// GymNerd · AI · 更新计划卡片工具
import Foundation

struct UpdatePlanMealTool: AgentTool {
    let name = "update_plan_meal"
    let description = "修改计划中某餐的内容。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "weekday": ["type": "string", "description": "today/tomorrow 或 monday...sunday"],
            "mealType": ["type": "string", "enum": ["breakfast", "lunch", "dinner", "snack"]],
            "instruction": ["type": "string", "description": "用户希望如何调整这餐"],
            "targetCalories": ["type": "number", "description": "可选的目标热量"]
        ]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        guard let plan = context.activePlan else {
            return ToolResult(content: "当前没有活跃计划。", userFacingCard: nil)
        }
        let weekday = resolvedWeekday(arguments["weekday"] as? String, now: context.currentDate)
        let mealType = MealType(rawValue: arguments["mealType"] as? String ?? "") ?? .lunch
        let instruction = arguments["instruction"] as? String ?? "按新要求调整"
        guard let card = plan.mealCards.first(where: { $0.weekday == weekday && $0.mealType == mealType }) else {
            return ToolResult(content: "没找到对应的计划餐卡。", userFacingCard: nil)
        }
        let previousTitle = card.title
        let previousCalories = card.targetCalories

        if let generated = try await generateMealUpdate(
            instruction: instruction,
            mealType: mealType,
            currentCard: card,
            context: context
        ) {
            card.title = generated.title
            card.targetCalories = generated.calories
            card.targetProteinG = generated.proteinG
            card.mealDescription = generated.description
        } else {
            card.title = instruction
            if let calories = numberValue(arguments["targetCalories"]) {
                card.targetCalories = calories
            }
        }
        try context.modelContext.save()
        return ToolResult(
            content: "已更新 \(weekday.chineseLabel) \(mealType.displayName) 计划。",
            userFacingCard: ActionCard(
                type: .planUpdated,
                title: "计划已更新",
                detail: "\(weekday.chineseLabel) · \(mealType.displayName) → \(instruction)",
                relatedId: card.id,
                canUndo: true,
                undoAction: .planMeal(cardId: card.id, previousTitle: previousTitle, previousCalories: previousCalories),
                editSuggestion: "把\(weekday.chineseLabel)的\(mealType.displayName)再调整一下"
            )
        )
    }

    private func generateMealUpdate(
        instruction: String,
        mealType: MealType,
        currentCard: MealCard,
        context: AgentContext
    ) async throws -> MealSuggestion? {
        guard let router = context.router, router.primaryProvider != nil else {
            return nil
        }

        let prompt = """
        用户要求：\(instruction)
        当前餐次：\(mealType.displayName)
        当前计划：\(currentCard.title)，热量 \(Int(currentCard.targetCalories)) kcal
        用户饮食限制：\(dietaryRestrictionsText(context.userProfile))

        请输出 JSON：
        {
          "title": "具体餐食名称",
          "calories": 0,
          "proteinG": 0,
          "description": "一句简短说明"
        }
        """

        var output = ""
        for try await event in router.chat(
            messages: [
                ChatMessage(role: .system, content: "你是 GymNerd 的餐食计划生成器，只输出 JSON。"),
                ChatMessage(role: .user, content: prompt)
            ],
            config: ChatConfig(temperature: 0.4, maxTokens: 300, stream: false)
        ) {
            if case .text(let text) = event {
                output += text
            }
        }

        guard let json = firstJSONObject(in: output),
              let data = json.data(using: .utf8) else {
            return nil
        }
        return try? JSONDecoder().decode(MealSuggestion.self, from: data)
    }

    private func resolvedWeekday(_ raw: String?, now: Date) -> Weekday {
        switch raw {
        case "today", nil: Weekday(date: now)
        case "tomorrow":
            Weekday(date: Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now)
        default:
            Weekday(rawValue: raw ?? "") ?? Weekday(date: now)
        }
    }

    private func dietaryRestrictionsText(_ profile: UserProfile?) -> String {
        guard let profile else { return "无" }
        let values = profile.dietaryRestrictions.map(\.displayName).filter { $0 != "无限制" }
        return values.isEmpty ? "无" : values.joined(separator: "、")
    }

    private func numberValue(_ value: Any?) -> Double? {
        if let number = value as? Double { return number }
        if let number = value as? Int { return Double(number) }
        if let text = value as? String { return Double(text) }
        return nil
    }

    private func firstJSONObject(in text: String) -> String? {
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

private struct MealSuggestion: Codable {
    let title: String
    let calories: Double
    let proteinG: Double
    let description: String
}
