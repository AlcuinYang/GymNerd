# GymNerd — 详细设计文档

> 版本 0.4 · 2026-03-15
> 人人可用的本地优先健康管理 iOS App，API 自备或 VIP 订阅

---

## 一、设计原则

| 原则 | 含义 |
|------|------|
| **本地优先** | 所有健康数据默认存储在设备，不强制云服务 |
| **Bring Your Own Key** | 用户自选 LLM Provider + API Key，不绑定任何厂商，自己控制 token 消耗 |
| **人人可用** | 不懂技术的用户可选 VIP 托管模式，无需自己配置 API Key |
| **无功能墙** | BYOK 用户与 VIP 用户功能完全一致，VIP 只是替用户解决了 Key 的问题 |
| **可导出** | 所有数据支持 JSON / CSV 导出，不锁死数据 |
| **引导式 AI** | AI 对话有结构、有目标，主动引导用户，不是空白聊天框 |

---

## 二、系统架构

```
┌─────────────────────────────────────────────────────┐
│                   iOS App (SwiftUI)                  │
│                                                       │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────┐   │
│  │ Onboard  │  │Dashboard │  │   Chat / AI       │   │
│  │ (引导流) │  │(数据总览)│  │  (对话 + 规划)   │   │
│  └──────────┘  └──────────┘  └──────────────────┘   │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────┐   │
│  │  Log     │  │ Progress │  │   Settings        │   │
│  │(记录饮食)│  │(趋势图表)│  │(Model / Export)  │   │
│  └──────────┘  └──────────┘  └──────────────────┘   │
│                                                       │
│  ─────────────── Domain Layer ──────────────────     │
│  UserProfileService │ PlanService │ AnalysisService   │
│                                                       │
│  ─────────────── Data Layer ────────────────────     │
│  SwiftData (Local) │ CloudKit (Sync) │ HealthKit       │
│  ExportManager                                        │
│                                                       │
│  ─────────────── AI Layer ──────────────────────     │
│  LLMRouter → [OpenAI | Claude | Kimi | DeepSeek      │
│               Qwen | Doubao | Ollama | Custom]        │
└─────────────────────────────────────────────────────┘
```

**两种 API 接入模式，其余均无后端：**

```
模式 A：BYOK（Bring Your Own Key）— 默认模式
  用户自己申请 API Key → 填入 Settings → App 直连 LLM Provider
  数据完全本地，GymNerd 不接触任何请求内容
  成本：用户自行承担 token 费用（DeepSeek 极便宜，约几分钱/天）

模式 B：VIP 托管模式
  用户付费订阅 → GymNerd 代理层转发请求 → LLM Provider
  用户无需申请 Key，开箱即用
  代理层仅做转发，不存储对话内容
  仅此功能需要极轻量的后端（token 鉴权 + 请求转发）
```

HealthKit 数据、SwiftData 存储、对话历史均在本地，与接入模式无关。

**iCloud 同步（可选）**：SwiftData 通过 CloudKit 自动跨设备同步，数据存储在用户自己的 iCloud 账户，GymNerd 不接触。用户可在设置中独立开关。换手机时无缝迁移，无需手动导出。

---

## 三、MLLM 抽象层

### 3.1 支持的 Provider

| Provider | Base URL | 视觉能力 | OpenAI 兼容 |
|----------|----------|----------|-------------|
| OpenAI | `api.openai.com` | ✅ GPT-4o | ✅ |
| Kimi (Moonshot) | `api.moonshot.cn/v1` | ✅ moonshot-v1-vision | ✅ |
| 通义千问 (Qwen) | `dashscope.aliyuncs.com/compatible-mode/v1` | ✅ qwen-vl-plus | ✅ |
| 智谱 GLM | `open.bigmodel.cn/api/paas/v4` | ✅ glm-4v | ✅ |
| 豆包 (Doubao) | `ark.cn-beijing.volces.com/api/v3` | ✅ | ✅ |


### 3.2 LLMProvider 协议

```swift
protocol LLMProvider {
    var name: String { get }
    var baseURL: URL { get }
    var apiKey: String { get }
    var defaultModel: String { get }
    var supportsVision: Bool { get }
    var supportsToolUse: Bool { get }    // 是否原生支持 function calling

    // 发送对话（streaming，无工具）
    func chat(messages: [ChatMessage], config: ChatConfig) -> AsyncThrowingStream<String, Error>

    // 发送对话（含工具定义，Agent 模式）
    // 返回流：可能是文字 token，也可能是 ToolCallEvent
    func chatWithTools(
        messages: [ChatMessage],
        tools: [AgentToolDefinition],
        config: ChatConfig
    ) -> AsyncThrowingStream<LLMStreamEvent, Error>

    // 图像识别（食物识别专用）
    func analyzeImage(_ imageData: Data, prompt: String) async throws -> String
}

enum LLMStreamEvent {
    case text(String)                         // 普通文字 token
    case toolCall(name: String, arguments: String)  // 工具调用请求
    case toolCallDelta(id: String, delta: String)   // 工具参数流式片段
    case done
}

struct AgentToolDefinition {
    let name: String
    let description: String
    let parametersSchema: [String: Any]       // JSON Schema
}
```

### 3.3 路由策略

```
用户设置:
  primaryProvider  → 用于对话 & 规划（推荐高智能模型：DeepSeek-R1 / Kimi / GPT-4o）
  visionProvider   → 用于图像识别（需支持视觉：Kimi-vision / Qwen-VL / GPT-4o）

LLMRouter:
  .chat()     → primaryProvider
  .vision()   → visionProvider（若不支持则提示用户配置）
```

### 3.4 Anthropic 特殊处理

Claude 不走 OpenAI 格式，需单独实现 `AnthropicProvider`，处理 `x-api-key` header 和 `anthropic-version`，消息格式转换为 Claude API 格式。

---

## 四、数据模型

### 4.1 用户画像 `UserProfile`

```swift
@Model class UserProfile {
    // 基础信息
    var nickname: String
    var birthDate: Date
    var gender: Gender          // male / female / other
    var heightCm: Double

    // 职业 & 生活方式（影响计划生成）
    var occupation: OccupationType  // student / office / physical / freelance / other
    var occupationDetail: String    // 补充说明，如"大学生，无法开伙"
    var activityLevel: ActivityLevel // sedentary / light / moderate / active / veryActive
    var sleepHoursPerDay: Double

    // 健康目标
    var primaryGoal: Goal       // loseWeight / gainMuscle / maintain / recomposition
    var targetWeightKg: Double?
    var targetBodyFatPercent: Double?
    var targetDate: Date?

    // 饮食偏好 & 限制
    var dietaryRestrictions: [DietaryRestriction]  // vegetarian / halal / lactose / etc.
    var cuisinePreferences: [String]               // 偏好菜系
    var cookingAbility: CookingAbility             // none / basic / intermediate / advanced
    var dailyBudget: Double?                       // 每日餐食预算（元）

    // 训练偏好
    var trainingExperience: TrainingLevel          // beginner / intermediate / advanced
    var availableEquipment: [Equipment]            // gym / dumbbells / barbell / bodyweight / etc.
    var trainingDaysPerWeek: Int
    var sessionDurationMin: Int
    var injuriesOrLimitations: String

    // Onboarding 状态
    var onboardingCompleted: Bool
    var onboardingPhase: OnboardingPhase

    // 时间戳
    var createdAt: Date
    var updatedAt: Date
}
```

### 4.2 身体数据 `BodyMetric`

```swift
@Model class BodyMetric {
    var date: Date
    var weightKg: Double?
    var bodyFatPercent: Double?
    var muscleMassKg: Double?
    var bmi: Double?             // 自动计算
    var source: DataSource       // manual / healthKit / import

    // 围度（可选）
    var waistCm: Double?
    var hipCm: Double?
    var chestCm: Double?
    var armCm: Double?
    var thighCm: Double?
}
```

### 4.3 饮食记录 `MealLog`

```swift
@Model class MealLog {
    var date: Date
    var mealType: MealType       // breakfast / lunch / dinner / snack
    var description: String      // 用户描述或 AI 识别结果
    var imageData: Data?         // 食物照片

    // AI 解析结果
    var parsedFoods: [FoodItem]  // AI 识别的食物列表
    var totalCalories: Double?
    var proteinG: Double?
    var carbsG: Double?
    var fatG: Double?

    var aiAnalysisRaw: String    // 原始 AI 返回，便于 debug
    var source: DataSource       // manual / photo / text
}

struct FoodItem: Codable {
    var name: String
    var quantity: String         // "200g" / "1碗" 等
    var calories: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?
}
```

### 4.4 训练日志 `WorkoutLog`

```swift
@Model class WorkoutLog {
    var date: Date
    var workoutType: WorkoutType  // strength / cardio / flexibility / sport
    var durationMin: Int
    var exercises: [ExerciseRecord]
    var notes: String
    var source: DataSource        // manual / healthKit
    var caloriesBurned: Double?
}

struct ExerciseRecord: Codable {
    var name: String
    var sets: [SetRecord]
}

struct SetRecord: Codable {
    var reps: Int?
    var weightKg: Double?
    var durationSec: Int?        // 有氧或静态动作
    var distanceKm: Double?
}
```

### 4.5 AI 对话 `ConversationSession`

```swift
@Model class ConversationSession {
    var id: UUID
    var sessionType: SessionType  // onboarding / dailyChat / planGeneration / mealAnalysis
    var messages: [ChatMessage]
    var createdAt: Date
    var summary: String?          // AI 生成的摘要，用于上下文压缩
    var relatedPlanId: UUID?
}
```

### 4.6 计划卡片化数据模型

计划不再是一个 Markdown 大字符串，而是由独立的**卡片（Card）**组成。每张卡片可以被单独完成、替换、重新生成，用户粒度控制到每一餐和每一个训练日。

```
Plan（容器）
 └── [PlanCard]（卡片数组，按 weekday + slot 排列）
      ├── MealCard   （一个饮食槽位）
      └── WorkoutCard（一个训练日）
```

#### `Plan`（计划容器）

