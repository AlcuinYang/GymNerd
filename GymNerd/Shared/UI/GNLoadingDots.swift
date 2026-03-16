// GymNerd · Shared · 三点跳动加载动画（用于 LLM 流式输出前的 Chat 气泡）
import SwiftUI

struct GNLoadingDots: View {
    @State private var phase: Int = 0

    private let dotSize: CGFloat = 8
    private let dotSpacing: CGFloat = 6
    private let jumpHeight: CGFloat = 6
    private let animationDuration: Double = 0.4

    var body: some View {
        HStack(spacing: dotSpacing) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(Color.brandPrimary)
                    .frame(width: dotSize, height: dotSize)
                    .offset(y: phase == index ? -jumpHeight : 0)
                    .animation(
                        .easeInOut(duration: animationDuration)
                            .repeatForever(autoreverses: true)
                            .delay(Double(index) * animationDuration / 3),
                        value: phase
                    )
            }
        }
        .onAppear {
            phase = 0
            // 触发动画循环
            withAnimation { phase = 1 }
        }
    }
}
