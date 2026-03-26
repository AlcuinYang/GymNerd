// GymNerd · Plan · 周计划视图
import SwiftUI
import SwiftData

struct PlanView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Plan.generatedAt, order: .reverse) private var plans: [Plan]
    @Query(sort: \MealLog.date, order: .reverse) private var mealLogs: [MealLog]
    @Query(sort: \BodyMetric.date, order: .reverse) private var bodyMetrics: [BodyMetric]
    @Query private var profiles: [UserProfile]
    @Environment(\.editMode) private var editMode
    @State private var selectedWeekday = Weekday(date: .now)
    @State private var showingGeneratorHint = false
    @State private var isBootstrapping = true

    var body: some View {
        NavigationStack {
            Group {
                if isBootstrapping {
                    planSkeleton
                } else if let plan = activePlan {
                    List {
                        Section {
                            heroHeader(plan)
                            if let profile = activeProfile {
                                CalorieBudgetBannerView(
                                    profile: profile,
                                    todayCaloriesConsumed: todayCaloriesConsumed,
                                    todayCaloriesBurned: todayCaloriesBurned,
                                    todayProteinConsumed: todayProteinConsumed,
                                    todayCarbsConsumed: todayCarbsConsumed,
                                    todayFatConsumed: todayFatConsumed,
                                    currentWeightKg: latestWeightKg
                                )
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                            }
                            weekdaySelector
                                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                                .listRowBackground(Color.clear)
                        }

                        let items = dayItems(plan)
                        if items.isEmpty {
                            GNCard {
                                Text("当天还没有计划内容")
                                    .foregroundStyle(Color.textSecondary)
                            }
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                        } else {
                            ForEach(items) { item in
                                switch item {
                                case .meal(let card):
                                    MealCardView(
                                        card: card,
                                        editingEnabled: editMode?.wrappedValue.isEditing == true,
                                        onDelete: { deleteMealCard(card) }
                                    )
                                    .listRowSeparator(.hidden)
                                    .listRowBackground(Color.clear)
                                case .workout(let card):
                                    WorkoutCardView(
                                        card: card,
                                        editingEnabled: editMode?.wrappedValue.isEditing == true,
                                        onDelete: { deleteWorkoutCard(card) }
                                    )
                                    .listRowSeparator(.hidden)
                                    .listRowBackground(Color.clear)
                                }
                            }
                            .onMove(perform: moveItems)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                } else {
                    ScrollView {
                        GNEmptyState(
                            icon: "calendar.badge.plus",
                            title: "还没有计划，让 AI 帮你生成一个",
                            message: "先创建一份周计划，饮食卡片和训练安排会按天出现在这里。",
                            ctaTitle: "创建示例计划",
                            ctaAction: createPreviewPlan
                        )
                        .padding(.horizontal, .spacingLG)
                        .padding(.top, .spacing3XL)
                    }
                }
            }
            .toolbar(.hidden, for: .tabBar)
            .background(Color.backgroundSecondary.ignoresSafeArea())
            .navigationTitle("计划")
            .toolbarTitleDisplayMode(.inline)
            .task {
                guard isBootstrapping else { return }
                try? await Task.sleep(for: .milliseconds(220))
                isBootstrapping = false
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if activePlan != nil {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("生成新计划") {
                        showingGeneratorHint = true
                        if activePlan == nil {
                            createPreviewPlan()
                        }
                    }
                }
            }
            .alert("计划生成", isPresented: $showingGeneratorHint) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text("当前仓库还没有完整的计划生成 Agent，这里先提供可用的计划视图和示例计划入口。")
            }
        }
    }

    private var planSkeleton: some View {
        ScrollView {
            VStack(spacing: .spacingLG) {
                GNSkeleton(height: 152, cornerRadius: .radiusLG)
                GNSkeleton(height: 88, cornerRadius: .radiusLG)
                GNSkeleton(height: 156, cornerRadius: .radiusLG)
                GNSkeleton(height: 156, cornerRadius: .radiusLG)
            }
            .padding(.horizontal, .spacingLG)
            .padding(.vertical, .spacingLG)
            .redacted(reason: .placeholder)
        }
    }

    private func heroHeader(_ plan: Plan) -> some View {
        VStack(alignment: .leading, spacing: .spacingMD) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: .spacingXS) {
                    HStack(spacing: .spacingSM) {
                        GNChip(title: "本周计划", tint: Color.white.opacity(0.18), foreground: .white)
                        if selectedWeekday == Weekday(date: .now) {
                            GNChip(title: "今天", tint: Color.white.opacity(0.12), foreground: .white)
                        }
                    }
                    Text(plan.title)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(weekRangeText)
                        .foregroundStyle(Color.white.opacity(0.76))
                }
                Spacer()
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.86))
            }

            HStack(spacing: .spacingSM) {
                planStat(title: "当天餐卡", value: "\(selectedMealCount)")
                planStat(title: "当天训练", value: "\(selectedWorkoutCount)")
                planStat(title: "状态", value: selectedWorkoutCount == 0 ? "恢复" : "已安排")
            }
        }
        .padding(.spacingLG)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: .radiusMD, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.brandPrimary, Color.brandAccent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .shadow(color: Color.brandPrimary.opacity(0.25), radius: 16, x: 0, y: 8)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    private func planStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.68))
            Text(value)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, .spacingMD)
        .padding(.vertical, .spacingSM)
        .background(Color.white.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: .radiusMD, style: .continuous))
    }

    private var weekdaySelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: .spacingSM) {
                ForEach(Weekday.allCases, id: \.self) { weekday in
                    Button {
                        AppTheme.hapticMedium()
                        selectedWeekday = weekday
                    } label: {
                        VStack(spacing: .spacingXS) {
                            Text(weekday.shortLabel)
                                .font(.system(size: 13, weight: .medium))
                            Text(weekday.chineseLabel)
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundStyle(selectedWeekday == weekday ? .white : Color.textPrimary)
                        .frame(width: 68, height: 62)
                        .background(selectedWeekday == weekday ? Color.brandPrimary : Color.backgroundPrimary.opacity(0.92))
                        .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: .radiusLG, style: .continuous)
                                .strokeBorder(selectedWeekday == weekday ? Color.white.opacity(0.12) : Color.white.opacity(0.65), lineWidth: 1)
                        )
                        .overlay(alignment: .topTrailing) {
                            if weekday == Weekday(date: .now) {
                                Text("今")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(selectedWeekday == weekday ? Color.brandPrimary : .white)
                                    .padding(6)
                                    .background(selectedWeekday == weekday ? .white : Color.brandPrimary)
                                    .clipShape(Circle())
                                    .offset(x: 4, y: -4)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, .spacingSM)
        }
    }

    private var activePlan: Plan? {
        plans.first(where: \.isActive)
    }

    private var activeProfile: UserProfile? {
        profiles.first
    }

    private var latestWeightKg: Double? {
        bodyMetrics.first(where: { ($0.weightKg ?? 0) > 0 })?.weightKg
    }

    private var todayMealLogs: [MealLog] {
        let start = Calendar.current.startOfDay(for: .now)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? .now
        return mealLogs.filter { $0.date >= start && $0.date < end }
    }

    private var todayCaloriesConsumed: Double {
        todayMealLogs.reduce(0) { $0 + ($1.totalCalories ?? 0) }
    }

    private var todayProteinConsumed: Double {
        todayMealLogs.reduce(0) { $0 + ($1.proteinG ?? 0) }
    }

    private var todayCarbsConsumed: Double {
        todayMealLogs.reduce(0) { $0 + ($1.carbsG ?? 0) }
    }

    private var todayFatConsumed: Double {
        todayMealLogs.reduce(0) { $0 + ($1.fatG ?? 0) }
    }

    private var todayCaloriesBurned: Double {
        guard let profile = activeProfile else { return 0 }
        return CalorieBudget.calculate(from: profile, currentWeightKg: latestWeightKg).tdee
    }

    private var weekRangeText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd"
        let start = Calendar.current.startOfWeek(for: .now) ?? .now
        let end = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? .now
        return "\(formatter.string(from: start)) - \(formatter.string(from: end))"
    }

    private func dayItems(_ plan: Plan) -> [PlanDayItem] {
        let meals = plan.mealCards.filter { $0.weekday == selectedWeekday }.map(PlanDayItem.meal)
        let workouts = plan.workoutCards.filter { $0.weekday == selectedWeekday }.map(PlanDayItem.workout)
        return (meals + workouts).sorted {
            if $0.isCompleted != $1.isCompleted { return !$0.isCompleted }
            return $0.sortOrder < $1.sortOrder
        }
    }

    private var selectedMealCount: Int {
        activePlan?.mealCards.filter { $0.weekday == selectedWeekday }.count ?? 0
    }

    private var selectedWorkoutCount: Int {
        activePlan?.workoutCards.filter { $0.weekday == selectedWeekday && $0.isRestDay == false }.count ?? 0
    }

    private func moveItems(from source: IndexSet, to destination: Int) {
        guard let plan = activePlan else { return }
        var items = dayItems(plan)
        items.move(fromOffsets: source, toOffset: destination)
        for (index, item) in items.enumerated() {
            item.sortOrder = index
        }
        try? modelContext.save()
    }

    private func deleteMealCard(_ card: MealCard) {
        modelContext.delete(card)
        resequenceSortOrders()
    }

    private func deleteWorkoutCard(_ card: WorkoutCard) {
        modelContext.delete(card)
        resequenceSortOrders()
    }

    private func resequenceSortOrders() {
        guard let plan = activePlan else { return }
        let items = dayItems(plan)
        for (index, item) in items.enumerated() {
            item.sortOrder = index
        }
        try? modelContext.save()
    }

    private func createPreviewPlan() {
        let planId = UUID()
        let mealCards = Weekday.allCases.enumerated().flatMap { index, weekday in
            [
                MealCard(
                    planId: planId,
                    weekday: weekday,
                    mealType: .breakfast,
                    title: "高蛋白早餐",
                    mealDescription: "燕麦 + 鸡蛋 + 希腊酸奶",
                    targetCalories: 420,
                    targetProteinG: 28,
                    targetCarbsG: 42,
                    targetFatG: 12,
                    tags: ["快手", "高蛋白"],
                    alternatives: [
                        CardAlternative(title: "全麦三明治", reason: "更适合通勤日", targetCalories: 410, exercises: nil)
                    ],
                    sortOrder: index * 10
                ),
                MealCard(
                    planId: planId,
                    weekday: weekday,
                    mealType: .lunch,
                    title: "鸡胸肉能量碗",
                    mealDescription: "鸡胸肉 + 藜麦 + 西兰花",
                    targetCalories: 560,
                    targetProteinG: 42,
                    targetCarbsG: 55,
                    targetFatG: 14,
                    tags: ["外卖友好", "控脂"],
                    alternatives: [
                        CardAlternative(title: "牛肉糙米饭", reason: "训练日补充碳水更充分", targetCalories: 610, exercises: nil)
                    ],
                    sortOrder: index * 10 + 1
                ),
                MealCard(
                    planId: planId,
                    weekday: weekday,
                    mealType: .dinner,
                    title: "三文鱼晚餐",
                    mealDescription: "三文鱼 + 土豆泥 + 芦笋",
                    targetCalories: 620,
                    targetProteinG: 40,
                    targetCarbsG: 46,
                    targetFatG: 24,
                    tags: ["恢复", "高蛋白"],
                    alternatives: [
                        CardAlternative(title: "虾仁炒饭", reason: "准备时间更短", targetCalories: 590, exercises: nil)
                    ],
                    sortOrder: index * 10 + 2
                )
            ]
        }

        let workoutCards = Weekday.allCases.enumerated().map { index, weekday in
            if weekday == .wednesday || weekday == .sunday {
                return WorkoutCard(
                    planId: planId,
                    weekday: weekday,
                    sessionTitle: "主动恢复",
                    workoutType: .rest,
                    isRestDay: true,
                    plannedDurationMin: 20,
                    exercises: [],
                    notes: "拉伸、散步、补水",
                    tags: ["恢复"],
                    sortOrder: index * 10 + 3
                )
            }
            return WorkoutCard(
                planId: planId,
                weekday: weekday,
                sessionTitle: index % 2 == 0 ? "上肢力量 A" : "下肢力量 B",
                workoutType: .strength,
                isRestDay: false,
                plannedDurationMin: 60,
                exercises: [
                    ExerciseTemplate(name: "深蹲", sets: 4, reps: "6-8"),
                    ExerciseTemplate(name: "卧推", sets: 4, reps: "8-10"),
                    ExerciseTemplate(name: "划船", sets: 3, reps: "10-12"),
                    ExerciseTemplate(name: "下拉", sets: 3, reps: "12")
                ],
                notes: "训练前先热身 10 分钟",
                tags: ["力量", "主训练"],
                alternatives: [
                    CardAlternative(title: "哑铃替代版", reason: "没有固定器械时可直接切换", targetCalories: nil, exercises: [
                        ExerciseTemplate(name: "哑铃深蹲", sets: 4, reps: "10"),
                        ExerciseTemplate(name: "哑铃卧推", sets: 4, reps: "10"),
                        ExerciseTemplate(name: "哑铃划船", sets: 3, reps: "12")
                    ])
                ],
                sortOrder: index * 10 + 3
            )
        }

        let plan = Plan(
            id: planId,
            type: .combined,
            title: "示例周计划",
            generatedAt: .now,
            validFrom: Calendar.current.startOfWeek(for: .now) ?? .now,
            validUntil: Calendar.current.date(byAdding: .day, value: 6, to: Calendar.current.startOfWeek(for: .now) ?? .now),
            isActive: true,
            aiModel: "preview",
            mealCards: mealCards,
            workoutCards: workoutCards
        )

        plans.filter(\.isActive).forEach { $0.isActive = false }
        modelContext.insert(plan)
        try? modelContext.save()
    }
}

private enum PlanDayItem: Identifiable {
    case meal(MealCard)
    case workout(WorkoutCard)

    var id: UUID {
        switch self {
        case .meal(let card): card.id
        case .workout(let card): card.id
        }
    }

    var isCompleted: Bool {
        switch self {
        case .meal(let card): card.isCompleted
        case .workout(let card): card.isCompleted
        }
    }

    var sortOrder: Int {
        get {
            switch self {
            case .meal(let card): card.sortOrder
            case .workout(let card): card.sortOrder
            }
        }
        nonmutating set {
            switch self {
            case .meal(let card): card.sortOrder = newValue
            case .workout(let card): card.sortOrder = newValue
            }
        }
    }
}