```swift
@Model class Plan {
    var id: UUID
    var type: PlanType            // diet / workout / combined
    var title: String
    var generatedAt: Date
    var validFrom: Date
    var validUntil: Date?
    var isActive: Bool
    var aiModel: String           // 记录生成该计划的模型
    var baseProfileSnapshot: Data // 生成时的用户画像快照（JSON）

    // 卡片数组，替代原来的 content: String
    @Relationship(deleteRule: .cascade)
    var mealCards: [MealCard]
    @Relationship(deleteRule: .cascade)
    var workoutCards: [WorkoutCard]
}
```

#### `MealCard`（饮食卡片，每餐一张）

```swift
@Model class MealCard {
    var id: UUID
    var planId: UUID
    var weekday: Weekday           // monday ~ sunday
    var mealType: MealType         // breakfast / lunch / dinner / snack
    var title: String              // "鸡胸肉沙拉+全麦吐司"
    var description: String        // 详细说明（食材、做法简述）
    var targetCalories: Double
    var targetProteinG: Double?
    var targetCarbsG: Double?
    var targetFatG: Double?
    var tags: [String]             // ["高蛋白", "外卖友好", "低碳", "快手"]
    var isCompleted: Bool          // 用户标记已完成
    var linkedMealLogId: UUID?     // 关联的实际 MealLog 记录
    var alternatives: [CardAlternative]  // AI 预生成的替换选项（最多3个）
    var sortOrder: Int             // 展示排序
}
```

#### `WorkoutCard`（训练卡片，每个训练日一张）

```swift
@Model class WorkoutCard {
    var id: UUID
    var planId: UUID
    var weekday: Weekday
    var sessionTitle: String       // "上肢力量 A" / "有氧恢复日"
    var workoutType: WorkoutType   // strength / cardio / flexibility / rest
    var isRestDay: Bool            // 是否为休息日
    var plannedDurationMin: Int
    var exercises: [ExerciseTemplate]  // 计划动作列表
    var notes: String              // 教练提示，如"注意肩膀预热"
    var tags: [String]             // ["力量", "胸背", "器械"]
    var isCompleted: Bool
    var linkedWorkoutLogId: UUID?
    var alternatives: [CardAlternative]
    var sortOrder: Int
}

struct ExerciseTemplate: Codable {
    var name: String
    var sets: Int
    var reps: String               // "8-10" 或 "力竭"
    var weightNote: String?        // "上次 80kg，本次尝试 82.5kg"
    var restSec: Int?
    var durationSec: Int?          // 有氧/平板支撑等
}
```

#### `CardAlternative`（卡片替换选项）

```swift
struct CardAlternative: Codable {
    var title: String
    var reason: String             // "同等热量，外卖可选" / "设备不足时替代"
    var targetCalories: Double?
    var exercises: [ExerciseTemplate]?
}
```

### 4.7 饮水记录 `HydrationLog`

```swift
@Model class HydrationLog {
    var date: Date                 // 精确到分钟（每次喝水时记录）
    var amountMl: Int              // 本次饮水量（ml）
    var source: DataSource         // manual / chat（通过对话记录）/ reminder（从提醒触发）
}
```

`UserProfile` 新增字段：

```swift
// 饮水目标（加入 UserProfile）
var dailyWaterGoalMl: Int          // 每日目标，默认 2000ml，AI 根据体重/运动量计算建议值
var hydrationReminderEnabled: Bool
var hydrationReminderIntervalMin: Int  // 提醒间隔，默认 60 分钟
var hydrationReminderStartHour: Int    // 开始提醒时间，默认 8
var hydrationReminderEndHour: Int      // 停止提醒时间，默认 22
```

---

## 五、引导式问卷（Onboarding Flow）设计

### 5.1 核心理念

**问卷 + 一屏一问 + 最后一轮自由对话**。参考 GrowPal 的渐进式披露（Progressive Disclosure）方式：

- **Phase 0-3**：纯 UI 问卷，不消耗 LLM token。每屏只问一个核心问题，通过选择卡片、滑块、日期选择等原生控件收集结构化数据，减少用户认知负担。
- **Phase 4（还有什么要说的？）**：问卷结束后，开放一轮 LLM 自由对话，让用户补充 AI 无法通过选项捕捉的个性化需求（如"我膝盖旧伤不能深蹲"、"我在公司楼下有家麦当劳"）。**这一轮是可选的，用户可跳过。**
- **Phase 5-6**：HealthKit 授权 → AI 基于全部数据生成初始计划 → 进入主界面。

这样既保证了数据采集的完整性和易用性，又保留了 AI 个性化的能力。

### 5.2 阶段划分与每屏问题

```
Phase 0: 欢迎 & 选择接入方式（纯 UI）
    ├─ 路径 A：我自己有 API Key
    │     选择 Provider → 填入 Key → 选择模型 → 进入 Phase 1
    └─ 路径 B：帮我搞定（VIP）
          展示套餐 → 订阅/登录 → 自动配置 → 进入 Phase 1
    ↓
Phase 1: 目标 & 基础信息（纯 UI 问卷，共 7 屏）
    屏 1: 「你最主要的健康目标是什么？」
          选择卡片：减脂 💪 / 增肌 🏋 / 维持体型 ⚖️ / 体型重组 🔄
    屏 2: 「你的性别是？」
          选择卡片：男 / 女 / 其他
    屏 3: 「你的生日是？」
          日期滚轮（年龄自动计算）
    屏 4: 「你的身高是？」
          数字滑块 / 键盘输入（cm）
    屏 5: 「你现在的体重是？」
          数字输入（kg）
    屏 6: 「你的目标体重是？」（减脂/增肌才出现）
          数字输入（kg）+ 「暂时没有具体目标」跳过
    屏 7: 「你希望什么时候达成目标？」（有目标体重才出现）
          时间范围选择：1 个月 / 3 个月 / 6 个月 / 1 年 + 自定义
    ↓
Phase 2: 生活方式（纯 UI 问卷，共 4 屏）
    屏 1: 「你的职业 / 日常活动强度？」
          选择卡片：学生 📚 / 久坐上班族 💼 / 轻度体力劳动 🚶 / 重度体力劳动 🔩 / 自由职业 🏠
    屏 2: 「你的烹饪能力？」
          选择卡片：完全不会做饭 🤷 / 会简单料理 🍳 / 家常菜没问题 👨‍🍳 / 厨艺不错 🍽
    屏 3: 「你有哪些饮食偏好 / 限制？」（多选）
          选择卡片：无限制 / 素食 / 清真 / 乳糖不耐受 /  
    ↓
Phase 3: 训练背景（纯 UI 问卷，共 4 屏）
    屏 1: 「你的训练经验？」
          选择卡片：健身小白 🌱 / 断断续续练过 🌿 / 坚持训练 1 年+ 💪 / 运动老手 🏆
    屏 2: 「你能用到哪些器材？」（多选）
          选择卡片：无器材（徒手）/ 哑铃 / 商业健身房 / 家用综合训练架
    屏 3: 「你每周能训练几天？每次多久？」
          两个步进器：天数（1-7）× 时长（30/45/60/90/120 分钟）
    屏 4: 「有没有受伤或身体限制？」（可选）
          文字输入（自由描述）+ 「没有」跳过
    ↓
Phase 4: 还有什么要说的？（LLM 自由对话，可跳过）
    AI 根据前三个 Phase 收集的数据生成个性化开场白，
    邀请用户补充问卷无法覆盖的个性化需求。
    可跳过，跳过即使用问卷数据直接生成计划。
    ↓
Phase 5: HealthKit 授权（纯 UI）
    导入历史体重、步数、睡眠、心率数据
    GrowPal 风格插图说明 + 隐私承诺文案
    ↓
Phase 6: AI 分析 & 计划生成（AI 流式输出）
    基于问卷数据 + Phase 4 自由对话 + HealthKit 历史数据生成：
    - 现状简析（BMI、TDEE 估算）
    - 7 天饮食计划（卡片化）
    - 7 天训练计划（卡片化）
    - 个性化注意事项
    ↓
Phase 7: 计划确认 & 进入主界面
```

### 5.3 Prompt 策略（仅 Phase 4 & 6 使用 LLM）

#### Phase 4 — 自由对话开场白 Prompt

```
[System Prompt]
你是 GymNerd 的健康助理。用户刚完成了基础信息问卷，现在进入开放对话环节。

用户信息摘要：
目标：{goal}，{gender}，{age}岁，{heightCm}cm，{weightKg}kg
职业：{occupation}，烹饪：{cookingAbility}
饮食限制：{dietaryRestrictions}
训练经验：{trainingLevel}，器材：{equipment}，频率：{trainingDays}天/周 × {duration}分钟

规则：
1. 用友好轻松的中文开场，引导用户补充问卷没法问到的个性化细节
2. 开场白要基于用户数据做个性化定制（如"看到你是上班族，想多了解一下...）
3. 每次只问1个问题，不要轰炸
4. 当用户说"没有了"/"跳过"时，礼貌结束并告知将开始生成计划
5. 对话中提取到结构化信息时，在消息末尾输出用户不可见的 JSON 块：
   <!--PROFILE_UPDATE: {"field": "value"} -->
```

#### Phase 6 — 计划生成 Prompt

```
[System Prompt]
你是专业的个人健康规划师，基于用户完整档案生成首周计划。

用户完整档案：
{FULL_PROFILE_JSON}

HealthKit 数据摘要（如有）：
{HEALTHKIT_SUMMARY}

Phase 4 对话补充信息：
{FREEFORM_NOTES}

输出格式要求（严格按 JSON 输出，后面再加简短的中文分析）：
{
  "analysis": "现状简析（100字以内）",
  "weeklyCalorieTarget": 1800,
  "weeklyProteinTarget": 140,
  "mealPlan": [
    { "weekday": "monday", "mealType": "breakfast", "title": "...", "calories": 380,
      "proteinG": 24, "carbsG": 48, "fatG": 8,
      "description": "...", "tags": ["快手", "高蛋白"],
      "alternatives": [{"title": "...", "reason": "..."}] }
    // ... 7天 × 3-4餐
  ],
  "workoutPlan": [
    { "weekday": "monday", "sessionTitle": "...", "workoutType": "strength",
      "isRestDay": false, "plannedDurationMin": 60,
      "exercises": [{"name": "...", "sets": 4, "reps": "8-10"}],
      "notes": "...", "tags": ["力量", "上肢"] }
    // ... 7天
  ]
}
```

