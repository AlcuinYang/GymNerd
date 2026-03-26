// GymNerd · AI · Agent 上下文与对话记忆
import Foundation
import SwiftData

struct AgentContext {
    let modelContext: ModelContext
    let userProfile: UserProfile?
    let todaySummary: TodaySummary
    let activePlan: Plan?
    let currentDate: Date
    let pendingNudges: [Nudge]
    let profileGaps: [ProfileField]
    let memories: [AIMemoryEntry]
    var router: LLMRouter? = nil
}

@MainActor
struct ConversationMemoryService {
    private let maxMessageCount = 30
    private let preservedRecentMessageCount = 15

    func loadOrCreateSession(modelContext: ModelContext, type: SessionType = .dailyChat) throws -> ConversationSession {
        let descriptor = FetchDescriptor<ConversationSession>(
            predicate: #Predicate { session in
                session.sessionType == type
            },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )

        if let session = try modelContext.fetch(descriptor).first {
            return session
        }

        let session = ConversationSession(sessionType: type)
        modelContext.insert(session)
        try modelContext.save()
        return session
    }

    func preparedHistory(
        for session: ConversationSession,
        router: LLMRouter?
    ) async -> [ChatMessage] {
        await compressIfNeeded(session: session, router: router)

        var history: [ChatMessage] = []
        if let summary = session.summary, summary.isEmpty == false {
            history.append(.init(role: .system, content: "以下是此前对话摘要：\n\(summary)"))
        }
        history.append(contentsOf: session.messages)
        return history
    }

    func appendTurn(
        session: ConversationSession,
        userMessage: String,
        assistantMessage: String
    ) {
        var messages = session.messages
        messages.append(.init(role: .user, content: userMessage))
        messages.append(.init(role: .assistant, content: assistantMessage))
        session.messages = messages
        try? session.modelContext?.save()
    }

    private func compressIfNeeded(session: ConversationSession, router: LLMRouter?) async {
        let messages = session.messages
        guard messages.count > maxMessageCount else { return }

        let splitIndex = max(0, messages.count - preservedRecentMessageCount)
        let olderMessages = Array(messages.prefix(splitIndex))
        let recentMessages = Array(messages.suffix(preservedRecentMessageCount))
        guard olderMessages.isEmpty == false else { return }

        let summary = await summarize(messages: olderMessages, existingSummary: session.summary, router: router)
        session.summary = summary
        session.messages = recentMessages
        try? session.modelContext?.save()
    }

    private func summarize(
        messages: [ChatMessage],
        existingSummary: String?,
        router: LLMRouter?
    ) async -> String {
        guard let router, router.primaryProvider != nil else {
            return heuristicSummary(messages: messages, existingSummary: existingSummary)
        }

        let prompt = """
        你是 GymNerd 的对话压缩器。请把旧对话压缩成简短中文摘要，保留：
        1. 用户目标、限制、偏好
        2. 最近已记录的数据
        3. 尚未完成的请求
        4. 任何需要下轮继续追踪的事实

        输出纯文本，不要项目符号超过 4 条。
        """

        let transcript = messages
            .map { "\($0.role.rawValue): \($0.content)" }
            .joined(separator: "\n")

        let summaryInput = [
            existingSummary.map { ChatMessage(role: .system, content: "已有摘要：\n\($0)") },
            ChatMessage(role: .system, content: prompt),
            ChatMessage(role: .user, content: transcript)
        ].compactMap { $0 }

        var output = ""
        do {
            for try await event in router.chat(messages: summaryInput, config: ChatConfig(temperature: 0.2, maxTokens: 300, stream: true)) {
                if case .text(let text) = event {
                    output += text
                }
            }
        } catch {
            return heuristicSummary(messages: messages, existingSummary: existingSummary)
        }

        let cleaned = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? heuristicSummary(messages: messages, existingSummary: existingSummary) : cleaned
    }

    private func heuristicSummary(messages: [ChatMessage], existingSummary: String?) -> String {
        let condensed = messages
            .suffix(6)
            .map { message in
                let prefix = message.role == .user ? "用户" : "助手"
                return "\(prefix)：\(message.content.prefix(80))"
            }
            .joined(separator: "\n")

        return [existingSummary, condensed]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false }
            .joined(separator: "\n")
    }
}
