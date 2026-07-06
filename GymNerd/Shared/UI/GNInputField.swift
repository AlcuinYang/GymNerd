// GymNerd · Shared · 现代内嵌输入框样式
// 无边框、浅色填充、连续圆角，替代老式 .textFieldStyle(.roundedBorder)
import SwiftUI

extension View {
    /// 内嵌填充式输入框外壳。适用于卡片内的 TextField / SecureField。
    func gnInsetField(
        cornerRadius: CGFloat = .radiusMD,
        horizontalPadding: CGFloat = .spacingMD,
        verticalPadding: CGFloat = 10
    ) -> some View {
        self
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.backgroundSecondary)
            )
    }
}
