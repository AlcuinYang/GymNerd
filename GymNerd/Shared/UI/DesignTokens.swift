import SwiftUI

extension Color {
    // 背景层
    static let backgroundPrimary = Color(hex: "#FFFFFF")
    static let backgroundSecondary = Color(hex: "#F2F2F7")
    static let backgroundTertiary = Color(hex: "#E5E5EA")

    // 品牌色
    static let brandPrimary = Color(hex: "#1B2C4E")
    static let brandLight = Color(hex: "#EEF1F8")
    static let brandAccent = Color(hex: "#3F5E92")

    // 功能色（与 iOS 系统色保持一致）
    static let positive = Color(hex: "#34C759")
    static let warning = Color(hex: "#FF9F0A")
    static let negative = Color(hex: "#FF3B30")
    static let info = Color(hex: "#007AFF")

    // 文字层
    static let textPrimary = Color(hex: "#1A1A1A")
    static let textSecondary = Color(hex: "#6C6C70")
    static let textTertiary = Color(hex: "#AEAEB2")

    // 分割线
    static let divider = Color(red: 60/255, green: 60/255, blue: 67/255).opacity(0.12)
}

extension CGFloat {
    // 间距
    static let spacingXS: CGFloat = 4
    static let spacingSM: CGFloat = 8
    static let spacingMD: CGFloat = 12
    static let spacingLG: CGFloat = 16
    static let spacingXL: CGFloat = 20
    static let spacing2XL: CGFloat = 24
    static let spacing3XL: CGFloat = 32

    // 圆角
    static let radiusSM: CGFloat = 8
    static let radiusMD: CGFloat = 12
    static let radiusLG: CGFloat = 16
    static let radiusXL: CGFloat = 20
    static let radiusXXL: CGFloat = 28
    static let radiusFull: CGFloat = 9999
}
