# GymNerd 审核与改进清单

> 审核日期:2026-06-09 · 资深 iOS 视角 · 面向"free-sub 正式发布 + 私教级 AI"目标
> 用法:按优先级从上往下做;每项含位置与判定依据,完成后勾选。
> 分工:架构/设计/Prompt 由 Claude 输出,代码实现交 Codex。

图例:🔴 阻断级 / 🟠 重要 / 🟡 打磨 / ⚪ 卫生

---

## P0 — 上线前必须解决(阻断级)

- [ ] 🔴 **吊销并移除硬编码 API Key**
  `GymNerd/App/AppContainer.swift:42-45` 在 `#if DEBUG` 写死了真实 Kimi(`sk-kc2…`)和豆包(`03dc4209…`)密钥,每次 DEBUG 启动写入 Keychain。
  - 去 Moonshot / 火山引擎控制台**吊销重置**这两把 Key(已视为泄露)。
  - 密钥改走 `xcconfig` / 环境变量 / git-ignore 的 `Secrets.local.swift`,绝不进源码。

- [ ] 🔴 **补相机/相册权限描述**
  `MealLogView.swift` 用了图片选择/相机,但 `project.pbxproj` 里 `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` 数量为 0 → 走相机会直接 crash。
  - 加两条 usage string(走相机必须;PHPicker 可不需相册权限,确认实际用的是哪种)。

- [ ] 🔴 **修复或下线 iCloud 同步(当前是假功能)**
  `cloudKitDatabase: .automatic` 已用,但:① 找不到 CloudKit/iCloud entitlement;② 模型违反 CloudKit 硬约束 —— `Plan.swift:16-17` 的 `@Relationship` 无可选、无 inverse;`UserProfile`/`MealLog` 等非可选属性无行内默认值。
  - 结果:开同步即抛错,`AppContainer.swift:93-122` 静默 fallback 到本地,用户以为同步实则没同步,换机丢数据。
  - 要么补 entitlement + 改模型满足 CloudKit;要么先去掉设置里的同步开关,别留假承诺。
  - ⚠️ 这条同时是"记忆模块能否立住"的前提(记忆在 SwiftData,不同步=换机清零)。

- [ ] 🔴 **健康/医疗建议免责声明**
  App 会解读"膝盖受伤"并给训练/热量建议。App Store 对健康建议敏感且有责任风险。
  - 加显式"非医疗建议"声明 + 隐私政策入口。

- [ ] 🔴 **隐私合规与数据流向披露**
  健康数据 + 食物照片会发给第三方 LLM(多为中国大陆厂商)。HealthKit 条款要求隐私政策、明确告知与同意、禁止用于广告。
  - 补 Privacy Nutrition Label + "哪些数据发给哪个 provider"的披露。
  - 处理跨境:非中国用户数据发到 ark.cn/moonshot.cn;中国用户用 OpenAI 的合规。

- [ ] 🔴 **审核可演示性(2.1/4.2)**
  纯 BYOK 下审核员无 Key 无法体验核心功能,易被拒。
  - 提供一条免 Key 体验路径(试用额度 / 内置 demo)。

---

## P1 — AI 架构与成本(影响留存/口碑/账单)

- [ ] 🔴 **消除隐形多次 LLM 调用(token 翻倍)**
  每发一条消息,除主对话外还触发:`MemoryExtractor.extractAndSave`(非流式整轮)+ 历史超长时 `ConversationMemoryService.summarize`。BYOK 下用户为看不见的调用买单。
  - 记忆抽取改批量/按需;与下方"记忆单管线"合并处理。

- [ ] 🟠 **System Prompt 瘦身 + Prompt Caching**
  `ChatAgentService.swift:308-387` 规则极密且每轮全量重发,弱模型(DeepSeek/Qwen/GLM)指令遵循率下降(已出现 SLOT 标记泄漏,靠 `stripPendingIntentMarker` 兜底)。
  - 精简规则;对 Anthropic 走 prompt caching;考虑把"器材/记忆/计划偏差"规则下沉到工具描述层。

