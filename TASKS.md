# GymNerd · 开发任务板

> 由架构师（Claude）维护。Codex 完成编码、架构师 review 通过后删除对应条目。
> 优先级：🔴 P0 阻断 → 🟠 P1 核心 → 🟡 P2 体验

---

## ✅ 已完成（参考）

- OpenAI-compatible SSE 流式对话 + tool use（含 `indexToId` streaming delta 修复）
- `ChatAgentService` native tool loop：assistant 消息含 `tool_calls` 数组正确追加到历史
- Chat 输入框触摸拦截修复（装饰渐变层加 `.allowsHitTesting(false)`）
- HealthKit 扩展读取：`heartRate` / `appleSleepingWristTemperature` / `respiratoryRate`
- Dashboard 昨晚生命体征 Section（睡眠时长、睡眠心率、腕温）
- Kimi `kimi-k2-turbo-preview` 模型切换
- LogMealTool / LogWorkoutTool / LogBodyMetricTool 补全 `parametersSchema` properties（修复"未命名餐食 · 0 kcal"）
- Dashboard 新增"最近运动"Section（最近 3 条 WorkoutLog，含空状态）
- Chat 对话历史持久化到 SwiftData（`ConversationSession`，最多 20 轮）
- Chat 输入框回车发送（`.submitLabel(.send)` + `.onSubmit`）
- Dashboard 今日步数 & 主动消耗热量（`fetchTodayStepCount` / `fetchTodayActiveCalories`，`UserProfile.dailyStepGoal`）
- Chat 对话历史核查：确认 `history` 正确传入每次 LLM 请求
- Onboarding Phase2 饮食偏好 `ScrollView` 包裹（10 个选项卡不再被截断）
- FEAT-05：`get_recent_logs` 返回实际内容（含 parametersSchema days/type/limit）
- FEAT-06：新增 `get_exercise_alternatives` Tool + `ExerciseLibrary` 静态映射表
- FEAT-07：`AgentContext` 加入 `router`，`GeneratePlanTool` LLM 生成 + 规则降级，`UpdatePlanMealTool` LLM 餐食生成
- UX-06：WorkoutLogView 全面重设计（ScrollView + GNCard，结构化动作输入）
- UX-07：ProgressView 重设计（Tab 结构 + WorkoutSessionCard + WorkoutDetailView + 心率区间）
- FEAT-08：计划页热量缺口可视化（CalorieBudgetBannerView + CalorieBudgetService）
- Chat 键盘 Bug 修复：键盘弹出不再顶起 Tab Bar，输入框贴键盘顶部，点击空白收键盘
- Chat 系统 prompt 加入多轮补全规则（rule 5，临时缓解措施）
- UX-08：Dashboard"最近运动"改为 HealthKit 只读数据 + GrowPal 风格卡片
- ARCH-01：多轮 Slot Filling —— 追问后的补充回答能正确触发工具调用（PendingSlotIntent 状态机）
- BUG-01：Phase6 计划生成解析失败 —— `repairJSON`（补 `}`、替换中文 key、补逗号）+ `spanJSON` 兜底 + `allJSONObjects` 多块尝试 + `GeneratedAlternative` 宽松 decoder + Prompt 新增英文 key 强制规则 + `maxTokens` 提升至 8192
- DBG-01：`DebugLogger`（`#if DEBUG`，NDJSON 写入 `Documents/gymnerd_debug.json`）+ OnboardingViewModel / ChatViewModel 调用点接入
- BUG-02：`repairJSON` 全角冒号正则修复（`"key"："` → `"key":"`）+ `calutes` key 修正 + `CodingKeys` fallback decode
- BUG-03：`phase4SystemPrompt` 规则5改为 Q&A 问答对格式记录 `freeformNotes`
- BUG-04：`ConversationMemoryService` 压缩参数修正（`maxMessageCount=30` / `preservedRecentMessageCount=15`）
- FEAT-09：`UpdatePlanWorkoutTool` — 已完成/HealthKit同步运动只读保护 + 未完成计划可修改
- FEAT-10：`ChatAgentService` 系统Prompt规则7（计划偏差主动推理）+ `maxIterations` 提升至6

