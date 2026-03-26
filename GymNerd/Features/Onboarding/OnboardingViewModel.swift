// GymNerd · Onboarding · 引导页视图模型
import Foundation
import Combine
import SwiftData

@MainActor
final class OnboardingViewModel: ObservableObject {
    enum ConnectionMode: Hashable {
        case byok
        case vip
    }

    enum ProviderChoice: String, CaseIterable {
        case kimi
        case deepseek
        case qwen
        case glm
        case doubao
        case openai
        case custom

        var displayName: String { rawValue.capitalized }
    }

    enum TargetDatePreset: String, Hashable, CaseIterable {
        case oneMonth
        case threeMonths
        case sixMonths
        case oneYear

        var title: String {
            switch self {
            case .oneMonth: "1个月"
            case .threeMonths: "3个月"
            case .sixMonths: "6个月"
            case .oneYear: "1年"
            }
        }

        var months: Int {
            switch self {
            case .oneMonth: 1
            case .threeMonths: 3
            case .sixMonths: 6
            case .oneYear: 12
            }
        }
    }

    @Published var phase: OnboardingPhase = .phase0
    @Published var draft = UserProfileDraft()
    @Published var currentSubStep: Int = 0
    @Published var phase4Messages: [ChatMessage] = []
    @Published var phase4Done = false
    @Published var generatedPlan: GeneratedPlanResponse?
    @Published var connectionMode: ConnectionMode? = .vip
    @Published var selectedProviderType: ProviderChoice = .kimi
    @Published var apiKey = ""
    @Published var modelName = "kimi-k2-0711-preview"
    @Published var providerValidationError: String?
    @Published var isValidatingProvider = false
    @Published var isPhase4Streaming = false
    @Published var isRequestingHealthKit = false
    @Published var phase6StreamedText = ""
    @Published var phase6Error: String?
    @Published var isGeneratingPlan = false
    @Published var targetDateSelection: TargetDatePreset? {
        didSet {
            if let preset = targetDateSelection {
                draft.targetDate = Calendar.current.date(byAdding: .month, value: preset.months, to: .now)
            }
        }
    }

    let healthKitService = HealthKitService()

    private weak var appContainer: AppContainer?
    private var modelContext: ModelContext?
    private var userProfile: UserProfile?
    private var phase4Started = false
    private var savedPlan: Plan?

    var dietaryOptions: [OptionItem<DietaryRestriction>] {
        DietaryRestriction.allCases
            .map { restriction in
                let descriptor = dietaryOptionDescriptor(for: restriction)
                return .init(
                    value: restriction,
                    emoji: descriptor.emoji,
                    label: descriptor.label,
                    subtitle: nil
                )
            }
    }

    var selectedDietaryRestrictions: Set<DietaryRestriction> {
        get { Set(draft.dietaryRestrictions) }
        set {
            var values = newValue
            if values.contains(.other) {
                values = [.other]
            } else {
                values.remove(.other)
            }
            draft.dietaryRestrictions = Array(values).sorted { $0.rawValue < $1.rawValue }
        }
    }

    var selectedEquipment: Set<Equipment> {
        get { Set(draft.availableEquipment) }
        set { draft.availableEquipment = Array(newValue).sorted { $0.rawValue < $1.rawValue } }
    }

