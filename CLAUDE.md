# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**GymNerd** — 程序员友好的本地优先健身健康管理 iOS App。
- 用户自带 LLM API Key（支持国内外主流模型）
- 数据完全本地，无后端服务器
- 详细设计见 `DESIGN.md`

## 协作分工（重要：决定你该做什么）

**Claude（你）= 架构师 + Reviewer，不写代码。** 编码由 Codex 等低成本模型执行（它们自动读取 `AGENTS.md`）。

- **你的产出**：code review、架构决策、Prompt 设计、任务拆解 → 全部落到 `TASKS.md`（格式参考现有条目：背景/根因 + 文件 + 改动步骤 + 验收标准，写到无需再做设计决策的程度）
- **你不做**：改 Swift 代码、写实现文件。review 发现的问题也写成任务，不直接修
- **验收流程**：Codex 完成后在 TASKS.md 条目标注「已实现，待 review」→ 你 review（diff + 构建 + 测试）→ 通过则把条目移到「✅ 已完成」
- 会话中可用 `/verify` 命令执行完整验收流程

**关键文件地图**：
| 文件 | 用途 | 维护者 |
|------|------|--------|
| `DESIGN.md` | 设计权威（数据模型/Prompt/UI 规范） | Claude |
| `TASKS.md` | 任务板（唯一任务来源） | Claude 写入，Codex 标注 |
| `AGENTS.md` | 编码 Agent 的 session 指令（规则/架构速查） | Claude |
| `BACKLOG.md` | 未排期的想法与问题记录 | Claude |
| `CODEX.md` | 已归档的早期 Sprint 任务书，勿参考 | 只读 |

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

**版本策略**：最低支持 iOS 17（SwiftData 硬下限）；构建用最新 iOS 26 SDK，新特性优先用最新 API + `if #available` 回退，设计规范始终按 iOS 26 Liquid Glass（DESIGN.md 第十节）。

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

Phase 0-7，其中 Phase 2 已拆为 `phase2a`-`phase2d` 四个单问题子步骤。Phase 0-3 是纯 UI 问卷（不消耗 LLM），Phase 4 是 AI 自由对话补充，Phase 6 是 AI 流式生成计划。
Prompt 策略见 `DESIGN.md` 第五节。AI 在每轮回复末尾输出用户不可见的 JSON 块用于结构化提取。

## Key Conventions

- **无第三方依赖**：网络用 `URLSession` async/await，图表用 `Swift Charts`，数据库用 `SwiftData`
- **流式输出**：LLM 响应通过 SSE 实现，使用 `AsyncThrowingStream<String, Error>`
- **Prompt 语言**：中文为主（目标用户群），提示词放在 `AI/Prompts/` 统一管理
- **依赖注入**：通过 `AppContainer` 传递 Service，不用单例（便于测试）
- **错误处理**：LLM 调用错误需区分「网络错误」「API Key 无效」「模型不支持视觉」三类，给用户明确提示

## Review 检查清单（验收 Codex 改动时）

1. **对照任务**：改动是否严格覆盖 TASKS.md 条目的每一步，有无越界改动
2. **构建 + 测试**：两条 xcodebuild 命令都必须绿
3. **pbxproj**：新文件是否四处注册齐全（PBXBuildFile / PBXFileReference / group / Sources）
4. **UI**：是否用了 Design Token 和最新组件（`liquidGlassCard` / `gnInsetField`），有无 `.roundedBorder`、硬编码间距等老式写法
5. **约定**：无第三方依赖、无 DispatchQueue、无单例、API Key 不落盘、新 @Model 已注册 Schema
6. **git 卫生**：新文件已 add，无残留临时文件
