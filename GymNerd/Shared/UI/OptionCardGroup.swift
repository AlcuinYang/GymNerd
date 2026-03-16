import SwiftUI

struct OptionItem<Value: Hashable>: Identifiable, Hashable {
    let value: Value
    let emoji: String
    let label: String
    let subtitle: String?

    var id: Value { value }
}

struct OptionCardGroup<Value: Hashable>: View {
    private let options: [OptionItem<Value>]
    private let singleSelection: Binding<Value?>?
    private let multipleSelection: Binding<Set<Value>>?

    init(options: [OptionItem<Value>], selection: Binding<Value?>) {
        self.options = options
        self.singleSelection = selection
        self.multipleSelection = nil
    }

    init(options: [OptionItem<Value>], selections: Binding<Set<Value>>) {
        self.options = options
        self.singleSelection = nil
        self.multipleSelection = selections
    }

    var body: some View {
        VStack(spacing: 14) {
            ForEach(options) { option in
                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        if let singleSelection {
                            singleSelection.wrappedValue = option.value
                        } else if let multipleSelection {
                            if multipleSelection.wrappedValue.contains(option.value) {
                                multipleSelection.wrappedValue.remove(option.value)
                            } else {
                                multipleSelection.wrappedValue.insert(option.value)
                            }
                        }
                    }
                } label: {
                    OptionCard(
                        emoji: option.emoji,
                        label: option.label,
                        subtitle: option.subtitle,
                        isSelected: isSelected(option.value),
                        isMultiple: multipleSelection != nil
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func isSelected(_ value: Value) -> Bool {
        if let singleSelection {
            return singleSelection.wrappedValue == value
        }
        return multipleSelection?.wrappedValue.contains(value) == true
    }
}

private struct OptionCard: View {
    let emoji: String
    let label: String
    let subtitle: String?
    let isSelected: Bool
    let isMultiple: Bool

    var body: some View {
        HStack(spacing: 16) {
            Text(emoji)
                .font(.system(size: 28))

            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)
                if let subtitle, subtitle.isEmpty == false {
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            ZStack {
                Circle()
                    .stroke(isSelected ? Color.brandPrimary : Color.secondary.opacity(0.25), lineWidth: 1.5)
                    .frame(width: 24, height: 24)
                if isSelected {
                    Group {
                        if isMultiple {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            Circle()
                                .fill(.white)
                                .frame(width: 8, height: 8)
                        }
                    }
                    .frame(width: 18, height: 18)
                    .background(Color.brandPrimary)
                    .clipShape(Circle())
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(isSelected ? Color.brandLight : Color.backgroundPrimary)
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)
                .stroke(isSelected ? Color.brandPrimary : Color.white.opacity(0.82), lineWidth: 1.5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius)
                .fill(
                    LinearGradient(
                        colors: isSelected ? [Color.white.opacity(0.08), .clear] : [.clear, .clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .shadow(color: Color.brandPrimary.opacity(0.08), radius: 14, x: 0, y: 5)
        .scaleEffect(isSelected ? 0.98 : 1)
    }
}
