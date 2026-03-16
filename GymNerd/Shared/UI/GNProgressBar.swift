import SwiftUI

struct GNProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { proxy in
            let normalized = max(0, min(value, 1.2))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.divider)
                Capsule()
                    .fill(progressColor)
                    .frame(width: proxy.size.width * normalized)
            }
        }
        .frame(height: 6)
    }

    private var progressColor: Color {
        switch value {
        case ..<0.85:
            .positive
        case ...1.0:
            .warning
        default:
            .negative
        }
    }
}
