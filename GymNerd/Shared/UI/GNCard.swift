import SwiftUI

struct GNCard<Content: View>: View {
    @ViewBuilder let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .spacingMD) {
            content
        }
        .padding(.spacingLG)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.backgroundPrimary)
        .clipShape(RoundedRectangle(cornerRadius: .radiusXL, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: .radiusXL, style: .continuous)
                .strokeBorder(Color.white.opacity(0.88), lineWidth: 1)
        )
        .shadow(color: Color.brandPrimary.opacity(0.08), radius: 16, x: 0, y: 6)
    }
}
