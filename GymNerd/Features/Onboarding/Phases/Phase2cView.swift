import SwiftUI

struct Phase2cView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        PhasePager(
            title: viewModel.phase2Title,
            content: {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: .spacingMD) {
                        OptionCardGroup(options: viewModel.dietaryOptions, selections: $viewModel.selectedDietaryRestrictions)

                        VStack(alignment: .leading, spacing: .spacingSM) {
                            Text("补充说明（可选）")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.textSecondary)

                            TextField("比如乳糖不耐、夜宵偏好…", text: $viewModel.draft.dietaryRestrictionOther.bound)
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.textPrimary)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .onboardingInputShell()
                        }
                    }
                    .padding(.bottom, .spacing2XL)
                }
                .scrollDismissesKeyboard(.interactively)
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
