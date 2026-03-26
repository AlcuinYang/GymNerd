// GymNerd · Shared · 通用 UI 主题
import SwiftUI
import UIKit

enum AppTheme {
    static let onboardingBackground = Color.backgroundSecondary
    static let cardCornerRadius: CGFloat = .radiusXL
    static let primaryButtonHeight: CGFloat = 52
    static let floatingTabBarReservedInset: CGFloat = 112
    static let floatingTabBarBottomPadding: CGFloat = 10

    // Taptic Engine 规范（见 DESIGN.md 10.1）
    static func hapticLight() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func hapticMedium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func hapticRigid() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }

    static func hapticSuccess() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func hapticError() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    static func hapticSelection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
