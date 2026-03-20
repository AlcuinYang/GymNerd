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

---

## 🔴 P0 — 阻断

### BUG-02：Phase6 计划 JSON 仍解析失败——`repairJSON` 未覆盖全部 LLM 格式错误

**根因（已从 console_output.md 定位）：**

| 问题 | 示例 | 影响 |
|------|------|------|
| 中文全角冒号出现在 key 分隔符位置 | `"title："即食鸡胸肉"` | JSON 结构非法，解析直接失败 |
| LLM 笔误 key 名 | `"calutes":540` | `calories` 字段丢失，decode 失败 |
| 同上，`sessionTitle` 值以 `:` 开头 | `"sessionTitle":":全身拉伸"` | 数据脏但不影响解析，低优先级 |

**需改动的文件：**

- `GymNerd/Features/Onboarding/OnboardingViewModel.swift` — `repairJSON(_:)` 函数

**具体改动：**

在现有 `repairJSON` 中追加两条修复（放在最前面，在其他替换之前执行）：

```swift
// 全角冒号 → ASCII 冒号（"title："value → "title":"value"）
s = s.replacingOccurrences(of: "：", with: ":")
// 修正已知笔误 key 名
s = s.replacingOccurrences(of: "\"calutes\":", with: "\"calories\":")
```

**注意：** 全角冒号替换对 string value 内部的中文标点（如"早饭：燕麦粥"）会轻微改变展示文本，可接受。

---

### BUG-03：Phase4 freeformNotes 只存用户裸答案，丢失 LLM 提问上下文

**根因：**

Phase 4 是 LLM 主导的对话式补充信息采集。LLM 每轮问一个问题，用户回答后，LLM 把提取到的信息写入 `<!--PROFILE_UPDATE: {"freeformNotes":"..."} -->` 隐藏标记。

当前行为：`freeformNotes` 只累积用户的裸答案，例如 `"不会\n晚饭\n食堂"`。Phase 6 生成计划时拿到这段文本，完全不知道每条答案对应什么问题，无法正确理解语义。

**现象（来自 console_output.md）：**

```
Phase 4 对话补充信息：
不会
晚饭
食堂
```

Phase 6 的 LLM 需要猜测这些是对什么问题的回答，结果可能产生错误假设。

**需改动的文件：**

- `GymNerd/AI/Prompts/OnboardingPrompts.swift` — `phase4SystemPrompt` 中的规则 5

**具体改动：**

把规则 5 改为要求 LLM 以"问答对"格式记录 `freeformNotes`，而不是只记录用户答案：

```
// 改前
5. 只有在你确实从用户输入中提取到新的结构化信息时，才在回复末尾追加：
   <!--PROFILE_UPDATE: {"freeformNotes":"...","injuriesOrLimitations":"..."} -->

// 改后
5. 只有在你确实从用户输入中提取到新的结构化信息时，才在回复末尾追加：
   <!--PROFILE_UPDATE: {"freeformNotes":"Q：你提的问题\nA：用户的回答","injuriesOrLimitations":"..."} -->
   freeformNotes 必须以"Q：…\nA：…"问答对格式记录，每轮一对，多轮用换行拼接。
   不得只写用户答案，必须带上对应的问题，否则上下文传递到计划生成阶段时会丢失语义。
```

**预期效果（Phase 6 收到的补充信息）：**

```
Q：你平时会自己做饭吗？
A：不会
Q：你通常在哪里吃晚饭？
A：晚饭在食堂
Q：…
A：…
```