### 5.4 职业对计划的影响（由 Phase 6 Prompt 处理，非追问）

| 职业 | 计划生成时的特殊考虑 |
|------|-------------------|
| 学生 | 食堂/外卖为主，预算控制，宿舍无器械 |
| 久坐上班族 | 外卖热量控制，午休碎片化训练，饭后步行 |
| 体力劳动者 | 热量需求上调，训练以恢复/体能为主 |
| 自由职业 | 灵活时段，注意久坐，计划时间弹性大 |

---

## 六、主要功能模块

### 6.1 Dashboard（主界面）

- 今日体重 & 与目标差距
- 今日热量摄入 vs 目标（环形图）
- 今日训练完成情况
- 快捷入口：记录体重 / 记录饮食 / 开始训练
- AI 每日 Tips（基于近期数据的简短建议，懒加载）

### 6.2 饮食记录（Log Meal）

**录入方式：**
1. **拍照识别**：调用 visionProvider，Prompt 要求返回结构化 JSON（食物名/份量/营养素）
2. **文字描述**：发给 primaryProvider 解析（如"吃了一碗米饭加红烧肉"）
3. **手动录入**：基础表单

**识别 Prompt（图像）：**
```
分析这张食物图片，识别所有食物，返回 JSON：
{
  "foods": [
    {"name": "白米饭", "quantity": "200g", "calories": 232, "protein": 4.8, "carbs": 51, "fat": 0.4}
  ],
  "totalCalories": 232,
  "confidence": "high|medium|low",
  "notes": "图片清晰度有限，份量估算可能有误"
}
```

### 6.3 AI 对话 Agent（Chat — App 的大脑）

Chat 不是一个空白输入框，而是**主动引导 + 自由对话**的混合界面。纯对话模式会让用户不知道说什么、不知道自己缺什么信息；纯表单模式又丧失灵活性。Chat 的界面由三层叠加构成：

```
┌─────────────────────────────────────────────┐
│  💡 今日洞察卡（NudgeCard，AI 主动发现）      │  ← 层1：主动引导
│  "午餐还没记录，按计划是鸡胸肉沙拉，吃了吗？"│
│                            [记录了] [换掉它] │
├─────────────────────────────────────────────┤
│  对话消息流                                  │  ← 层2：自由对话
│  （用户消息 + AI 回复 + ActionCard）         │
├─────────────────────────────────────────────┤
│  [记录午餐] [记录训练] [今日进度] [喝水+]    │  ← 层3：快捷操作栏
│  ┌──────────────────────────────┐           │
│  │ 说点什么…                    │  📷  ➤   │
│  └──────────────────────────────┘           │
└─────────────────────────────────────────────┘
```

Chat 不是普通聊天窗口，而是一个具备 **工具调用能力的 Agent**：

```
用户说："我今天午餐吃了一份能量碗，大概500kcal"
  → Agent 调用 log_meal(mealType: .lunch, description: "能量碗", calories: 500)
  → SwiftData 写入 MealLog
  → Chat 界面显示"确认卡片"：✅ 已记录午餐·能量碗·500 kcal
  → Dashboard 实时同步更新

用户说："今天做了30分钟跑步"
  → Agent 调用 log_workout(type: .cardio, durationMin: 30, exercises: [{name:"跑步"}])
  → WorkoutLog 写入
  → 显示确认卡片

用户说："帮我把下周一的晚餐换成低碳水"
  → Agent 调用 get_active_plan() → 读取当前计划
  → Agent 调用 update_plan_meal(weekday: .monday, mealType: .dinner, instruction: "低碳水替换")
  → Plan 更新，Chat 显示修改内容
```

**支持的对话操作：**

| 意图 | Agent 工具 | 结果 |
|------|-----------|------|
| 记录饮食 | `log_meal` | 写入 MealLog，Dashboard 更新 |
| 记录训练 | `log_workout` | 写入 WorkoutLog |
| 记录体重/体脂 | `log_body_metric` | 写入 BodyMetric，HealthKit 同步 |
| 查询今日进度 | `get_today_summary` | 返回热量/训练完成情况 |
| 查询近期数据 | `get_recent_logs` | 支持"最近7天"等自然语言 |
| 修改计划 | `update_plan_meal` | 调整特定日期的饮食/训练 |
| 重新生成计划 | `generate_plan` | 触发完整计划重建流程 |
| 分析数据 | `get_analysis` | AI 对近期趋势的解读 |

**上下文注入（每次请求自动携带）：**
```
- 用户画像摘要（目标、限制、偏好）
- 今日数据摘要（已摄入热量、已完成训练）
- 当前有效计划摘要
- 近3条对话历史（防止重复追问）
- 当前待处理的 Nudge 列表（让 AI 知道用户刚点了哪个引导）
```

---

### 6.3.1 层1：今日洞察卡（NudgeCard）

由 `NudgeEngine` 服务驱动，打开 Chat 时懒加载计算，最多展示 **2 条**，按优先级排序。

```
NudgeEngine.evaluate(context) → [Nudge]

每条 Nudge 包含：
  - 类型（见下表）
  - 展示文案
  - 主操作按钮文案 + 点击行为（直接触发工具 / 预填对话 / 跳转页面）
  - 次操作按钮（可选，如"待会再说"/"跳过"）
```

**Nudge 类型与触发条件：**

| 类型 | 触发条件 | 主操作 | 次操作 |
|------|---------|--------|--------|
| `missedMeal` | 当前时间超过某餐时间窗且未记录 | "记录 [早/午/晚]餐" → 预填对话 | "今天没吃" |
| `plannedWorkout` | 计划今日有训练 & 未记录 & 时间>18:00 | "记录训练" → 预填对话 | "今天休息" |
| `weightStale` | 上次记录体重 > 3 天前 | "记录体重" → 预填 | "稍后记录" |
| `waterBehind` | 当前时间已过半天 & 饮水 < 目标 40% | "快速 +300ml" → 直接调用工具 | - |
| `profileGap` | 画像完整度 < 阈值 | "完善信息" → 开启补全对话 | "暂不" |
| `planExpiring` | 当前计划 ≤ 3 天后到期 | "生成新计划" → 触发规划流程 | - |
| `weeklyReview` | 每周一早上首次打开 | "看上周总结" → 调用分析工具 | - |

**同一 Nudge 当日只提醒一次**（用 `UserDefaults` 记录 dismissedNudges 日期集合）。

---

### 6.3.2 层2：首次打开引导菜单

当对话历史为空（新用户或清空后），替代空白框，展示结构化快捷入口：

```
今天想做什么？

  📝 记录今天的        📊 看看我的数据
  ┌──────────────┐   ┌──────────────┐
  │ 早餐 / 午餐  │   │ 今日进度     │
  │ 晚餐 / 训练  │   │ 本周回顾     │
  │ 体重 / 饮水  │   │ 趋势分析     │
  └──────────────┘   └──────────────┘

  🗓 调整我的计划      💬 问个问题
  ┌──────────────┐   ┌──────────────┐
  │ 换掉某餐     │   │ 直接输入…   │
  │ 调整训练日   │   │              │
  │ 重新生成计划 │   │              │
  └──────────────┘   └──────────────┘
```

用户点击任意子项 → 预填消息发送（如点"午餐"→ 发送 "我要记录今天的午餐"）→ AI 进入引导对话。

---

### 6.3.3 层3：快捷操作栏（Quick Actions）

横向滚动 Chip 列表，内容由 `QuickActionProvider` 根据当前状态动态生成。

**Chip 来源规则（按优先级排列，最多显示6个）：**

```
1. 时间感知 Chips（按当前时刻）
   07:00~10:00 → [记录早餐] [记录体重]
   11:30~13:30 → [记录午餐]
   17:30~20:00 → [记录晚餐] [记录训练]
   全天         → [喝水 +200ml] [喝水 +500ml]

2. 计划感知 Chips（今日有计划内容）
   今日有训练计划 → [今日训练：上肢力量]（点击预填训练内容）
   今日有饮食计划 → [按计划记录午餐]（点击带入计划菜单描述）

3. 数据缺口 Chips
   热量剩余明确   → [还差 800 kcal]（点击询问加餐建议）
   饮水落后       → [今日饮水 40%]（点击快速记录）

4. 兜底 Chips（始终保留）
   [今日进度] [问个问题]
```

---

### 6.3.4 用户画像持续补全（Profile Gap Detection）

Onboarding 只能收集基础信息，用户可能跳过某些字段或信息随时间变化。Chat 负责在**日常对话中自然补全**，而不是弹出表单。

**ProfileCompletenessService 维护一个完整度评分：**

```
必填字段（缺失则计划无法生成）：
  height, birthDate, gender, currentWeight, primaryGoal → 各占 15 分

重要字段（缺失则计划精度下降）：
  activityLevel, dietaryRestrictions, trainingExperience,
  availableEquipment, trainingDaysPerWeek → 各占 6 分

辅助字段（缺失则个性化程度低）：
  occupation, cookingAbility, cuisinePreferences,
  dailyBudget, injuriesOrLimitations, sleepHoursPerDay → 各占 1-2 分

满分 100 分，< 60 分触发 profileGap Nudge
```

**补全对话由 AI 自然发起，不是弹框：**

```
触发 profileGap Nudge → 用户点击"完善信息"
→ Chat 开启一轮轻量对话（3~5 个问题，类 Onboarding Phase 风格）
→ AI 优先问缺失的高权重字段
→ 用户回答后即时写入 UserProfile，完整度实时更新

示例：
AI："我发现还不太了解你的训练情况，能告诉我你平时用什么器材健身吗？
     比如家里有哑铃、去健身房、还是纯徒手？"
```

**信息时效性检测：**

| 字段 | 过期阈值 | 行为 |
|------|---------|------|
| `currentWeight` | 7 天 | 触发 `weightStale` Nudge |
| `activityLevel` | 90 天 | 在补全对话中追问 |
| `trainingDaysPerWeek` | 90 天 | 生成新计划时自动追问 |
| `primaryGoal` | 180 天 | 里程碑达成时触发目标回顾对话 |

