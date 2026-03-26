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
                    trainingDaysStep.tag(3)
                    injuryStep.tag(4)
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

    private var trainingLevelStep: some View {
        OptionCardGroup(options: [
            .init(value: TrainingLevel.beginner, emoji: "🌱", label: "健身小白", subtitle: nil),
            .init(value: TrainingLevel.intermediate, emoji: "🌿", label: "断续训练", subtitle: nil),
            .init(value: TrainingLevel.advanced, emoji: "🏆", label: "坚持 1 年+", subtitle: nil)
        ], selection: $viewModel.draft.trainingExperience)
    }

    private var equipmentStep: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                OptionCardGroup(options: [
                    .init(value: TrainingVenue.commercial, emoji: "🏢", label: "商业健身房", subtitle: "随便用什么器械"),
                    .init(value: TrainingVenue.homeGym, emoji: "🏠", label: "居家有器材", subtitle: "哑铃弹力带等"),
                    .init(value: TrainingVenue.bodyweight, emoji: "🙌", label: "徒手 / 户外", subtitle: "不需要任何器械")
                ], selection: trainingVenueBinding)

                if viewModel.draft.trainingVenue == .homeGym {
                    OptionCardGroup(options: [
                        .init(value: Equipment.dumbbells, emoji: "🏋️", label: "哑铃", subtitle: nil),
                        .init(value: Equipment.resistanceBand, emoji: "🪢", label: "弹力带", subtitle: nil),
                        .init(value: Equipment.kettlebell, emoji: "⚫", label: "壶铃", subtitle: nil),
                        .init(value: Equipment.barbell, emoji: "🏗", label: "杠铃 + 架", subtitle: nil),
                        .init(value: Equipment.pullupBar, emoji: "🧗", label: "单杠", subtitle: nil),
                        .init(value: Equipment.treadmill, emoji: "🏃", label: "跑步机", subtitle: nil),
                        .init(value: Equipment.machine, emoji: "🧰", label: "其他固定器械", subtitle: nil)
                    ], selections: $viewModel.selectedEquipment)
                }
            }
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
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

    private var trainingDaysStep: some View {
        VStack(spacing: 20) {
            let targetCount = viewModel.draft.trainingDaysPerWeek ?? 3
            let selectedCount = viewModel.draft.preferredTrainingDays.count

            Text("已选 \(selectedCount) 天 / 目标 \(targetCount) 天")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(selectedCount == targetCount ? Color.brandPrimary : Color.textSecondary)
                .animation(.easeOut(duration: 0.2), value: selectedCount)

            let days: [(Weekday, String)] = [
                (.monday, "周一"), (.tuesday, "周二"), (.wednesday, "周三"),
                (.thursday, "周四"), (.friday, "周五"), (.saturday, "周六"), (.sunday, "周日")
            ]

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(days, id: \.0) { weekday, label in
                    let isSelected = viewModel.draft.preferredTrainingDays.contains(weekday)
                    Button {
                        AppTheme.hapticMedium()
                        if isSelected {
                            viewModel.draft.preferredTrainingDays.removeAll { $0 == weekday }
                        } else {
                            viewModel.draft.preferredTrainingDays.append(weekday)
                        }
                    } label: {
                        Text(label)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(isSelected ? .white : Color.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(isSelected ? Color.brandPrimary : Color.backgroundPrimary.opacity(0.96))
                            .clipShape(RoundedRectangle(cornerRadius: .radiusXL, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: .radiusXL, style: .continuous)
                                    .strokeBorder(isSelected ? Color.brandPrimary : Color.white.opacity(0.84), lineWidth: 1)
                            )
                            .shadow(color: isSelected ? Color.brandPrimary.opacity(0.22) : .clear, radius: 8, x: 0, y: 3)
                    }
                    .buttonStyle(.plain)
                    .animation(.spring(duration: 0.22), value: isSelected)
                }
            }
        }
    }

    private var injuryStep: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("伤病或限制")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.textSecondary)

                    TextEditor(text: $viewModel.draft.injuriesOrLimitations.bound)
                        .scrollContentBackground(.hidden)
                        .frame(height: 180)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.textPrimary)
                        .onboardingInputShell()
                }

                Button("没有") {
                    viewModel.draft.injuriesOrLimitations = nil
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
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var trainingVenueBinding: Binding<TrainingVenue?> {
        Binding(
            get: { viewModel.draft.trainingVenue },
            set: { newValue in
                let venue = newValue ?? .commercial
                viewModel.draft.trainingVenue = venue
                switch venue {
                case .commercial, .bodyweight:
                    viewModel.draft.availableEquipment = []
                case .homeGym:
                    break
                }
            }
        )
    }

    private func stepperRow(title: String, value: Binding<Int>, range: ClosedRange<Int>? = nil, values: [Int]? = nil, suffix: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(Color.brandPrimary)

            HStack {
                Button { adjust(value, delta: -1, range: range, values: values) } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.brandPrimary)
                        .frame(width: 44, height: 44)
                        .background(Color.brandLight.opacity(0.95))
                        .clipShape(Circle())
                }

                Spacer()

                Text("\(value.wrappedValue)\(suffix)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)

                Spacer()

                Button { adjust(value, delta: 1, range: range, values: values) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.brandPrimary)
                        .frame(width: 44, height: 44)
                        .background(Color.brandLight.opacity(0.95))
                        .clipShape(Circle())
                }
            }
        }
        .padding(22)
        .background(Color.backgroundPrimary.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.84), lineWidth: 1)
        )
        .shadow(color: Color.brandPrimary.opacity(0.07), radius: 16, x: 0, y: 6)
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
