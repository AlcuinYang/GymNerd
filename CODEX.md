# GymNerd — Codex 开发指令【已归档 2026-07-04】

> ⚠️ **本文件已归档，仅作历史参考，内容大量过时（Phase2View 已拆分、工具已扩至 14 个等）。**
> ⚠️ **编码 Agent 请读 `AGENTS.md`（session 规则）+ `TASKS.md`（当前任务），不要执行本文件中的任何任务。**

---

## 全局规则（每次任务都必须遵守）

```
1. 最低支持版本：iOS 17，Swift 5.9+，SwiftUI
2. 无第三方依赖：网络用 URLSession，数据库用 SwiftData，图表用 Swift Charts
3. 并发模型：全部用 async/await + AsyncThrowingStream，禁止 DispatchQueue 和 Completion Handler
4. 依赖注入：所有 Service 通过 AppContainer 传入，禁止单例（除 AppContainer 本身）
5. API Key 只存 Keychain，禁止写入 SwiftData、UserDefaults 或代码
6. 错误类型：LLM 调用错误必须区分 networkError / invalidAPIKey / modelNotSupported / rateLimited
7. 语言：用户界面文字、Prompt、注释全部用中文；Swift 标识符用英文
8. 不写 TODO / FIXME / placeholder，要么实现要么不写
9. 每个文件顶部注释：// GymNerd · [模块名] · [文件功能一句话说明]
10. SwiftData Model 类用 @Model，值类型用 struct，枚举用 enum，协议用 protocol
```

### 测试原则

**写测试的模块**（有纯逻辑，值得测）：
- `NudgeEngine` — 条件判断复杂，边界情况多
- `ProfileCompletenessService` — 评分算法有明确输入输出
- `ContextBuilder` — 模板拼装格式直接影响 AI 理解
- `ExportManager` — 数据格式精确性要求高

**不写测试的模块**（测试性价比低）：
- SwiftUI 视图 — 改 UI 就要改测试，维护成本高
- LLMProvider 实现 — 需要真实 API Key，mock 价值低
- SwiftData 模型 — 只是 schema 声明，无逻辑

**测试文件位置**：`GymNerdTests/` 目录，文件名对应被测类，如 `NudgeEngineTests.swift`。

**测试规范**：
```
- 用 Swift Testing（@Test，#expect）而非 XCTest
- 每个测试方法名用中文描述意图：@Test("热量超标时不触发 waterBehind Nudge")
- 不 mock SwiftData，用 ModelContainer(isStoredInMemoryOnly: true) 内存模式
- 每个测试独立，setUp/tearDown 清空数据
```

---

## Sprint 1 — 骨架 & AI 层

### 任务 1-A：初始化项目结构

**目标**：创建符合 DESIGN.md 第九节文件结构的 Xcode 项目骨架。

**要做的事**：
1. 创建 `GymNerd.xcodeproj`，Bundle ID `com.gymnerd.app`，最低版本 iOS 17
2. 按以下结构创建空文件夹和占位 Swift 文件（每个文件只有注释和 import，不写实现）：
   ```
   GymNerd/
   ├── App/GymNerdApp.swift
   ├── App/AppContainer.swift
   ├── Features/Onboarding/
   ├── Features/Dashboard/
   ├── Features/MealLog/
   ├── Features/WorkoutLog/
   ├── Features/Plan/
   ├── Features/Hydration/
   ├── Features/Progress/
   ├── Features/Chat/
   ├── Features/Settings/
   ├── Domain/Services/
   ├── Domain/Models/
   ├── Data/SwiftData/Models/
   ├── Data/SwiftData/GymNerdSchema.swift
   ├── Data/Export/ExportManager.swift
   ├── AI/LLMProvider.swift
   ├── AI/LLMRouter.swift
   ├── AI/Providers/
   ├── AI/Agent/
   ├── AI/Agent/Tools/
   ├── AI/Prompts/
   └── Shared/UI/
   ```
3. `GymNerdApp.swift`：入口，创建 `AppContainer` 并注入环境
4. `AppContainer.swift`：持有所有 Service 实例，用 `@Observable` 或 `ObservableObject`

**不要做**：不要实现任何 Service，不要写 UI，只是骨架。

---

### 任务 1-B：SwiftData 数据模型

**目标**：实现 `Data/SwiftData/Models/` 下所有 `@Model` 类。

**参考**：DESIGN.md 第四节（4.1 ~ 4.7）。

**要实现的文件**：
- `UserProfile.swift` — 见 DESIGN.md 4.1，包含所有字段和枚举
- `BodyMetric.swift` — 见 DESIGN.md 4.2
- `MealLog.swift` + `FoodItem.swift` — 见 DESIGN.md 4.3
- `WorkoutLog.swift` + `ExerciseRecord.swift` + `SetRecord.swift` — 见 DESIGN.md 4.4
- `ConversationSession.swift` + `ChatMessage.swift` — 见 DESIGN.md 4.5
- `Plan.swift` — 见 DESIGN.md 4.6（容器，持有 MealCard 和 WorkoutCard 数组）
- `MealCard.swift` + `WorkoutCard.swift` + `CardAlternative.swift` + `ExerciseTemplate.swift` — 见 DESIGN.md 4.6
- `HydrationLog.swift` — 见 DESIGN.md 4.7

**枚举定义**（放在 `Domain/Models/` 下对应文件）：
```
Gender.swift          — male / female / other
Goal.swift            — loseWeight / gainMuscle / maintain / recomposition
ActivityLevel.swift   — sedentary / light / moderate / active / veryActive
OccupationType.swift  — student / office / physical / freelance / other
CookingAbility.swift  — none / basic / intermediate / advanced
TrainingLevel.swift   — beginner / intermediate / advanced
Equipment.swift       — gym / dumbbells / barbell / bodyweight / resistanceBand / etc.
DietaryRestriction.swift — vegetarian / vegan / halal / lactoseFree / glutenFree / etc.
MealType.swift        — breakfast / lunch / dinner / snack
WorkoutType.swift     — strength / cardio / flexibility / sport
DataSource.swift      — manual / healthKit / photo / chat / reminder
PlanType.swift        — diet / workout / combined
SessionType.swift     — onboarding / dailyChat / planGeneration / mealAnalysis
Weekday.swift         — monday / tuesday / ... / sunday
OnboardingPhase.swift — phase0 / phase1 / phase2 / phase3 / phase4 / phase5 / phase6 / phase7
```

**`GymNerdSchema.swift`**：
```swift
// 注册所有 @Model 类型到 ModelContainer
let schema = Schema([
    UserProfile.self,
    BodyMetric.self,
    MealLog.self,
    WorkoutLog.self,
    ConversationSession.self,
    Plan.self,
    MealCard.self,
    WorkoutCard.self,
    HydrationLog.self
])
```