### 6.3.5 计划卡片 UI 交互

计划展示为卡片列表（按星期分组），完全模块化，用户有完整的增删改排序自由度。

```
┌─────────────────────────────────────┐
│  ≡  周一 · 午餐                 ✓   │  ← 左侧拖拽手柄
│  鸡胸肉沙拉 + 全麦吐司              │
│  目标：550 kcal · 蛋白质 45g        │
│  🏷 高蛋白  外卖友好               │
│         [临时替换] [换一个↻] [···]  │  ← 操作区
└─────────────────────────────────────┘
```

**完整交互列表：**

| 交互 | 行为 |
|------|------|
| 点击卡片 | 展开查看详情（食材/动作列表）|
| 勾选完成 | 标记 isCompleted，若有关联 Log 则高亮 |
| 拖拽手柄（≡）| 同一天内重新排序，更新 sortOrder，`.rigid` impact |
| 点击 [临时替换] | 仅修改今日实际记录（写 MealLog/WorkoutLog），**不改计划**，适合临时换动作/换餐 |
| 点击 [换一个↻] | 弹出 alternatives 列表，永久替换此计划卡 |
| 点击 [···] | 更多操作菜单：编辑 / 删除此卡 / 复制到其他天 |
| 长按卡片 | 进入内联编辑模式（直接改热量/动作参数，键盘弹起，`.rigid` impact） |
| 右滑卡片 | 快捷删除（红色删除区），需二次确认 |
| Chat 中说"帮我换掉周二午餐" | 调用 `update_plan_card`，对应卡片内容更新 |

**"临时替换"与"换一个"的区别：**
```
临时替换（今日有效）：
  → 创建 MealLog/WorkoutLog 记录实际发生的内容
  → Plan 中对应卡片保持不变（下周还是原计划）
  → 卡片显示"今日实际：XX"角标

换一个（永久修改）：
  → 修改 MealCard/WorkoutCard 本身
  → 从 alternatives 中选，或让 AI 重新生成
  → 影响本周及后续所有同位置卡片
```

**卡片状态颜色：**
- 未完成：默认色
- 今日卡片：Brand 色标题
- 已完成且有实际记录：Positive 绿色左边框
- 已完成但无记录（仅勾选）：灰色完成态
- 有临时替换记录：Warning 橙色角标"今日已替换"

### 6.3.6 约束追加与计划冲突检测

用户在对话中随时可能追加新约束（如"我不能吃牛肉"、"我膝盖受伤了"）。Agent 必须：

**检测 → 更新 → 扫描 → 提示**，四步联动：

```
用户说："对了，我不能吃牛肉"
  ↓
LLM 识别为新约束，调用 update_user_profile(field: "dietaryRestrictions", append: "noBeel")
  ↓ UserProfile 立刻写入，后续所有 LLM 请求都会携带新约束
  ↓
调用 scan_plan_conflicts()
  → 扫描当前 Plan 中所有 MealCard，找出含"牛肉"的卡片
  → 返回冲突列表：[周一午餐·牛肉饭, 周三晚餐·番茄牛腩]
  ↓
LLM 在回复中主动告知：
  "已记录你不吃牛肉！我发现本周计划里有 2 餐含牛肉，要帮你换掉吗？"
  [换掉它们] [我自己处理]
  ↓ 用户点"换掉它们"
  → 批量调用 update_plan_card，为冲突卡片生成替换内容
```

**新增两个 Agent 工具：**

```json
update_user_profile:
  功能：更新 UserProfile 中的单个字段（追加或覆盖）
  参数：field（字段名）, value（新值）, mode（append/overwrite）
  适用：对话中检测到用户信息变化时立刻调用，无需用户确认

scan_plan_conflicts:
  功能：扫描当前活跃计划，检测与最新 UserProfile 的冲突
  参数：无（自动读取当前 Plan + UserProfile）
  返回：冲突卡片列表（含 cardId、冲突原因）
```

### 6.3.7 话题漂移处理

Chat 是健身助理，不是通用聊天机器人。当用户切换到非健康相关话题时，LLM 需要温和引导，而不是拒绝或强硬打断。

**策略（写入 System Prompt）：**

```
话题分类：
  核心话题（充分响应）：
    健身、饮食、营养、体重、睡眠、压力、恢复、运动损伤、健康知识

  边缘话题（简短回应 + 引导）：
    与健身有一定关联但非核心，如"推荐一双跑鞋"
    → 简短回答后，顺带问一句相关健身问题

  偏离话题（委婉提示 + 引导）：
    与健康完全无关，如天气、新闻、写代码、讲笑话
    → 承认但不展开，将话题引回

偏离话题时的回应模板（LLM 灵活运用，不要生硬套用）：
  "哈哈这个问题我可能帮不上太多忙，不过你今天的[训练/饮食]情况怎么样了？"
  "这个超出我的专业范围啦，不过说到这个，你最近睡眠质量如何？"

原则：
  - 不拒绝、不说教、不重复提醒
  - 每次漂移只引导一次，用户坚持聊则正常配合（避免烦人）
  - token 消耗归用户承担（BYOK），不做硬限制
```

### 6.4 饮水提醒（Hydration）

**Dashboard 模块：**
- 今日饮水量环形进度条（当日已记录 ml / 目标 ml）
- 快捷记录按钮：+200ml / +300ml / +500ml / 自定义
- 通过 Chat 也可记录："刚喝了一杯水"→ 调用 `log_water` 工具

**本地推送通知策略：**

```
间隔：用户设置（默认每 60 分钟）
时间窗：起床时间 ~ 睡前 1 小时（默认 08:00 ~ 22:00）
智能调整：
  - 训练后 15 分钟内强制提醒（HKWorkout 结束后触发）
  - 当日已达目标 → 停止提醒
  - 已记录饮水后 → 重置倒计时
通知文案（随机轮换，不烦人）：
  - "距离上次喝水已过去1小时，喝一杯吧"
  - "今天还差 600ml，keep going"
  - "刚训练完，补水更重要"
```

**Chat Agent 新增工具 `log_water`：**

```json
{
  "name": "log_water",
  "description": "记录一次饮水。用户提到喝水/补水时调用。",
  "parameters": {
    "amountMl": { "type": "integer", "description": "饮水量(ml)，'一杯'≈250ml，'一瓶'≈500ml" },
    "targetDate": { "type": "string", "format": "date", "description": "默认今天" }
  },
  "required": ["amountMl"]
}
```

### 6.5 Progress（数据可视化）

- 体重趋势折线图（可选7日/30日/90日/全部）
- 热量摄入趋势
- 训练频率热力图（类似 GitHub contributions）
- 体成分变化（如有数据）

### 6.5 Settings（设置）

```
AI 配置
  ├── 主要模型（对话 & 规划）
  │     Provider / API Key / Base URL / Model Name
  └── 视觉模型（图像识别）
        Provider / API Key / Base URL / Model Name

健康目标
  ├── 每日热量目标（可手动覆盖 AI 计算值）
  └── 每日饮水目标（ml，AI 根据体重建议，可手动调整）

饮水提醒
  ├── 开关
  ├── 提醒间隔（30 / 60 / 90 / 120 分钟）
  ├── 提醒开始时间（默认 08:00）
  └── 提醒结束时间（默认 22:00）

iCloud 同步
  ├── 开关（默认开启，需登录 Apple ID）
  └── 说明："数据仅同步到你自己的 iCloud，GymNerd 无法访问"

数据管理
  ├── 从 Apple Health 导入
  ├── 导出全部数据（JSON）
  ├── 导出饮食记录（CSV）
  ├── 导出训练记录（CSV）
  └── 清除所有数据

关于
  └── 版本信息 / 反馈
```

---

## 六·五、Chat Agent 技术架构（核心）

### 工具调用协议

```swift
// AI/Agent/AgentTool.swift
protocol AgentTool {
    var name: String { get }
    var description: String { get }       // 给 LLM 看的工具说明
    var parametersSchema: [String: Any] { get }  // JSON Schema

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult
}

struct ToolResult {
    let content: String          // 返回给 LLM 的执行结果
    let userFacingCard: ActionCard?  // 展示给用户的确认卡片（可为 nil）
}

// 用户可见的"操作确认卡片"
struct ActionCard {
    enum CardType { case mealLogged, workoutLogged, metricLogged, planUpdated }
    let type: CardType
    let summary: String          // "已记录午餐·能量碗·500 kcal"
    let relatedId: UUID          // 关联的 SwiftData 记录，用于撤销/编辑
    let canUndo: Bool
}
```

### 工具列表定义

```swift
// AI/Agent/Tools/
LogMealTool.swift         // 写入 MealLog
LogWorkoutTool.swift      // 写入 WorkoutLog
LogBodyMetricTool.swift   // 写入 BodyMetric
GetTodaySummaryTool.swift // 查询今日热量/训练
GetRecentLogsTool.swift   // 查询近N天数据
GetActivePlanTool.swift   // 读取当前计划
UpdatePlanMealTool.swift  // 修改计划中的特定餐
GeneratePlanTool.swift    // 触发重新生成计划
```

**`LogMealTool` 参数 Schema 示例：**
```json
{
  "type": "object",
  "properties": {
    "mealType": { "type": "string", "enum": ["breakfast","lunch","dinner","snack"] },
    "description": { "type": "string" },
    "estimatedCalories": { "type": "number" },
    "estimatedProteinG": { "type": "number" },
    "estimatedCarbsG": { "type": "number" },
    "estimatedFatG": { "type": "number" },
    "targetDate": { "type": "string", "format": "date", "description": "留空则默认今天" }
  },
  "required": ["mealType", "description"]
}
```

### Agent 执行循环

```
用户消息
    │
    ▼
ChatAgentService.send(userMessage, context)
    │
    ├─ 构建 messages 数组（含 System Prompt + 历史 + 当前用户消息）
    ├─ 注入 AgentContext（用户画像摘要 + 今日数据摘要）
    ├─ 携带全部 tools 定义
    │
    ▼
LLMProvider.chat(messages, tools: allTools)  [支持 tool_use]
    │
    ├─ [情况A] LLM 直接回复文字  → 流式输出给用户，结束
    │
    └─ [情况B] LLM 请求调用工具
           │
           ▼
       AgentToolExecutor.execute(toolCall)
           │
           ├─ 执行工具（写 SwiftData / 读数据）
           ├─ 返回 ToolResult（文字结果 + 可选 ActionCard）
           │
           ▼
       将工具结果追加到 messages，再次调用 LLM
           │
           ▼
       LLM 根据工具结果生成最终确认回复（流式输出）
       同时在 UI 插入 ActionCard（可撤销/编辑）
```

