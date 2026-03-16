// GymNerd · Domain · 数据来源枚举
import Foundation

enum DataSource: String, Codable, CaseIterable {
    case manual
    case healthKit
    case photo
    case chat
    case reminder
    case `import`
}
