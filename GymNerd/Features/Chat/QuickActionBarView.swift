// GymNerd · Chat · 快捷操作栏视图
import SwiftUI

struct QuickActionBarView: View {
    let actions: [QuickAction]
    var onTap: (QuickAction) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: .spacingSM) {
                ForEach(actions) { action in
                    Button {
                        onTap(action)
                    } label: {
                        HStack(spacing: .spacingSM) {
                            Image(systemName: action.systemImage)
                                .font(.system(size: 12, weight: .semibold))
                                .frame(width: 24, height: 24)
                                .background(Color.white.opacity(0.82))
                                .clipShape(Circle())
                            Text(action.label)
                                .font(.system(size: 14, weight: .medium))
                        }
                        .foregroundStyle(Color.textPrimary)
                        .padding(.horizontal, .spacingMD)
                        .padding(.vertical, .spacingSM)
                        .background(Color.backgroundPrimary.opacity(0.76))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
                        )
                        .shadow(color: Color.brandPrimary.opacity(0.07), radius: 10, x: 0, y: 5)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
