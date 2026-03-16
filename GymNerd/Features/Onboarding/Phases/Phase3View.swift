import SwiftUI

struct Phase3View: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        PhasePager(
            title: viewModel.phase3Title,
            content: {
                TabView(selection: $viewModel.currentSubStep) {
                    trainingLevelStep.tag(0)
                    equipmentStep.tag(1)
                    scheduleStep.tag(2)
                    injuryStep.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            },
            backAction: viewModel.goBack,
            forwardAction: viewModel.advance,
            canContinue: viewModel.canContinueCurrentStep
        )
    }

    private var trainingLevelStep: some View {
        OptionCardGroup(options: [
            .init(value: TrainingLevel.beginner, emoji: "🌱", label: "健身小白", subtitle: nil),
            .init(value: TrainingLevel.intermediate, emoji: "🌿", label: "断续训练", subtitle: nil),
            .init(value: TrainingLevel.advanced, emoji: "🏆", label: "坚持 1 年+", subtitle: nil)
        ], selection: $viewModel.draft.trainingExperience)
    }

    private var equipmentStep: some View {
        OptionCardGroup(options: [
            .init(value: Equipment.bodyweight, emoji: "🙌", label: "无器材", subtitle: nil),
            .init(value: Equipment.dumbbells, emoji: "🏋️", label: "哑铃", subtitle: nil),
            .init(value: Equipment.barbell, emoji: "🏗", label: "杠铃", subtitle: nil),
            .init(value: Equipment.gym, emoji: "🏢", label: "商业健身房", subtitle: nil),
            .init(value: Equipment.machine, emoji: "🧰", label: "家用训练架", subtitle: nil)
        ], selections: $viewModel.selectedEquipment)
    }

    private var scheduleStep: some View {
        VStack(spacing: 20) {
            stepperRow(
                title: "每周训练天数",
                value: Binding(
                    get: { viewModel.draft.trainingDaysPerWeek ?? 3 },
                    set: { viewModel.draft.trainingDaysPerWeek = min(max($0, 1), 7) }
                ),
                range: 1...7,
                suffix: "天"
            )

            stepperRow(
                title: "每次时长",
                value: Binding(
                    get: { viewModel.draft.sessionDurationMin ?? 60 },
                    set: { viewModel.draft.sessionDurationMin = $0 }
                ),
                values: [30, 45, 60, 90, 120],
                suffix: "分钟"
            )
        }
    }

    private var injuryStep: some View {
        VStack(spacing: 16) {
            TextEditor(text: $viewModel.draft.injuriesOrLimitations.bound)
                .frame(height: 180)
                .padding(12)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            Button("没有") {
                viewModel.draft.injuriesOrLimitations = nil
                viewModel.advance()
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.secondary)
        }
    }

    private func stepperRow(title: String, value: Binding<Int>, range: ClosedRange<Int>? = nil, values: [Int]? = nil, suffix: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.brandPrimary)

            HStack {
                Button { adjust(value, delta: -1, range: range, values: values) } label: {
                    Image(systemName: "minus")
                        .frame(width: 44, height: 44)
                        .background(Color.brandLight)
                        .clipShape(Circle())
                }

                Spacer()

                Text("\(value.wrappedValue)\(suffix)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)

                Spacer()

                Button { adjust(value, delta: 1, range: range, values: values) } label: {
                    Image(systemName: "plus")
                        .frame(width: 44, height: 44)
                        .background(Color.brandLight)
                        .clipShape(Circle())
                }
            }
        }
        .padding(20)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
    }

    private func adjust(_ value: Binding<Int>, delta: Int, range: ClosedRange<Int>?, values: [Int]?) {
        if let values, let index = values.firstIndex(of: value.wrappedValue) {
            let newIndex = min(max(index + delta, 0), values.count - 1)
            value.wrappedValue = values[newIndex]
            return
        }
        if let range {
            value.wrappedValue = min(max(value.wrappedValue + delta, range.lowerBound), range.upperBound)
        }
    }
}