**要求**：
- 所有 `Codable` 结构体（FoodItem 等）存为 SwiftData 模型的 `Data` 或用 `@Attribute(.transformable)`
- 日期字段全部用 `Date` 类型
- 可选字段加 `?`，有默认值的字段直接赋值

---

### 任务 1-C：LLMProvider 协议 & 数据结构

**目标**：实现 `AI/LLMProvider.swift` 协议和相关数据类型。

**参考**：DESIGN.md 3.2 节。

**要实现的内容**：

```swift
// ChatMessage：对话消息
struct ChatMessage: Codable {
    enum Role: String, Codable { case system, user, assistant, tool }
    var role: Role
    var content: String
    var toolCallId: String?   // tool 角色时使用
    var toolName: String?
}

// ChatConfig：请求配置
struct ChatConfig {
    var temperature: Double = 0.7
    var maxTokens: Int = 2048
    var stream: Bool = true
}

// AgentToolDefinition：工具描述（传给 LLM）
struct AgentToolDefinition {
    var name: String
    var description: String
    var parametersSchema: [String: Any]
}

// LLMStreamEvent：流式响应事件
enum LLMStreamEvent {
    case text(String)
    case toolCall(id: String, name: String, arguments: String)
    case toolCallDelta(id: String, delta: String)
    case done
}

// LLMError：错误类型
enum LLMError: LocalizedError {
    case networkError(underlying: Error)
    case invalidAPIKey
    case modelNotSupported(model: String)
    case rateLimited
    case invalidResponse(String)
}

// LLMProvider 协议
protocol LLMProvider {
    var name: String { get }
    var baseURL: URL { get }
    var defaultModel: String { get }
    var supportsVision: Bool { get }
    var supportsToolUse: Bool { get }

    func chat(
        messages: [ChatMessage],
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error>

    func chatWithTools(
        messages: [ChatMessage],
        tools: [AgentToolDefinition],
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error>

    func analyzeImage(
        _ imageData: Data,
        prompt: String
    ) async throws -> String
}
```

---

### 任务 1-D：OpenAI Compatible Provider

**目标**：实现 `AI/Providers/OpenAICompatibleProvider.swift`，一份代码复用于 Kimi / DeepSeek / Qwen / GLM / Doubao / Ollama / 自定义。

**参考**：DESIGN.md 3.1 节 Provider 列表。

**要实现的内容**：

1. `ProviderConfig.swift`：
```swift
struct ProviderConfig: Codable {
    var providerType: ProviderType  // openai / anthropic / openaiCompatible / custom
    var name: String
    var baseURL: URL
    var apiKey: String              // 运行时从 Keychain 读，此处为空
    var model: String
    var visionModel: String?
    var supportsToolUse: Bool
    var supportsVision: Bool
}

enum ProviderType: String, Codable {
    case openai, anthropic, kimi, deepseek, qwen, glm, doubao, ollama, custom
}
```

2. `OpenAICompatibleProvider.swift`：
   - 实现 `LLMProvider` 协议
   - `chat()` 方法：POST 到 `{baseURL}/chat/completions`，headers 含 `Authorization: Bearer {apiKey}`，body 为 OpenAI 格式 JSON，解析 SSE 流
   - `chatWithTools()` 方法：同上，body 中增加 `tools` 数组（OpenAI function calling 格式）
   - `analyzeImage()` 方法：构建含 base64 图片的 messages，发送普通请求（非流式）
   - SSE 解析：逐行读取 `data: {...}` 或 `data: [DONE]`，映射为 `LLMStreamEvent`
   - 错误映射：HTTP 401 → `invalidAPIKey`，HTTP 429 → `rateLimited`，网络错误 → `networkError`

3. **Keychain 工具**（`Shared/Extensions/Keychain.swift`）：
   - `static func save(key: String, value: String)`
   - `static func load(key: String) -> String?`
   - `static func delete(key: String)`
   - key 格式：`com.gymnerd.apikey.{providerType}`

---

### 任务 1-E：Anthropic Provider

**目标**：实现 `AI/Providers/AnthropicProvider.swift`，处理 Claude 原生 API 格式差异。

**Claude API 特殊处理**：
- Header：`x-api-key: {apiKey}`，`anthropic-version: 2023-06-01`，`content-type: application/json`
- 没有 `Authorization: Bearer` 头
- 请求 body 结构与 OpenAI 不同：`model`, `max_tokens`, `messages`, `system`（系统提示单独字段）
- tool_use 格式与 OpenAI function calling 不同，需要分别处理
- SSE 事件类型：`content_block_delta`（含 `delta.type: text_delta` 或 `input_json_delta`）

**要求**：输出统一转换为 `LLMStreamEvent`，调用方无感知。

---

### 任务 1-F：LLMRouter

**目标**：实现 `AI/LLMRouter.swift`。

```swift
@Observable class LLMRouter {
    var primaryProvider: (any LLMProvider)?   // 对话 & 规划
    var visionProvider: (any LLMProvider)?    // 图像识别

    // 对话（走 primaryProvider）
    func chat(messages: [ChatMessage], config: ChatConfig) -> AsyncThrowingStream<LLMStreamEvent, Error>

    // 带工具的对话（走 primaryProvider，若不支持 toolUse 则自动降级）
    func chatWithTools(messages: [ChatMessage], tools: [AgentToolDefinition], config: ChatConfig) -> AsyncThrowingStream<LLMStreamEvent, Error>

    // 图像分析（走 visionProvider，若未配置则抛 modelNotSupported）
    func analyzeImage(_ imageData: Data, prompt: String) async throws -> String

    // 降级检测
    var primarySupportsToolUse: Bool
}
```

**降级逻辑**：`chatWithTools` 被调用时，若 `primaryProvider.supportsToolUse == false`，返回的流中不会有 `toolCall` 事件，由上层 `ChatAgentService` 负责切换到 JSON 提取模式。

---

## Sprint 2 — Onboarding ✅ 已完成

### 任务 2-A：Onboarding Prompts & UserProfileDraft

**目标**：实现 `AI/Prompts/OnboardingPrompts.swift`，包含 **2 个 Prompt**（Phase 4 自由对话 + Phase 6 计划生成）和 Onboarding 中间状态结构体。

**参考**：DESIGN.md 5.3 节（Prompt 策略）。

**注意**：Phase 0-3 是纯 UI 问卷，不消耗 LLM，**不需要 Prompt**。