- [ ] 🟠 **撤销改用 relatedId 精确定位**
  `ChatViewModel.undo:191-238` 靠"同一天 && 描述相同 && 热量相同"模糊匹配,会删错/失效。`ActionCard.relatedId` 本为此设计但没用上。

- [ ] 🟠 **会话存储改为分行 + 分页**
  `ConversationSession.messagesData` 把全部历史编码进单个 Data,每轮整块重写(O(n) 写放大),只有一个会话、无会话列表。长期启动慢/内存涨。
  - 消息改独立 `@Model` 行 + 分页;支持多会话/历史。

---

## P1 — 记忆模块(私教级,Claude memory 水位)

> 现状:已有 `AIMemoryEntry` + `StoreMemoryTool` + `MemoryExtractor` + `ContextBuilder` 注入,属 v0.5。

- [ ] 🔴 **单一抽取管线(二选一)**
  内联 `store_memory` 与事后 `MemoryExtractor` 在做同一件事,互不知情 → 重复写、key 不稳定致 dedup 失效(`StoreMemoryTool:65` 按 key 精确匹配)、双倍 token。保留其一。

- [ ] 🔴 **召回从"全量倾倒"改"Top-K 检索"**
  `ContextBuilder.buildSystemPromptInjection:142-162` 每轮注入全部记忆 → 膨胀、烧钱、被稀释。
  - 端上 `NLEmbedding`(Natural Language,无后端)按 `相关度 × 时近度 × 分类权重` 取 Top-K(~8 条)。
  - 退一步:分类配额 + 当前消息关键词命中 + 最近更新优先 的打分截断。

- [ ] 🟠 **衰减 / 去重 / 置信度**
  随口一句与反复强调权重相同且永久。易变事实("出差中")应过期;PR 应 upsert 不累加。
  - `category` 带 TTL 策略;加 `lastConfirmedAt` + 出现次数,反复提到才固化。

- [ ] 🟠 **记忆管理页(看/改/删)**
  Claude memory 灵魂是用户能看见并纠正/删除。已有 `categoryDisplayName` 等 UI 字段,缺 Settings 里的管理界面。既是信任感,也是隐私合规(用户有权删除画像)。

- [ ] 🟠 **厘清记忆 vs UserProfile 职责**
  偏好同时存在结构化 `UserProfile` 和自由 `AIMemoryEntry`,Agent 既有 `update_user_profile` 又有 `store_memory` → 漂移。
  - 规则:可枚举/驱动计划的事实 → UserProfile;模糊/情景化 → AIMemoryEntry。在工具描述层写死,别只靠 prompt 自然语言。

- [ ] 🟠 **记忆喂进计划生成**
  记忆目前只注入聊天 prompt。"讨厌有氧/肩伤"应流入下次生成的计划。
  - 确认 `PlanGenerationService` 是否消费 `AIMemoryEntry`(大概率没有),接上。

---

## P1 — Agent 化(支持 App 内 + 外部技能)

> 现状:`AgentTool` 协议 + `AgentToolExecutor` + native tool-use 循环 + JSON 降级,标准 tool-calling 架构。加 App 内技能成本低。

- [ ] 🔴 **工具副作用分级 + 执行前确认**
  `runNativeToolLoop:178-195` 对每个 tool call 立即执行(prompt 还写了"无需二次确认")。外部/不可逆动作(发消息、建日历、花钱、调外部 API)必须先经用户同意;`ActionCard.canUndo` 是事后撤销,动作已发生。
  - 工具声明 `sideEffect`(`.localReversible` / `.external` / `.irreversible`),后两类暂停弹确认卡、用户确认后再执行。

- [ ] 🔴 **工具错误回灌模型,不杀整轮**
  tool 抛错 `throw error` 直接挂掉这轮;更糟:`AnthropicProvider:248` 把 tool_result 的 `isError` 写死 false,模型永远不知道工具失败,无法自我恢复。
  - tool 错误作为 `tool_result(isError:true)` 喂回模型让它解释/重试。

- [ ] 🟠 **降级路径改 ReAct 多步**
  `runJSONFallbackLoop` 只执行一次,不循环 → 多步技能在不支持 tool_use 的便宜模型上降级成单步。
  - 要么 Agent 功能明示"需 tool-capable 模型",要么把降级改成真正多步循环。

