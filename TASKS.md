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
- UX-10：GNCard 圆角统一为 `radiusXL = 20pt`
- UX-11：Phase2 Onboarding 拆分为 4 个独立子步骤（`phase2a`/`phase2b`/`phase2c`/`phase2d`）
- UX-12：NudgeCardView 换用 `.ultraThinMaterial` 毛玻璃背景
- UX-15：Phase4View 输入框改为 composerDock 风格
- FEAT-11：被动记忆提取（`MemoryExtractor`）落地 + review 加固：失败回合不写会话记忆/不触发提取（`turnSucceeded` 守卫）；提取器改为写入前重取最新快照，消除连发消息插入重复 key 的竞态；JSON 解析改为截取首 `[` 到末 `]`；LLM/保存失败路径补日志
- UX-17：新增共享组件 `Shared/UI/LiquidGlassCard.swift`（`liquidGlassCard()` 修饰符，iOS 26 原生 `glassEffect` + iOS 17-25 Material 回退），NudgeCardView 接入并按规范去掉玻璃卡阴影
- UX-18：新增 `Shared/UI/GNInputField.swift`（`gnInsetField()` 内嵌填充输入框），清除全仓库老式 `.textFieldStyle(.roundedBorder)`（Phase0View / MealCardView / WorkoutCardView 行内编辑）
- BUG-05：`ChatAgentService.buildMessages` 历史窗口修复 — 历史摘要（history 首位 system 消息）固定保留，会话窗口 `suffix(10)` → `suffix(20)`。原 bug：长对话时摘要恰好被截掉、模型每轮只见 5 个来回，是"对话不智能"的主因
- 测试修复：`AgentContext` 新增 `memories` 字段后，NudgeEngineTests / QuickActionProviderTests / ContextBuilderTests 共 6 处调用点补 `memories: []`
- 仓库清理：删除根目录空壳 `Domain/`（0 字节 DebugLogger 残留）；`Untitled` → `BACKLOG.md`；`.gitignore` 补 `console_output.md` / `CODEX_SESSION.md`
- AI-01：Prompt 缓存重构 — `staticSystemPrompt`（字节级稳定）+ 动态上下文独立第二条 system 消息；`AnthropicProvider` system 改 block 数组、首块加 `cache_control: ephemeral`；附带修复 assistant 消息 `tool_use` block 编码（原先 toolCalls 被丢弃，Anthropic tool_result 无配对会 400）
- AI-02：`runJSONFallbackLoop` 补齐 `maxIterations` 多轮工具循环，工具结果以 user 消息喂回，保留 JSON→纯文本→关键词路由三级兜底
- AI-03：历史窗口 token 预算制（`historyTokenBudget=8000`，字符数/2 估算），含截断点落在 assistant/tool 消息的边界修正
- AI-04：每轮状态提醒（时段 + 今日热量/训练/饮水一行摘要），按设计与 AI-01 的动态 system 消息合并，未重复注入
- AI-05：记忆分层注入 — pr/health/goal/preference 长期保留，lifestyle/note 仅 30 天内 + 时间前缀标注；总量上限 20 条按 `updatedAt` 取最新；`MemoryExtractor` prompt 补 lifestyle 归类规则
- UX-13：硬编码数值替换为 Design Token（OptionCardGroup / ChatView 等）
- UX-14：长按/选中触感确认已齐（MealCard/WorkoutCard `hapticRigid`、PlanView weekday `hapticMedium`，过期条目）
- UX-16：全部 5 个 Tab 根视图 + WorkoutDetailView 加 `.toolbar(.hidden, for: .tabBar)`，双 Tab Bar 消除

---

## 🟠 P1 — 核心

> 暂无——AI-01 / AI-02 / UX-16 已通过验收，见「✅ 已完成」

---

## 🔴 P0 — 阻断

> 暂无阻断任务

---

## 🟡 P2 — 体验

### MAINT-01：统一 pbxproj 中不一致的 SWIFT_VERSION【已实现，待 review】

**根因（架构师 review）：** `GymNerd.xcodeproj/project.pbxproj` 中 `SWIFT_VERSION` 一处为 `5.0`、一处为 `5.9`（不同 build configuration 各写了一个值），语言模式因配置而异。

**改动：** 全部统一为 `SWIFT_VERSION = 5.9`（共 2 处，直接改 pbxproj）。不要升到 6.0——Swift 6 严格并发是独立迁移项，已记入 BACKLOG。

**验收：** `grep SWIFT_VERSION` 只出现 5.9；构建 + 测试通过。

---
