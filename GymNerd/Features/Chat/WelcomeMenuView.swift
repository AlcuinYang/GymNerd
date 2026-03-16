// GymNerd · Chat · 首次打开引导菜单
import SwiftUI

struct WelcomeMenuView: View {
    let items: [QuickAction]
    var onTap: (QuickAction) -> Void

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(spacing: 20) {
            LazyVGrid(columns: columns, spacing: .spacingLG) {
                ForEach(items.prefix(4)) { item in
                    Button {
                        onTap(item)
                    } label: {
                        GNCard {
                            VStack(alignment: .leading, spacing: .spacingSM) {
                                ZStack {
                                    Circle()
                                        .fill(Color.brandLight.opacity(0.95))
                                    Image(systemName: item.systemImage)
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(Color.brandPrimary)
                                }
                                .frame(width: 42, height: 42)

                                Text(item.label)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color.textPrimary)
                                Text("一键发起对话")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("你也可以直接在下面输入一句自然语言。")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}
