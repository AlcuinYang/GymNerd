// GymNerd · Plan · 训练卡片
import SwiftUI
import SwiftData

struct WorkoutCardView: View {
    @Environment(\.modelContext) private var modelContext
    let card: WorkoutCard
    var editingEnabled = false
    var onDelete: (() -> Void)? = nil
    @State private var showingWorkoutLog = false
    @State private var isExpanded = false
    @State private var isInlineEditing = false
    @State private var showingAlternatives = false
    @State private var showingDeleteAlert = false
    @State private var showingTemporaryReplace = false
    @State private var showingRMInfo = false
    @State private var tempWorkoutName = ""
    @State private var tempWorkoutDuration = "45"
    @State private var checkedExercises: Set<Int> = []

    var body: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                HStack(alignment: .top, spacing: .spacingMD) {
                    if editingEnabled {
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(Color.textSecondary)
                            .padding(.top, 4)
                    }

                    VStack(alignment: .leading, spacing: .spacingSM) {
                        HStack(spacing: .spacingSM) {
                            workoutTypeBadge
                            if card.isCompleted {
                                GNChip(title: "已完成", tint: Color.positive.opacity(0.12), foreground: Color.positive)
                            }
                        }
                        Text(card.isRestDay ? "休息日" : card.sessionTitle)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(card.isRestDay ? Color.textSecondary : Color.textPrimary)
                        Text(card.isRestDay ? "休息日 · 注意恢复" : "预计 \(card.plannedDurationMin) 分钟")
                            .foregroundStyle(Color.textSecondary)
                    }
                    Spacer()
                    if card.isRestDay == false {
                        Menu {
                            Button("内联编辑") {
                                isInlineEditing.toggle()
                            }
                            if onDelete != nil {
                                Button("删除", role: .destructive) {
                                    showingDeleteAlert = true
                                }
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Color.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        card.isCompleted.toggle()
                        try? modelContext.save()
                    } label: {
                        Image(systemName: card.isCompleted ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(card.isCompleted ? Color.positive : Color.textSecondary)
                            .font(.system(size: 22))
                    }
                    .buttonStyle(.plain)
                }

                if card.isRestDay {
                    GNChip(title: "恢复优先", tint: Color.backgroundSecondary, foreground: Color.textSecondary)
                    if card.notes.isEmpty == false {
                        Text(card.notes)
                            .foregroundStyle(Color.textSecondary)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        // Progress indicator
                        if card.exercises.isEmpty == false && isInlineEditing == false {
                            HStack(spacing: .spacingSM) {
                                let total = card.exercises.count
                                let done = checkedExercises.count
                                Text("\(done) / \(total) 完成")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(done == total ? Color.positive : Color.textSecondary)
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.backgroundSecondary).frame(height: 4)
                                        Capsule()
                                            .fill(Color.positive)
                                            .frame(width: total > 0 ? geo.size.width * CGFloat(done) / CGFloat(total) : 0, height: 4)
                                            .animation(.spring(response: 0.4), value: done)
                                    }
                                }
                                .frame(height: 4)

                                Button {
                                    showingRMInfo = true
                                } label: {
                                    Image(systemName: "info.circle")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(Color.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .popover(isPresented: $showingRMInfo, arrowEdge: .top) {
                                    RMInfoPopover()
                                        .presentationCompactAdaptation(.popover)
                                }
                            }
                            .padding(.bottom, 4)
                        }

                        let visibleExercises = card.exercises.prefix(isExpanded ? card.exercises.count : card.exercises.count)
                        ForEach(Array(visibleExercises.enumerated()), id: \.offset) { index, exercise in
                            if isInlineEditing {
                                HStack(spacing: .spacingSM) {
                                    TextField("动作", text: Binding(
                                        get: { card.exercises[index].name },
                                        set: {
                                            card.exercises[index].name = $0
                                            try? modelContext.save()
                                        }
                                    ))
                                    .gnInsetField()
                                    TextField("组数", value: Binding(
                                        get: { card.exercises[index].sets },
                                        set: {
                                            card.exercises[index].sets = $0
                                            try? modelContext.save()
                                        }
                                    ), format: .number)
                                    .gnInsetField()
                                    .frame(width: 68)
                                    TextField("次数", text: Binding(
                                        get: { card.exercises[index].reps },
                                        set: {
                                            card.exercises[index].reps = $0
                                            try? modelContext.save()
                                        }
                                    ))
                                    .gnInsetField()
                                    .frame(width: 76)
                                }
                            } else {
                                let isDone = checkedExercises.contains(index)
                                Button {
                                    toggleExercise(index)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 18))
                                            .foregroundStyle(isDone ? Color.positive : Color.textSecondary)
                                        Text("\(exercise.name)  \(exercise.sets)组 × \(exercise.reps)")
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(isDone ? Color.textSecondary : Color.textPrimary)
                                            .strikethrough(isDone, color: Color.textSecondary)
                                        Spacer()
                                    }
                                    .contentShape(Rectangle())
                                    .padding(.vertical, 3)
                                }
                                .buttonStyle(.plain)
                                .animation(.spring(response: 0.25), value: isDone)
                            }
                        }
                    }

