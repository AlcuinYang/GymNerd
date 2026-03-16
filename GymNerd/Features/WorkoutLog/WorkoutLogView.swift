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
    @State private var exerciseLines: [String] = ["深蹲|4|8-10", "卧推|4|8-10", "划船|3|10-12"]

    init(prefilledCard: WorkoutCard? = nil) {
        self.prefilledCard = prefilledCard
        _workoutType = State(initialValue: prefilledCard?.workoutType ?? .strength)
        _durationText = State(initialValue: String(prefilledCard?.plannedDurationMin ?? 60))
        _caloriesText = State(initialValue: "")
        _notes = State(initialValue: prefilledCard?.notes ?? "")
        let lines = prefilledCard?.exercises.map { "\($0.name)|\($0.sets)|\($0.reps)" }
        _exerciseLines = State(initialValue: lines?.isEmpty == false ? lines! : [""])
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("训练概况") {
                    Picker("类型", selection: $workoutType) {
                        ForEach(WorkoutType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    TextField("时长（分钟）", text: $durationText)
                        .keyboardType(.numberPad)
                    TextField("消耗热量（可选）", text: $caloriesText)
                        .keyboardType(.decimalPad)
                    TextField("备注", text: $notes, axis: .vertical)
                }

                Section("动作列表") {
                    ForEach(Array(exerciseLines.enumerated()), id: \.offset) { index, line in
                        TextField("动作|组数|次数", text: Binding(
                            get: { line },
                            set: { exerciseLines[index] = $0 }
                        ))
                    }
                    Button("新增动作") {
                        exerciseLines.append("")
                    }
                }
            }
            .navigationTitle("记录训练")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") { saveWorkout() }
                }
            }
        }
    }

    private func saveWorkout() {
        let exercises = exerciseLines.compactMap(parseExercise)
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

    private func parseExercise(_ line: String) -> ExerciseRecord? {
        let parts = line.split(separator: "|").map(String.init)
        guard parts.isEmpty == false else { return nil }
        return ExerciseRecord(
            name: parts[safe: 0] ?? "动作",
            sets: Array(
                repeating: SetRecord(
                    reps: parseReps(parts[safe: 2] ?? "10"),
                    weightKg: nil,
                    durationSec: nil,
                    distanceKm: nil
                ),
                count: max(1, Int(parts[safe: 1] ?? "") ?? 3)
            )
        )
    }

    private func parseReps(_ value: String) -> Int? {
        if let direct = Int(value) {
            return direct
        }
        let digits = value.split(whereSeparator: { $0.isNumber == false })
        return Int(digits.first ?? "")
    }
}
