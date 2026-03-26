// GymNerd · Chat · 计划生成等待时的健身小知识轮播
import SwiftUI

struct FitnessTipBannerView: View {
    @State private var currentIndex = 0
    @State private var timer: Timer?

    private let tips: [Tip] = [
        Tip(icon: "arrow.up.right", text: "渐进超负荷是进步的核心——每隔几次训练，尝试增加 2.5% 的重量或多 1 个次数。"),
        Tip(icon: "fork.knife", text: "训练后 30 分钟内摄入蛋白质，肌肉合成效率最高，优先选鸡蛋、希腊酸奶或蛋白粉。"),
        Tip(icon: "moon.zzz", text: "睡眠是最强的天然合成代谢激素。7-9 小时睡眠让肌肉恢复效率比 8 小时以下高 20%+。"),
        Tip(icon: "figure.walk", text: "主动恢复比完全静止更好。休息日轻度散步 20 分钟，能加速乳酸代谢，减少延迟性肌肉酸痛。"),
        Tip(icon: "scalemass", text: "增肌期每公斤体重每天摄入 1.6-2.2g 蛋白质。70kg 的人每天约需 112-154g 蛋白质。"),
        Tip(icon: "bolt.heart", text: "复合动作（深蹲、硬拉、卧推、划船）同时刺激多个肌群，是时间效率最高的训练选择。"),
        Tip(icon: "drop", text: "即便轻微脱水（-2% 体重）也会让力量输出下降 10-15%。训练中每 15-20 分钟喝一次水。")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(Color.brandPrimary)
                    .scaleEffect(0.85)

                Text("正在生成计划")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.brandPrimary)

                Spacer()

                HStack(spacing: 4) {
                    ForEach(tips.indices, id: \.self) { i in
                        Capsule()
                            .fill(i == currentIndex ? Color.brandPrimary : Color.brandPrimary.opacity(0.2))
                            .frame(width: i == currentIndex ? 14 : 5, height: 5)
                            .animation(.spring(response: 0.4), value: currentIndex)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Divider()
                .overlay(Color.brandPrimary.opacity(0.12))

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: tips[currentIndex].icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.brandPrimary)
                    .frame(width: 28, height: 28)
                    .background(Color.brandLight)
                    .clipShape(Circle())

                Text(tips[currentIndex].text)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                    .id(currentIndex)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Color.brandPrimary.opacity(0.18), lineWidth: 1)
                )
        )
        .shadow(color: Color.brandPrimary.opacity(0.08), radius: 12, x: 0, y: 4)
        .onAppear { startTimer() }
        .onDisappear { stopTimer() }
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.35)) {
                currentIndex = (currentIndex + 1) % tips.count
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private struct Tip {
        let icon: String
        let text: String
    }
}