                    if card.tags.isEmpty == false {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: .spacingSM) {
                            ForEach(card.tags, id: \.self) { tag in
                                GNChip(title: tag)
                            }
                        }
                        }
                    }

                    HStack {
                        Button("临时替换") {
                            tempWorkoutName = ""
                            tempWorkoutDuration = "\(card.plannedDurationMin)"
                            showingTemporaryReplace = true
                        }
                        .workoutActionStyle()

                        Button("换一个 ↻") {
                            showingAlternatives = true
                        }
                        .workoutActionStyle()
                        .disabled(card.alternatives.isEmpty)

                        Spacer()

                        Button {
                            showingWorkoutLog = true
                        } label: {
                            Text("开始训练")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, .spacingLG)
                                .padding(.vertical, .spacingMD)
                                .background(Color.brandPrimary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onLongPressGesture {
            guard card.isRestDay == false else { return }
            AppTheme.hapticRigid()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                isInlineEditing.toggle()
            }
        }
        .sheet(isPresented: $showingWorkoutLog) {
            WorkoutLogView(prefilledCard: card)
        }
        .sheet(isPresented: $showingAlternatives) {
            CardAlternativesSheet(
                alternatives: card.alternatives,
                onRegenerate: regenerateAlternatives,
                onSelect: { alternative in
                    card.sessionTitle = alternative.title
                    card.notes = alternative.reason
                    if let exercises = alternative.exercises {
                        card.exercises = exercises
                    }
                    try? modelContext.save()
                }
            )
        }
        .alert("删除这张训练卡？", isPresented: $showingDeleteAlert) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                onDelete?()
            }
        }
        .alert("临时替换训练", isPresented: $showingTemporaryReplace) {
            TextField("实际完成内容", text: $tempWorkoutName)
            TextField("时长（分钟）", text: $tempWorkoutDuration)
            Button("取消", role: .cancel) {}
            Button("写入记录") {
                let log = WorkoutLog(
                    date: .now,
                    workoutType: card.workoutType,
                    durationMin: Int(tempWorkoutDuration) ?? card.plannedDurationMin,
                    exercises: [ExerciseRecord(name: tempWorkoutName.isEmpty ? "临时替换训练" : tempWorkoutName, sets: [])],
                    notes: "来自计划临时替换：\(card.sessionTitle)",
                    source: .manual
                )
                modelContext.insert(log)
                card.isCompleted = true
                try? modelContext.save()
            }
        } message: {
            Text("这会写入 WorkoutLog，但不会改动原始 WorkoutCard。")
        }
        .swipeActions(edge: .trailing) {
            if onDelete != nil {
                Button(role: .destructive) {
                    showingDeleteAlert = true
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        }
    }

    private func toggleExercise(_ index: Int) {
        withAnimation(.spring(response: 0.25)) {
            if checkedExercises.contains(index) {
                checkedExercises.remove(index)
                if card.isCompleted {
                    card.isCompleted = false
                    try? modelContext.save()
                }
            } else {
                checkedExercises.insert(index)
                if checkedExercises.count == card.exercises.count {
                    // Small delay so the last checkmark animation plays first
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        withAnimation(.spring(response: 0.4)) {
                            card.isCompleted = true
                            try? modelContext.save()
                        }
                    }
                }
            }
        }
    }

    private var workoutTypeBadge: some View {
        ZStack {
            Circle()
                .fill(card.isRestDay ? Color.backgroundSecondary : Color.brandLight)
            Image(systemName: card.isRestDay ? "figure.walk.motion" : "dumbbell.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(card.isRestDay ? Color.textSecondary : Color.brandPrimary)
        }
        .frame(width: 28, height: 28)
    }

    private func regenerateAlternatives() {
        let duration = max(card.plannedDurationMin, 30)
        card.alternatives = [
            CardAlternative(title: "器械循环训练", reason: "降低动作学习成本，更容易按时完成", targetCalories: nil, exercises: [
                ExerciseTemplate(name: "腿举", sets: 4, reps: "10"),
                ExerciseTemplate(name: "坐姿推胸", sets: 4, reps: "10"),
                ExerciseTemplate(name: "高位下拉", sets: 3, reps: "12")
            ]),
            CardAlternative(title: "哑铃快节奏版本", reason: "适合时间紧张，压缩到 \(duration - 10) 分钟", targetCalories: nil, exercises: [
                ExerciseTemplate(name: "哑铃深蹲", sets: 4, reps: "10"),
                ExerciseTemplate(name: "哑铃卧推", sets: 4, reps: "10"),
                ExerciseTemplate(name: "单臂划船", sets: 3, reps: "12")
            ]),
            CardAlternative(title: "徒手替代版", reason: "没有器械时也能完成当天训练刺激", targetCalories: nil, exercises: [
                ExerciseTemplate(name: "俯卧撑", sets: 4, reps: "12"),
                ExerciseTemplate(name: "弓步蹲", sets: 4, reps: "12"),
                ExerciseTemplate(name: "平板支撑", sets: 3, reps: "45秒")
            ])
        ]
        try? modelContext.save()
    }
}

