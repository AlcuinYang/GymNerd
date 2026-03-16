// GymNerd · Chat · 操作确认卡片视图
import SwiftUI

struct ActionCardView: View {
    let card: ActionCard
    let onUndo: (() -> Void)?
    let onEdit: (() -> Void)?

    var body: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                HStack(alignment: .top, spacing: .spacingMD) {
                    VStack(alignment: .leading, spacing: .spacingSM) {
                        Text(card.title)
                            .font(.system(size: 17, weight: .semibold))
                        Text(card.detail)
                            .foregroundStyle(Color.textSecondary)
                    }
                    Spacer()
                    Text(card.canUndo ? "可撤销" : "已写入")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(card.canUndo ? Color.warning : Color.positive)
                        .padding(.horizontal, .spacingSM)
                        .padding(.vertical, 6)
                        .background((card.canUndo ? Color.warning : Color.positive).opacity(0.12))
                        .clipShape(Capsule())
                }

                HStack(spacing: .spacingSM) {
                    if let onEdit {
                        Button("编辑", action: onEdit)
                            .buttonStyle(.plain)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.brandPrimary)
                            .padding(.horizontal, .spacingMD)
                            .padding(.vertical, .spacingSM)
                            .background(Color.brandLight)
                            .clipShape(Capsule())
                    }
                    if card.canUndo, let onUndo {
                        Button("撤销", role: .destructive, action: onUndo)
                            .buttonStyle(.plain)
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, .spacingMD)
                            .padding(.vertical, .spacingSM)
                            .background(Color.negative.opacity(0.1))
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.positive)
                .frame(width: 3)
        }
    }
}
