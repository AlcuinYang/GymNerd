import SwiftUI

struct Phase7View: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingScaffold(
            title: "计划已就绪",
            subtitle: "先看一下前三张饮食卡，确认后就能进入主界面。"
        ) {
            VStack(spacing: 14) {
                ForEach(Array(viewModel.planPreviewTitles.prefix(3).enumerated()), id: \.offset) { index, title in
                    HStack {
                        Text("\(index + 1)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Color.brandPrimary)
                            .clipShape(Circle())
                        Text(title)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.brandPrimary)
                        Spacer()
                    }
                    .padding(18)
                    .background(Color.backgroundPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
                    )
                }
            }
        } footer: {
            Button("开始使用 GymNerd") {
                viewModel.completeOnboarding()
            }
            .onboardingPrimaryButton()
        }
    }
}
