// GymNerd · WorkoutLog · 训练记录
import SwiftUI
import SwiftData

struct WorkoutLogView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    var prefilledCard: WorkoutCard?

    @State private var workoutType: WorkoutType = .strength
    @State private var durationText = "60"
    @State private var caloriesText = ""
    @State private var notes = ""
    @State private var exerciseEntries: [ExerciseEntry] = [ExerciseEntry(name: "", sets: 3, reps: "10")]

    init(prefilledCard: WorkoutCard? = nil) {
        self.prefilledCard = prefilledCard
        _workoutType = State(initialValue: prefilledCard?.workoutType ?? .strength)
        _durationText = State(initialValue: String(prefilledCard?.plannedDurationMin ?? 60))
        _caloriesText = State(initialValue: "")
        _notes = State(initialValue: prefilledCard?.notes ?? "")

        let entries = prefilledCard?.exercises.map {
            ExerciseEntry(name: $0.name, sets: max(1, $0.sets), reps: $0.reps)
        } ?? []
        _exerciseEntries = State(initialValue: entries.isEmpty ? [ExerciseEntry(name: "", sets: 3, reps: "10")] : entries)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [Color.brandLight.opacity(0.38), Color.backgroundSecondary, Color.backgroundPrimary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: .spacingLG) {
                    headerSection
                    overviewCard
                    exercisesCard
                    notesCard
                }
                .padding(.horizontal, .spacingLG)
                .padding(.top, .spacingMD)
                .padding(.bottom, 100)
            }
            .scrollDismissesKeyboard(.interactively)

            saveBar
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil,
                        from: nil,
                        for: nil
                    )
                }
                .fontWeight(.semibold)
            }
        }
    }

    private var headerSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(workoutTypeEmoji)
                    .font(.system(size: 44))
                Text("记录训练")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundStyle(Color.textPrimary)
            }
            Spacer()
            Button("取消") { dismiss() }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.textSecondary)
                .padding(.top, 8)
        }
        .padding(.top, 56)
    }

    private var overviewCard: some View {
        GNCard {
            HStack(spacing: .spacingMD) {
                overviewCell(title: "类型") {
                    Picker("", selection: $workoutType) {
                        ForEach(WorkoutType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Divider()

                overviewCell(title: "时长（分钟）") {
                    TextField("60", text: $durationText)
                        .keyboardType(.numberPad)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.textPrimary)
                }

                Divider()

                overviewCell(title: "消耗（kcal）") {
                    TextField("选填", text: $caloriesText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(caloriesText.isEmpty ? Color.textSecondary : Color.textPrimary)
                }
            }
            .frame(height: 80)
        }
    }

    private var exercisesCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Label("动作列表", systemImage: "list.bullet.clipboard")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.textSecondary)

                ForEach(Array(exerciseEntries.indices), id: \.self) { index in
                    exerciseRow(index: index)
                    if index < exerciseEntries.count - 1 {
                        Divider()
                    }
                }

                Button {
                    exerciseEntries.append(ExerciseEntry(name: "", sets: 3, reps: "10"))
                } label: {
                    Label("新增动作", systemImage: "plus.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.brandPrimary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var notesCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Label("备注", systemImage: "square.and.pencil")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.textSecondary)

                TextField("记录今天的状态、重量感受或训练备注", text: $notes, axis: .vertical)
                    .lineLimit(4...8)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.textPrimary)
                    .padding(.spacingMD)
                    .background(Color.backgroundSecondary.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
            }
        }
    }

    private var saveBar: some View {
        HStack(spacing: .spacingMD) {
            Button("取消") { dismiss() }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())

            Button("保存训练") { saveWorkout() }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    LinearGradient(
                        colors: [Color.brandPrimary, Color.brandAccent],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(Capsule())
        }
        .padding(.horizontal, .spacingLG)
        .padding(.bottom, .spacingLG)
        .padding(.top, 12)
        .background(.ultraThinMaterial.opacity(0.9))
    }

    private func overviewCell<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.textSecondary)
            content()
        }
        .frame(maxWidth: .infinity)
    }

    private func exerciseRow(index: Int) -> some View {
        HStack(spacing: .spacingMD) {
            TextField("动作名称", text: $exerciseEntries[index].name)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                Button {
                    if exerciseEntries[index].sets > 1 {
                        exerciseEntries[index].sets -= 1
                    }
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color.brandPrimary)
                }

                Text("\(exerciseEntries[index].sets)组")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                    .frame(width: 38)

                Button {
                    exerciseEntries[index].sets += 1
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color.brandPrimary)
                }
            }
            .buttonStyle(.plain)

            TextField("次数", text: $exerciseEntries[index].reps)
                .font(.system(size: 15, weight: .semibold))
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Color.textPrimary)
                .frame(width: 54)
        }
        .buttonStyle(.plain)
    }

    private func saveWorkout() {
        let exercises = exerciseEntries
            .filter { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
            .map { entry in
                ExerciseRecord(
                    name: entry.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    sets: Array(
                        repeating: SetRecord(
                            reps: parseReps(entry.reps),
                            weightKg: nil,
                            durationSec: parseDuration(entry.reps),
                            distanceKm: nil
                        ),
                        count: max(1, entry.sets)
                    )
                )
            }

        let workout = WorkoutLog(
            date: .now,
            workoutType: workoutType,
            durationMin: Int(durationText) ?? 0,
            exercises: exercises,
            notes: notes,
            source: .manual,
            caloriesBurned: Double(caloriesText)
        )
        modelContext.insert(workout)

        if let card = prefilledCard {
            card.isCompleted = true
        }

        try? modelContext.save()
        Task {
            try? await HealthKitService().writeWorkoutSession(
                workoutType: workout.workoutType,
                durationMin: workout.durationMin,
                caloriesBurned: workout.caloriesBurned,
                date: workout.date
            )
        }
        dismiss()
    }

    private func parseReps(_ value: String) -> Int? {
        if let direct = Int(value) {
            return direct
        }
        let digits = value.split(whereSeparator: { $0.isNumber == false })
        return Int(digits.first ?? "")
    }

    private func parseDuration(_ value: String) -> Int? {
        guard value.contains("秒") else { return nil }
        let digits = value.split(whereSeparator: { $0.isNumber == false })
        return Int(digits.first ?? "")
    }

    private var workoutTypeEmoji: String {
        switch workoutType {
        case .strength:
            "🏋️"
        case .cardio:
            "🏃"
        case .flexibility:
            "🧘"
        case .sport:
            "⚽"
        case .rest:
            "🛌"
        }
    }
}

private struct ExerciseEntry: Equatable {
    var name: String
    var sets: Int
    var reps: String
}
