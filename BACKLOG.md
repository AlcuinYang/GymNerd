## 🟠 P1 — 核心

### FEAT-11：被动记忆提取 —— 每轮对话结束后自动学习用户事实

**背景：** 现有记忆写入依赖主 Agent 主动调用 `store_memory` 工具，判断遗漏时记忆就永久丢失。改为每轮对话结束后由独立轻量 LLM 调用专门提取，不干扰主对话流程。

**新增文件：** `GymNerd/AI/Agent/MemoryExtractor.swift`

```swift
struct MemoryExtractor {
    let router: LLMRouter

    /// 从一轮对话中提取值得长期记忆的用户事实，写入 SwiftData
    func extractAndSave(
        userMessage: String,
        assistantReply: String,
        existingMemories: [AIMemoryEntry],
        modelContext: ModelContext
    ) async
}
```

**实现要求：**

1. **Prompt 设计**（System）：
   ```
   你是记忆提取助手。从用户与健身AI的一轮对话中，提取值得长期记忆的用户事实。
   只提取明确陈述的事实，不推测。已有记忆中已有的信息不重复输出。
   
   category 枚举：pr（训练最大重量）/ preference（偏好习惯）/ health（健康信息）/ lifestyle（生活方式）/ goal（目标）/ note（其他备注）
   
   输出 JSON 数组，无需解释。若无值得提取的内容，输出空数组 []。
   格式：[{"key":"bench_press_1rm","value":"100kg","category":"pr"},...]
   ```
   User 部分传入：`用户说：{userMessage}\nAI回复：{assistantReply}\n\n已有记忆：{existingMemories 的 key 列表}`

2. **调用策略：**
   - 使用 `router.primaryProvider` 非流式调用（`chat()`），不用 tool use
   - 请求参数：`maxTokens: 512`，`temperature: 0`（稳定输出）
   - 如果 LLM 调用失败或解析失败，静默忽略（不影响主流程）

3. **写入逻辑：**
   - 解析返回的 JSON 数组
   - 对每条结果：若 `key` 已存在于 `AIMemoryEntry`，更新 `value` 和 `updatedAt`；否则新增
   - 写入 `modelContext`，调用 `try? modelContext.save()`

4. **调用时机 —— 在 `ChatViewModel.swift` 中接入：**
   - 找到现有的 `memoryService.appendTurn(userText:assistantText:)` 调用位置
   - 在其**之后**，异步触发提取（`Task { await extractor.extractAndSave(...) }`）
   - 传入 `userMessage`、`assistantReply`（完整回复文本）、当前 `AIMemoryEntry` 列表、`modelContext`
   - `MemoryExtractor` 实例在 `ChatViewModel` 初始化时通过 `AppContainer` 传入（或直接用 `router` 构造）

5. **AppContainer 接入：**
   - `AppContainer.swift` 中新增 `memoryExtractor: MemoryExtractor` 属性（用已有 `router` 构造）
   - 注入到 `ChatViewModel`

**不需要改动：** `StoreMemoryTool` 保留，Agent 仍可主动写记忆，两条通道互补。

---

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

### TECH：评估 Swift 6 语言模式迁移

当前 SWIFT_VERSION=5.9（Xcode 26 下的 Swift 5 语言模式）。迁移到 Swift 6 模式可获得编译期数据竞争检查，但需要处理严格并发：ObservableObject / ModelContext 跨 Task 传递、AsyncThrowingStream continuation 捕获等都会报错。工作量中等偏大，建议功能稳定后单独排期，一次性迁移并全量回归。