```swift
// AI/Prompts/OnboardingPrompts.swift

// Onboarding 中间状态（尚未写入 SwiftData，全部用可选值）
struct UserProfileDraft {
    var primaryGoal: Goal?
    var gender: Gender?
    var birthDate: Date?
    var heightCm: Double?
    var currentWeightKg: Double?
    var targetWeightKg: Double?
    var targetDate: Date?
    var occupation: OccupationType?
    var cookingAbility: CookingAbility?
    var dietaryRestrictions: [DietaryRestriction] = []
    var dailyBudget: Double?
    var trainingExperience: TrainingLevel?
    var availableEquipment: [Equipment] = []
    var trainingDaysPerWeek: Int?
    var sessionDurationMin: Int?
    var injuriesOrLimitations: String?
    var freeformNotes: String?      // Phase 4 自由对话提取的补充信息
}

struct OnboardingPrompts {

    // Phase 4 — 自由对话开场白
    // draft 是问卷已收集的数据，AI 据此个性化开场
    static func phase4SystemPrompt(draft: UserProfileDraft) -> String

    // Phase 6 — 计划生成（返回严格 JSON + 中文简析）
    // healthKitSummary 可为 nil（用户跳过 HealthKit）
    // freeformNotes 可为 nil（用户跳过 Phase 4）
    static func phase6PlanGenerationPrompt(
        draft: UserProfileDraft,
        healthKitSummary: String?,
        freeformNotes: String?
    ) -> String
}
```

**phase4SystemPrompt 要求**（必须体现在生成的 Prompt 中）：
- 开场白基于 draft 数据个性化，不要千篇一律（如"你是上班族，外卖可能比较多，想多了解一下..."）
- 告知用户这是可选的自由补充环节
- 每轮只问 1 个问题，保持轻松不烦人
- 用户说"没了"/"跳过"/"不用了"时礼貌结束，返回特殊标记 `<!--PHASE4_DONE-->`
- 每条 AI 回复末尾输出用户不可见的 JSON 块：`<!--PROFILE_UPDATE: {...} -->`（仅在确实提取到字段时输出）

**phase6PlanGenerationPrompt 要求**：
- 严格按 DESIGN.md 5.3 节 Phase 6 Prompt 中的 JSON Schema 输出
- mealPlan 覆盖 7 天 × 3-4 餐（根据用户偏好决定是否含加餐）
- workoutPlan 覆盖 7 天（休息日 isRestDay: true，exercises 为空数组）
- 每张 MealCard 必须有 1-3 个 alternatives
- 输出完整 JSON 后，追加简短中文分析（100 字以内）

---

### 任务 2-B：Onboarding 视图（问卷风格）

**目标**：实现 `Features/Onboarding/` 下的所有视图。

**参考**：DESIGN.md 5.2（阶段 & 每屏问题列表）、10.5（Onboarding 视觉风格）。

**视觉规范总结**（必须按此实现，不可简化）：
- 背景色：`Color(.systemGroupedBackground)`（= #F2F2F7 浅灰）
- 进度条：顶部，Brand 色，高度 4pt，圆角 `.capsule`，动画平滑推进
- 问题标题：SF Pro Rounded Bold 28pt，左对齐
- 选择卡片：白底，圆角 20pt，阴影 color=rgba(0,0,0,0.05) radius=8 y=2，选中态 Brand 色边框 1.5pt + `Color.brandLight` 背景 + `.medium` 触感
- CTA 按钮：Brand 背景，全宽，圆角 20pt，高度 52pt，固定在底部安全区上方，未满足条件时禁用（灰色）

**文件列表**：
```
Features/Onboarding/
├── OnboardingView.swift              # 总容器，根据 phase 切换子视图
├── OnboardingViewModel.swift         # 管理 phase 流转、UserProfileDraft、LLM 调用
└── Phases/
    ├── Phase0View.swift              # 选择接入方式（BYOK / VIP）
    ├── Phase1View.swift              # 目标 & 基础信息（多屏问卷）
    ├── Phase2View.swift              # 生活方式（多屏问卷）
    ├── Phase3View.swift              # 训练背景（多屏问卷）
    ├── Phase4View.swift              # 还有什么要说的？（LLM 自由对话，可跳过）
    ├── Phase5View.swift              # HealthKit 授权
    ├── Phase6View.swift              # AI 流式输出计划
    └── Phase7View.swift              # 计划确认 & 进入主界面
```

**OnboardingViewModel**（关键状态）：
```swift
@Observable class OnboardingViewModel {
    var phase: OnboardingPhase = .phase0
    var draft = UserProfileDraft()
    var currentSubStep: Int = 0         // Phase 1-3 内部的第几屏
    var phase4Messages: [ChatMessage] = []
    var phase4Done: Bool = false
    var generatedPlan: GeneratedPlanResponse? = nil  // Phase 6 解析结果

    // Phase 内部子步骤总数
    func totalSubSteps(for phase: OnboardingPhase) -> Int
    // 前进/后退
    func advance()
    func goBack()
}
```

---

**Phase0View 细节**：
- 两张大选择卡：「我自己有 API Key 🔑」和「帮我搞定 ✨（VIP）」
- 选中卡：Brand 色边框 1.5pt + brandLight 背景 + `.medium` impact
- 选 BYOK 后展开：Provider Picker（Kimi / DeepSeek / Qwen / GLM / Doubao / OpenAI / 自定义）+ API Key SecureField + 模型名称输入框
- 「验证并继续」按钮：发一条测试请求（`chat([.init(role:.user, content:"hi")])` 取前几个字符即可），成功才能继续；失败展示内联错误文字

---

**Phase1View 多屏结构**（`currentSubStep` 驱动，用 `TabView` + `.tabViewStyle(.page)` 实现水平滑动，禁用用户手势滑动，只允许按钮推进）：

| subStep | 问题 | 控件 |
|---------|------|------|
| 0 | 你最主要的健康目标是什么？ | `OptionCardGroup`（单选）：减脂/增肌/维持/体型重组 |
| 1 | 你的性别是？ | `OptionCardGroup`（单选）：男/女/其他 |
| 2 | 你的生日是？ | `DatePicker` 轮式，仅年月日 |
| 3 | 你的身高是？ | 大数字 + 步进按钮（±1cm）+ 直接键盘输入 |
| 4 | 你现在的体重是？ | 大数字 + 步进按钮（±0.5kg）|
| 5 | 你的目标体重是？（仅减脂/增肌显示） | 大数字 + 步进按钮 + 「暂无目标」跳过链接 |
| 6 | 希望什么时候达成？（有目标体重时显示） | `OptionCardGroup`：1个月/3个月/6个月/1年 + 「暂不确定」跳过 |

---

**Phase2View 多屏结构**：

| subStep | 问题 | 控件 |
|---------|------|------|
| 0 | 你的职业 / 日常活动强度？ | `OptionCardGroup`（单选）：学生📚 / 久坐上班族💼 / 轻度体力劳动🚶 / 重度体力劳动🔩 / 自由职业🏠 |
| 1 | 你的烹饪能力？ | `OptionCardGroup`（单选）：完全不会🤷 / 简单料理🍳 / 家常菜👨‍🍳 / 厨艺不错🍽 |
| 2 | 有哪些饮食偏好 / 限制？ | `OptionCardGroup`（多选）：无限制 / 素食 / 清真 / 乳糖不耐 / 低碳 / 低脂 + 「其他」文字输入 |
| 3 | 每天餐食预算大约是？ | 金额输入（元/天）+ 「不限制」跳过链接 |

