import SwiftUI

struct Phase6View: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.brandLight.opacity(0.55), AppTheme.onboardingBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                Image(systemName: "sparkles")
                    .font(.system(size: 52))
                    .foregroundStyle(Color.brandPrimary)
                    .symbolEffect(.variableColor.iterative)

                Text("正在为你生成首周计划")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)

                ScrollView {
                    Text(viewModel.phase6StreamedText.isEmpty ? "整理你的目标、习惯和训练偏好…" : viewModel.phase6StreamedText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                        .background(Color.backgroundPrimary.opacity(0.95))
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
                        )
                }

                if let error = viewModel.phase6Error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if viewModel.generatedPlan != nil {
                    Button("查看计划 →") {
                        viewModel.advance()
                    }
                    .onboardingPrimaryButton()
                } else if !viewModel.isGeneratingPlan {
                    Button("重试") {
                        Task { await viewModel.generatePlan() }
                    }
                    .onboardingPrimaryButton()
                }
            }
            .padding(24)
        }
        .task {
            await viewModel.generatePlanIfNeeded()
        }
    }
}
