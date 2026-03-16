import SwiftUI

struct Phase1View: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        PhasePager(
            title: viewModel.phase1Title,
            content: {
                TabView(selection: $viewModel.currentSubStep) {
                    goalStep.tag(0)
                    genderStep.tag(1)
                    birthDateStep.tag(2)
                    heightStep.tag(3)
                    currentWeightStep.tag(4)
                    targetWeightStep.tag(5)
                    targetDateStep.tag(6)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            },
            backAction: viewModel.goBack,
            forwardAction: viewModel.advance,
            canContinue: viewModel.canContinueCurrentStep
        )
    }

    private var goalStep: some View {
        OptionCardGroup(options: [
            .init(value: Goal.loseWeight, emoji: "💪", label: "减脂", subtitle: "优先控制热量并减掉多余脂肪"),
            .init(value: Goal.gainMuscle, emoji: "🏋️", label: "增肌", subtitle: "提升肌肉量和力量表现"),
            .init(value: Goal.maintain, emoji: "⚖️", label: "维持", subtitle: "保持体重和当前状态"),
            .init(value: Goal.recomposition, emoji: "🔄", label: "体型重组", subtitle: "兼顾减脂与增肌")
        ], selection: $viewModel.draft.primaryGoal)
    }

    private var genderStep: some View {
        OptionCardGroup(options: [
            .init(value: Gender.male, emoji: "♂️", label: "男", subtitle: nil),
            .init(value: Gender.female, emoji: "♀️", label: "女", subtitle: nil),
            .init(value: Gender.other, emoji: "🌈", label: "其他", subtitle: nil)
        ], selection: $viewModel.draft.gender)
    }

    private var birthDateStep: some View {
        DatePicker("", selection: Binding(
            get: { viewModel.draft.birthDate ?? Calendar.current.date(byAdding: .year, value: -25, to: .now) ?? .now },
            set: { viewModel.draft.birthDate = $0 }
        ), displayedComponents: .date)
        .datePickerStyle(.wheel)
        .labelsHidden()
        .frame(maxWidth: .infinity)
    }

    private var heightStep: some View {
        numberStep(
            value: Binding(
                get: { viewModel.draft.heightCm ?? 170 },
                set: { viewModel.draft.heightCm = max(100, min(240, $0)) }
            ),
            label: "cm",
            step: 1
        )
    }

    private var currentWeightStep: some View {
        numberStep(
            value: Binding(
                get: { viewModel.draft.currentWeightKg ?? 65 },
                set: { viewModel.draft.currentWeightKg = max(25, min(300, $0)) }
            ),
            label: "kg",
            step: 0.5
        )
    }

    private var targetWeightStep: some View {
        VStack(spacing: 20) {
            numberStep(
                value: Binding(
                    get: { viewModel.draft.targetWeightKg ?? viewModel.draft.currentWeightKg ?? 60 },
                    set: { viewModel.draft.targetWeightKg = max(25, min(300, $0)) }
                ),
                label: "kg",
                step: 0.5
            )

            Button("暂无目标") {
                viewModel.draft.targetWeightKg = nil
                viewModel.advance()
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.secondary)
        }
        .opacity(viewModel.shouldAskTargetWeight ? 1 : 0.45)
        .allowsHitTesting(viewModel.shouldAskTargetWeight)
    }

    private var targetDateStep: some View {
        VStack(spacing: 14) {
            OptionCardGroup(options: viewModel.targetDateOptions, selection: $viewModel.targetDateSelection)
            Button("暂不确定") {
                viewModel.draft.targetDate = nil
                viewModel.advance()
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.secondary)
        }
        .opacity(viewModel.shouldAskTargetDate ? 1 : 0.45)
        .allowsHitTesting(viewModel.shouldAskTargetDate)
    }

    private func numberStep(value: Binding<Double>, label: String, step: Double) -> some View {
        VStack(spacing: 22) {
            HStack(spacing: 18) {
                Button { value.wrappedValue -= step } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 48, height: 48)
                        .background(Color.brandLight)
                        .clipShape(Circle())
                }

                VStack(spacing: 8) {
                    Text(value.wrappedValue.formatted(.number.precision(.fractionLength(step == 1 ? 0 : 1))))
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.brandPrimary)
                    Text(label)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                Button { value.wrappedValue += step } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 48, height: 48)
                        .background(Color.brandLight)
                        .clipShape(Circle())
                }
            }

            TextField("", value: value, format: .number)
                .keyboardType(.decimalPad)
                .font(.title3)
                .multilineTextAlignment(.center)
                .padding()
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}