---

**Phase3View 多屏结构**：

| subStep | 问题 | 控件 |
|---------|------|------|
| 0 | 你的训练经验？ | `OptionCardGroup`（单选）：健身小白🌱 / 断续训练🌿 / 坚持1年+💪 / 运动老手🏆 |
| 1 | 你能用到哪些器材？ | `OptionCardGroup`（多选）：无器材 / 哑铃 / 杠铃 / 商业健身房 / 家用训练架 |
| 2 | 每周训练几天？每次多久？ | 两行步进器（天数 1-7 / 时长 30/45/60/90/120 分钟）|
| 3 | 有受伤或身体限制吗？ | `TextEditor`（多行输入）+ 「没有」跳过链接 |

---

**OptionCardGroup 组件**（在 `Shared/UI/OptionCardGroup.swift` 实现，供 Phase1-3 复用）：
```swift
// 单选
OptionCardGroup(options: [...], selection: $binding) { option in
    OptionCard(emoji: option.emoji, label: option.label)
}

// 多选
OptionCardGroup(options: [...], selections: $bindingSet) { option in
    OptionCard(emoji: option.emoji, label: option.label)
}
```
每张 `OptionCard`：白底 #FFFFFF，圆角 20pt，内边距 H:20pt V:16pt，左侧 emoji 28pt，右侧单/多选圈，选中态 brandLight 背景 + Brand 色边框 1.5pt + `.medium` impact + scale(0.98) spring 动画。

---

**Phase4View 细节**（LLM 自由对话，可跳过）：
- 顶部：跳过按钮（右上角，Text Secondary 色，「直接生成计划」）
- 中部：对话气泡列表（与主 Chat 界面完全相同的气泡样式）
- AI 打字动画：三点跳动（收到 `.done` 前显示）
- 底部：输入框 + 发送按钮
- 流式输出中解析 `<!--PROFILE_UPDATE: {...} -->` → 更新 `draft.freeformNotes`
- 收到 `<!--PHASE4_DONE-->` 标记 → 自动展示「继续」按钮（底部浮现）
- 首次打开时自动发送 AI 开场白（调用 `phase4SystemPrompt`，model 调用，流式展示）

---

**Phase5View 细节**（HealthKit）：
- 中央插图：设备 frame 内展示 Apple Health 图标 + 双向箭头 + 应用图标（SF Symbols 拼接即可，不用真实插图）
- 说明文字：「我们建议开启所有健康类别以获得最佳体验」
- 隐私声明：「我们不会将你的健康信息出售或共享给第三方」+ 🔒 图标
- 两个按钮：「继续」（调用 HealthKitService.requestAuthorization()）、「跳过」（跳到 Phase6）

---

**Phase6View 细节**（AI 流式生成计划）：
- 全屏，轻量 Brand 色渐变背景（opacity 0.06）
- 居中：SF Symbols `sparkles` 动画（`.symbolEffect(.variableColor)`）
- 流式文字区域：滚动显示 AI 回复文字（Markdown 不做解析，纯文字即可）
- 完成后（收到 `.done`）：解析 JSON 写入 SwiftData → 展示「查看计划 →」按钮
- 失败时：展示错误横幅 + 「重试」按钮

JSON 解析逻辑：用正则从 AI 回复中提取 `{ ... }` 块（第一个完整 JSON 对象），解析为计划数据，创建 `Plan` + 对应 `MealCard[]` + `WorkoutCard[]` 写入 ModelContext。

---

**Phase7View 细节**（确认进入主界面）：
- 展示「计划已就绪」大标题 + 计划卡片预览（前3张 MealCard 名称列表）
- 底部唯一按钮「开始使用 GymNerd」→ 设置 `UserProfile.onboardingCompleted = true` → 切换到主 TabView

---

### 任务 2-C：HealthKit Service

**目标**：实现 `Domain/Services/HealthKitService.swift`。

**参考**：DESIGN.md 第七节。

**要实现的方法**：
```swift
class HealthKitService {
    func requestAuthorization() async throws
    func fetchRecentWeights(days: Int) async throws -> [BodyMetric]
    func fetchRecentWorkouts(days: Int) async throws -> [WorkoutLog]
    func fetchSleepHours(for date: Date) async throws -> Double?
    func fetchStepCount(for date: Date) async throws -> Double?
    func fetchActiveCalories(for date: Date) async throws -> Double?
    func writeWeight(_ kg: Double, date: Date) async throws
    func writeDietaryCalories(_ kcal: Double, date: Date) async throws
    func writeDietaryWater(_ ml: Double, date: Date) async throws
    // 监听训练结束（用于喝水提醒触发）
    func startWorkoutObserver(onWorkoutEnd: @escaping () -> Void)
}
```

---

## Sprint 3 — 主功能界面

### Sprint 3 Checklist

- [x] 3-A：CloudKit 同步接入
- [x] 3-B：设计系统
- [x] 3-C：Dashboard 视图
- [x] 3-D：计划（Plan）视图
- [x] 3-E：饮食 & 训练记录视图
- [x] 3-F：饮水模块
- [x] 3-G：Progress 视图
- [x] 3-H：ExportManager

### [x] 任务 3-A：CloudKit 同步接入（先做，影响 ModelContainer 配置）

**目标**：接入 SwiftData + CloudKit 自动同步，并在 Settings 加入开关。

**前置条件**：Xcode 项目需开启 iCloud capability + CloudKit（在 Signing & Capabilities 中添加）。

**AppContainer.swift 修改**：
```swift
// 根据用户设置决定是否启用 CloudKit
static func makeModelContainer(cloudSyncEnabled: Bool) throws -> ModelContainer {
    let schema = GymNerdSchema.schema
    let config: ModelConfiguration = cloudSyncEnabled
        ? ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        : ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
    return try ModelContainer(for: schema, configurations: config)
}
```

**Settings 中的 iCloud 开关**：
- 用 `UserDefaults` 存储 `iCloudSyncEnabled`（Bool，默认 `true`）
- 开关变更时需要重建 `ModelContainer`（提示用户重启 App 生效，或在 App 下次启动时生效）
- 未登录 iCloud 时开关置灰，显示说明"请先在系统设置中登录 Apple ID"

**CloudKit 兼容性要求**（@Model 类必须满足）：
- 所有属性必须是可选或有默认值（CloudKit 不支持非空约束）
- 检查现有模型，将没有默认值的非可选属性补上默认值
- `@Relationship` 的 `deleteRule` 保持 `.cascade` 不变

**不需要**：不需要自定义 CloudKit 容器，`.automatic` 会自动使用 App 的默认 iCloud 容器（`iCloud.com.gymnerd.app`）。

---

### [x] 任务 3-B：设计系统（先做，其他界面依赖）

**目标**：实现 `Shared/UI/` 下的设计 Token 和基础组件。

