// GymNerd · Shared · Liquid Glass 卡片表面
// iOS 26+ 使用系统原生 glassEffect（真实折射/色散），低版本回退到 Material + 着色
import SwiftUI

extension View {
    /// 为卡片内容附加 Liquid Glass 背景。
    /// - Parameters:
    ///   - tint: 玻璃着色。深色品牌 tint 上请使用白色文字。
    ///   - cornerRadius: 卡片圆角，默认 `.radiusXL`。
    ///   - interactive: iOS 26 下开启触摸响应的玻璃形变高光。
    func liquidGlassCard(
        tint: Color? = nil,
        cornerRadius: CGFloat = .radiusXL,
        interactive: Bool = false
    ) -> some View {
        modifier(LiquidGlassCardModifier(tint: tint, cornerRadius: cornerRadius, interactive: interactive))
    }
}

private struct LiquidGlassCardModifier: ViewModifier {
    let tint: Color?
    let cornerRadius: CGFloat
    let interactive: Bool

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(glass, in: shape)
        } else {
            // 回退路径：tint 实色打底保证前景可读，material 提供毛玻璃质感
            content
                .background(shape.fill(.ultraThinMaterial))
                .background(shape.fill(tint ?? .clear))
                .clipShape(shape)
                .overlay(shape.strokeBorder(.white.opacity(0.25), lineWidth: 1))
        }
    }

    @available(iOS 26.0, *)
    private var glass: Glass {
        var glass: Glass = .regular
        if let tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
}
