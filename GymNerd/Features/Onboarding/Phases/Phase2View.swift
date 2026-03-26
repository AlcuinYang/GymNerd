import SwiftUI

struct Phase2View: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        PhasePager(
            title: viewModel.phase2Title,
            content: {
                TabView(selection: $viewModel.currentSubStep) {
                    occupationStep.tag(0)
                    cookingStep.tag(1)
                    dietStep.tag(2)
                    budgetStep.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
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

    private var occupationStep: some View {
        OptionCardGroup(options: [
            .init(value: OccupationType.student, emoji: "📚", label: "学生", subtitle: nil),
            .init(value: OccupationType.office, emoji: "💼", label: "久坐上班族", subtitle: nil),
            .init(value: OccupationType.physical, emoji: "🚶", label: "轻度体力劳动", subtitle: nil),
            .init(value: OccupationType.other, emoji: "🔩", label: "重度体力劳动", subtitle: nil),
            .init(value: OccupationType.freelance, emoji: "🏠", label: "自由职业", subtitle: nil)
        ], selection: $viewModel.draft.occupation)
    }

    private var cookingStep: some View {
        OptionCardGroup(options: [
            .init(value: CookingAbility.none, emoji: "🤷", label: "完全不会", subtitle: nil),
            .init(value: CookingAbility.basic, emoji: "🍳", label: "简单料理", subtitle: nil),
            .init(value: CookingAbility.intermediate, emoji: "👨‍🍳", label: "家常菜", subtitle: nil),
            .init(value: CookingAbility.advanced, emoji: "🍽", label: "厨艺不错", subtitle: nil)
        ], selection: $viewModel.draft.cookingAbility)
    }

    private var dietStep: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: .spacingMD) {
                OptionCardGroup(options: viewModel.dietaryOptions, selections: $viewModel.selectedDietaryRestrictions)
                VStack(alignment: .leading, spacing: 8) {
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
    }

    private var budgetStep: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("每日预算")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.textSecondary)

                HStack(alignment: .firstTextBaseline, spacing: 10) {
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
    }
}