**`Shared/UI/DesignTokens.swift`**：
```swift
// 参考 DESIGN.md 10.1 的所有颜色和间距定义
extension Color {
    static let brandPrimary = Color(hex: "#1B2C4E")
    static let brandLight = Color(hex: "#EEF1F8")
    static let backgroundPrimary = Color(hex: "#FFFFFF")
    static let backgroundSecondary = Color(hex: "#F2F2F7")
    static let textPrimary = Color(hex: "#1A1A1A")
    static let textSecondary = Color(hex: "#6C6C70")
    // ... 其余颜色 Token
}

extension CGFloat {
    static let spacingXS: CGFloat = 4
    static let spacingSM: CGFloat = 8
    static let spacingMD: CGFloat = 12
    static let spacingLG: CGFloat = 16
    static let spacingXL: CGFloat = 20
    static let spacing2XL: CGFloat = 24
    static let spacing3XL: CGFloat = 32

    static let radiusSM: CGFloat = 8
    static let radiusMD: CGFloat = 12
    static let radiusLG: CGFloat = 16
    static let radiusXL: CGFloat = 20
}
```

**`Shared/UI/GNCard.swift`**：卡片容器组件
- 白底，圆角 12pt，阴影 `rgba(0,0,0,0.08) 0 2 12`
- 内边距 16pt
- 用法：`GNCard { content }`

**`Shared/UI/GNButton.swift`**：主按钮
- Brand 色背景，白色文字，圆角 20pt，高度 50pt

**`Shared/UI/GNProgressBar.swift`**：进度条
- 高度 6pt，圆角 full
- 颜色根据比例自动切换：<85% → Positive，85%~100% → Warning，>100% → Negative

**`Shared/UI/GNChip.swift`**：标签/Chip 组件，用于计划标签和快捷操作

**`Shared/Extensions/Color+Hex.swift`**：支持 `Color(hex: "#RRGGBB")` 初始化

---

### [x] 任务 3-C：Dashboard 视图

**目标**：实现 `Features/Dashboard/DashboardView.swift`。

**参考**：DESIGN.md 6.1、10.3（Dashboard 线框图）。

**布局**（ScrollView，垂直）：
1. 问候语 + 通知按钮（顶部）
2. 今日热量大卡（GNCard）：大数字 + 进度条 + 蛋白质/碳水/脂肪三栏
3. 训练卡 + 饮水卡（横排两栏 HStack）
4. 体重趋势迷你图（Swift Charts，近7天折线）
5. AI 每日建议（懒加载，显示加载骨架直到返回）

**数据来源**：从 `AppContainer` 获取当日 `MealLog` 总和、`WorkoutLog`、`HydrationLog` 总和、近7天 `BodyMetric`

---

### [x] 任务 3-D：计划（Plan）视图

**目标**：实现 `Features/Plan/` 下所有文件。

**参考**：DESIGN.md 6.3.5（卡片 UI 交互）、10.3（Plan 线框图）。

**PlanView.swift**：
- 顶部：周日期横向 Tab（可滑动），今日高亮
- 列表：当日 MealCard + WorkoutCard
- 右上角「生成新计划」按钮

**MealCardView.swift**（单张饮食卡）：
- 左侧拖拽手柄（≡，仅编辑模式下显示）
- 标题（餐类型 + 名称）+ 热量/蛋白质 + 标签 Chip 组
- 右侧勾选按钮（isCompleted 切换，`.medium` impact）
- 底部操作区：[临时替换] [换一个↻] [···更多]
- 长按进入内联编辑（热量/蛋白质数字可直接点击修改，`.rigid` impact）
- 右滑显示红色删除区（`.destructive`，需 Alert 二次确认）
- 完成态：Positive 绿色左边框 3pt
- 有临时替换时：Warning 橙色角标"今日已替换"

**WorkoutCardView.swift**（单张训练卡）：
- 左侧拖拽手柄（≡）
- 标题 + 动作列表（最多显示3条，超出折叠，展开后可内联编辑组数/次数/重量）
- 底部操作区：[临时替换] [换一个↻] [···更多]
- 「临时替换」：弹出简单输入框，记录实际完成的动作（写 WorkoutLog，不改 WorkoutCard）
- 休息日卡片：灰色主题，不显示操作按钮

**CardAlternativesSheet.swift**：
- 底部弹窗（`.presentationDetents([.medium])`）
- 列表展示 `CardAlternative` 数组（最多3个）+ 「让 AI 重新生成」入口
- 每条：标题 + 原因说明 + 热量 + 「选这个」按钮
- 「选这个」→ 更新 MealCard/WorkoutCard 内容，关闭弹窗，卡片内容刷新

**拖拽排序**（同一天内）：
- PlanView 使用 SwiftUI `List` + `.onMove`，或 `LazyVStack` + `.draggable`/`.dropDestination`
- 拖拽松手后更新对应卡片的 `sortOrder`，批量写入 ModelContext

---

### [x] 任务 3-E：饮食 & 训练记录视图

**目标**：实现 `Features/MealLog/` 和 `Features/WorkoutLog/`。

**MealLog 录入方式三选一**（见 DESIGN.md 6.2）：
- 拍照识别：调用相机 → 拿到 Data → 调用 `LLMRouter.analyzeImage()` → 解析 JSON → 填充表单
- 文字描述：输入框 → 调用 primaryProvider 解析 → 填充表单（使用 `MealAnalysisPrompts`）
- 手动录入：直接填写表单

**MealAnalysisPrompts.swift**（`AI/Prompts/`）：
- 文字解析 Prompt：让 LLM 从描述中提取食物列表和营养素，返回 JSON（见 DESIGN.md 6.2 识别 Prompt）
- 图像识别 Prompt：见 DESIGN.md 6.2

---

### [x] 任务 3-F：饮水模块

**目标**：实现 `Features/Hydration/`。

**HydrationView.swift**：
- 环形进度图（今日饮水 ml / 目标 ml）
- 快捷按钮：+200ml / +300ml / +500ml（点击直接写入 HydrationLog 并同步 HealthKit）
- 今日饮水记录列表（时间线样式）

**HydrationNotificationService.swift**（本地推送）：
- 读取 `UserProfile.hydrationReminderEnabled/IntervalMin/StartHour/EndHour`
- 使用 `UNUserNotificationCenter` 调度重复本地通知
- 通知文案随机从以下池中选取：
  ```
  "距离上次喝水已超过{n}小时，补充一杯吧"
  "今天还差 {remaining}ml，keep going"
  "训练结束后别忘了补水"
  "下午容易忘记喝水，现在来一杯？"
  ```
- 调用时机：App 启动、用户修改提醒设置、记录饮水后重置倒计时

---

### [x] 任务 3-G：Progress 视图

**目标**：实现 `Features/Progress/ProgressView.swift`。

**参考**：DESIGN.md 6.5、10.3（Progress 线框图）。