private struct RMInfoPopover: View {
    private let rows: [(range: String, label: String, tip: String)] = [
        ("1–3 RM",  "最大力量",   "用接近极限的重量，每组只能做 1-3 次"),
        ("4–6 RM",  "力量 + 增肌", "大重量训练，力量与肌肉双重发展"),
        ("6–12 RM", "增肌黄金区", "大多数人增肌效果最佳的次数区间"),
        ("12–20 RM","肌耐力",     "较轻重量，组数多，提升耐力与线条感")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.brandPrimary)
                    Text("什么是 RM？")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.textPrimary)
                }

                Text("RM（Repetition Maximum）= 最大重复次数。\n\"10 RM\" 意思是：你用某个重量刚好能做 10 次就到极限了。")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.textSecondary)
                    .lineSpacing(3)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()

            VStack(spacing: 0) {
                ForEach(rows, id: \.range) { row in
                    HStack(spacing: 10) {
                        Text(row.range)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.brandPrimary)
                            .frame(width: 64, alignment: .leading)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.label)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.textPrimary)
                            Text(row.tip)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    if row.range != rows.last?.range {
                        Divider().padding(.leading, 16)
                    }
                }
            }

            Text("计划中标注的次数即为目标 RM 区间，选择让该区间最后几下有挑战性的重量。")
                .font(.system(size: 12))
                .foregroundStyle(Color.textSecondary)
                .lineSpacing(2)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
        }
        .frame(width: 280)
        .background(Color.backgroundPrimary)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private extension View {
    func workoutActionStyle() -> some View {
        self
            .foregroundStyle(Color.brandPrimary)
            .padding(.horizontal, .spacingMD)
            .padding(.vertical, .spacingSM)
            .background(Color.brandLight)
            .clipShape(Capsule())
    }
}