### 降级策略（不支持 tool_use 的模型）

部分模型（如某些 Ollama 本地模型）不支持 function calling。此时切换为 **JSON 提取模式**：

```
System Prompt 追加：
"如果需要执行任何操作，在回复末尾用 <!--ACTION: {...} --> 格式输出 JSON，
用户不可见。格式：{"tool": "log_meal", "args": {...}}"

客户端解析回复，提取 <!--ACTION: ... --> 块并执行
```

### AgentContext 结构

`AgentContext` 是每次 LLM 请求时构建的完整上下文对象，由 `ContextBuilder` 服务负责组装：

```
AgentContext {
  userProfileSummary: String       // 目标、限制、偏好的紧凑摘要
  todaySummary: String             // 今日热量/训练/饮水进度
  activePlanSummary: String?       // 当前计划的今日部分
  pendingNudges: [Nudge]           // 当前待处理的引导项（让 AI 知道上下文）
  profileGaps: [ProfileField]      // 当前缺失的画像字段
  currentDatetime: String          // 含星期几，让 AI 有时间感知
  recentConversationSummary: String? // 近期对话摘要（对话过长时压缩）
}
```

注入到 System Prompt 末尾的模板：

```
【当前用户状态 · {weekday} {time}】
目标：{goal}（{currentWeight}kg → {targetWeight}kg）
今日摄入：{caloriesIn} / {caloriesTarget} kcal · 蛋白质 {protein}g
今日训练：{workoutStatus}
今日饮水：{waterIn}ml / {waterTarget}ml
计划有效期：{planExpiry}
饮食限制：{restrictions}

{if pendingNudges}
【用户刚刚触发的引导】
{nudgeContext}
{endif}

{if profileGaps}
【画像待补全字段（自然引导时可顺带问）】
{gapList}
{endif}

规则：直接调用工具记录数据，无需二次确认；数量模糊时估算并备注；画像字段缺失时可在对话自然时机顺带问，每次最多补一个字段。
```

### UI 消息流类型

Chat 消息流中有四种元素类型：

```
1. 用户消息气泡（右侧）
2. AI 回复气泡（左侧，支持流式）
3. ActionCard（操作确认卡，居中）
   ┌─────────────────────────────┐
   │ ✅ 已记录午餐               │
   │ 能量碗 · 约 500 kcal        │
   │ 蛋白质 ~25g · 碳水 ~60g     │
   │              [编辑] [撤销]  │
   └─────────────────────────────┘
4. NudgeCard（今日洞察，会话顶部，可关闭）
   ┌─────────────────────────────┐
   │ 💡 训练还没记录              │
   │ 今天计划：上肢力量训练       │
   │   [记录训练]   [今天跳过]   │
   └─────────────────────────────┘
```

---

## 七、HealthKit 集成

### 读取的数据类型

| HealthKit 类型 | 用途 |
|---------------|------|
| `HKQuantityTypeIdentifierBodyMass` | 历史体重 |
| `HKQuantityTypeIdentifierBodyFatPercentage` | 历史体脂 |
| `HKQuantityTypeIdentifierHeight` | 身高（预填） |
| `HKQuantityTypeIdentifierStepCount` | 活动量参考 |
| `HKQuantityTypeIdentifierActiveEnergyBurned` | 消耗热量 |
| `HKQuantityTypeIdentifierHeartRate` | 健康背景数据 |
| `HKCategoryTypeIdentifierSleepAnalysis` | 睡眠时长 |
| `HKWorkoutType` | 历史训练记录 |

### 读取的新增类型

| HealthKit 类型 | 用途 |
|---------------|------|
| `HKQuantityTypeIdentifierDietaryWater` | 历史饮水量（从 Apple Health 导入） |

### 写入的数据类型

| HealthKit 类型 | 触发时机 |
|---------------|---------|
| `HKQuantityTypeIdentifierBodyMass` | 用户在 App 内录入体重时 |
| `HKQuantityTypeIdentifierDietaryEnergyConsumed` | 记录饮食后（可选，用户授权） |
| `HKQuantityTypeIdentifierDietaryWater` | 用户记录饮水时同步写入 Apple Health |

---

## 八、数据导出格式

### JSON 全量导出结构

```json
{
  "exportedAt": "2026-03-12T10:00:00Z",
  "appVersion": "1.0.0",
  "userProfile": { ... },
  "bodyMetrics": [ ... ],
  "mealLogs": [ ... ],
  "workoutLogs": [ ... ],
  "plans": [ ... ],
  "conversations": [ ... ]
}
```

### CSV 导出（饮食）

```
date,mealType,description,calories,protein(g),carbs(g),fat(g)
2026-03-12,breakfast,燕麦粥+鸡蛋,320,18,48,6
```

---

## 九、项目文件结构

```
GymNerd/
├── App/
│   ├── GymNerdApp.swift          # App 入口
│   └── AppContainer.swift        # 依赖注入容器
│
├── Features/                     # 功能模块（每个模块独立）
│   ├── Onboarding/
│   │   ├── OnboardingView.swift
│   │   ├── OnboardingViewModel.swift
│   │   └── Phases/               # Phase0~6 各自的视图
│   ├── Dashboard/
│   ├── MealLog/
│   ├── WorkoutLog/
│   ├── Plan/
│   │   ├── PlanView.swift            # 计划总览（按周分组卡片列表）
│   │   ├── MealCardView.swift        # 饮食卡片组件
│   │   ├── WorkoutCardView.swift     # 训练卡片组件
│   │   └── CardAlternativesSheet.swift  # 换一个底部弹窗
│   ├── Hydration/
│   │   ├── HydrationView.swift       # 饮水进度 + 快捷记录
│   │   └── HydrationNotificationService.swift  # 本地推送调度
│   ├── Progress/
│   ├── Chat/
│   │   ├── ChatView.swift            # 主界面（NudgeCard + 消息流 + 快捷栏）
│   │   ├── ChatViewModel.swift
│   │   ├── NudgeCardView.swift       # 今日洞察卡
│   │   ├── QuickActionBarView.swift  # 快捷操作 Chips
│   │   ├── WelcomeMenuView.swift     # 首次打开的引导菜单
│   │   └── ActionCardView.swift     # 操作确认卡（已记录/已更新）
│   └── Settings/
│
├── Domain/                       # 业务逻辑层（纯 Swift，无 UI 依赖）
│   ├── Services/
│   │   ├── UserProfileService.swift
│   │   ├── PlanGenerationService.swift
│   │   ├── NutritionAnalysisService.swift
│   │   ├── HealthKitService.swift
│   │   ├── NudgeEngine.swift         # 主动引导逻辑：评估缺口 → 生成 Nudge 列表
│   │   ├── QuickActionProvider.swift # 根据时间+数据状态生成 Chip 列表
│   │   ├── ProfileCompletenessService.swift  # 画像完整度评分 + 缺口字段检测
│   │   └── ContextBuilder.swift     # 构建 AgentContext（注入 System Prompt）
│   └── Models/                   # 枚举、值类型
│       ├── Nudge.swift           # Nudge 类型 + 触发条件枚举
│       ├── QuickAction.swift     # QuickAction 结构（label + behavior）
│       └── ProfileField.swift    # ProfileField 枚举（用于完整度计算）
│
├── Data/
│   ├── SwiftData/
│   │   ├── Models/               # SwiftData @Model 类
│   │   └── GymNerdSchema.swift
│   └── Export/
│       └── ExportManager.swift
│
├── AI/                           # MLLM 抽象层
│   ├── LLMProvider.swift         # Protocol（含 tool_use 扩展）
│   ├── LLMRouter.swift           # 路由 + 降级逻辑
│   ├── Providers/
│   │   ├── OpenAIProvider.swift
│   │   ├── AnthropicProvider.swift
│   │   ├── OpenAICompatibleProvider.swift  # 通用：Kimi/DeepSeek/Qwen/GLM/Doubao/Ollama
│   │   └── ProviderConfig.swift
│   ├── Agent/                    # Chat Agent 核心
│   │   ├── AgentTool.swift       # AgentTool 协议 + ToolResult + ActionCard
│   │   ├── AgentContext.swift    # 上下文注入：用户画像摘要 + 今日数据
│   │   ├── AgentToolExecutor.swift  # 工具调度 + 降级(JSON提取模式)
│   │   ├── ChatAgentService.swift   # Agent 执行循环
│   │   └── Tools/
│   │       ├── LogMealTool.swift
│   │       ├── LogWorkoutTool.swift
│   │       ├── LogBodyMetricTool.swift
│   │       ├── GetTodaySummaryTool.swift
│   │       ├── GetRecentLogsTool.swift
│   │       ├── GetActivePlanTool.swift
│   │       ├── UpdatePlanMealTool.swift
│   │       └── GeneratePlanTool.swift
│   └── Prompts/
│       ├── OnboardingPrompts.swift
│       ├── MealAnalysisPrompts.swift
│       ├── PlanGenerationPrompts.swift
│       └── ChatAgentPrompts.swift   # Agent System Prompt + 上下文模板
│
└── Shared/
    ├── UI/                       # 可复用组件
    ├── Extensions/
    └── Constants.swift
```

---

## 十、UI 设计规范

> **设计基调：iOS 26 Liquid Glass × GrowPal 模块化原生感**
>
> 核心理念：界面是有物理厚度的透明介质，不是扁平的像素。数据模块是可交互的微型控制面板，不是静态展示容器。界面会根据用户当前状态动态重组，减少操作路径。触感与视觉同等重要。

### 10.0 设计语言概述

#### 四大支柱