四个图表模块（均用 Swift Charts）：
1. 体重趋势折线图（时间范围选择器：7/30/90/全部）
2. 热量摄入柱状图（每日摄入 vs 目标线）
3. 训练频率热力点图（周视图，● 有训练 ○ 无训练）
4. 饮水完成率进度条（本周均值）

---

### [x] 任务 3-H：ExportManager

**目标**：实现 `Data/Export/ExportManager.swift`。

**参考**：DESIGN.md 第八节（导出格式）。

```swift
class ExportManager {
    func exportAllJSON(context: ModelContext) throws -> Data     // 全量 JSON
    func exportMealLogsCSV(context: ModelContext) throws -> Data  // 饮食 CSV
    func exportWorkoutLogsCSV(context: ModelContext) throws -> Data // 训练 CSV
}
```

JSON 结构严格按 DESIGN.md 8.1，CSV 格式按 DESIGN.md 8.2。

**测试用例**（`GymNerdTests/ExportManagerTests.swift`）：

```
@Test("JSON 导出包含所有顶层字段")
  插入 1 条 MealLog → exportAllJSON → 解析 JSON
  #expect 包含 exportedAt / userProfile / mealLogs / workoutLogs 字段

@Test("饮食 CSV 第一行是正确的表头")
  exportMealLogsCSV → 转 String → 取第一行
  #expect == "date,mealType,description,calories,protein(g),carbs(g),fat(g)"

@Test("饮食 CSV 行数等于 MealLog 数量加1（表头）")
  插入 3 条 MealLog → exportMealLogsCSV → 计算行数
  #expect == 4

@Test("空数据库导出 JSON 不崩溃")
  空 ModelContainer → exportAllJSON
  #expect 不抛出异常，mealLogs 为空数组
```

---

## Sprint 4 — Chat Agent

### 任务 4-A：AgentTool 协议 & ToolResult

**目标**：实现 `AI/Agent/AgentTool.swift`。

```swift
protocol AgentTool {
    var name: String { get }
    var description: String { get }
    var parametersSchema: [String: Any] { get }
    var definition: AgentToolDefinition { get }  // 自动生成，传给 LLM
    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult
}

struct ToolResult {
    let content: String             // 返回给 LLM 看的结果文字
    let userFacingCard: ActionCard? // nil 则不展示卡片
}

struct ActionCard {
    enum CardType { case mealLogged, workoutLogged, metricLogged, waterLogged, planUpdated }
    let type: CardType
    let title: String         // "已记录午餐"
    let detail: String        // "能量碗 · 约 500 kcal"
    let relatedId: UUID
    let canUndo: Bool
}

struct AgentContext {
    let modelContext: ModelContext
    let userProfile: UserProfile?
    let todaySummary: TodaySummary
    let activePlan: Plan?
    let currentDate: Date
}

struct TodaySummary {
    var totalCalories: Double
    var caloriesTarget: Double
    var proteinG: Double
    var workoutCompleted: Bool
    var waterMl: Int
    var waterTargetMl: Int
}
```

---

### 任务 4-B：全部 Agent 工具实现

**目标**：实现 `AI/Agent/Tools/` 下 9 个工具文件。

每个工具文件按以下模板：
```swift
// 工具名：log_meal
// 参数 Schema 和行为 见 AI/Prompts/chat_agent_test.md 第二节
struct LogMealTool: AgentTool {
    var name = "log_meal"
    var description = "记录用户已吃的一餐。用户描述吃了什么时立刻调用，无需确认。"
    var parametersSchema: [String: Any] = [ /* 见 chat_agent_test.md JSON Schema */ ]
    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        // 1. 解析 arguments（mealType, description, estimatedCalories 等）
        // 2. 创建 MealLog 对象并写入 context.modelContext
        // 3. 返回 ToolResult（content: 结果摘要文字, userFacingCard: ActionCard）
    }
}
```

**11 个工具**（参数 Schema 见 `AI/Prompts/chat_agent_test.md` 第二节）：
- `LogMealTool` — 写入 MealLog
- `LogWorkoutTool` — 写入 WorkoutLog
- `LogBodyMetricTool` — 写入 BodyMetric，同步 HealthKit
- `LogWaterTool` — 写入 HydrationLog，同步 HealthKit
- `GetTodaySummaryTool` — 读取今日数据，返回格式化文字
- `GetRecentLogsTool` — 查询近N天记录，返回摘要
- `GetActivePlanTool` — 读取当前 Plan，返回今日卡片内容
- `UpdatePlanCardTool` — 修改 MealCard 或 WorkoutCard（永久修改计划）
- `GeneratePlanTool` — 触发 PlanGenerationService 生成新计划
- `UpdateUserProfileTool` — 更新 UserProfile 单个字段（追加或覆盖），对话中检测到新约束时立刻调用
- `ScanPlanConflictsTool` — 扫描当前计划与最新 UserProfile 的冲突，返回冲突卡片列表

**`UpdateUserProfileTool` 参数 Schema：**
```json
{
  "type": "object",
  "properties": {
    "field": { "type": "string", "description": "UserProfile 字段名，如 dietaryRestrictions / injuriesOrLimitations" },
    "value": { "description": "新的字段值，类型与字段匹配" },
    "mode": { "type": "string", "enum": ["append", "overwrite"], "description": "append：追加到数组；overwrite：覆盖整个字段" }
  },
  "required": ["field", "value", "mode"]
}
```

**`ScanPlanConflictsTool` 返回格式：**
```json
{
  "conflicts": [
    { "cardId": "uuid", "weekday": "monday", "mealType": "lunch",
      "title": "牛肉饭", "conflictReason": "含牛肉，用户标记不吃牛肉" }
  ],
  "totalConflicts": 2
}
```

---

### 任务 4-C：ChatAgentService（Agent Loop）

**目标**：实现 `AI/Agent/ChatAgentService.swift`。

**Agent Loop 逻辑**（参考 DESIGN.md 六·五 Agent 执行循环）：

```swift
class ChatAgentService {
    // 主入口：发送用户消息，返回流式事件
    func send(
        userMessage: String,
        history: [ChatMessage],
        context: AgentContext
    ) -> AsyncThrowingStream<ChatAgentEvent, Error>
}

enum ChatAgentEvent {
    case textDelta(String)         // 流式文字 token
    case actionCard(ActionCard)    // 工具执行后的确认卡片
    case done
}
```

**实现要点**：
1. 用 `ContextBuilder` 构建含 System Prompt + 用户状态的完整 messages
2. 调用 `LLMRouter.chatWithTools()`
3. 若收到 `toolCall` 事件：暂停文字流 → 执行工具 → 将 tool result 追加到 messages → 再次调用 LLM
4. 若 `primarySupportsToolUse == false`：调用普通 `chat()`，解析回复中的 `<!--ACTION_START ... ACTION_END-->` 块，执行工具（降级模式）
5. 将 ActionCard 通过 `ChatAgentEvent.actionCard` 发出
6. **约束追加联动**：当工具执行包含 `UpdateUserProfileTool` 时，自动串联调用 `ScanPlanConflictsTool`；若有冲突，将冲突信息追加到 messages，LLM 会在回复中主动提示用户

