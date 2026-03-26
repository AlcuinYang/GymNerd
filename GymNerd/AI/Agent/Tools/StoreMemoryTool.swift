// GymNerd · AI · 存储 / 更新 / 删除 AI 记忆工具
import Foundation
import SwiftData

struct StoreMemoryTool: AgentTool {
    let name = "store_memory"
    let description = "在用户对话中学到新事实时调用此工具永久记忆，支持新增、覆盖、删除。适用场景：PR 数据（如卧推 80kg）、训练偏好、健康状况、生活习惯、未完成目标等。"
    let parametersSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "action": [
                "type": "string",
                "enum": ["upsert", "delete"],
                "description": "upsert=新增或覆盖，delete=删除"
            ],
            "key": [
                "type": "string",
                "description": "记忆的唯一标识，使用下划线命名，如 bench_press_1rm、prefers_morning、shoulder_pain"
            ],
            "value": [
                "type": "string",
                "description": "记忆值，尽量简洁包含日期，如 '80kg（2026-03-26）'（action=delete 时可省略）"
            ],
            "category": [
                "type": "string",
                "enum": ["pr", "preference", "health", "lifestyle", "goal", "note"],
                "description": "pr=训练PR, preference=偏好, health=健康, lifestyle=生活, goal=目标, note=备注"
            ],
            "context": [
                "type": "string",
                "description": "可选：这条记忆是如何得知的，如 '用户提到卧推突破'"
            ]
        ],
        "required": ["action", "key"]
    ]

    func execute(arguments: [String: Any], context: AgentContext) async throws -> ToolResult {
        let action = arguments["action"] as? String ?? "upsert"
        let key = arguments["key"] as? String ?? ""
        guard key.isEmpty == false else {
            return ToolResult(content: "store_memory 失败：key 不能为空。", userFacingCard: nil)
        }

        if action == "delete" {
            let descriptor = FetchDescriptor<AIMemoryEntry>(
                predicate: #Predicate { $0.key == key }
            )
            if let existing = try? context.modelContext.fetch(descriptor).first {
                context.modelContext.delete(existing)
                try? context.modelContext.save()
                return ToolResult(content: "已删除记忆：\(key)", userFacingCard: nil)
            }
            return ToolResult(content: "记忆 \(key) 不存在，无需删除。", userFacingCard: nil)
        }

        // upsert
        let value = arguments["value"] as? String ?? ""
        let category = arguments["category"] as? String ?? "note"
        let memContext = arguments["context"] as? String

        guard value.isEmpty == false else {
            return ToolResult(content: "store_memory 失败：upsert 时 value 不能为空。", userFacingCard: nil)
        }

        let descriptor = FetchDescriptor<AIMemoryEntry>(
            predicate: #Predicate { $0.key == key }
        )
        if let existing = try? context.modelContext.fetch(descriptor).first {
            let oldValue = existing.value
            existing.value = value
            existing.category = category
            if let memContext { existing.context = memContext }
            existing.updatedAt = .now
            try? context.modelContext.save()
            return ToolResult(content: "记忆已更新：\(key) → \(value)（原值：\(oldValue)）", userFacingCard: nil)
        } else {
            let entry = AIMemoryEntry(key: key, value: value, category: category, context: memContext)
            context.modelContext.insert(entry)
            try? context.modelContext.save()
            return ToolResult(content: "已记住：[\(category)] \(key) = \(value)", userFacingCard: nil)
        }
    }
}
