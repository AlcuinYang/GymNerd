// GymNerd · Chat · 今日洞察卡片视图
import SwiftUI

struct NudgeCardView: View {
    let nudge: Nudge
    var onPrimaryAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: .spacingMD) {
            HStack {
                GNChip(title: "今日提醒", tint: Color.white.opacity(0.18), foreground: .white)
                Spacer()
                Image(systemName: "sparkles")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.8))
            }

            Text(nudge.title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(nudge.subtitle)
                .foregroundStyle(Color.white.opacity(0.82))
            Button(nudge.primaryActionLabel, action: onPrimaryAction)
                .buttonStyle(.plain)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.brandPrimary)
                .padding(.horizontal, .spacingLG)
                .padding(.vertical, .spacingMD)
                .background(.white)
                .clipShape(Capsule())
        }
        .padding(.spacingLG)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: .radiusXL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: .radiusXL, style: .continuous)
                .strokeBorder(.white.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: Color.brandPrimary.opacity(0.06), radius: 12, x: 0, y: 4)
        .background(
            RoundedRectangle(cornerRadius: .radiusXL, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.brandPrimary, Color.brandAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }
}