**System Prompt 必须包含的规则（在 `AI/Prompts/ChatAgentPrompts.swift` 中定义）**：
```
约束追加规则：
  当用户提到任何饮食限制、身体限制、过敏、受伤等新信息时，
  立即调用 update_user_profile 记录，然后调用 scan_plan_conflicts 检查冲突，
  在回复中主动告知用户并询问是否需要调整计划。

话题漂移规则：
  核心话题（充分响应）：健身、饮食、营养、体重、睡眠、运动损伤、健康知识
  偏离话题（委婉引导）：与健康完全无关的话题
  → 简短承认，不展开，用一句话将话题引回健康相关
  → 每次漂移只引导一次，用户坚持则正常回应，不反复提醒
  → 示例："这个超出我的专业范围，不过你今天的训练完成了吗？"
```

---

### 任务 4-D：NudgeEngine & QuickActionProvider（含测试）

**目标**：实现 `Domain/Services/NudgeEngine.swift` 和 `Domain/Services/QuickActionProvider.swift`。

**参考**：DESIGN.md 6.3.1（Nudge 类型与触发条件）和 6.3.3（Chip 来源规则）。

**NudgeEngine**：
```swift
class NudgeEngine {
    func evaluate(context: AgentContext, currentHour: Int) -> [Nudge]
    // 最多返回 2 条，按优先级排序
    // 同一类型当日已 dismiss 的不再返回（UserDefaults 记录）
}

struct Nudge {
    enum NudgeType { case missedMeal(MealType), plannedWorkout, weightStale, waterBehind, profileGap, planExpiring, weeklyReview }
    let type: NudgeType
    let title: String
    let subtitle: String
    let primaryActionLabel: String
    let primaryActionBehavior: NudgeAction
    let dismissActionLabel: String?
}

enum NudgeAction {
    case preFillMessage(String)    // 预填消息发送到 Chat
    case callTool(String, [String: Any])  // 直接调用工具（如 +300ml）
    case openPlanGeneration        // 打开计划生成流程
    case openWeeklyReview          // 打开周回顾
}
```

**QuickActionProvider**：
```swift
class QuickActionProvider {
    func actions(context: AgentContext, currentHour: Int) -> [QuickAction]
    // 最多返回 6 个，按优先级排序，见 DESIGN.md 6.3.3
}

struct QuickAction {
    let label: String              // "记录午餐"
    let systemImage: String        // SF Symbol 名称
    let behavior: NudgeAction      // 复用 NudgeAction
}
```

**测试用例**（`GymNerdTests/NudgeEngineTests.swift`）：

```
// ── missedMeal ──
@Test("午餐时间后未记录午餐，触发 missedMeal 午餐 Nudge")
  构造 AgentContext：今日无 MealLog，currentHour = 14
  evaluate() 结果包含 .missedMeal(.lunch)

@Test("午餐已记录，不触发 missedMeal 午餐 Nudge")
  构造 AgentContext：今日有 lunch MealLog，currentHour = 14
  evaluate() 结果不包含 .missedMeal(.lunch)

@Test("早上8点不触发 missedMeal 午餐 Nudge（未到午餐时间）")
  构造 AgentContext：今日无 MealLog，currentHour = 8
  evaluate() 结果不包含 .missedMeal(.lunch)

// ── waterBehind ──
@Test("下午3点饮水不足目标40%，触发 waterBehind Nudge")
  构造 AgentContext：waterMl=600, waterTargetMl=2000, currentHour=15
  evaluate() 结果包含 .waterBehind

@Test("饮水已超目标，不触发 waterBehind Nudge")
  构造 AgentContext：waterMl=2100, waterTargetMl=2000, currentHour=15
  evaluate() 结果不包含 .waterBehind

// ── 上限 ──
@Test("同时满足多个条件时，最多返回2条 Nudge")
  构造满足所有 Nudge 条件的 AgentContext
  #expect evaluate().count <= 2

// ── weightStale ──
@Test("上次体重记录超过3天，触发 weightStale Nudge")
  构造 AgentContext：lastWeightDate = 4天前
  evaluate() 结果包含 .weightStale

@Test("今日已记录体重，不触发 weightStale Nudge")
  构造 AgentContext：lastWeightDate = 今日
  evaluate() 结果不包含 .weightStale
```

**测试用例**（`GymNerdTests/QuickActionProviderTests.swift`）：

```
@Test("早上8点返回记录早餐和记录体重 Chip")
  actions(context:, currentHour: 8)
  结果 label 包含 "记录早餐" 和 "记录体重"

@Test("下午6点返回记录晚餐和记录训练 Chip")
  actions(context:, currentHour: 18)
  结果 label 包含 "记录晚餐"

@Test("任何时间都包含兜底 Chip")
  actions(context:, currentHour: 3)  // 凌晨
  结果 label 包含 "今日进度"

@Test("返回数量不超过6个")
  构造所有条件都满足的 context
  #expect actions().count <= 6
```

---

### 任务 4-E：ContextBuilder（含测试）

**目标**：实现 `Domain/Services/ContextBuilder.swift`。

**功能**：在每次 LLM 请求前组装 `AgentContext` 并生成注入 System Prompt 的用户状态文本块。

```swift
class ContextBuilder {
    func buildContext(modelContext: ModelContext) async -> AgentContext
    func buildSystemPromptInjection(context: AgentContext) -> String
    // 输出格式见 DESIGN.md 六·五 AgentContext 注入模板
}
```

**测试用例**（`GymNerdTests/ContextBuilderTests.swift`）：

```
@Test("注入文本包含今日热量数据")
  构造 AgentContext：caloriesIn=1200, caloriesTarget=1800
  let text = buildSystemPromptInjection(context)
  #expect text.contains("1200")
  #expect text.contains("1800")

@Test("注入文本包含星期几")
  构造 AgentContext：currentDatetime 为周三
  let text = buildSystemPromptInjection(context)
  #expect text.contains("周三") || text.contains("Wednesday")

@Test("有 pendingNudges 时注入文本包含引导上下文")
  构造 AgentContext：pendingNudges 非空
  let text = buildSystemPromptInjection(context)
  #expect text.contains("用户刚刚触发的引导")

@Test("无 pendingNudges 时注入文本不含引导区块")
  构造 AgentContext：pendingNudges 为空
  let text = buildSystemPromptInjection(context)
  #expect !text.contains("用户刚刚触发的引导")

@Test("有 profileGaps 时注入文本包含待补全字段")
  构造 AgentContext：profileGaps = [.availableEquipment]
  let text = buildSystemPromptInjection(context)
  #expect text.contains("availableEquipment") || text.contains("训练器材")
```

