# GymNerd — 编码 Agent 指令（AGENTS.md）

> 本文件由编码工具（Codex CLI / Cursor 等）在每个 session 自动加载。
> 若在网页对话中使用（ChatGPT 等），把本文件 + TASKS.md 中对应任务条目一起粘贴。
> 设计决策以 `DESIGN.md` 为准；任务以 `TASKS.md` 为准；两者都不要擅自修改设计意图。

## 角色与工作流

你是 iOS 开发工程师，负责实现任务；架构师（Claude）负责出任务和验收。

1. **取任务**：打开 `TASKS.md`，按 🔴 P0 → 🟠 P1 → 🟡 P2 顺序取第一个未完成条目。条目里写明了背景、文件、改动步骤、验收标准——照做，不要扩大范围。
2. **实现**：只改任务涉及的文件。新建 Swift 文件必须同步注册进 `GymNerd.xcodeproj/project.pbxproj`（PBXBuildFile + PBXFileReference + group + Sources 四处）。
3. **自验**：构建和测试必须通过（命令见下）。
4. **交付**：在 TASKS.md 对应条目标题后追加 `【已实现，待 review】`，不要自行删除条目——架构师 review 通过后归档。

## 构建与测试（完成的定义）

```bash
xcodebuild -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro' build

xcodebuild test -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro'
```

两条都绿才算完成。测试规范：Swift Testing（`@Test` / `#expect`），测试名用中文描述意图，SwiftData 用 `ModelContainer(isStoredInMemoryOnly: true)`，不 mock。

## 全局规则（每次任务都必须遵守）

```
1. 版本策略：最低支持 iOS 17（SwiftData 硬下限），但用最新 iOS 26 SDK 构建。
   实现 UI/功能时优先用最新 API（如 glassEffect），配 if #available 回退到 iOS 17；
   禁止因为"最低支持 17"就只用老 API、写老式 UI
2. 无第三方依赖：网络 URLSession，数据库 SwiftData，图表 Swift Charts
3. 并发：全部 async/await + AsyncThrowingStream，禁止 DispatchQueue / Completion Handler
4. 依赖注入：Service 通过 AppContainer 传入，禁止新增单例
5. API Key 只存 Keychain，禁止写入 SwiftData / UserDefaults / 代码
6. 文件顶部注释：// GymNerd · [模块名] · [功能一句话说明]
7. Swift 标识符用英文；注释 / 界面文字 / Prompt 用中文
8. 不写 TODO / FIXME / placeholder；不加超出任务范围的功能
9. LLM 错误必须区分 networkError / invalidAPIKey / modelNotSupported / rateLimited
```

## 关键架构速查

```
AppContainer          @MainActor ObservableObject，持有 modelContainer / llmRouter / memoryExtractor
LLMRouter             primaryProvider（对话）+ visionProvider（图像）
LLMProvider           chat / chatWithTools / analyzeImage → AsyncThrowingStream<LLMStreamEvent>
                      实现：OpenAICompatibleProvider（Kimi/DeepSeek/Qwen/GLM/Doubao/Ollama 共用）
                            AnthropicProvider（Claude 原生格式）
                      两者均支持 config.stream == false 的非流式路径
ChatAgentService      Agent 循环 maxIterations=6；原生 tool use + JSON fallback 双模式
AgentContext          modelContext / userProfile / todaySummary / activePlan /
                      currentDate / pendingNudges / profileGaps / memories / router
AgentTool protocol    name / description / parametersSchema / execute(arguments:context:)
ToolResult            content: String（给LLM）/ userFacingCard: ActionCard?（给UI）
ConversationMemoryService  loadOrCreateSession / preparedHistory / appendTurn / compressIfNeeded
                      （maxMessageCount=30，压缩后摘要放 history 首位 system 消息）
MemoryExtractor       每轮对话后被动提取用户事实 → AIMemoryEntry（key/value/category）
AIMemoryEntry         @Model：key / value / category / context / createdAt / updatedAt
```

## UI 规范速查（一律用最新组件，禁止老式样式）

```swift
// 颜色 Token（DesignTokens.swift）
Color.brandPrimary           // #1B2C4E 深蓝
Color.brandLight             // #EEF1F8 浅蓝背景
Color.backgroundSecondary    // #F2F2F7 页面背景

// 间距 / 圆角 Token（CGFloat extension）——禁止硬编码数值
.spacingSM=8  .spacingMD=12  .spacingLG=16  .spacingXL=20  .spacing2XL=24
.radiusMD=12  .radiusLG=16   .radiusXL=20   .radiusFull=999

// 卡片
GNCard { content }                        // 白底实体卡

// Liquid Glass 卡片（NudgeCard 等浮层）—— 用共享修饰符，不要手拼 material 堆叠
.liquidGlassCard(tint: Color.brandPrimary.opacity(0.85), interactive: true)
// iOS 26 走原生 glassEffect，低版本自动回退；深色 tint 上用白色前景；玻璃卡不加阴影

// 输入框 —— 禁止 .textFieldStyle(.roundedBorder)
TextField(...).gnInsetField()             // 卡片内的内嵌填充式输入框
// Onboarding 独立大输入框用 .onboardingInputShell()

// 触感
AppTheme.hapticMedium()   // 选中
AppTheme.hapticRigid()    // 长按
AppTheme.hapticSuccess()  // 操作成功
```

## 新增 AgentTool 模板

```swift
// GymNerd · AI · [工具功能一句话说明]
import Foundation
import SwiftData

struct XxxTool: AgentTool {
    let name = "tool_name"
    let description = "工具描述，说清楚何时调用、做什么。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "param1": ["type": "string", "description": "参数说明"]
        ],
        "required": ["param1"]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let param1 = arguments["param1"] as? String ?? ""
        return ToolResult(content: "结果描述", userFacingCard: nil)
    }
}
```

注册到 `ChatAgentService.init()` 的 `resolvedTools` 数组末尾。

## 新增 SwiftData Model 注意事项

- 新 `@Model` 类必须注册进 `GymNerd/Data/SwiftData/GymNerdSchema.swift` 的 `Schema([...])`
- CloudKit 兼容：所有属性可选或有默认值
- Codable 嵌套结构用 `Data` 字段 + 手动 encode/decode，参考 `ConversationSession.messagesData`
