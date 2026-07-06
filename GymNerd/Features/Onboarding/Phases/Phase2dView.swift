import SwiftUI

struct Phase2dView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        PhasePager(
            title: viewModel.phase2Title,
            content: {
                VStack(spacing: .spacingXL) {
                    VStack(alignment: .leading, spacing: .spacingSM) {
                        Text("每日预算")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.textSecondary)

                        HStack(alignment: .firstTextBaseline, spacing: .spacingSM) {
                            Text("¥")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.brandPrimary)

                            TextField("输入每日预算（元/天）", value: $viewModel.draft.dailyBudget.bound, format: .number)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.textPrimary)
                        }
                        .onboardingInputShell()
                    }

                    Button("不限制") {
                        viewModel.draft.dailyBudget = nil
                        viewModel.advance()
                    }
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.textSecondary)
                }
                .toolbar {
                    ToolbarItem(placement: .keyboard) {
                        HStack {
                            Spacer()
                            Button("完成") {
                                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                            }
                            .fontWeight(.semibold)
                        }
                    }
                }
            },
            backAction: viewModel.goBack,
            forwardAction: viewModel.advance,
            canContinue: viewModel.canContinueCurrentStep
        )
    }
}