| 支柱 | 含义 | 在 GymNerd 的体现 |
|------|------|-----------------|
| **Liquid Glass（液态玻璃）** | UI 表面像有物理厚度的透明介质，模糊度与色散随下层内容实时变化 | Tab Bar、浮层卡片、NudgeCard 使用 `.ultraThinMaterial`，滚动时透明度实时震荡 |
| **Bento Grid 2.0（分栏布局进化）** | 非对称、可交互的模块，每个格子是微型控制面板 | Dashboard 以 2×2 + 全宽混排的 Bento 网格取代线性列表，小卡片直接内嵌交互控件 |
| **Predictive UI（预测性界面）** | 基于本地 AI 意图识别，根据用户当下状态动态重组模块 | `ContextualDashboardEngine` 根据时段、已完成数据、计划进度，重新排列 Dashboard 模块优先级 |
| **Tactile Feedback（触觉化反馈）** | Neomorphism 2.0 + 精准 Taptic Engine 联动，"好摸"的 UI | 长按卡片时触发 `.medium` impact + 视觉凹陷；滑动进度环时触发 `.selection` 反馈；完成打卡时触发 `.success` notification |

#### 与 GrowPal 的对比定位

```
GrowPal                         GymNerd
────────────────────────────── ────────────────────────────────
freemium + 变现压力             完全免费（BYOK token 自付）
订阅墙遮挡核心功能              无功能墙
饮食 & 体重监控强              + 健身规划 & 饮食规划（AI 生成）
原生感极强，Bento 布局          继承其原生感，加入 Liquid Glass
深度压感长按展开细节            同等交互 + 更完整的 AI 对话层
```

---

### 10.1 设计 Token

#### 颜色系统

```
【背景层】
Background Primary    #FFFFFF           页面主背景（实体）
Background Secondary  #F2F2F7           分组列表背景（iOS system grouped）
Background Tertiary   #E5E5EA           内嵌区域、骨架屏

【Liquid Glass 材质层（优先使用系统 Material）】
Glass Ultra Thin      .ultraThinMaterial  Tab Bar、浮层、NudgeCard 背景
Glass Thin            .thinMaterial       快捷操作栏（Chat 底部）
Glass Regular         .regularMaterial    模态浮层、ActionSheet
Glass Tint (Brand)    rgba(27,44,78,0.12) 品牌色玻璃（选中态卡片背景）

【卡片 & 表面】
Surface               #FFFFFF           实体卡片背景（Bento 格子）
Surface Elevated      #FFFFFF           带阴影的浮层卡片
Separator             rgba(60,60,67,0.12) 分割线（系统值，深色模式自适应）

【品牌色】
Brand                 #1B2C4E           深靛蓝（沉稳、科技感）
Brand Light           #EEF1F8           品牌色浅底（标签、选中态背景）
Brand Glass           rgba(27,44,78,0.10) 品牌色玻璃叠加层

【功能色】
Positive              #34C759           热量达标、训练完成（iOS system green）
Warning               #FF9F0A           接近上限、提醒（iOS system orange）
Negative              #FF3B30           超标、错误（iOS system red）
Info                  #007AFF           信息提示（iOS system blue）

【文字层】
Text Primary          #1A1A1A           主文字
Text Secondary        #6C6C70           次级文字、说明
Text Tertiary         #AEAEB2           占位符、禁用态
Text OnBrand          #FFFFFF           品牌色/深色背景上的文字
Text OnGlass          使用系统 .primary / .secondary  玻璃材质上的文字，自动适配深色模式
```

#### 字体（全部使用 SF Pro，中文 PingFang SC）

```
Display     SF Pro Rounded · Bold · 34pt      大数字（热量、体重）— 呼吸感数字
Title 1     SF Pro Display · Semibold · 28pt  页面主标题
Title 2     SF Pro Display · Semibold · 22pt  Bento 卡片标题
Headline    SF Pro Text · Semibold · 17pt     列表标题、按钮
Body        SF Pro Text · Regular · 17pt      正文、对话气泡
Subhead     SF Pro Text · Regular · 15pt      副标题、Chip 标签
Caption     SF Pro Text · Regular · 12pt      时间戳、角标

原则：不用 Heavy/Black 字重。大数字用 SF Pro Rounded 增加圆润感与亲近感，
      普通文字用 SF Pro Text 保持密度。层级通过大小+颜色建立，非字重。
```

#### 间距与圆角

```
【间距单位】
xs   4pt    内部紧凑间距
sm   8pt    图标与文字间距、Bento 格子间隙
md   12pt   卡片内边距（compact）
lg   16pt   卡片内边距（standard）
xl   20pt   Bento 区块间距
2xl  24pt   页面水平边距
3xl  32pt   大模块间距

【圆角】
sm   8pt    标签、Chip
md   12pt   标准 Bento 格子卡片
lg   16pt   大卡片、ActionSheet
xl   20pt   输入框、大按钮、全宽卡片
xxl  28pt   Hero 卡片（热量主卡）
full 9999pt 胶囊形按钮、进度标签

【阴影（分层）】
卡片标准：  color rgba(0,0,0,0.07)  offset(0,2)   blur 10pt
卡片悬浮：  color rgba(0,0,0,0.12)  offset(0,6)   blur 20pt  （长按展开时）
无大阴影，保持轻盈感；玻璃材质卡片不加额外阴影（系统材质自带景深）
```

#### Taptic Engine 规范

```
【场景 → 反馈类型（UIImpactFeedbackGenerator / UINotificationFeedbackGenerator）】

轻量交互（Chip 点击、按钮普通点击）    → .light impact
标准交互（卡片勾选完成、切换 Tab）     → .medium impact
重要操作（长按展开卡片、拖拽排序开始） → .rigid impact + 视觉凹陷 2pt
成功反馈（打卡完成、计划生成完毕）     → .success notification
警告反馈（超出热量目标、操作失败）     → .warning notification
进度环/滑块滑动经过刻度点              → .selection feedback（每10%一次）

原则：不滥用震动；静音模式下视觉反馈独立存在，不依赖震动传递信息。
```

---

### 10.2 导航结构

5 个 Tab，Chat 居中且视觉突出：

```
┌─────┬─────┬─────────┬─────┬─────┐
│ 今日 │ 计划 │  对话   │ 数据 │ 我的 │
│  ⌂  │  📋 │  ✦ 对话  │  📈 │  👤 │
└─────┴─────┴─────────┴─────┴─────┘

今日  → Dashboard（今日总览）
计划  → Plan（周计划卡片列表）
对话  → Chat（AI Agent 主界面，Tab 图标用 Brand 色 + 稍大）
数据  → Progress（趋势图表）
我的  → Settings + 用户信息
```

**对话 Tab** 的图标比其他 Tab 稍大（28pt vs 24pt），颜色始终保持 Brand 色（不随选中态变化），强调 Chat 是核心功能。

---

### 10.3 各界面布局

#### 今日（Dashboard）— Bento Grid 2.0 布局

Dashboard 采用**非对称 Bento 网格**，模块由 `ContextualDashboardEngine` 根据用户当前状态动态排序。每个格子不只是展示容器，而是内嵌了主要操作（如快速记录、快速喝水）的微型控制面板。

**模块优先级规则（`ContextualDashboardEngine`）：**
```
早餐时段（06:00-10:00） → 热量卡置顶，体重卡第二（晨起记录）
训练时段（17:00-20:00） → 训练卡置顶，饮水卡第二
睡前（21:00+）         → 当日总结卡置顶（摘要热量/训练/饮水完成度）
目标完成日            → 里程碑庆祝卡取代 AI Tips 位置
```

**布局线框（标准状态 · 白天）：**
```
┌────────────────────────────────────┐
│  状态栏                             │
│  Good morning, 小李  🔔            │  ← 问候语（时段感知）+ 通知
├────────────────────────────────────┤
│  ┌──────────────────────────────┐  │
│  │  今日热量                 📝 │  │  ← Hero 卡（全宽，圆角 xxl=28pt）
│  │                              │  │    右上角快速记录按钮（Liquid Glass 材质）
│  │         1 2 0 0              │  │  ← Display 字号，Brand 色
│  │      / 1800 kcal             │  │
│  │   ●●●●●●●●○○○○  67%         │  │  ← 进度环（Swift Charts，触摸时 selection 反馈）
│  │                              │  │
│  │  蛋白质      碳水       脂肪 │  │  ← 三栏宏量，点击跳 Progress
│  │   68g ✓      142g       38g  │  │    蛋白质达标则显示绿色勾
│  └──────────────────────────────┘  │
│                                    │
│  ┌─────────────┐ ┌─────────────┐  │  ← 两栏小 Bento 格（各占 ~半宽）
│  │ 今日训练     │ │ 今日饮水     │  │
│  │ ─────────── │ │ ─────────── │  │
│  │ 上肢力量 A  │ │  750        │  │
│  │ 60 min      │ │  /2000 ml   │  │
│  │             │ │  ●●●○○○○   │  │  ← 饮水格：内嵌 +300ml 按钮
│  │ [开始训练]  │ │  [+300ml]  │  │    点击直接记录，.medium impact
│  └─────────────┘ └─────────────┘  │
│                                    │
│  ┌──────────┐ ┌───────────────┐   │  ← 非对称：1/3 + 2/3
│  │  体重     │ │ 近7天热量趋势  │   │
│  │ ──────── │ │ ─────────── │   │
│  │  71.6 kg │ │  ▇ ▅ ▇ ▆ ▇ ▅│   │  ← 折线/柱状迷你图（Swift Charts）
│  │  ↓ -0.5  │ │  均值1650    │   │
│  │ [记录]   │ │              │   │
│  └──────────┘ └───────────────┘   │
│                                    │
│  ┌──────────────────────────────┐  │  ← 最近运动 Section（全宽）
│  │  最近运动          查看全部 > │  │    Section Header + 导航按钮
│  ├──────────────────────────────┤  │
│  │ ┌────────────────────────┐   │  │  ← 运动行（WorkoutRow）
│  │ │ 🟢  力量训练  ●●■    昨天 >│  │    图标 + 类型 + 肌群点 + 日期
│  │ │     338 千卡  │  53 分钟   │  │    热量 | 时长（竖线分隔）
│  │ └────────────────────────┘   │  │
│  │ ┌────────────────────────┐   │  │
│  │ │ 🟢  力量训练  ●●    3/16 > │  │
│  │ │     285 千卡  │  46 分钟   │  │
│  │ └────────────────────────┘   │  │
│  │  （最多展示 3 条，点"查看全部"→ WorkoutLog 列表页）
│  └──────────────────────────────┘  │
│                                    │
│  ┌──────────────────────────────┐  │
│  │  💡 今日建议                  │  │  ← AI Tips 卡（Liquid Glass 材质）
│  │  "本周蛋白质摄入持续偏低，    │  │    懒加载，Nudge 有内容时被替换
│  │   午餐可以考虑加一个鸡蛋…"  │  │
│  └──────────────────────────────┘  │
└────────────────────────────────────┘
```

