import SwiftUI

struct Phase2bView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        PhasePager(
            title: viewModel.phase2Title,
            content: {
                OptionCardGroup(options: [
                    .init(value: CookingAbility.none, emoji: "🤷", label: "完全不会", subtitle: nil),
                    .init(value: CookingAbility.basic, emoji: "🍳", label: "简单料理", subtitle: nil),
                    .init(value: CookingAbility.intermediate, emoji: "👨‍🍳", label: "家常菜", subtitle: nil),
                    .init(value: CookingAbility.advanced, emoji: "🍽", label: "厨艺不错", subtitle: nil)
                ], selection: $viewModel.draft.cookingAbility)
            },
            backAction: viewModel.goBack,
            forwardAction: viewModel.advance,
            canContinue: viewModel.canContinueCurrentStep
        )
    }
}
