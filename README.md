# GymNerd

**中文** | [English](#english)

> 本地优先的 AI 健身健康管理 iOS App — 用自然语言记录饮食训练，数据完全属于你

---

## 简介

GymNerd 是一款面向所有人的 iOS 健康管理应用，核心理念是：**数据本地存储，AI 能力自由选择**。

- **BYOK 模式**：自带 LLM API Key，App 直连大模型，数据不经过任何中间服务器
- **VIP 模式**：不想折腾 Key 的用户可订阅 VIP，开箱即用，代理层仅转发不存储
- 两种模式功能完全一致，VIP 只是替你解决了 Key 的问题

## 功能特性

### AI Agent 对话记录

用自然语言完成所有操作，无需手动填表：

```
"今天早饭吃了两个鸡蛋和一根玉米"  → 自动记录早餐，估算热量
"我刚跑了 5 公里，大概 30 分钟"    → 记录有氧训练，写入 HealthKit
"今天进度怎么样"                   → 汇总当日热量、训练、饮水
"帮我把明天午餐换成轻食"           → LLM 修改计划，生成具体菜单
```

Agent 内置 11 个工具，支持记录、查询、计划修改、用户画像更新，工具调用结果实时反馈到界面。

### 今日 Dashboard

- 热量摄入环形图（含三大宏量营养素）
- 今日训练 + 今日饮水两栏 Bento 卡片
- HealthKit 实时同步：今日步数、主动消耗热量
- 最近运动 Section（最近 3 条记录）
- 昨晚生命体征（睡眠时长、睡眠心率、腕温）
- 近 7 天体重趋势 + AI 每日建议

### 个性化训练计划

- 引导式 Onboarding 采集目标、训练水平、**训练场地**（商业健身房 / 居家有器材 / 徒手）
- 根据可用器材生成个性化周计划，徒手 / 哑铃 / 健身房三套模板
- **卡片化计划**：每餐、每个训练日独立成卡片，可单独完成、替换或重新生成
- 对话修改计划：LLM 理解「没有史密斯机，换个动作」并给出替代方案
- 器材变更自动持久化到用户画像，下次生成计划自动适配

### HealthKit 双向同步

| 读取 | 写入 |
|------|------|
| 体重 / 身高 / 体脂 | 体重 |
| 步数 / 主动热量 | 饮食热量 |
| 睡眠时长 / 心率 | 饮水量 |
| 腕温 / 呼吸频率 | 训练记录 |
| 近期运动记录 | — |

### 支持的 AI 模型

| Provider | 对话 + 工具调用 | 图像识别 |
|----------|----------------|----------|
| OpenAI (GPT-4o) | ✅ | ✅ |
| Anthropic (Claude) | ✅ | ✅ |
| Kimi (Moonshot) | ✅ | ✅ |
| DeepSeek | ✅ | — |
| 通义千问 (Qwen) | ✅ | ✅ |
| 智谱 GLM | ✅ | ✅ |
| 豆包 (Doubao) | ✅ | ✅ |
| Ollama（本地） | ✅ | — |
| 自定义 OpenAI 兼容接口 | ✅ | — |

## 技术栈

- **UI**：SwiftUI + iOS 26 Liquid Glass 设计语言
- **数据库**：SwiftData（本地）+ CloudKit（iCloud 同步，可选）
- **图表**：Swift Charts
- **健康数据**：HealthKit
- **AI 接入**：URLSession async/await + SSE 流式输出，支持 native tool use
- **Agent**：ReAct 风格工具调用循环，最多 4 轮迭代，带 JSON fallback 降级
- **对话记忆**：ConversationSession 持久化 + 超长对话自动压缩摘要
- **无第三方依赖**

## 快速开始

### 环境要求

- Xcode 16+
- iOS 17+（SwiftData 依赖）
- 一个 LLM API Key（或订阅 VIP）

### 构建运行

```bash
git clone https://github.com/yourname/GymNerd.git
cd GymNerd
open GymNerd.xcodeproj
```

在 Xcode 中选择目标设备，按 `Cmd+R` 运行。首次启动进入引导流，选择接入方式并填入 API Key。

```bash
# 命令行构建
xcodebuild -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro' build

# 运行测试
xcodebuild test -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro'
```

## 项目结构

```
GymNerd/
├── App/              # 入口 + AppContainer（依赖注入）
├── Features/         # 功能模块
│   ├── Onboarding/   # AI 引导式 8 阶段引导流（Phase 0~7）
│   ├── Dashboard/    # 今日数据总览（Bento Grid 布局）
│   ├── MealLog/      # 饮食记录
│   ├── WorkoutLog/   # 训练日志
│   ├── Plan/         # 周计划卡片（饮食 + 训练）
│   ├── Hydration/    # 饮水打卡
│   ├── Progress/     # 趋势图表
│   ├── Chat/         # AI 对话（Agent 主界面）
│   └── Settings/     # 模型配置 + 数据导出
├── Domain/           # 业务逻辑 Service 层（纯 Swift，无 UI 依赖）
├── Data/             # SwiftData Models + ExportManager
├── AI/               # MLLM 抽象层（核心）
│   ├── LLMProvider.swift      # Provider 协议
│   ├── LLMRouter.swift        # 主模型 / 视觉模型路由
│   ├── Providers/             # OpenAI 兼容 + Anthropic 单独实现
│   ├── Agent/                 # Agent Loop + 11 个 Tool 实现
│   └── Prompts/               # Prompt 统一管理
└── Shared/           # 可复用 UI 组件 + Extensions
```

## 隐私说明

- GymNerd 不收集任何用户数据
- BYOK 模式下，健康数据直接从设备发往你选择的 AI Provider，不经过 GymNerd 服务器
- VIP 模式下，代理层仅做请求转发，不存储任何对话内容
- API Key 使用 iOS Keychain 加密存储，绝不写入数据库或代码

## License

MIT

---

<a name="english"></a>

# GymNerd

[中文](#gymnerd) | **English**

> A local-first AI fitness & health iOS app — log meals and workouts in natural language, your data stays on device


---

## Overview

GymNerd is an iOS health management app built around one idea: **local-first data, freedom to choose your AI**.

- **BYOK Mode**: Bring your own LLM API key. The app connects directly to the AI provider — no data passes through GymNerd's servers.
- **VIP Mode**: Don't want to manage API keys? Subscribe to VIP for a hassle-free experience. The proxy layer forwards requests only and never stores conversation content.
- Both modes offer identical features — VIP just handles the key management for you.

## Features

### AI Agent Conversation Logging

Use natural language for everything — no manual forms:

```
"Had two eggs and a corn for breakfast"  → Logs meal, estimates calories
"Just ran 5km in about 30 minutes"       → Logs cardio, syncs to HealthKit
"How am I doing today?"                  → Summarizes calories, workout, water
"Change tomorrow's lunch to a light meal" → LLM updates plan with specific menu
```

The agent has 11 built-in tools covering logging, querying, plan modification, and profile updates — all with real-time UI feedback via ActionCards.

### Today Dashboard

- Calorie ring with macronutrient breakdown
- Workout + hydration dual Bento cards
- Live HealthKit sync: today's steps and active calories
- Recent workouts section (last 3 entries)
- Last night's vitals (sleep duration, sleep heart rate, wrist temperature)
- 7-day weight trend chart + AI daily tip

### Personalized Training Plans

- Guided onboarding collects goals, training level, and **training venue** (commercial gym / home with equipment / bodyweight)
- Generates weekly plans matched to available equipment
- **Card-based plans**: each meal and workout day is an independent card — complete, swap, or regenerate individually
- Conversational plan modification: LLM understands "no Smith machine, give me an alternative"
- Equipment changes persist to user profile and inform future plan generation

### HealthKit Two-Way Sync

| Read | Write |
|------|-------|
| Weight / Height / Body Fat | Weight |
| Steps / Active Calories | Dietary Calories |
| Sleep / Heart Rate | Water Intake |
| Wrist Temperature / Respiratory Rate | Workout Sessions |
| Recent Workouts | — |

### Supported AI Models

| Provider | Chat + Tool Use | Vision |
|----------|----------------|--------|
| OpenAI (GPT-4o) | ✅ | ✅ |
| Anthropic (Claude) | ✅ | ✅ |
| Kimi (Moonshot) | ✅ | ✅ |
| DeepSeek | ✅ | — |
| Qwen (Alibaba) | ✅ | ✅ |
| Zhipu GLM | ✅ | ✅ |
| Doubao (ByteDance) | ✅ | ✅ |
| Ollama (local) | ✅ | — |
| Custom OpenAI-compatible endpoint | ✅ | — |

## Tech Stack

- **UI**: SwiftUI + iOS 26 Liquid Glass design language
- **Database**: SwiftData (local) + CloudKit (optional iCloud sync)
- **Charts**: Swift Charts
- **Health Data**: HealthKit
- **AI Integration**: URLSession async/await + SSE streaming with native tool use
- **Agent**: ReAct-style tool-calling loop, up to 4 iterations, JSON fallback for providers without native tool support
- **Conversation Memory**: ConversationSession persistence + automatic summarization for long histories
- **Zero third-party dependencies**

## Getting Started

### Requirements

- Xcode 16+
- iOS 17+ (required for SwiftData)
- An LLM API key (or VIP subscription)

### Build & Run

```bash
git clone https://github.com/yourname/GymNerd.git
cd GymNerd
open GymNerd.xcodeproj
```

Select your target device in Xcode and press `Cmd+R`. On first launch, complete the onboarding flow and enter your API key.

```bash
# Command line build
xcodebuild -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro' build

# Run tests
xcodebuild test -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro'
```

## Project Structure

```
GymNerd/
├── App/              # Entry point + AppContainer (dependency injection)
├── Features/         # Feature modules
│   ├── Onboarding/   # AI-guided onboarding flow (Phase 0~7)
│   ├── Dashboard/    # Today overview (Bento Grid layout)
│   ├── MealLog/      # Meal logging
│   ├── WorkoutLog/   # Workout tracking
│   ├── Plan/         # Weekly plan cards (meals + workouts)
│   ├── Hydration/    # Water intake
│   ├── Progress/     # Trend charts
│   ├── Chat/         # AI conversation (Agent main interface)
│   └── Settings/     # Model config + data export
├── Domain/           # Business logic services (pure Swift, no UI)
├── Data/             # SwiftData models + ExportManager
├── AI/               # MLLM abstraction layer (core)
│   ├── LLMProvider.swift      # Provider protocol
│   ├── LLMRouter.swift        # Primary / vision model routing
│   ├── Providers/             # OpenAI-compatible + Anthropic implementations
│   ├── Agent/                 # Agent loop + 11 tool implementations
│   └── Prompts/               # Centralized prompt management
└── Shared/           # Reusable UI components + extensions
```

## Privacy

- GymNerd collects zero user data
- In BYOK mode, your health data goes directly from your device to your chosen AI provider — GymNerd's servers are never involved
- In VIP mode, the proxy layer only forwards requests and never stores conversation content
- API keys are encrypted in iOS Keychain — never written to the database or source code

## License

MIT
