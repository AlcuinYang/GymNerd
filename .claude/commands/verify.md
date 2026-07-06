---
description: 验收 Codex 完成的任务：diff 对照 TASKS.md、构建、测试、更新任务板
---

对当前工作区执行完整验收流程（你是架构师，只 review 不改代码；发现问题写回 TASKS.md）：

1. `git status --porcelain` + `git diff` 查看全部改动（含未跟踪文件）。
2. 打开 `TASKS.md`，找到标注「已实现，待 review」的条目（若无，则按改动内容反查对应条目），逐条对照验收标准检查 diff：
   - 是否覆盖条目要求的每一步；有无超出任务范围的改动
   - 新 Swift 文件是否在 pbxproj 四处注册齐全，且已 `git add`
   - UI 改动是否用 Design Token 与最新组件（`liquidGlassCard` / `gnInsetField`），无 `.roundedBorder` 等老式写法
   - 无第三方依赖 / DispatchQueue / 单例 / API Key 落盘；新 `@Model` 已注册 `GymNerdSchema`
3. 运行构建与测试（都必须通过）：
   ```bash
   xcodebuild -project GymNerd.xcodeproj -scheme GymNerd -destination 'platform=iOS Simulator,name=iPhone 17 pro' build
   xcodebuild test -project GymNerd.xcodeproj -scheme GymNerd -destination 'platform=iOS Simulator,name=iPhone 17 pro'
   ```
4. 更新 `TASKS.md`：
   - 通过 → 条目移入「✅ 已完成（参考）」（一行摘要），删除原详情段
   - 不通过 → 保留条目，在其下追加「**Review 反馈：**」列出具体问题（文件:行号 + 期望行为），把「已实现，待 review」标注改为「返工」
5. 最后输出验收报告：通过/退回了哪些任务、构建测试结果、发现的问题清单。不要修改任何 Swift 代码。
