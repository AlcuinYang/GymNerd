# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**GymNerd** — 程序员友好的本地优先健身健康管理 iOS App。
- 用户自带 LLM API Key（支持国内外主流模型）
- 数据完全本地，无后端服务器
- 详细设计见 `DESIGN.md`

## Build & Run

```bash
# 打开项目
open GymNerd.xcodeproj

# 命令行构建（模拟器）
xcodebuild -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro' build

# 运行测试
xcodebuild test -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro'

# 运行单个测试
xcodebuild test -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro' \
  -only-testing:GymNerdTests/TargetTestClass/testMethodName
```

**最低支持版本：iOS 17**（SwiftData 依赖）

## Architecture

```
GymNerd/
├── App/            # 入口 + AppContainer（依赖注入）
├── Features/       # 功能模块（Onboarding / Dashboard / MealLog / Chat / Settings…）
├── Domain/         # 业务逻辑 Service 层（纯 Swift，无 UI 依赖）
├── Data/           # SwiftData Models + ExportManager
├── AI/             # MLLM 抽象层（核心）
└── Shared/         # 可复用 UI 组件 + Extensions
```

### AI 层（`AI/`）是核心

- `LLMProvider` protocol：所有模型通过此协议接入
- `OpenAICompatibleProvider`：复用一份代码接入 Kimi / DeepSeek / Qwen / GLM / Doubao / Ollama
- `AnthropicProvider`：Claude 原生 API 单独实现
- `LLMRouter`：区分 `primaryProvider`（对话）和 `visionProvider`（图像识别）
- **API Key 存储在 Keychain，绝不写入 SwiftData 或代码**

### 数据层（`Data/SwiftData/`）

核心模型：`UserProfile` / `BodyMetric` / `MealLog` / `WorkoutLog` / `Plan` / `ConversationSession`。
完整字段定义见 `DESIGN.md` 第四节。

### Onboarding 引导流

6 个阶段（Phase 0-5），Phase 1-3 是 AI 对话式信息采集，不是表单。
Prompt 策略见 `DESIGN.md` 第五节。AI 在每轮回复末尾输出用户不可见的 JSON 块用于结构化提取。

## Key Conventions

- **无第三方依赖**：网络用 `URLSession` async/await，图表用 `Swift Charts`，数据库用 `SwiftData`
- **流式输出**：LLM 响应通过 SSE 实现，使用 `AsyncThrowingStream<String, Error>`
- **Prompt 语言**：中文为主（目标用户群），提示词放在 `AI/Prompts/` 统一管理
- **依赖注入**：通过 `AppContainer` 传递 Service，不用单例（便于测试）
- **错误处理**：LLM 调用错误需区分「网络错误」「API Key 无效」「模型不支持视觉」三类，给用户明确提示

## Agent Roles（多 Agent 协作时参考）

| Agent | 负责范围 |
|-------|---------|
| `architect` | 接口设计、AppContainer、跨模块依赖 |
| `data-engineer` | `Data/` + `Domain/Services/` + HealthKit |
| `ai-integrator` | `AI/` 目录、Prompt 工程 |
| `ios-dev` | `Features/` 视图层 |
| `ui-polisher` | `Shared/UI/`、动画、设计一致性 |
