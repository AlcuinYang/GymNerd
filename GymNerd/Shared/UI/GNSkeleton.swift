// GymNerd · Shared · 骨架屏组件（数据加载中）
import SwiftUI

struct GNSkeleton: View {
    var height: CGFloat = 88
    var cornerRadius: CGFloat = .radiusMD

    @State private var opacity: Double = 0.4

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.backgroundTertiary)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .opacity(opacity)
            .onAppear {
                withAnimation(
                    .easeInOut(duration: 1.2)
                        .repeatForever(autoreverses: true)
                ) {
                    opacity = 1.0
                }
            }
    }
}

/// 多行文字骨架屏
struct GNSkeletonLines: View {
    var lines: Int = 3
    var lastLineWidth: CGFloat = 0.6

    var body: some View {
        VStack(alignment: .leading, spacing: .spacingSM) {
            ForEach(0..<lines, id: \.self) { index in
                GNSkeleton(height: 14, cornerRadius: .radiusSM)
                    .frame(maxWidth: index == lines - 1 ? .infinity * lastLineWidth : .infinity)
            }
        }
    }
}