**Bento 格子交互规范（GrowPal 风格深度压感）：**
```
普通点击   → 跳转对应详情页（MealLog / WorkoutLog / Progress）
长按格子   → 触发 .rigid impact + 格子视觉下沉 2pt（scaleEffect 0.97）
             展开内联细节（今日各餐明细 / 训练动作列表）
             松手后 spring 回弹（stiffness 300, damping 20）
内联快捷操作按钮 → 格子内直接执行，无需跳转页面（如 [+300ml] [记录体重]）
```

#### Dashboard · 最近运动 Section 详细规范

**位置：** 两栏小 Bento 格（训练 + 饮水）下方，AI Tips 卡上方；始终可见，不受 `ContextualDashboardEngine` 优先级排序影响。

**数据来源：**
- 优先读 `WorkoutLog`（SwiftData）中最近 `startedAt` 倒序的 3 条记录
- 若用户授权 HealthKit 且 SwiftData 无记录，fallback 读 HealthKit Workout samples

**WorkoutRow 卡片规范：**
```
┌──────────────────────────────────────────┐
│  [图标圈]  类型名    [肌群小点 ×N]   日期 > │
│            热量数字 千卡 │ 时长          │
└──────────────────────────────────────────┘
```
| 元素 | 规格 |
|------|------|
| 图标圈 | 48×48pt，`brandLight` 背景（绿色浅色），SF Symbol 居中，`brandPrimary` 色 |
| 类型名 | `.system(size: 15, weight: .semibold)`，`textPrimary` |
| 肌群小点 | 直径 7pt 圆点，最多 4 个，颜色对应肌群（`brandPrimary` / `brandAccent` / `textTertiary`）；从 `WorkoutLog.exercises` 提取肌群分类 |
| 日期 | 今天→"今天"，昨天→"昨天"，否则"M月d日"；`.system(size: 13)`，`textSecondary` |
| `>` 箭头 | `chevron.right`，`textTertiary`，跳转 WorkoutLog 详情页 |
| 热量 | `\(Int(kcal)) 千卡`，`.system(size: 22, weight: .bold)`，`textPrimary` |
| 分隔竖线 | 1pt，`textTertiary.opacity(0.4)` |
| 时长 | `\(min) 分钟` 或 `\(h)h \(m)m`；`.system(size: 22, weight: .bold)`，`textPrimary` |

**Section Header：**
```swift
HStack {
    Text("最近运动")
        .font(.system(size: 17, weight: .bold))
    Spacer()
    NavigationLink("查看全部") { WorkoutLogListView() }
        .font(.system(size: 14))
        .foregroundStyle(Color.brandPrimary)
}
```

**空状态：**
```
┌──────────────────────────────┐
│  还没有运动记录               │
│  去 Chat 说一句"今天跑了30分钟"│
│  或点击下方快速记录            │
│           [记录运动]          │
└──────────────────────────────┘
```

**卡片样式：**
- 背景：`.backgroundPrimary.opacity(0.94)` + `ultraThinMaterial`
- 圆角：`cornerRadius: 16, style: .continuous`
- 描边：`Color.white.opacity(0.8)` strokeBorder 1pt
- 阴影：`black.opacity(0.04)` radius 10 y 4
- 每行之间间距：`8pt`；点击整行 → `.selection` Taptic + 跳转详情

#### 计划（Plan）

```
┌────────────────────────────────────┐
│  本周计划  2026-03-09 ~ 03-15      │
│                        [生成新计划]│
├────────────────────────────────────┤
│  周一  3/9                   今天  │  ← 日期 Tab 横向滚动
│  ─────────────────────────────    │
│  ┌──────────────────────────────┐  │
│  │  早餐                    ✓  │  │  ← 完成态绿色勾
│  │  燕麦粥 + 水煮蛋             │  │
│  │  380 kcal  蛋白质 24g       │  │
│  │  🏷 快手   低脂             │  │
│  └──────────────────────────────┘  │
│                                    │
│  ┌──────────────────────────────┐  │
│  │  午餐                        │  │
│  │  鸡胸肉沙拉 + 全麦吐司        │  │
│  │  550 kcal  蛋白质 45g       │  │
│  │  🏷 高蛋白  外卖友好         │  │
│  │                   [换一个 ↻] │  │
│  └──────────────────────────────┘  │
│                                    │
│  ┌──────────────────────────────┐  │
│  │  🏋 训练  上肢力量 A          │  │
│  │  预计 60 分钟                 │  │
│  │  卧推 / 肩推 / 引体 / 绳索   │  │
│  │                   [开始训练] │  │
│  └──────────────────────────────┘  │
└────────────────────────────────────┘
```

#### 对话（Chat）

```
┌────────────────────────────────────┐
│  对话                         ···  │
├────────────────────────────────────┤
│  ┌──────────────────────────────┐  │
│  │ 💡 午餐还没记录               │  │  ← NudgeCard（可关闭）
│  │ 计划：鸡胸肉沙拉，550 kcal    │  │
│  │            [记录了] [换掉它]  │  │
│  └──────────────────────────────┘  │
│                                    │
│           ── 今天 ──              │
│                                    │
│  ┌────────────────────────┐       │
│  │ 早餐记录好了，继续加油  │       │  ← AI 气泡（左）
│  └────────────────────────┘       │
│                                    │
│              ┌──────────────────┐ │
│              │ 刚吃了碗面，大概 │ │  ← 用户气泡（右，Brand 色背景）
│              │ 500kcal          │ │
│              └──────────────────┘ │
│                                    │
│  ┌──────────────────────────────┐  │
│  │  ✅ 已记录午餐               │  │  ← ActionCard（居中）
│  │  杂酱面 · 约 500 kcal        │  │
│  │  碳水 ~75g · 蛋白质 ~18g    │  │
│  │                [编辑] [撤销] │  │
│  └──────────────────────────────┘  │
│                                    │
├────────────────────────────────────┤
│  [记录午餐] [记录训练] [喝水+200] … │  ← Quick Action Chips（横滑）
│  ┌──────────────────────┐  📷  ➤ │
│  │  说点什么…            │        │
│  └──────────────────────┘        │
└────────────────────────────────────┘
```

#### 数据（Progress）

```
┌────────────────────────────────────┐
│  数据                              │
│  [7天] [30天] [90天] [全部]        │  ← 时间范围选择器
├────────────────────────────────────┤
│  体重趋势                          │
│  ┌──────────────────────────────┐  │
│  │ 72.1kg      ↓ -0.5kg / 7天  │  │
│  │  ╮                           │  │
│  │   ╰─╮                        │  │
│  │      ╰──────                 │  │  ← 折线图
│  └──────────────────────────────┘  │
│                                    │
│  热量摄入                          │
│  ┌──────────────────────────────┐  │
│  │ 均值 1650 kcal/天  目标 1800 │  │
│  │  ▇ ▅ ▇ ▆ ▇ ▅ ▇              │  │  ← 柱状图
│  └──────────────────────────────┘  │
│                                    │
│  训练频率                          │
│  ┌──────────────────────────────┐  │
│  │  一 二 三 四 五 六 日         │  │
│  │  ● ○ ● ● ○ ● ○             │  │  ← 热力点图
│  │  ● ○ ● ○ ● ○ ○             │  │
│  └──────────────────────────────┘  │
│                                    │
│  饮水完成率  本周 68%              │
│  ████████████░░░░░░               │
└────────────────────────────────────┘
```

#### 我的（Settings）

```
┌────────────────────────────────────┐
│  我的                              │
├────────────────────────────────────┤
│  ┌──────────────────────────────┐  │
│  │  👤  小李                    │  │
│  │      目标：减脂到 65kg        │  │
│  │      进度：72.0 → 71.6kg    │  │
│  └──────────────────────────────┘  │
├────────────────────────────────────┤
│  AI 配置                      ›   │
│  饮水提醒                     ›   │
│  健康目标                     ›   │
├────────────────────────────────────┤
│  iCloud 同步               🟢 ›   │
│  从 Apple Health 导入         ›   │
│  导出数据                     ›   │
├────────────────────────────────────┤
│  订阅状态  免费版（BYOK）     ›   │
│  升级到 VIP                   ›   │
├────────────────────────────────────┤
│  版本信息 / 反馈              ›   │
└────────────────────────────────────┘
```

---

### 10.4 核心组件规范

#### Bento 格子卡片（BentoCard）
```
【实体卡（数据展示型）】
背景：Surface #FFFFFF
圆角：md（12pt）标准格子 / xxl（28pt）Hero 格子
阴影：rgba(0,0,0,0.07)  offset(0,2)  blur 10pt
内边距：lg（16pt）
交互：长按 → scaleEffect(0.97) + .rigid impact → spring 回弹

【玻璃卡（浮层/提示型）】
背景：.ultraThinMaterial + Brand Glass rgba(27,44,78,0.10) 叠层
圆角：lg（16pt）
内边距：lg（16pt）
使用场景：NudgeCard、AI Tips 卡、浮层快捷操作
```

#### Quick Action Chip
```
背景：.thinMaterial（Chat 底栏背景为玻璃时保持统一）/ #F2F2F7（普通页面）
圆角：full（胶囊形）
字体：Subhead · Medium
内边距：水平 12pt，垂直 6pt
选中态：Brand Glass 背景 + Brand 色文字
点击反馈：.light impact
```

#### 进度环 & 进度条
```
【进度环（CircularProgress）— 热量主卡专用】
线宽：10pt（外圈轨道）
圆角：lineCap .round
轨道色：rgba(0,0,0,0.06)
填充色：Positive（≤100%）/ Warning（>85% 逼近）/ Negative（>100%）
旋转动画：spring，拖拽时每 10% 触发 .selection feedback

【进度条（LinearProgress）— 饮水、宏量素】
高度：6pt
圆角：full
背景轨道：rgba(0,0,0,0.06)
填充色同上
```

