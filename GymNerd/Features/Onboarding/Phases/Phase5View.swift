import SwiftUI

struct Phase5View: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingScaffold(
            title: "连接 Apple Health",
            subtitle: "我们建议开启所有健康类别，以获得最佳体验。"
        ) {
            VStack(spacing: 24) {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.white)
                        .frame(height: 220)
                        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4)

                    HStack(spacing: 20) {
                        VStack(spacing: 10) {
                            Image(systemName: "iphone.gen3")
                                .font(.system(size: 40))
                            Image(systemName: "heart.text.square.fill")
                                .font(.system(size: 34))
                                .foregroundStyle(.pink)
                        }
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(Color.brandAccent)
                        Image(systemName: "figure.strengthtraining.traditional")
                            .font(.system(size: 46))
                            .foregroundStyle(Color.brandPrimary)
                    }
                }

                Label("我们不会将你的健康信息出售或共享给第三方", systemImage: "lock.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            VStack(spacing: 12) {
                Button {
                    Task { await viewModel.requestHealthKitAuthorization() }
                } label: {
                    if viewModel.isRequestingHealthKit {
                        SwiftUI.ProgressView()
                            .tint(.white)
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("继续")
                            .frame(maxWidth: .infinity)
                    }
                }
                .disabled(viewModel.isRequestingHealthKit)
                .onboardingPrimaryButton()

                Button("跳过") {
                    viewModel.advance()
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
            }
        }
    }
}
