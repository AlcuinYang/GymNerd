// GymNerd · AI · 每轮对话后自动提取并保存长期记忆
import Foundation
import SwiftData

struct MemoryExtractor {
    let router: LLMRouter

    /// 从一轮对话中提取用户事实并 upsert 到 AIMemoryEntry。
    /// 记忆在方法内部自取：LLM 调用返回后、写入前重新 fetch 最新快照，
    /// 避免连续多轮提取并发时基于过期快照插入重复 key。
    @MainActor
    func extractAndSave(
        userMessage: String,
        assistantReply: String,
        modelContext: ModelContext
    ) async {
        guard router.primaryProvider != nil else { return }

        let existingKeys = fetchMemories(modelContext: modelContext)
            .map(\.key)
            .sorted()
            .joined(separator: ", ")
        let messages = [
            ChatMessage(
                role: .system,
                content: """
                你是记忆提取助手。从用户与健身AI的一轮对话中，提取值得长期记忆的用户事实。
                只提取明确陈述的事实，不推测。已有记忆中已有的信息不重复输出。

                category 枚举：pr（训练最大重量）/ preference（偏好习惯）/ health（健康信息）/ lifestyle（生活方式）/ goal（目标）/ note（其他备注）
                值会随时间变化的事实（体重、出差、作息、近期训练地点/频率等）归入 lifestyle，不要归入 note。

                输出 JSON 数组，无需解释。若无值得提取的内容，输出空数组 []。
                格式：[{"key":"bench_press_1rm","value":"100kg","category":"pr"}]
                """
            ),
            ChatMessage(
                role: .user,
                content: """
                用户说：\(userMessage)
                AI回复：\(assistantReply)

                已有记忆：\(existingKeys.isEmpty ? "无" : existingKeys)
                """
            )
        ]

        let output: String
        do {
            output = try await collectReply(
                messages: messages,
                config: ChatConfig(temperature: 0, maxTokens: 512, stream: false)
            )
        } catch {
            NSLog("[MemoryExtractor] LLM 调用失败: %@", error.localizedDescription)
            return
        }

        let cleanedOutput = normalizedJSONArrayText(from: output)
        guard
            let data = cleanedOutput.data(using: .utf8),
            let payloads = try? JSONDecoder().decode([ExtractedMemory].self, from: data)
        else {
            NSLog("[MemoryExtractor] JSON 解析失败")
            #if DEBUG
            DebugLogger.shared.log(.llmResponse(rawText: output, parseOk: false, parseError: "MemoryExtractor: 无法解析为 [ExtractedMemory]"))
            #endif
            return
        }
        guard payloads.isEmpty == false else { return }

        // 重新取最新快照再写入：此处到 insert 之间无 await，主线程上不会与其他提取任务交错
        var existingByKey = fetchMemories(modelContext: modelContext).reduce(into: [String: AIMemoryEntry]()) { partialResult, memory in
            partialResult[memory.key] = memory
        }
        for payload in payloads {
            let key = payload.key.trimmingCharacters(in: .whitespacesAndNewlines)
            let value = payload.value.trimmingCharacters(in: .whitespacesAndNewlines)
            let category = payload.category.trimmingCharacters(in: .whitespacesAndNewlines)
            guard key.isEmpty == false, value.isEmpty == false, category.isEmpty == false else {
                continue
            }

            if let existing = existingByKey[key] {
                existing.value = value
                existing.category = category
                existing.updatedAt = .now
            } else {
                let entry = AIMemoryEntry(key: key, value: value, category: category)
                modelContext.insert(entry)
                existingByKey[key] = entry
            }
        }

        do {
            try modelContext.save()
        } catch {
            NSLog("[MemoryExtractor] 保存失败: %@", error.localizedDescription)
        }
    }

    @MainActor
    private func fetchMemories(modelContext: ModelContext) -> [AIMemoryEntry] {
        (try? modelContext.fetch(FetchDescriptor<AIMemoryEntry>())) ?? []
    }

    private func collectReply(
        messages: [ChatMessage],
        config: ChatConfig
    ) async throws -> String {
        var output = ""
        for try await event in router.chat(messages: messages, config: config) {
            switch event {
            case .text(let text):
                output += text
            case .done:
                break
            default:
                continue
            }
        }
        return output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 截取首个 "[" 到末个 "]" 之间的内容，兼容模型输出 code fence 或前后附加说明文字的情况
    private func normalizedJSONArrayText(from text: String) -> String {
        guard
            let start = text.firstIndex(of: "["),
            let end = text.lastIndex(of: "]"),
            start < end
        else {
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return String(text[start...end])
    }
}

private struct ExtractedMemory: Decodable {
    let key: String
    let value: String
    let category: String
}
