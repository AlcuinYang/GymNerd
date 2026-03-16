import SwiftUI

struct GNChip: View {
    let title: String
    var tint: Color = .brandLight
    var foreground: Color = .brandPrimary

    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(foreground)
            .padding(.horizontal, .spacingMD)
            .padding(.vertical, .spacingSM)
            .background(tint)
            .clipShape(Capsule())
    }
}
