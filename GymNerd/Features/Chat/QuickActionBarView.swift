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
                                .background(Color.white.opacity(0.75))
                                .clipShape(Circle())
                            Text(action.label)
                                .font(.system(size: 14, weight: .medium))
                        }
                        .foregroundStyle(Color.textPrimary)
                        .padding(.horizontal, .spacingMD)
                        .padding(.vertical, .spacingSM)
                        .background(Color.backgroundPrimary.opacity(0.9))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.65), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
