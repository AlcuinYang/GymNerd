// GymNerd · Data · SwiftData 模型的 Codable 编解码辅助
import Foundation

enum ModelValueCoder {
    static func encode<T: Encodable>(_ value: T) -> Data {
        do {
            return try JSONEncoder().encode(value)
        } catch {
            assertionFailure("编码失败: \(error.localizedDescription)")
            return Data()
        }
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data, fallback: T) -> T {
        guard data.isEmpty == false else {
            return fallback
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            assertionFailure("解码失败: \(error.localizedDescription)")
            return fallback
        }
    }
}