---

### 任务 4-F：Chat 视图

**目标**：实现 `Features/Chat/` 下所有文件。

**参考**：DESIGN.md 6.3、10.3（Chat 线框图）。

**ChatView.swift 布局**（从上到下）：
1. `NudgeCardView`（若 NudgeEngine 有结果）
2. 消息流 `ScrollView`（自动滚动到底部）
   - 若历史为空：显示 `WelcomeMenuView`
   - 否则：消息气泡列表
3. `QuickActionBarView`（横向滚动 Chips）
4. 输入栏（TextField + 相机按钮 + 发送按钮）

**消息气泡**（见 DESIGN.md 10.4 AI 气泡规范）：
- 用户：Brand 色背景，右对齐
- AI：白色背景+阴影，左对齐，流式文字用 `@State` 累加
- ActionCard：居中，Positive 色左边框，「编辑」「撤销」按钮
- NudgeCard：Brand Light 背景，Brand 色左边框

**WelcomeMenuView.swift**：2×2 卡片网格（记录今天的 / 看看我的数据 / 调整我的计划 / 问个问题），点击预填消息。

---

### 任务 4-G：ProfileCompletenessService（含测试）

**目标**：实现 `Domain/Services/ProfileCompletenessService.swift`。

**参考**：DESIGN.md 6.3.4。

```swift
class ProfileCompletenessService {
    func score(profile: UserProfile) -> Double   // 0.0 ~ 1.0
    func missingFields(profile: UserProfile) -> [ProfileField]
    func isStale(field: ProfileField, profile: UserProfile) -> Bool
}
```

权重见 DESIGN.md 6.3.4 完整度评分表。

**测试用例**（`GymNerdTests/ProfileCompletenessTests.swift`）：

```
@Test("全部必填字段齐全时分数不低于75分")
  构造填满所有必填字段的 UserProfile（height/birthDate/gender/weight/goal）
  #expect score(profile) >= 0.75

@Test("缺少所有必填字段时分数为0")
  构造完全空的 UserProfile
  #expect score(profile) == 0.0

@Test("缺少 height 时 missingFields 包含 height")
  构造缺少 heightCm 的 UserProfile
  #expect missingFields(profile).contains(.height)

@Test("缺少必填字段时分数低于60分触发阈值")
  缺少 3 个必填字段
  #expect score(profile) < 0.6

@Test("体重记录超过7天判定为过期")
  构造 lastWeightDate = 8天前的 UserProfile
  #expect isStale(.currentWeight, profile) == true

@Test("今日体重不判定为过期")
  构造 lastWeightDate = 今日的 UserProfile
  #expect isStale(.currentWeight, profile) == false

@Test("满分 profile 的 missingFields 为空")
  构造所有字段都填写的 UserProfile
  #expect missingFields(profile).isEmpty
```

---

### 任务 4-H：Settings 视图

**目标**：实现 `Features/Settings/SettingsView.swift`。

**参考**：DESIGN.md 6.6（Settings 结构）、10.3（Settings 线框图）。

**各子页面**：
- `AIConfigView`：Provider 选择（Picker）、API Key 输入（SecureField，保存到 Keychain）、模型名称、测试连接按钮
- `HydrationSettingsView`：开关、间隔选择、开始/结束时间
- `HealthGoalView`：每日热量目标、每日饮水目标（可覆盖 AI 计算值）
- `DataManagementView`：导入 HealthKit、导出 JSON、导出 CSV、清除数据（二次确认 Alert）
- 订阅状态显示（BYOK 免费版 / VIP）

---

## Sprint 5 — 打磨

### 任务 5-A：空状态 & 骨架屏

**目标**：为所有主要界面补充空状态和加载态。

**参考**：DESIGN.md 10.6。

每个界面的空状态：
| 界面 | 空状态文案 | 图标 |
|------|-----------|------|
| Dashboard（无今日记录） | "今天还没有记录，说点什么？" | bubble.left.and.bubble.right |
| Plan（无活跃计划） | "还没有计划，让 AI 帮你生成一个" | calendar.badge.plus |
| Progress（数据不足） | "记录 7 天后这里会出现趋势图" | chart.line.uptrend.xyaxis |
| Chat（历史为空） | 显示 WelcomeMenuView，不显示空状态文案 | — |

骨架屏：用 `redacted(reason: .placeholder)` + 固定尺寸 View。

---

### 任务 5-B：Tab Bar

**目标**：实现主 Tab Bar（`App/MainTabView.swift`）。

**参考**：DESIGN.md 10.2。

5 个 Tab：今日 / 计划 / 对话 / 数据 / 我的。

「对话」Tab 的图标：
- 使用 `bubble.left.and.bubble.right.fill` SF Symbol
- 图标尺寸比其他 Tab 稍大：用 `.imageScale(.large)` 或自定义 `tabItem`
- 颜色始终为 `Color.brandPrimary`，不随系统 tint 变化

---

### 任务 5-C：全局错误处理

**目标**：统一 LLM 调用的错误展示。

```swift
// Shared/UI/GNErrorBanner.swift
// 顶部滑入 Banner，3 秒后自动消失
// LLMError 映射为用户可读文案：
//   invalidAPIKey → "API Key 无效，请在设置中重新填写"
//   rateLimited   → "请求太频繁，稍后再试"
//   networkError  → "网络连接失败，请检查网络"
//   modelNotSupported → "当前模型不支持此功能，请在设置中配置视觉模型"
```

---

## 附录：各任务依赖关系

```
1-A（骨架）
  └── 1-B（数据模型）
        └── 1-C（LLMProvider 协议）
              ├── 1-D（OpenAI Compatible）
              ├── 1-E（Anthropic）
              └── 1-F（LLMRouter）
                    ├── 2-A（Onboarding Prompts & UserProfileDraft）
                    │     └── 2-B（Onboarding 视图，Phase 0-7）
                    │           └── 2-C（HealthKit，Phase5 依赖）
                    └── 3-A（CloudKit）
                          └── 3-B（设计系统）
                                ├── 3-C（Dashboard）
                                ├── 3-D（Plan 视图）
                                ├── 3-E（MealLog / WorkoutLog）
                                ├── 3-F（Hydration）
                                └── 3-G（Progress）
                                └── 4-A（AgentTool）
                                      ├── 4-B（工具实现）
                                      ├── 4-C（ChatAgentService）
                                      ├── 4-D（NudgeEngine）
                                      ├── 4-E（ContextBuilder）
                                      └── 4-F（Chat 视图）
```

**建议执行顺序**：1-A → 1-B → 1-C → 1-D+1-E（并行）→ 1-F → 3-A → 3-B → 2-A → 2-B+2-C（并行）→ 3-C~3-H（并行）→ 4-A → 4-B~4-G（串行）→ 5-A~5-C
