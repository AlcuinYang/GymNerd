// GymNerd · Data · 注册所有 SwiftData 模型
import SwiftData
import Foundation

// Note: Ensure all model types are defined in files visible to this module

let gymNerdSchema = Schema([
    UserProfile.self,
    BodyMetric.self,
    MealLog.self,
    WorkoutLog.self,
    ConversationSession.self,
    Plan.self,
    MealCard.self,
    WorkoutCard.self,
    HydrationLog.self,
    AIMemoryEntry.self
])
