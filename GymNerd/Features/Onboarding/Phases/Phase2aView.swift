import SwiftUI

struct Phase2aView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        PhasePager(
            title: viewModel.phase2Title,
            content: {
                OptionCardGroup(options: [
                    .init(value: OccupationType.student, emoji: "📚", label: "学生", subtitle: nil),
                    .init(value: OccupationType.office, emoji: "💼", label: "久坐上班族", subtitle: nil),
                    .init(value: OccupationType.physical, emoji: "🚶", label: "轻度体力劳动", subtitle: nil),
                    .init(value: OccupationType.other, emoji: "🔩", label: "重度体力劳动", subtitle: nil),
                    .init(value: OccupationType.freelance, emoji: "🏠", label: "自由职业", subtitle: nil)
                ], selection: $viewModel.draft.occupation)
            },
            backAction: viewModel.goBack,
            forwardAction: viewModel.advance,
            canContinue: viewModel.canContinueCurrentStep
        )
    }
}
