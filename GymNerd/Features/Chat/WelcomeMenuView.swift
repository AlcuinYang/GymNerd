// GymNerd · Chat · 首次打开引导菜单
import SwiftUI

struct WelcomeMenuView: View {
    let items: [QuickAction]
    var onTap: (QuickAction) -> Void

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(alignment: .leading, spacing: .spacingLG) {
            VStack(alignment: .leading, spacing: .spacingSM) {
                Text("开始今天的记录")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)
                Text("说一句自然语言也可以，下面这些入口适合快速开始。")
                    .font(.system(size: 15))
                    .foregroundStyle(Color.textSecondary)
            }

            LazyVGrid(columns: columns, spacing: .spacingLG) {
                ForEach(items.prefix(4)) { item in
                    Button {
                        onTap(item)
                    } label: {
                        GNCard {
                            VStack(alignment: .leading, spacing: .spacingSM) {
                                ZStack {
                                    Circle()
                                        .fill(Color.brandLight)
                                    Image(systemName: item.systemImage)
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(Color.brandPrimary)
                                }
                                .frame(width: 42, height: 42)

                                Text(item.label)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color.textPrimary)
                                Text("一键预填消息")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 116, alignment: .leading)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