---

## 🟠 P1 — 核心

### UX-10：GNCard 圆角与 AppTheme.cardCornerRadius 冲突，全 App 卡片不统一

**根因：**
- `GNCard.swift` 使用 `radiusMD = 12pt`
- `AppTheme.cardCornerRadius = 20pt`（= radiusXL）
- `Phase0View`、`OptionCardGroup` 等用的是 `AppTheme.cardCornerRadius`
- 结果：Onboarding 选项卡 20pt，主界面内容卡 12pt，视觉风格割裂

**决策（由架构师定）：** 统一为 `radiusXL = 20pt`，与 Onboarding 保持一致，符合 iOS 26 圆润趋势。

**改动：**

1. `GNCard.swift`：把 `cornerRadius: .radiusMD` 改为 `cornerRadius: .radiusXL`（两处：`clipShape` 和 `overlay` 的 `strokeBorder`）
2. `AppTheme.swift`：把 `cardCornerRadius` 改为直接引用 `CGFloat.radiusXL`（避免后续再出现两个来源）

---

### UX-11：Phase2View 违反 Onboarding 一屏一问规范

**根因：** Phase2 用 `TabView` + `tabViewStyle(.page)` 把「职业」「烹饪能力」「饮食限制」「每日预算」4 个问题放在同一个 View 内分页。虽然分页了，但这 4 个维度在语义上完全独立，应该作为 4 个独立的 `OnboardingPhase` 子步骤，每步有自己的进度指示，和 Phase0-3 其他步骤平级。

**改动量较大，拆分为子任务：**

1. 在 `OnboardingPhase` 枚举（`Domain/Models/OnboardingPhase.swift`）中把 Phase2 拆成 4 个子步 `phase2a`（职业）/ `phase2b`（烹饪）/ `phase2c`（饮食）/ `phase2d`（预算）
2. 把现有 `Phase2View.swift` 拆成 4 个独立 View（`Phase2aView`... `Phase2dView`），每个都是全屏单问题 + 大圆角选项卡 + `brandLight` 选中态
3. `OnboardingView.swift` 路由表更新，把原来跳 `phase2` 的逻辑改为依次跳 `phase2a→phase2b→phase2c→phase2d`
4. 进度条要更新为新的总步数（原 6 步 → 现 9 步或保持 6 大步内嵌进度）

**注意：** Phase2 原有的 `@Binding var draft` 数据流不要改动，只动 UI 层。

---

### UX-12：NudgeCardView 缺 `.ultraThinMaterial` 毛玻璃效果

**根因：** 设计规范（DESIGN.md 10.0）要求 NudgeCard 使用 Liquid Glass 毛玻璃，但 `NudgeCardView.swift` 目前是 `GNCard`（实色背景）包一层渐变 overlay，没有材质感。

**改动：** 把 `NudgeCardView` 的背景从 `GNCard` 换成 `.ultraThinMaterial`：

```swift
// 改前
GNCard { ... }

// 改后（结构示意）
content
    .padding(.spacingLG)
    .background(.ultraThinMaterial)
    .clipShape(RoundedRectangle(cornerRadius: .radiusXL, style: .continuous))
    .overlay(
        RoundedRectangle(cornerRadius: .radiusXL, style: .continuous)
            .strokeBorder(.white.opacity(0.25), lineWidth: 1)
    )
    .shadow(color: .brandPrimary.opacity(0.06), radius: 12, x: 0, y: 4)
```

---

### UX-15：Phase4View 输入框样式过时（老式 `.roundedBorder`）

**根因：** `Phase4View.swift` 的输入区使用 `.textFieldStyle(.roundedBorder)` + `.keyboardDismissToolbar()`，展现为原生灰边框输入框 + 系统「完成」工具栏按钮，与 ChatView 的毛玻璃 composerDock 风格完全不一致。

**改动：** 重构 `Phase4View.swift` 底部输入区，改为与 ChatView composerDock 一致的样式：

