import SwiftUI

struct GNButton: View {
    let title: String
    var systemImage: String? = nil
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: .spacingSM) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(disabled ? Color.textSecondary.opacity(0.4) : Color.brandPrimary)
            .clipShape(RoundedRectangle(cornerRadius: .radiusXL, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}
