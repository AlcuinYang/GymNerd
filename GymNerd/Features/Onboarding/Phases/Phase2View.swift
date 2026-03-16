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
        VStack(spacing: 14) {
            OptionCardGroup(options: viewModel.dietaryOptions, selections: $viewModel.selectedDietaryRestrictions)
            TextField("其他饮食偏好 / 限制", text: $viewModel.draft.dietaryRestrictionOther.bound)
                .textFieldStyle(.roundedBorder)
        }
    }

    private var budgetStep: some View {
        VStack(spacing: 20) {
            TextField("输入每日预算（元/天）", value: $viewModel.draft.dailyBudget.bound, format: .number)
                .keyboardType(.decimalPad)
                .textFieldStyle(.roundedBorder)
                .font(.title3)

            Button("不限制") {
                viewModel.draft.dailyBudget = nil
                viewModel.advance()
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.secondary)
        }
    }
}
