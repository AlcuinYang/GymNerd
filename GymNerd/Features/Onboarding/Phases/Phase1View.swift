import SwiftUI

struct Phase1View: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @FocusState private var isNicknameFocused: Bool

    var body: some View {
        PhasePager(
            title: viewModel.phase1Title,
            content: {
                TabView(selection: $viewModel.currentSubStep) {
                    nicknameStep.tag(0)
                    genderStep.tag(1)
                    birthDateStep.tag(2)
                    heightStep.tag(3)
                    currentWeightStep.tag(4)
                    goalStep.tag(5)
                    targetWeightStep.tag(6)
                    targetDateStep.tag(7)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            },
            backAction: viewModel.goBack,
            forwardAction: viewModel.advance,
            canContinue: viewModel.canContinueCurrentStep
        )
    }

    private var nicknameStep: some View {
        VStack(spacing: 0) {
            TextField("小明、Alex…", text: Binding(
                get: { viewModel.draft.nickname ?? "" },
                set: { viewModel.draft.nickname = $0.isEmpty ? nil : $0 }
            ))
            .font(.system(size: 32, weight: .semibold, design: .rounded))
            .multilineTextAlignment(.center)
            .textInputAutocapitalization(.words)
            .submitLabel(.next)
            .onSubmit {
                if viewModel.canContinueCurrentStep { viewModel.advance() }
            }
            .focused($isNicknameFocused)
            .padding(.horizontal, 8)
            .padding(.bottom, 12)

            Rectangle()
                .fill(Color.brandPrimary.opacity(0.5))
                .frame(height: 1.5)
                .padding(.horizontal, 24)
        }
        .onAppear { isNicknameFocused = true }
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
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.textSecondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Color.backgroundPrimary.opacity(0.96))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.84), lineWidth: 1)
            )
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
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.textSecondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Color.backgroundPrimary.opacity(0.96))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.84), lineWidth: 1)
            )
        }
        .opacity(viewModel.shouldAskTargetDate ? 1 : 0.45)
        .allowsHitTesting(viewModel.shouldAskTargetDate)
    }

    private func numberStep(value: Binding<Double>, label: String, step: Double) -> some View {
        VStack(spacing: 18) {
            Text(label)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.textSecondary)

            HStack(spacing: 18) {
                pickerColumn(
                    values: wholeValues(for: label, current: value.wrappedValue),
                    selected: Binding(
                        get: { Int(value.wrappedValue.rounded(.down)) },
                        set: { newValue in
                            let decimal = step == 1 ? 0.0 : value.wrappedValue.truncatingRemainder(dividingBy: 1)
                            value.wrappedValue = Double(newValue) + decimal
                        }
                    ),
                    suffix: step == 1 ? label : nil
                )

                if step != 1 {
                    pickerColumn(
                        values: [0, 5],
                        selected: Binding(
                            get: { value.wrappedValue.truncatingRemainder(dividingBy: 1) >= 0.5 ? 5 : 0 },
                            set: { decimal in
                                let whole = floor(value.wrappedValue)
                                value.wrappedValue = whole + (decimal == 5 ? 0.5 : 0)
                            }
                        ),
                        suffix: nil,
                        formatter: { $0 == 0 ? ".0" : ".5" }
                    )
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color.backgroundPrimary.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
            )
            .shadow(color: Color.brandPrimary.opacity(0.08), radius: 18, x: 0, y: 6)

            Text(value.wrappedValue.formatted(.number.precision(.fractionLength(step == 1 ? 0 : 1))) + " " + label)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(Color.brandPrimary)
        }
    }

    private func wholeValues(for label: String, current: Double) -> [Int] {
        if label == "cm" {
            return Array(100...220)
        }
        let lower = max(25, Int(current.rounded(.down)) - 35)
        let upper = min(160, Int(current.rounded(.down)) + 35)
        return Array(lower...upper)
    }

    private func pickerColumn(
        values: [Int],
        selected: Binding<Int>,
        suffix: String?,
        formatter: @escaping (Int) -> String = { "\($0)" }
    ) -> some View {
        Picker("", selection: selected) {
            ForEach(values, id: \.self) { item in
                Text(formatter(item))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .tag(item)
            }
        }
        .pickerStyle(.wheel)
        .frame(maxWidth: .infinity)
        .frame(height: 180)
        .overlay(alignment: .bottom) {
            if let suffix {
                Text(suffix)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.textSecondary)
                    .padding(.bottom, 8)
            }
        }
        .clipped()
    }
}