    var canContinuePhase0: Bool {
        guard let connectionMode else { return false }
        if connectionMode == .vip { return true }
        return apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false &&
            modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    var shouldAskTargetWeight: Bool {
        draft.primaryGoal == .loseWeight || draft.primaryGoal == .gainMuscle || draft.primaryGoal == .recomposition
    }

    var shouldAskTargetDate: Bool {
        shouldAskTargetWeight && draft.targetWeightKg != nil
    }

    var canContinueCurrentStep: Bool {
        switch phase {
        case .phase1:
            switch currentSubStep {
            case 0: (draft.nickname ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            case 1: draft.gender != nil
            case 2: draft.birthDate != nil
            case 3: draft.heightCm != nil
            case 4: draft.currentWeightKg != nil
            case 5: draft.primaryGoal != nil
            case 6: shouldAskTargetWeight == false || draft.targetWeightKg != nil
            case 7: shouldAskTargetDate == false || draft.targetDate != nil
            default: true
            }
        case .phase2, .phase2a:
            draft.occupation != nil
        case .phase2b:
            draft.cookingAbility != nil
        case .phase2c, .phase2d:
            true
        case .phase3:
            switch currentSubStep {
            case 0: draft.trainingExperience != nil
            case 1:
                switch draft.trainingVenue {
                case .commercial, .bodyweight:
                    true
                case .homeGym:
                    draft.availableEquipment.isEmpty == false
                }
            case 2: draft.trainingDaysPerWeek != nil && draft.sessionDurationMin != nil
            case 3: draft.preferredTrainingDays.isEmpty == false
            case 4: true
            default: true
            }
        default:
            true
        }
    }

    var targetDateOptions: [OptionItem<TargetDatePreset>] {
        TargetDatePreset.allCases.map { .init(value: $0, emoji: "⏳", label: $0.title, subtitle: nil) }
    }

    var phase1Title: String {
        let titles = [
            "你想让我怎么称呼你？",
            "你的性别是？",
            "你的生日是？",
            "你的身高是？",
            "你现在的体重是？",
            "你最主要的健康目标是什么？",
            "你的目标体重是？",
            "希望什么时候达成？"
        ]
        return titles[safe: currentSubStep] ?? titles.last ?? ""
    }

    var phase2Title: String {
        switch phase {
        case .phase2:
            "你的职业 / 日常活动强度？"
        case .phase2a:
            "你的职业 / 日常活动强度？"
        case .phase2b:
            "你的烹饪能力？"
        case .phase2c:
            "有哪些饮食偏好 / 限制？"
        case .phase2d:
            "每天餐食预算大约是？"
        default:
            "你的职业 / 日常活动强度？"
        }
    }

    var phase3Title: String {
        let titles = [
            "你的训练经验？",
            "你目前在哪里训练？",
            "每周训练几天？每次多久？",
            "你想在哪几天训练？",
            "有受伤或身体限制吗？"
        ]
        return titles[safe: currentSubStep] ?? titles.last ?? ""
    }

    var planPreviewTitles: [String] {
        generatedPlan?.mealPlan.map(\.title) ?? savedPlan?.mealCards.sorted { $0.sortOrder < $1.sortOrder }.map(\.title) ?? []
    }

    func configure(appContainer: AppContainer, modelContext: ModelContext, profile: UserProfile) {
        if self.appContainer == nil { self.appContainer = appContainer }
        if self.modelContext == nil { self.modelContext = modelContext }
        if self.userProfile == nil {
            self.userProfile = profile
            self.phase = profile.onboardingPhase == .phase2 ? .phase2a : profile.onboardingPhase
            clampCurrentSubStep()
            seedDraft(from: profile)
        }
    }

    func totalSubSteps(for phase: OnboardingPhase) -> Int {
        switch phase {
        case .phase1: 8
        case .phase3: 5
        default: 1
        }
    }

    func advance() {
        applyDefaultValueIfNeeded()
        switch phase {
        case .phase0:
            phase = .phase1
            currentSubStep = 0
        case .phase1, .phase3:
            advanceWithinCurrentPhase()
        case .phase2, .phase2a, .phase2b, .phase2c, .phase2d:
            phase = nextPhase(after: phase)
            currentSubStep = 0
        case .phase4, .phase5, .phase6:
            phase = nextPhase(after: phase)
            currentSubStep = 0
        case .phase7:
            break
        }
        clampCurrentSubStep()
        syncProfileState()
    }

    func goBack() {
        switch phase {
        case .phase0:
            return
        case .phase1, .phase3:
            if currentSubStep > 0 {
                currentSubStep -= 1
            } else {
                phase = previousPhase(before: phase)
                currentSubStep = max(totalSubSteps(for: phase) - 1, 0)
            }
        case .phase2, .phase2a, .phase2b, .phase2c, .phase2d:
            phase = previousPhase(before: phase)
            currentSubStep = 0
        case .phase4, .phase5, .phase6, .phase7:
            phase = previousPhase(before: phase)
            currentSubStep = 0
        }
        clampCurrentSubStep()
        syncProfileState()
        applyDefaultValueIfNeeded()
    }

    func applyDefaultValueIfNeeded() {
        switch phase {
        case .phase1:
            switch currentSubStep {
            case 2:
                draft.birthDate = draft.birthDate ?? Calendar.current.date(byAdding: .year, value: -25, to: .now) ?? .now
            case 3:
                draft.heightCm = draft.heightCm ?? 170
            case 4:
                draft.currentWeightKg = draft.currentWeightKg ?? 65
            case 6 where shouldAskTargetWeight:
                draft.targetWeightKg = draft.targetWeightKg ?? draft.currentWeightKg ?? 60
            default:
                break
            }
        case .phase3:
            switch currentSubStep {
            case 2:
                draft.trainingDaysPerWeek = draft.trainingDaysPerWeek ?? 3
                draft.sessionDurationMin = draft.sessionDurationMin ?? 60
            case 3:
                if draft.preferredTrainingDays.isEmpty {
                    draft.preferredTrainingDays = defaultTrainingDays(for: draft.trainingDaysPerWeek ?? 3)
                }
            default:
                break
            }
        default:
            break
        }
    }

    private func advanceWithinCurrentPhase() {
        switch phase {
        case .phase1:
            switch currentSubStep {
            case 5:  // primaryGoal → conditionally show target weight
                if shouldAskTargetWeight {
                    currentSubStep = 6
                } else {
                    draft.targetWeightKg = nil
                    draft.targetDate = nil
                    phase = nextPhase(after: phase)
                    currentSubStep = 0
                }
            case 6:  // targetWeight → conditionally show target date
                if shouldAskTargetDate {
                    currentSubStep = 7
                } else {
                    draft.targetDate = nil
                    phase = nextPhase(after: phase)
                    currentSubStep = 0
                }
            default:
                advanceToNextStepOrPhase()
            }
        default:
            advanceToNextStepOrPhase()
        }
    }

    private func advanceToNextStepOrPhase() {
        if currentSubStep < totalSubSteps(for: phase) - 1 {
            currentSubStep += 1
        } else {
            phase = nextPhase(after: phase)
            currentSubStep = 0
        }
        clampCurrentSubStep()
    }

    func validateProvider() async {
        guard canContinuePhase0 else { return }
        guard let appContainer else { return }

        isValidatingProvider = true
        providerValidationError = nil
        defer { isValidatingProvider = false }

        let config = providerConfig()
        appContainer.configurePrimaryProvider(config)

        do {
            var echoed = ""
            for try await event in appContainer.llmRouter.chat(messages: [.init(role: .user, content: "hi")], config: ChatConfig(temperature: 0, maxTokens: 12, stream: true)) {
                if case .text(let chunk) = event {
                    echoed += chunk
                    if echoed.count > 2 { break }
                }
            }
            advance()
        } catch {
            providerValidationError = error.localizedDescription
            appContainer.clearProviders()
        }
    }

    func startPhase4IfNeeded() async {
        guard phase4Started == false else { return }
        phase4Started = true
        isPhase4Streaming = true

        let prompt = OnboardingPrompts.phase4SystemPrompt(draft: draft)
        let fallback = personalizedFallbackOpening()

        if appContainer?.llmRouter.primaryProvider != nil {
            let messages = [
                ChatMessage(role: .system, content: prompt),
                ChatMessage(role: .user, content: "请先给我一句开场白。")
            ]
            await streamAssistantMessage(with: appContainer?.llmRouter, messages: messages, fallbackText: fallback)
        } else {
            phase4Messages.append(.init(role: .assistant, content: fallback))
            isPhase4Streaming = false
        }
    }

    func sendPhase4Message(_ text: String) {
        phase4Messages.append(.init(role: .user, content: text))
        draft.freeformNotes = [draft.freeformNotes, text].compactMap { $0 }.filter { $0.isEmpty == false }.joined(separator: "\n")

        guard let container = appContainer, container.llmRouter.primaryProvider != nil else {
            let done = ["没了", "跳过", "不用了"].contains { text.contains($0) }
            if done {
                phase4Messages.append(.init(role: .assistant, content: "收到，那我就基于前面的信息开始生成计划。"))
                finishPhase4()
            } else {
                phase4Messages.append(.init(role: .assistant, content: "明白了。我还会把这些补充记进去；如果没有别的了，你可以直接生成计划。"))
            }
            return
        }

        Task {
            isPhase4Streaming = true
            let prompt = OnboardingPrompts.phase4SystemPrompt(draft: draft)
            let messages = [ChatMessage(role: .system, content: prompt)] + phase4Messages
            await streamAssistantMessage(with: container.llmRouter, messages: messages, fallbackText: "收到，我继续为你补充记录。")
        }
    }

    func finishPhase4() {
        phase4Done = true
        if phase == .phase4 {
            advance()
        }
    }

    func requestHealthKitAuthorization() async {
        isRequestingHealthKit = true
        defer { isRequestingHealthKit = false }

        do {
            try await healthKitService.requestAuthorization()
        } catch {
            phase6Error = error.localizedDescription
        }
        advance()
    }

    func generatePlanIfNeeded() async {
        guard generatedPlan == nil, isGeneratingPlan == false else { return }
        await generatePlan()
    }

    func generatePlan() async {
        guard let modelContext else { return }
        isGeneratingPlan = true
        phase6Error = nil
        phase6StreamedText = ""
        defer { isGeneratingPlan = false }

        let healthSummary = await makeHealthSummary()
        let prompt = OnboardingPrompts.phase6PlanGenerationPrompt(draft: draft, healthKitSummary: healthSummary, freeformNotes: draft.freeformNotes)
        print("─────────────── [PlanGen] Prompt sent to LLM ─────────────")
        print(prompt)
        print("──────────────────────────────────────────────────────────")
        let responseText: String

        if appContainer?.llmRouter.primaryProvider != nil {
            responseText = await streamPlanResponse(router: appContainer?.llmRouter, prompt: prompt)
        } else {
            let local = makeFallbackPlan()
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            responseText = (try? String(data: encoder.encode(local), encoding: .utf8)) ?? ""
            phase6StreamedText = "已根据你的问卷信息生成首周计划。"
        }

        print("─────────────── [PlanGen] LLM raw response ───────────────")
        print(responseText.isEmpty ? "(empty — API likely returned an error)" : responseText)
        print("──────────────────────────────────────────────────────────")

        // API 返回错误（responseText 为空且 phase6Error 已设置）→ 直接展示错误，让用户重试
        if responseText.isEmpty, phase6Error != nil {
            print("[PlanGen] ⚠️ Aborting: API error, not falling back to template")
            return
        }

        do {
            let plan = try parseGeneratedPlan(from: responseText)
            print("[PlanGen] ✅ Parse OK — \(plan.workoutPlan.count) workout days, \(plan.mealPlan.count) meal entries")
            #if DEBUG
            DebugLogger.shared.log(.llmResponse(rawText: responseText, parseOk: true, parseError: nil))
            #endif
            generatedPlan = plan
            savedPlan = try persist(plan: plan, modelContext: modelContext)
            // 用 analysis 字段作为展示文字，避免 streaming 深度计数失效时把 JSON 片段显示出来
            let analysisText = plan.analysis.trimmingCharacters(in: .whitespacesAndNewlines)
            if analysisText.isEmpty == false {
                phase6StreamedText = analysisText
            } else if phase6StreamedText.hasPrefix("{") || phase6StreamedText.hasPrefix(",") || phase6StreamedText.hasPrefix("[") {
                phase6StreamedText = ""
            }
        } catch {
            print("[PlanGen] ❌ Parse FAILED: \(error)")
            #if DEBUG
            DebugLogger.shared.log(.llmResponse(rawText: responseText, parseOk: false, parseError: error.localizedDescription))
            #endif
            // 仅在确实有 response 但解析失败时才降级（不覆盖 API 错误）
            if phase6Error == nil {
                let fallback = makeFallbackPlan()
                generatedPlan = fallback
                savedPlan = try? persist(plan: fallback, modelContext: modelContext)
                // 无条件覆盖 — 防止 streaming 把 JSON 片段留在 phase6StreamedText 里
                phase6StreamedText = "模型返回格式有误，已使用基础计划作为起点，可在计划页调整。"
            }
        }
    }

    func completeOnboarding() {
        guard let profile = userProfile, let modelContext else { return }
        applyDraft(to: profile)
        profile.onboardingCompleted = true
        profile.onboardingPhase = .phase7
        try? modelContext.save()
        objectWillChange.send()
    }

    private func nextPhase(after phase: OnboardingPhase) -> OnboardingPhase {
        switch phase {
        case .phase0: .phase1
        case .phase1: .phase2a
        case .phase2: .phase2b
        case .phase2a: .phase2b
        case .phase2b: .phase2c
        case .phase2c: .phase2d
        case .phase2d: .phase3
        case .phase3: .phase4
        case .phase4: .phase5
        case .phase5: .phase6
        case .phase6, .phase7: .phase7
        }
    }

    private func previousPhase(before phase: OnboardingPhase) -> OnboardingPhase {
        switch phase {
        case .phase0, .phase1: .phase0
        case .phase2: .phase1
        case .phase2a: .phase1
        case .phase2b: .phase2a
        case .phase2c: .phase2b
        case .phase2d: .phase2c
        case .phase3: .phase2d
        case .phase4: .phase3
        case .phase5: .phase4
        case .phase6: .phase5
        case .phase7: .phase6
        }
    }

    private func syncProfileState() {
        userProfile?.onboardingPhase = phase
        try? modelContext?.save()
    }

    private func dietaryOptionDescriptor(for restriction: DietaryRestriction) -> (emoji: String, label: String) {
        switch restriction {
        case .vegetarian:
            return ("🥗", "素食")
        case .vegan:
            return ("🌱", "纯素")
        case .halal:
            return ("🕌", "清真")
        case .lactoseFree:
            return ("🥛", "无乳糖")
        case .glutenFree:
            return ("🌾", "无麸质")
        case .nutFree:
            return ("🥜", "无坚果")
        case .lowSugar:
            return ("🧃", "低糖")
        case .lowSodium:
            return ("🧂", "低钠")
        case .seafoodFree:
            return ("🦐", "无海鲜")
        case .other:
            return ("👌", "没有限制")
        }
    }

    private func clampCurrentSubStep() {
        let maxIndex = max(totalSubSteps(for: phase) - 1, 0)
        currentSubStep = min(max(currentSubStep, 0), maxIndex)
    }

    private func providerConfig() -> ProviderConfig {
        let mapping: (ProviderType, String) = switch selectedProviderType {
        case .kimi: (.kimi, "https://api.moonshot.cn/v1")
        case .deepseek: (.deepseek, "https://api.deepseek.com/v1")
        case .qwen: (.qwen, "https://dashscope.aliyuncs.com/compatible-mode/v1")
        case .glm: (.glm, "https://open.bigmodel.cn/api/paas/v4")
        case .doubao: (.doubao, "https://ark.cn-beijing.volces.com/api/v3")
        case .openai: (.openai, "https://api.openai.com/v1")
        case .custom: (.custom, "https://api.openai.com/v1")
        }

        return ProviderConfig(
            providerType: mapping.0,
            name: selectedProviderType.displayName,
            baseURL: URL(string: mapping.1)!,
            apiKey: apiKey,
            model: modelName,
            visionModel: nil,
            supportsToolUse: true,
            supportsVision: false
        )
    }

    private func personalizedFallbackOpening() -> String {
        let occupation: String = switch draft.occupation {
        case .office: "看到你平时是久坐上班族"
        case .student: "看到你现在还是学生"
        case .physical: "看到你平时活动量不低"
        case .freelance: "看到你的日程比较灵活"
        default: "我已经拿到你的基础问卷信息"
        }
        return "\(occupation)，这一步是可选的。你可以补充任何问卷没问到、但会影响计划的细节，比如作息、旧伤、常吃外卖或不想吃的食物。我先问一个：你最近最想解决的真实卡点是什么？"
    }

    private func streamAssistantMessage(with router: LLMRouter?, messages: [ChatMessage], fallbackText: String) async {
        guard let router else {
            phase4Messages.append(.init(role: .assistant, content: fallbackText))
            isPhase4Streaming = false
            return
        }

        var content = ""
        do {
            for try await event in router.chat(messages: messages, config: ChatConfig(temperature: 0.7, maxTokens: 500, stream: true)) {
                switch event {
                case .text(let text):
                    content += text
                case .done:
                    break
                default:
                    break
                }
            }
        } catch {
            content = fallbackText
        }

        let cleaned = handlePhase4Response(content)
        phase4Messages.append(.init(role: .assistant, content: cleaned))
        isPhase4Streaming = false
    }

    private func handlePhase4Response(_ content: String) -> String {
        var cleaned = content
        if content.contains("<!--PHASE4_DONE-->") {
            cleaned = cleaned.replacingOccurrences(of: "<!--PHASE4_DONE-->", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            phase4Done = true
        }

        if let range = cleaned.range(of: #"<!--PROFILE_UPDATE:\s*(\{.*?\})\s*-->"#, options: .regularExpression) {
            let raw = String(cleaned[range])
            if let jsonRange = raw.range(of: #"\{.*\}"#, options: .regularExpression),
               let data = String(raw[jsonRange]).data(using: .utf8),
               let payload = try? JSONSerialization.jsonObject(with: data) as? [String: String] {
                if let notes = payload["freeformNotes"], notes.isEmpty == false {
                    draft.freeformNotes = [draft.freeformNotes, notes].compactMap { $0 }.joined(separator: "\n")
                }
                if let injuries = payload["injuriesOrLimitations"], injuries.isEmpty == false {
                    draft.injuriesOrLimitations = injuries
                }
            }
            cleaned.removeSubrange(range)
        }

        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func makeHealthSummary() async -> String? {
        do {
            let steps = try await healthKitService.fetchStepCount(for: .now)
            let calories = try await healthKitService.fetchActiveCalories(for: .now)
            let sleep = try await healthKitService.fetchSleepHours(for: .now)
            let summary = [
                steps.map { "今日步数约 \($0.formatted(.number.precision(.fractionLength(0))))" },
                calories.map { "活跃消耗约 \($0.formatted(.number.precision(.fractionLength(0)))) kcal" },
                sleep.map { "昨晚睡眠约 \($0.formatted(.number.precision(.fractionLength(1)))) 小时" }
            ].compactMap { $0 }
            return summary.isEmpty ? nil : summary.joined(separator: "，")
        } catch {
            return nil
        }
    }

    private func streamPlanResponse(router: LLMRouter?, prompt: String) async -> String {
        guard let router else { return "" }
        let messages = [ChatMessage(role: .system, content: prompt), ChatMessage(role: .user, content: "请开始生成。")]
        let config = ChatConfig(temperature: 0.6, maxTokens: 8192, stream: true)
        var output = ""
        var jsonDepth = 0
        var scanCursor: String.Index? = nil   // 已扫描到的位置
        var jsonEndIndex: String.Index? = nil // JSON 根级 } 的位置

        #if DEBUG
        DebugLogger.shared.log(.llmRequest(
            model: router.primaryProvider?.defaultModel ?? "unknown",
            provider: router.primaryProvider?.name ?? "unknown",
            messages: messages,
            config: LLMRequestConfig(
                temperature: config.temperature,
                maxTokens: config.maxTokens,
                stream: config.stream
            )
        ))
        #endif
        do {
            for try await event in router.chat(messages: messages, config: config) {
                if case .text(let text) = event {
                    output += text
                    // 只扫描新增的字符，使用字符串感知的深度计数（忽略 JSON 字符串内的 {/}）
                    if jsonEndIndex == nil {
                        let start = scanCursor ?? output.startIndex
                        var inString = false
                        var escaping = false
                        for idx in output[start...].indices {
                            let char = output[idx]
                            if escaping {
                                escaping = false
                                continue
                            }
                            if char == "\\" {
                                escaping = true
                                continue
                            }
                            if char == "\"" {
                                inString.toggle()
                                continue
                            }
                            if inString { continue }
                            if char == "{" { jsonDepth += 1 }
                            else if char == "}" {
                                jsonDepth -= 1
                                if jsonDepth == 0 {
                                    jsonEndIndex = idx
                                    break
                                }
                            }
                        }
                        scanCursor = output.endIndex
                    }
                    // JSON 结束后把中文简析实时展示给用户（仅做预览，parse 完成后会用 analysis 字段覆盖）
                    if let end = jsonEndIndex {
                        let afterJSON = String(output[output.index(after: end)...])
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if afterJSON.isEmpty == false,
                           afterJSON.hasPrefix("{") == false,
                           afterJSON.hasPrefix(",") == false,
                           afterJSON.hasPrefix("[") == false {
                            phase6StreamedText = afterJSON
                        }
                    }
                }
            }
        } catch {
            phase6Error = error.localizedDescription
        }
        return output
    }

    private func parseGeneratedPlan(from response: String) throws -> GeneratedPlanResponse {
        let sanitized = response
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let extracted = firstJSONObject(in: sanitized) ?? spanJSON(in: sanitized) ?? sanitized
        let repaired = repairJSON(extracted)
        let decoder = JSONDecoder()

        // 策略1：优先解析首个根级 JSON 对象
        if let data = repaired.data(using: .utf8) {
            if let plan = try? decoder.decode(GeneratedPlanResponse.self, from: data) {
                return plan
            }
            #if DEBUG
            do { _ = try decoder.decode(GeneratedPlanResponse.self, from: data) }
            catch { NSLog("[PlanGen] Strategy1 decode error: \(error)") }
            #endif
        }

        // 策略2：提取所有完整 JSON 块，从最后一个开始尝试
        for candidate in allJSONObjects(in: repaired).reversed() {
            if let data = candidate.data(using: .utf8),
               let plan = try? decoder.decode(GeneratedPlanResponse.self, from: data) {
                return plan
            }
        }

        // 策略2：花括号不平衡时（如 LLM 漏写 }），取首 { 到末 } 的整段文本
        if let span = spanJSON(in: repaired),
           let data = span.data(using: .utf8),
           let plan = try? decoder.decode(GeneratedPlanResponse.self, from: data) {
            return plan
        }

        throw LLMError.invalidResponse("计划 JSON 解析失败")
    }

    /// 修复常见的 LLM JSON 格式错误
    private func repairJSON(_ raw: String) -> String {
        var s = raw
        // 0. 统一全角标点，修复 key/value 分隔符异常
        s = s.replacingOccurrences(of: "“", with: "\"")
        s = s.replacingOccurrences(of: "”", with: "\"")
        s = s.replacingOccurrences(of: #"\"([^\"]+)\"："#, with: "\"$1\":", options: .regularExpression)
        // 1. LLM 有时把 "reason" 写成中文 "原因"
        s = s.replacingOccurrences(of: "\"原因\":", with: "\"reason\":")
        s = s.replacingOccurrences(of: "\"calutes\":", with: "\"calories\":")
        // 2. alternatives 对象末尾漏写 }，如 "reason":"value"] → "reason":"value"}]
        //    同时兼容 "title" 是最后一个字段的情况
        let patterns = [
            #"(,"reason":"(?:[^"\\]|\\.)*")\]"#,
            #"(,"title":"(?:[^"\\]|\\.)*")\]"#
        ]
        for pattern in patterns {
            s = s.replacingOccurrences(of: pattern, with: "$1}]", options: .regularExpression)
        }
        // 3. 数组中相邻对象缺少逗号：} { → }, {
        s = s.replacingOccurrences(of: "} {\"", with: "}, {\"")
        return s
    }

    /// 兜底提取：取文本中首个 { 到最后一个 } 之间的内容
    private func spanJSON(in text: String) -> String? {
        guard let start = text.firstIndex(of: "{"),
              let end = text.lastIndex(of: "}"),
              start <= end else { return nil }
        return String(text[start...end])
    }

    private func persist(plan: GeneratedPlanResponse, modelContext: ModelContext) throws -> Plan {
        let existingPlans = try? modelContext.fetch(FetchDescriptor<Plan>())
        existingPlans?.forEach { $0.isActive = false }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let snapshot = (try? encoder.encode(draft)) ?? Data()
        let planModel = Plan(
            type: .combined,
            title: "GymNerd 首周计划",
            generatedAt: .now,
            validFrom: .now,
            validUntil: Calendar.current.date(byAdding: .day, value: 7, to: .now),
            isActive: true,
            aiModel: modelName,
            baseProfileSnapshot: snapshot
        )

        planModel.mealCards = plan.mealPlan.enumerated().map { index, item in
            MealCard(
                planId: planModel.id,
                weekday: item.weekday,
                mealType: item.mealType,
                title: item.title,
                mealDescription: item.description,
                targetCalories: item.calories,
                targetProteinG: item.proteinG,
                targetCarbsG: item.carbsG,
                targetFatG: item.fatG,
                tags: item.tags,
                alternatives: item.alternatives.map { CardAlternative(title: $0.title, reason: $0.reason) },
                sortOrder: index
            )
        }

        planModel.workoutCards = plan.workoutPlan.enumerated().map { index, item in
            WorkoutCard(
                planId: planModel.id,
                weekday: item.weekday,
                sessionTitle: item.sessionTitle,
                workoutType: item.workoutType,
                isRestDay: item.isRestDay,
                plannedDurationMin: item.plannedDurationMin,
                exercises: item.exercises,
                notes: item.notes,
                tags: item.tags,
                sortOrder: index
            )
        }

        modelContext.insert(planModel)
        applyDraft(to: userProfile)
        userProfile?.onboardingPhase = .phase7
        try modelContext.save()
        return planModel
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

    private func allJSONObjects(in text: String) -> [String] {
        var results: [String] = []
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
                        results.append(buffer)
                        started = false
                        buffer = ""
                    }
                }
            }

            escaping = character == "\\" && escaping == false
            if character != "\\" { escaping = false }
        }

        return results
    }

    private func makeFallbackPlan() -> GeneratedPlanResponse {
        let days = Weekday.allCases
        let meals: [GeneratedMealPlanItem] = days.flatMap { day in
            [
                GeneratedMealPlanItem(weekday: day, mealType: .breakfast, title: "\(day.displayName) 高蛋白早餐", calories: 420, proteinG: 30, carbsG: 42, fatG: 12, description: "酸奶燕麦+鸡蛋+水果", tags: ["快手", "高蛋白"], alternatives: [
                    .init(title: "全麦三明治", reason: "更方便带走"),
                    .init(title: "豆浆鸡蛋组合", reason: "更适合中式口味")
                ]),
                GeneratedMealPlanItem(weekday: day, mealType: .lunch, title: "\(day.displayName) 午餐碗", calories: 620, proteinG: 42, carbsG: 55, fatG: 18, description: "米饭+鸡胸/牛肉+蔬菜", tags: ["均衡"], alternatives: [
                    .init(title: "轻食沙拉饭盒", reason: "外卖可替代"),
                    .init(title: "盖饭减油版", reason: "适合食堂环境")
                ]),
                GeneratedMealPlanItem(weekday: day, mealType: .dinner, title: "\(day.displayName) 晚餐恢复餐", calories: 560, proteinG: 38, carbsG: 40, fatG: 16, description: "主食半份+优质蛋白+大量蔬菜", tags: ["恢复"], alternatives: [
                    .init(title: "番茄牛肉面", reason: "更容易坚持"),
                    .init(title: "鱼肉豆腐锅", reason: "提高饱腹感")
                ])
            ]
        }

        let workouts: [GeneratedWorkoutPlanItem] = days.enumerated().map { index, day in
            if index == 2 || index == 6 {
                return GeneratedWorkoutPlanItem(weekday: day, sessionTitle: "主动恢复", workoutType: .rest, isRestDay: true, plannedDurationMin: 20, exercises: [], notes: "散步和拉伸为主", tags: ["恢复"])
            }
            return GeneratedWorkoutPlanItem(
                weekday: day,
                sessionTitle: index.isMultiple(of: 2) ? "全身力量" : "有氧+核心",
                workoutType: index.isMultiple(of: 2) ? .strength : .cardio,
                isRestDay: false,
                plannedDurationMin: draft.sessionDurationMin ?? 60,
                exercises: index.isMultiple(of: 2) ? [
                    .init(name: "深蹲", sets: 4, reps: "8-10"),
                    .init(name: "俯卧撑", sets: 4, reps: "10-15"),
                    .init(name: "划船", sets: 3, reps: "10-12")
                ] : [
                    .init(name: "快走/慢跑", sets: 1, reps: "25分钟"),
                    .init(name: "平板支撑", sets: 3, reps: "45秒")
                ],
                notes: "先完成热身，再根据状态微调重量。",
                tags: index.isMultiple(of: 2) ? ["力量", "全身"] : ["心肺", "核心"]
            )
        }

        return GeneratedPlanResponse(
            analysis: "已根据你的目标、生活方式和训练背景生成一个便于上手的首周计划。",
            weeklyCalorieTarget: Int((draft.currentWeightKg ?? 60) * 28),
            weeklyProteinTarget: Int((draft.currentWeightKg ?? 60) * 2),
            mealPlan: meals,
            workoutPlan: workouts
        )
    }

    func defaultTrainingDays(for count: Int) -> [Weekday] {
        switch count {
        case 1: return [.wednesday]
        case 2: return [.monday, .thursday]
        case 3: return [.monday, .wednesday, .friday]
        case 4: return [.monday, .tuesday, .thursday, .friday]
        case 5: return [.monday, .tuesday, .wednesday, .thursday, .friday]
        case 6: return [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        default: return Weekday.allCases
        }
    }

    private func applyDraft(to profile: UserProfile?) {
        guard let profile else { return }
        profile.nickname = draft.nickname ?? profile.nickname
        profile.primaryGoal = draft.primaryGoal ?? profile.primaryGoal
        profile.gender = draft.gender ?? profile.gender
        profile.birthDate = draft.birthDate ?? profile.birthDate
        profile.heightCm = draft.heightCm ?? profile.heightCm
        profile.targetWeightKg = draft.targetWeightKg
        profile.targetDate = draft.targetDate
        profile.occupation = draft.occupation ?? profile.occupation
        profile.cookingAbility = draft.cookingAbility ?? profile.cookingAbility
        profile.dailyBudget = draft.dailyBudget
        profile.trainingExperience = draft.trainingExperience ?? profile.trainingExperience
        profile.trainingVenue = draft.trainingVenue
        profile.availableEquipment = draft.availableEquipment
        profile.trainingDaysPerWeek = draft.trainingDaysPerWeek ?? profile.trainingDaysPerWeek
        profile.sessionDurationMin = draft.sessionDurationMin ?? profile.sessionDurationMin
        profile.injuriesOrLimitations = draft.injuriesOrLimitations ?? ""
        if draft.preferredTrainingDays.isEmpty == false {
            profile.preferredTrainingDays = draft.preferredTrainingDays
        }
        if let notes = draft.freeformNotes, notes.isEmpty == false {
            profile.freeformNotes = notes
        }
        profile.dietaryRestrictions = draft.dietaryRestrictions
        profile.updatedAt = .now
    }

    private func seedDraft(from profile: UserProfile) {
        draft.nickname = profile.nickname.isEmpty ? nil : profile.nickname
        draft.primaryGoal = profile.primaryGoal
        draft.gender = profile.gender
        draft.birthDate = profile.birthDate
        draft.heightCm = profile.heightCm == 0 ? nil : profile.heightCm
        draft.targetWeightKg = profile.targetWeightKg
        draft.targetDate = profile.targetDate
        draft.occupation = profile.occupation == .other ? nil : profile.occupation
        draft.cookingAbility = profile.cookingAbility
        draft.dailyBudget = profile.dailyBudget
        draft.trainingExperience = profile.trainingExperience
        draft.trainingVenue = profile.trainingVenue
        draft.availableEquipment = profile.availableEquipment
        draft.trainingDaysPerWeek = profile.trainingDaysPerWeek
        draft.sessionDurationMin = profile.sessionDurationMin
        draft.injuriesOrLimitations = profile.injuriesOrLimitations.isEmpty ? nil : profile.injuriesOrLimitations
        draft.preferredTrainingDays = profile.preferredTrainingDays
        draft.freeformNotes = profile.freeformNotes
        draft.dietaryRestrictions = profile.dietaryRestrictions
    }
}

struct GeneratedPlanResponse: Codable, Equatable {
    var analysis: String
    var weeklyCalorieTarget: Int
    var weeklyProteinTarget: Int
    var mealPlan: [GeneratedMealPlanItem]
    var workoutPlan: [GeneratedWorkoutPlanItem]
}

struct GeneratedMealPlanItem: Codable, Equatable {
    var weekday: Weekday
    var mealType: MealType
    var title: String
    var calories: Double
    var proteinG: Double
    var carbsG: Double
    var fatG: Double
    var description: String
    var tags: [String]
    var alternatives: [GeneratedAlternative]
}

extension GeneratedMealPlanItem {
    enum CodingKeys: String, CodingKey {
        case weekday, mealType, title, calories, calutes, proteinG, carbsG, fatG, description, tags, alternatives
    }
}

extension GeneratedMealPlanItem {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        weekday = try container.decode(Weekday.self, forKey: .weekday)
        title = (try? container.decode(String.self, forKey: .title)) ?? ""
        calories = Self.decodeLossyDouble(from: container, primary: .calories, fallback: .calutes)
        proteinG = Self.decodeLossyDouble(from: container, primary: .proteinG)
        carbsG = Self.decodeLossyDouble(from: container, primary: .carbsG)
        fatG = Self.decodeLossyDouble(from: container, primary: .fatG)
        description = (try? container.decode(String.self, forKey: .description)) ?? ""
        tags = (try? container.decode([String].self, forKey: .tags)) ?? []
        alternatives = (try? container.decode([GeneratedAlternative].self, forKey: .alternatives)) ?? []

        let rawMealType = (try? container.decode(String.self, forKey: .mealType)) ?? MealType.breakfast.rawValue
        mealType = Self.mapMealType(rawMealType)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(weekday, forKey: .weekday)
        try container.encode(mealType, forKey: .mealType)
        try container.encode(title, forKey: .title)
        try container.encode(calories, forKey: .calories)
        try container.encode(proteinG, forKey: .proteinG)
        try container.encode(carbsG, forKey: .carbsG)
        try container.encode(fatG, forKey: .fatG)
        try container.encode(description, forKey: .description)
        try container.encode(tags, forKey: .tags)
        try container.encode(alternatives, forKey: .alternatives)
    }

    private static func mapMealType(_ raw: String) -> MealType {
        switch raw.lowercased() {
        case "brunch": return .breakfast
        case "snack", "tea", "dessert": return .snack
        case "dinner", "supper": return .dinner
        default: return MealType(rawValue: raw.lowercased()) ?? .lunch
        }
    }

    private static func decodeLossyDouble(
        from container: KeyedDecodingContainer<CodingKeys>,
        primary: CodingKeys,
        fallback: CodingKeys? = nil
    ) -> Double {
        if let value = try? container.decode(Double.self, forKey: primary) {
            return value
        }
        if let fallback, let value = try? container.decode(Double.self, forKey: fallback) {
            return value
        }
        if let value = try? container.decode(Int.self, forKey: primary) {
            return Double(value)
        }
        if let fallback, let value = try? container.decode(Int.self, forKey: fallback) {
            return Double(value)
        }
        return 0
    }
}

struct GeneratedWorkoutPlanItem: Equatable {
    var weekday: Weekday
    var sessionTitle: String
    var workoutType: WorkoutType
    var isRestDay: Bool
    var plannedDurationMin: Int
    var exercises: [ExerciseTemplate]
    var notes: String
    var tags: [String]
}

extension GeneratedWorkoutPlanItem: Codable {
    enum CodingKeys: String, CodingKey {
        case weekday, sessionTitle, workoutType, isRestDay, plannedDurationMin, exercises, notes, tags
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weekday            = try c.decode(Weekday.self, forKey: .weekday)
        sessionTitle       = try c.decode(String.self, forKey: .sessionTitle)
        let typeRaw        = (try? c.decode(String.self, forKey: .workoutType)) ?? "strength"
        workoutType        = WorkoutType(rawValue: typeRaw) ?? Self.mapWorkoutType(typeRaw)
        isRestDay          = (try? c.decode(Bool.self,   forKey: .isRestDay))          ?? false
        plannedDurationMin = (try? c.decode(Int.self,    forKey: .plannedDurationMin)) ?? 60
        exercises          = (try? c.decode([ExerciseTemplate].self, forKey: .exercises)) ?? []
        notes              = (try? c.decode(String.self, forKey: .notes)) ?? ""
        tags               = (try? c.decode([String].self, forKey: .tags)) ?? []
    }

    /// LLM 有时输出非标准 workoutType 字符串，在此做容错映射
    private static func mapWorkoutType(_ raw: String) -> WorkoutType {
        switch raw.lowercased() {
        case "mixed", "hiit", "circuit", "functional": return .strength
        case "mobility", "yoga", "stretch", "flexibility": return .flexibility
        case "sport", "game", "outdoor": return .sport
        case "rest", "recovery", "active_recovery": return .rest
        default: return .cardio
        }
    }
}

struct GeneratedAlternative: Equatable {
    var title: String
    var reason: String

    init(title: String, reason: String) {
        self.title = title
        self.reason = reason
    }
}

extension GeneratedAlternative: Codable {
    private enum CodingKeys: String, CodingKey { case title, reason }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title  = (try? c.decode(String.self, forKey: .title))  ?? ""
        reason = (try? c.decode(String.self, forKey: .reason)) ?? ""
    }
}

private extension Weekday {
    var displayName: String {
        switch self {
        case .monday: "周一"
        case .tuesday: "周二"
        case .wednesday: "周三"
        case .thursday: "周四"
        case .friday: "周五"
        case .saturday: "周六"
        case .sunday: "周日"
        }
    }
}
