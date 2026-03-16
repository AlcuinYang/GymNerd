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
        .clipShape(RoundedRectangle(cornerRadius: .radiusMD, style: .continuous))
        .shadow(color: .black.opacity(0.07), radius: 10, x: 0, y: 2)
    }
}
