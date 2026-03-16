// GymNerd · Plan · 卡片替代方案弹窗
import SwiftUI

struct CardAlternativesSheet: View {
    let alternatives: [CardAlternative]
    var onRegenerate: (() -> Void)? = nil
    var onSelect: (CardAlternative) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(alternatives.prefix(3), id: \.self) { alternative in
                    VStack(alignment: .leading, spacing: .spacingSM) {
                        Text(alternative.title)
                            .font(.system(size: 18, weight: .semibold))
                        Text(alternative.reason)
                            .foregroundStyle(Color.textSecondary)
                        if let calories = alternative.targetCalories {
                            Text("\(Int(calories)) kcal")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Color.textPrimary)
                        }
                        Button("选这个") {
                            onSelect(alternative)
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.brandPrimary)
                    }
                    .padding(.vertical, .spacingSM)
                }

                if let onRegenerate {
                    Button {
                        onRegenerate()
                    } label: {
                        Label("让 AI 重新生成", systemImage: "wand.and.stars")
                    }
                    .foregroundStyle(Color.brandPrimary)
                }
            }
            .navigationTitle("换一个")
            .presentationDetents([.medium])
        }
    }
}