1. 删除 `.textFieldStyle(.roundedBorder)` 和 `.keyboardDismissToolbar()` 调用
2. 将 `TextField` 嵌入自定义容器：
```swift
HStack(spacing: .spacingMD) {
    TextField("随便说...", text: $inputText, axis: .vertical)
        .lineLimit(1...5)
        .font(.body)
        .foregroundStyle(.primary)

    Button { Task { await send() } } label: {
        Image(systemName: "arrow.up.circle.fill")
            .font(.system(size: 28))
            .foregroundStyle(inputText.trimmingCharacters(in: .whitespaces).isEmpty ? .tertiary : .brandPrimary)
    }
    .disabled(inputText.trimmingCharacters(in: .whitespaces).isEmpty)
}
.padding(.horizontal, .spacingLG)
.padding(.vertical, .spacingMD)
.background(.ultraThinMaterial)
.clipShape(RoundedRectangle(cornerRadius: .radiusFull, style: .continuous))
.overlay(RoundedRectangle(cornerRadius: .radiusFull, style: .continuous)
    .strokeBorder(.white.opacity(0.25), lineWidth: 1))
.padding(.horizontal, .spacingLG)
.padding(.bottom, .spacingLG)
```
3. 点击空白处收键盘：在外层容器加 `.onTapGesture { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }`

---

### UX-16：双 Tab Bar 问题（原生 Tab Bar 未完全隐藏）

**根因：** `GymNerdApp.swift` 在 `TabView` 上设置了 `.toolbar(.hidden, for: .tabBar)`，但这个修饰器不能穿透 `NavigationStack`。每个 Tab 的子视图内部有 `NavigationStack`，NavigationStack 会重新创建工具栏环境，使系统原生 Tab Bar 在某些跳转路径下再次出现，叠在浮动 Tab Bar 上方。

**改动：** 在以下 5 个 Tab 根视图的 `NavigationStack` 的根内容上各加一行：

- `Features/Dashboard/DashboardView.swift`
- `Features/Chat/ChatView.swift`
- `Features/Plan/PlanView.swift`
- `Features/Progress/ProgressView.swift`（或同名文件）
- `Features/Settings/SettingsView.swift`

每个文件找到最顶层 `NavigationStack { ... }` 的直接子视图（通常是 `ScrollView` 或 `VStack`），在其上添加：
```swift
.toolbar(.hidden, for: .tabBar)
```

如果 NavigationStack 内还有 `NavigationLink` 跳转的详情页，详情页也同样添加，确保整条导航链路都不显示原生 Tab Bar。

---

## 🔴 P0 — 阻断

> 暂无阻断任务

---

## 🟡 P2 — 体验

### UX-13：硬编码数值替换为 Design Token

**涉及文件与具体位置：**

| 文件 | 问题 | 修正 |
|------|------|------|
| `ChatView.swift` | `spacing: 14` | → `.spacingMD`(12) |
| `ChatView.swift` | `padding: 18`（横/纵） | → `.spacingLG`(16) |
| `ChatView.swift` | `cornerRadius: 30`（composer） | → `.radiusFull` |
| `OptionCardGroup.swift` | `cornerRadius: 24` | → `.radiusXXL`(28) |
| `OptionCardGroup.swift` | `spacing: 14` | → `.spacingMD`(12) |
| `ProgressView.swift` | `padding: 10`（垂直） | → `.spacingSM`(8) |
| `Phase2View.swift` | `spacing: 14` | → `.spacingMD`(12) |
| `Phase2View.swift` | `.padding(.bottom, 24)` | → `.spacing2XL` |

---

### UX-14：长按/选中缺 Haptic Feedback

**改动：**

1. `Features/Plan/MealCardView.swift`：找到 `.onLongPressGesture` 或 `longPressAction`，在触发时加 `AppTheme.hapticRigid()`
2. `Features/Plan/WorkoutCardView.swift`：同上
3. `Features/Plan/PlanView.swift`：找到 weekday selector（Tab / Picker 切换），在 `onChange` 中加 `AppTheme.hapticMedium()`