- [ ] 🟠 **外部技能落地用 App Intents**
  "用对话在手机上做事"的 iOS 正解:技能底层用 App Intent 实现,既给 Agent 调用,也复用给 Siri/快捷指令/Spotlight,且对接未来 Apple Intelligence。
  - 内部技能继续 `AgentTool`;跨 App/系统能力的技能用 App Intent,`AgentTool` 做薄封装。
  - 第一个落地候选:日历 / 提醒事项。

---

## P2 — 并发与稳定性

- [ ] 🟠 **理清 ModelContext 的 actor 归属**
  `ChatViewModel.send:150` 在 `Task { @MainActor }` 把 `modelContext` 传入 `MemoryExtractor`;Provider 又在 detached Task 跑网络。`ModelContext` 非 Sendable,开 Swift 6 严格并发会报错/偶崩。
  - 约定:所有 SwiftData 写入走同一 `@MainActor` context,网络只在工具外层。

- [ ] 🟡 **计划生成的流式超时**
  `OpenAICompatibleProvider:116` 流式超时仅 60s,长计划(7 天 JSON,几千 token)易中途超时 → 抛"流式响应提前结束"且已烧 token。
  - 长输出单独放宽超时或做断点续传。

---

## P2 — UI/UX 与定位

- [ ] 🟠 **iOS 17 vs iOS 26 取舍**
  部署目标 `17.0`,但 DESIGN/记忆主打 iOS 26 Liquid Glass。要么没真用 26 API(设计语言落空),要么用了会在 17 掉链子;锁 26 又砍掉大半用户(2026 渗透率低)。明确取舍。

- [ ] 🟡 **未配 Key 时的降级体验**
  没 Key 走 `ChatAgentService.route` 关键词 if-else 猜意图,体验断崖。新用户 Phase 0 跳过配 Key 则 AI 能力近乎不可用。

- [ ] 🟡 **国际化基础**
  prompt/UI/文案全中文硬编码。"面向所有用户 + free-sub 推广"若出海,零 i18n 基础。

---

## 商业 / 合规(free-sub 发布)

- [ ] 🟠 **重算 IAP 抽成后的毛利**
  VIP 订阅须走 StoreKit IAP(抽 15–30%),而转卖 DeepSeek/Kimi token 毛利极低,可能倒挂。

- [ ] 🟠 **确认各 provider 转售 ToS**
  多数厂商禁止未授权代理/转售 API。VIP 模式需单独商务协议,否则随时被封、VIP 用户集体挂掉。

- [ ] 🟠 **VIP 代理层的滥用与成本防护**
  鉴权、限流、防刷、越狱内容审查;免费档尤其会被自动化薅,账单是你的。

---

## ⚪ 工程卫生

- [ ] ⚪ 删除仓库根空文件 `Domain/Services/DebugLogger.swift`(0 字节,与 `GymNerd/Domain/Services/DebugLogger.swift` 重复)。
- [ ] ⚪ 清理 `Untitled` / `console_output.md` / `CODEX_SESSION.md` 等临时文件(进 .gitignore 或删)。
- [ ] ⚪ 补 AI 层测试:Provider / Agent 循环 / 工具执行 / SwiftData 迁移当前零覆盖。
- [ ] ⚪ 收敛日志:`print` 与 `NSLog` 混用,Provider 把 model/messages/对话打进系统日志,注意别泄露用户数据。

---

## 建议推进顺序(两条主线并行)

| 阶段 | 发布合规线 | AI 能力线 |
|---|---|---|
| 马上 | 吊销密钥 / 补权限 / 决定 iCloud 去留 | 砍重复抽取器 |
| 上线前 | 免责声明 / 隐私标签 / 审核体验路径 | 工具副作用分级 + 执行前确认 |
| 商业决策 | IAP 毛利 / 转售 ToS / 数据出境 | 召回改 Top-K 检索 + 记忆喂进计划 |
| 体验打磨 | i18n / 未配 Key 降级 | 工具错误回灌 + 降级多步 + App Intents 首个外部技能 |
