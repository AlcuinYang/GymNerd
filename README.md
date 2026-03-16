# GymNerd

**中文** | [English](#english)

> 程序员友好的本地优先健康管理 iOS App — 用 AI 管理你的健身与饮食，数据完全属于你

---

## 简介

GymNerd 是一款面向所有人的 iOS 健康管理应用，核心理念是：**数据本地存储，AI 能力自由选择**。

- **BYOK 模式**：自带 LLM API Key，App 直连大模型，数据不经过任何中间服务器
- **VIP 模式**：不想折腾 Key 的用户可订阅 VIP，开箱即用，代理层仅转发不存储
- 两种模式功能完全一致，VIP 只是替你解决了 Key 的问题

## 功能特性

### AI 驱动的健康管理

| 功能 | 说明 |
|------|------|
| **AI 引导式 Onboarding** | 6 阶段对话式信息采集，AI 主动提问，无需填表 |
| **饮食记录** | 拍照 / 文字描述 → AI 自动识别食物、计算营养素 |
| **训练日志** | 记录动作、组数、重量，支持 HealthKit 同步 |
| **AI 规划生成** | 根据目标、体质、设备生成个性化饮食 & 训练计划 |
| **每日对话** | 随时问 AI 关于今天的饮食、训练、调整建议 |
| **趋势图表** | 体重、体脂、热量趋势可视化（Swift Charts） |

### 数据安全

- 所有健康数据存储在设备本地（SwiftData）
- API Key 仅存 Keychain，绝不写入数据库或代码
- 支持 iCloud 同步（可选，存储在用户自己的 iCloud 账户）
- 数据可随时导出为 JSON / CSV，不锁死

### 支持的 AI 模型

| Provider | 对话 | 图像识别 |
|----------|------|----------|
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
- **AI 接入**：URLSession async/await + SSE 流式输出
- **并发**：async/await + AsyncThrowingStream
- **无第三方依赖**

## 快速开始

### 环境要求

- Xcode 16+
- iOS 17+（SwiftData 依赖）
- 一个 LLM API Key（或订阅 VIP）

### 构建运行

```bash
# 克隆仓库
git clone https://github.com/yourname/GymNerd.git
cd GymNerd

# 打开 Xcode 项目
open GymNerd.xcodeproj
```

在 Xcode 中选择目标设备，按 `Cmd+R` 运行。

首次启动后进入 Settings，填入你的 LLM API Key 即可开始使用。

### 命令行构建

```bash
xcodebuild -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro' build
```

### 运行测试

```bash
xcodebuild test -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro'
```

## 项目结构

```
GymNerd/
├── App/              # 入口 + AppContainer（依赖注入）
├── Features/         # 功能模块
│   ├── Onboarding/   # AI 引导式 6 阶段引导流
│   ├── Dashboard/    # 数据总览
│   ├── MealLog/      # 饮食记录
│   ├── WorkoutLog/   # 训练日志
│   ├── Plan/         # 计划展示
│   ├── Hydration/    # 喝水打卡
│   ├── Progress/     # 趋势图表
│   ├── Chat/         # AI 对话
│   └── Settings/     # 模型配置 + 数据导出
├── Domain/           # 业务逻辑 Service 层（纯 Swift，无 UI 依赖）
├── Data/             # SwiftData Models + ExportManager
├── AI/               # MLLM 抽象层
│   ├── LLMProvider.swift
│   ├── LLMRouter.swift
│   ├── Providers/    # OpenAI 兼容 + Anthropic 单独实现
│   ├── Agent/        # Agent 模式 + Tool 定义
│   └── Prompts/      # 提示词统一管理
└── Shared/           # 可复用 UI 组件 + Extensions
```

## 隐私说明

- GymNerd 不收集任何用户数据
- BYOK 模式下，你的健康数据直接发往你选择的 AI Provider，不经过 GymNerd 服务器
- VIP 模式下，代理层仅做请求转发，不存储任何对话内容
- API Key 使用 iOS Keychain 加密存储

## License

MIT

---

<a name="english"></a>

# GymNerd

[中文](#gymnerd) | **English**

> A privacy-first iOS health & fitness app powered by AI — your data stays on your device

---

## Overview

GymNerd is an iOS health management app built around one idea: **local-first data, freedom to choose your AI**.

- **BYOK Mode** (Bring Your Own Key): Bring your own LLM API key. The app connects directly to the AI provider — no data passes through GymNerd's servers.
- **VIP Mode**: Don't want to manage API keys? Subscribe to VIP for a hassle-free experience. The proxy layer forwards requests only and never stores conversation content.
- Both modes offer identical features — VIP just handles the key management for you.

## Features

### AI-Powered Health Management

| Feature | Description |
|---------|-------------|
| **AI-Guided Onboarding** | 6-phase conversational profile setup — AI asks the questions, no forms to fill |
| **Meal Logging** | Photo or text → AI identifies food and calculates macros automatically |
| **Workout Log** | Track exercises, sets, and weights with HealthKit sync |
| **AI Plan Generation** | Personalized diet & training plans based on your goals, body, and equipment |
| **Daily Chat** | Ask your AI coach anything about today's nutrition, training, or adjustments |
| **Progress Charts** | Visualize weight, body fat, and calorie trends (Swift Charts) |

### Privacy & Security

- All health data stored locally on device (SwiftData)
- API keys stored exclusively in iOS Keychain — never in the database or code
- Optional iCloud sync stores data in your own iCloud account, not GymNerd's
- Export all data as JSON / CSV at any time — no lock-in

### Supported AI Models

| Provider | Chat | Vision |
|----------|------|--------|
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
- **AI Integration**: URLSession async/await + SSE streaming
- **Concurrency**: async/await + AsyncThrowingStream
- **Zero third-party dependencies**

## Getting Started

### Requirements

- Xcode 16+
- iOS 17+ (required for SwiftData)
- An LLM API key (or VIP subscription)

### Build & Run

```bash
# Clone the repo
git clone https://github.com/yourname/GymNerd.git
cd GymNerd

# Open in Xcode
open GymNerd.xcodeproj
```

Select your target device in Xcode and press `Cmd+R` to run.

On first launch, go to Settings and enter your LLM API key to get started.

### Command Line Build

```bash
xcodebuild -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro' build
```

### Run Tests

```bash
xcodebuild test -project GymNerd.xcodeproj -scheme GymNerd \
  -destination 'platform=iOS Simulator,name=iPhone 17 pro'
```

## Project Structure

```
GymNerd/
├── App/              # Entry point + AppContainer (dependency injection)
├── Features/         # Feature modules
│   ├── Onboarding/   # AI-guided 6-phase onboarding flow
│   ├── Dashboard/    # Health data overview
│   ├── MealLog/      # Meal logging
│   ├── WorkoutLog/   # Workout tracking
│   ├── Plan/         # Plan display
│   ├── Hydration/    # Water intake tracking
│   ├── Progress/     # Trend charts
│   ├── Chat/         # AI conversation
│   └── Settings/     # Model config + data export
├── Domain/           # Business logic services (pure Swift, no UI)
├── Data/             # SwiftData models + ExportManager
├── AI/               # MLLM abstraction layer
│   ├── LLMProvider.swift
│   ├── LLMRouter.swift
│   ├── Providers/    # OpenAI-compatible + Anthropic implementations
│   ├── Agent/        # Agent mode + tool definitions
│   └── Prompts/      # Centralized prompt management
└── Shared/           # Reusable UI components + extensions
```

## Privacy

- GymNerd collects zero user data
- In BYOK mode, your health data goes directly from your device to your chosen AI provider — GymNerd's servers are never involved
- In VIP mode, the proxy layer only forwards requests and never stores conversation content
- API keys are encrypted in iOS Keychain

## License

MIT
