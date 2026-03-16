// GymNerd · Data · AI 对话会话模型
import Foundation
import SwiftData

@Model
final class ConversationSession {
    var id: UUID
    var sessionType: SessionType
    var messagesData: Data
    var createdAt: Date
    var summary: String?
    var relatedPlanId: UUID?

    var messages: [ChatMessage] {
        get { ModelValueCoder.decode([ChatMessage].self, from: messagesData, fallback: []) }
        set { messagesData = ModelValueCoder.encode(newValue) }
    }

    init(
        id: UUID = UUID(),
        sessionType: SessionType = .dailyChat,
        messages: [ChatMessage] = [],
        createdAt: Date = .now,
        summary: String? = nil,
        relatedPlanId: UUID? = nil
    ) {
        self.id = id
        self.sessionType = sessionType
        self.messagesData = ModelValueCoder.encode(messages)
        self.createdAt = createdAt
        self.summary = summary
        self.relatedPlanId = relatedPlanId
    }
}
