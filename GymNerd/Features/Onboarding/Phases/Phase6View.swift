import SwiftUI

struct Phase6View: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @State private var tipIndex = 0

    private let tips = [
        "先把你的目标、习惯和偏好都摊开看看…",
        "正在根据你的训练经验选择合适动作…",
        "计算每日热量缺口，匹配你的减脂节奏…",
        "安排训练日和休息日的合理分配…",
        "为每一餐搭配蛋白质和碳水比例…",
        "马上就好，值得等一下 💪"
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.brandLight.opacity(0.55), AppTheme.onboardingBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 36) {
                Spacer()

                if viewModel.isGeneratingPlan {
                    loadingView
                        .transition(.opacity)
                } else if viewModel.generatedPlan != nil {
                    successView
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .center)))
                } else {
                    retryView
                        .transition(.opacity)
                }

                Spacer()
            }
            .padding(.horizontal, 32)
            .animation(.smooth(duration: 0.45), value: viewModel.isGeneratingPlan)
            .animation(.smooth(duration: 0.45), value: viewModel.generatedPlan != nil)
        }
        .task {
            await viewModel.generatePlanIfNeeded()
        }
    }

    // MARK: - Loading

    private var loadingView: some View {
        VStack(spacing: 32) {
            ZStack {
                Circle()
                    .fill(Color.brandLight.opacity(0.45))
                    .frame(width: 110, height: 110)
                Circle()
                    .stroke(Color.brandPrimary.opacity(0.12), lineWidth: 1.5)
                    .frame(width: 110, height: 110)
                Image(systemName: "sparkles")
                    .font(.system(size: 46, weight: .medium))
                    .foregroundStyle(Color.brandPrimary)
                    .symbolEffect(.variableColor.iterative.dimInactiveLayers)
            }

            VStack(spacing: 12) {
                Text("正在生成你的首周计划")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)
                    .multilineTextAlignment(.center)

                Text(tips[tipIndex])
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 44)
                    .id(tipIndex)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.5), value: tipIndex)
                    .onAppear {
                        Timer.scheduledTimer(withTimeInterval: 2.8, repeats: true) { timer in
                            if viewModel.isGeneratingPlan {
                                withAnimation { tipIndex = (tipIndex + 1) % tips.count }
                            } else {
                                timer.invalidate()
                            }
                        }
                    }
            }

            GNLoadingDots()
        }
    }

    // MARK: - Success

    private var successView: some View {
        VStack(spacing: 32) {
            ZStack {
                Circle()
                    .fill(Color.brandLight.opacity(0.5))
                    .frame(width: 110, height: 110)
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.brandPrimary)
                    .symbolEffect(.bounce, value: viewModel.generatedPlan != nil)
            }

            VStack(spacing: 10) {
                Text("首周计划已就绪 🎉")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)
                    .multilineTextAlignment(.center)

                if let plan = viewModel.generatedPlan {
                    let workoutDays = plan.workoutPlan.filter { !$0.isRestDay }.count
                    Text("\(workoutDays) 个训练日 · \(plan.mealPlan.count) 份餐食方案")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.textSecondary)
                }

                if viewModel.phase6StreamedText.isEmpty == false {
                    Text(viewModel.phase6StreamedText)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
            }

            Button("查看首周计划") {
                viewModel.advance()
            }
            .onboardingPrimaryButton()
        }
    }

    // MARK: - Retry

    private var retryView: some View {
        VStack(spacing: 28) {
            ZStack {
                Circle()
                    .fill(Color.backgroundPrimary.opacity(0.8))
                    .frame(width: 110, height: 110)
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.textSecondary)
            }

            VStack(spacing: 8) {
                Text("生成遇到了点问题")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)

                if let error = viewModel.phase6Error {
                    Text(error)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }

            Button("重新生成") {
                Task { await viewModel.generatePlan() }
            }
            .onboardingPrimaryButton()
        }
    }
}