#### 主按钮（CTA）
```
背景：Brand #1B2C4E
文字：Text OnBrand，Headline · Semibold
圆角：xl（20pt）
高度：50pt
按下态：scaleEffect(0.97) + 透明度 0.90 + .medium impact
```

#### 内联快捷按钮（格子内操作，如 [+300ml]）
```
背景：.ultraThinMaterial（玻璃态，嵌在实体卡内形成层次感）
圆角：full（胶囊）
字体：Subhead · Semibold，Brand 色
内边距：水平 10pt，垂直 5pt
点击：直接执行操作 + .medium impact，无跳转
```

#### AI 气泡
```
用户气泡：Brand 色背景，Text OnBrand，右对齐，圆角 16pt（右下角 4pt）
AI 气泡：.ultraThinMaterial 背景 + 轻微阴影，Text Primary，左对齐，圆角 16pt（左下角 4pt）
ActionCard：居中，Surface 背景，Positive/Brand 色左边框 3pt，圆角 12pt
NudgeCard：全宽，.thinMaterial 背景 + Brand Glass 叠层，Brand 色左边框 3pt，圆角 12pt
```

#### Tab Bar
```
背景：.ultraThinMaterial（iOS 26 原生 Liquid Glass Tab Bar）
对话 Tab 图标：28pt（其余 24pt），颜色始终 Brand（不随选中变色），强调核心地位
切换 Tab：.light impact
```

---

### 10.5 Onboarding 视觉风格

> GrowPal 风格：呼吸感配色 × 渐进式披露 × 触觉化选择反馈

```
【整体布局】
背景：全屏浅灰底（#F2F2F7，iOS system grouped），单列居中布局
进度：顶部细线进度条（Brand 色渐变，高度 4pt，圆角 full，animate 平滑推进）
返回：左上角圆形玻璃按钮（.ultraThinMaterial + chevron.left，28pt）
动态背景：无复杂光效，保持简洁，与 GrowPal 一致的干净感

【问题标题区（每屏顶部）】
主标题：SF Pro Rounded · Bold · 28pt，Text Primary，左对齐，行高舒展
副标题：Body · Regular · 17pt，Text Secondary，主标题下 8pt
两者之间有呼吸空间（主标题到选项区距离 32pt）

【选择卡片（Option Card）— 核心组件】
背景：Surface #FFFFFF，圆角 xl（20pt），阴影 rgba(0,0,0,0.05) offset(0,2) blur 8pt
内边距：垂直 16pt，水平 20pt
左侧：emoji 图标（28pt）
文字：Headline · Semibold，Text Primary
右侧：圆形单选圈（24pt，未选：rgba(60,60,67,0.18)；已选：Brand 色填充 + 白色勾）

选中态：
  背景 → Brand Light #EEF1F8
  边框 → Brand #1B2C4E，1.5pt
  视觉：卡片轻微缩放 scale(0.98) 后 spring 回弹至 scale(1.0)
  反馈：.medium impact（模拟物理按下感，GrowPal "下陷"效果的 iOS 实现）

多选题：右侧换为方形复选框（rounded corners 6pt），其余相同

卡片间距：8pt

【数字输入屏（身高/体重）】
大数字展示：SF Pro Rounded · Bold · 56pt，Brand 色，居中
单位标签：Body · Regular，Text Secondary，数字右下角
+-步进按钮：圆形，.ultraThinMaterial，直径 44pt，左右两侧
或：原生数字键盘（次选）
滑块：系统 Slider，Brand 色 tint，上方实时显示当前值

【可跳过的问题】
底部灰色文字链接："跳过这步"，Text Tertiary，Caption，点击 .light impact

【Phase 4 — "还有什么要说的？"屏】
切换到对话风格（与主 Chat 界面视觉一致）：
  AI 头像：圆形，.ultraThinMaterial + sparkle 图标
  AI 开场气泡：左对齐，.ultraThinMaterial 背景，附打字动画
  输入框：底部固定，.thinMaterial 背景
  顶部显示跳过按钮（"直接生成计划"），用 Text Secondary 色弱化

【Phase 5 — HealthKit 授权屏】
中央插图区：设备框架内展示健康 App 开关动画（参考 GrowPal 截图风格）
隐私说明：居中 Body 文字 + 🔒 图标，Text Secondary
主 CTA："继续"（Brand 背景）
次 CTA："跳过"（文字链接，Text Secondary）

【Phase 6 — 计划生成屏】
全屏沉浸态，Brand 色渐变背景（opacity 0.08）
居中：sparkle 动画 + 流式文字输出
底部：品牌标语（小字，不抢夺注意力）

【主 CTA 按钮（全局一致）】
位置：底部固定，距底部安全区 16pt
样式：Brand 背景，Text OnBrand，Headline · Semibold，圆角 xl（20pt），高度 52pt，全宽
按下：scaleEffect(0.97) + 透明度 0.90 + .medium impact
禁用态（未选择时）：背景 #E5E5EA，Text Tertiary，不可点击
```

---

### 10.6 空状态 & 加载态

```
空状态：
  居中图标（线性，Brand 色，64pt）
  Title 2 标题 + Body 说明文字
  可选：一个 CTA 按钮

加载态（LLM 流式输出前）：
  三点跳动动画（Brand 色，12pt 圆点）
  放在 AI 气泡内，气泡宽度固定

骨架屏（数据加载中）：
  Card 形状 + Background Tertiary 色块
  淡入淡出呼吸动画（透明度 0.4 ↔ 1.0，1.2s 周期）
```

---

## 十一、Agent 开发计划

### Agent 角色定义

```
architect     → 技术决策、接口设计、数据模型复核
data-engineer → SwiftData 模型、HealthKit 集成、ExportManager
ai-integrator → AI/ 目录下所有代码，Prompt 工程
ios-dev       → Features/ 视图层，SwiftUI 组件
ui-polisher   → Shared/UI，设计一致性，动画
```

### 开发阶段

**Sprint 1 — 骨架 & AI 层**
- [ ] `architect`: 初始化 Xcode 项目，AppContainer（依赖注入）
- [ ] `data-engineer`: 所有 SwiftData Model 定义
- [ ] `ai-integrator`: LLMProvider 协议 + OpenAICompatibleProvider + AnthropicProvider

**Sprint 2 — Onboarding** ✅ 已完成
- [x] `ai-integrator`: OnboardingPrompts.swift（Phase 4 自由对话开场白 + Phase 6 计划生成）
- [x] `ios-dev`: OnboardingView + 各 Phase 视图（Phase 0-7，GrowPal 问卷风格）
- [x] `data-engineer`: HealthKit 授权 & 数据导入（Phase 5）

**Sprint 3 — 主功能**
- [ ] `architect`: CloudKit 同步接入（ModelConfiguration + iCloud 开关 + CloudKit 兼容性检查）
- [ ] `ios-dev`: Dashboard / MealLog / WorkoutLog / Progress
- [ ] `ios-dev`: Plan 卡片视图（PlanView + MealCardView + WorkoutCardView）
- [ ] `ios-dev`: Hydration 饮水模块（进度视图 + 本地推送）
- [ ] `ai-integrator`: MealAnalysisPrompts + 图像识别流程
- [ ] `data-engineer`: ExportManager（JSON + CSV）
- [ ] `data-engineer`: HydrationLog + MealCard + WorkoutCard SwiftData 模型

**Sprint 4 — Chat Agent & Settings**
- [ ] `ai-integrator`: `AgentTool` 协议 + 全部 8 个工具实现
- [ ] `ai-integrator`: `ChatAgentService`（Agent Loop + 降级 JSON 提取模式）
- [ ] `ai-integrator`: `AgentContext` 上下文构建（用户画像摘要 + 今日数据注入）
- [ ] `ios-dev`: Chat 界面（流式气泡 + ActionCard 确认卡片 + 撤销/编辑）
- [ ] `ios-dev`: Settings 界面（Provider 配置）
- [ ] `ai-integrator`: 上下文管理（对话摘要压缩）

**Sprint 5 — 打磨** ✅ 已完成
- [x] `ui-polisher`: 全局设计系统、空状态、加载动画
- [x] `architect`: 错误处理统一、边界情况
- [x] 全功能联调

---

## 十二、关键技术决策记录

| 决策 | 选择 | 原因 |
|------|------|------|
| 本地数据库 | SwiftData | iOS 17+，与 SwiftUI 深度集成，比 CoreData 简洁 |
| 最低支持版本 | iOS 17 | SwiftData 需要 iOS 17，HealthKit API 更完善 |
| 网络层 | URLSession (async/await) | 无需第三方，原生支持 SSE streaming |
| 图表 | Swift Charts | 原生，iOS 16+，满足基础需求 |
| AI 流式输出 | Server-Sent Events (SSE) | 所有主流 LLM API 均支持 |
| Prompt 多语言 | 中文为主，英文备用 | 目标用户以中文用户为主，中文 Prompt 效果更稳定 |
| 无第三方依赖原则 | 尽量使用 Apple 原生 | 减少维护成本，提高安全性 |
| VIP 后端最小化 | 仅做 token 鉴权 + 请求转发，无状态 | 保持"本地优先"承诺，不存储用户数据 |
| 收入模式 | BYOK 免费 + VIP 订阅（RevenueCat） | 不靠功能阉割，只靠解决"不会配置 Key"的问题变现 |
| 云同步 | SwiftData + CloudKit（.automatic） | 零后端成本，数据存用户自己的 iCloud，符合本地优先理念 |
| 账号系统 | 无自建账号，依赖 Apple ID（iCloud） | 减少摩擦，iOS 用户天然已登录 |

---

## 十三、隐私 & 安全

- API Key 存储在 **Keychain**，不写入 SwiftData
- 无任何数据上传到 GymNerd 服务器（因为根本没有服务器）
- 用户与 LLM 的对话直接从设备发往用户选择的 Provider，GymNerd 不中转
- 照片仅在分析时发送，不永久存储在服务器
