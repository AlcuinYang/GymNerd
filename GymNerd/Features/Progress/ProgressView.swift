// GymNerd · Progress · 数据趋势
import SwiftUI
import SwiftData
import Charts
#if canImport(HealthKit)
import HealthKit
#endif

struct ProgressView: View {
    enum ProgressTab: String, CaseIterable, Identifiable {
        case weight = "体重趋势"
        case workouts = "运动历史"
        case calories = "热量摄入"
        case hydration = "饮水"

        var id: String { rawValue }
    }

    enum Range: String, CaseIterable, Identifiable {
        case seven = "7天"
        case thirty = "30天"
        case ninety = "90天"
        case all = "全部"

        var id: String { rawValue }
        var days: Int? {
            switch self {
            case .seven: 7
            case .thirty: 30
            case .ninety: 90
            case .all: nil
            }
        }
    }

    @Query(sort: \BodyMetric.date, order: .forward) private var bodyMetrics: [BodyMetric]
    @Query(sort: \MealLog.date, order: .forward) private var mealLogs: [MealLog]
    @Query(sort: \WorkoutLog.date, order: .forward) private var workoutLogs: [WorkoutLog]
    @Query(sort: \HydrationLog.date, order: .forward) private var hydrationLogs: [HydrationLog]
    @Query private var profiles: [UserProfile]

    @State private var selectedTab: ProgressTab = .workouts
    @State private var selectedRange: Range = .thirty
    @State private var isBootstrapping = true
    @State private var isLoadingWorkoutHistory = false
#if canImport(HealthKit)
    @State private var healthKitWorkouts: [HKWorkout] = []
    @State private var selectedWorkout: SelectedWorkout?
#endif

    private let calendar = Calendar.current
    private let healthKitService = HealthKitService()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: .spacingLG) {
                    headerTabs

                    if isBootstrapping {
                        progressSkeleton
                    } else {
                        currentTabContent
                    }
                }
                .padding(.horizontal, .spacingLG)
                .padding(.vertical, .spacingLG)
            }
            .toolbar(.hidden, for: .tabBar)
            .background(backgroundView)
            .navigationTitle("进度")
            .toolbarTitleDisplayMode(.inline)
            .task {
                await bootstrap()
            }
            .refreshable {
                await bootstrap(force: true)
            }
#if canImport(HealthKit)
            .sheet(item: $selectedWorkout) { item in
                WorkoutDetailView(workout: item.workout, userProfile: profiles.first)
            }
#endif
        }
    }

    private var backgroundView: some View {
        LinearGradient(
            colors: [Color.brandLight.opacity(0.48), Color.backgroundSecondary, Color.backgroundPrimary],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    private var headerTabs: some View {
        VStack(alignment: .leading, spacing: .spacingMD) {
            Text("数据面板")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundStyle(Color.textPrimary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: .spacingSM) {
                    ForEach(ProgressTab.allCases) { tab in
                        Button {
                            selectedTab = tab
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(selectedTab == tab ? .white : Color.textPrimary)
                                .padding(.horizontal, .spacingLG)
                                .padding(.vertical, .spacingSM)
                                .background(
                                    selectedTab == tab
                                    ? LinearGradient(
                                        colors: [Color.brandPrimary, Color.brandAccent],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    : LinearGradient(
                                        colors: [Color.backgroundPrimary.opacity(0.92), Color.brandLight.opacity(0.72)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var currentTabContent: some View {
        switch selectedTab {
        case .weight:
            weightTabContent
        case .workouts:
            workoutsTabContent
        case .calories:
            caloriesTabContent
        case .hydration:
            hydrationTabContent
        }
    }

    private var weightTabContent: some View {
        VStack(alignment: .leading, spacing: .spacingLG) {
            rangePicker

            GNCard {
                VStack(alignment: .leading, spacing: .spacingMD) {
                    Text("体重趋势")
                        .font(.system(size: 20, weight: .semibold))
                    if filteredWeightPoints.isEmpty {
                        emptyCard(
                            icon: "scalemass",
                            title: "暂无体重记录",
                            message: "记录体重后，这里会显示变化趋势。"
                        )
                    } else {
                        Chart(filteredWeightPoints) { point in
                            LineMark(x: .value("日期", point.date), y: .value("体重", point.value))
                                .foregroundStyle(Color.brandPrimary)
                            AreaMark(x: .value("日期", point.date), y: .value("体重", point.value))
                                .foregroundStyle(Color.brandLight.opacity(0.55))
                            PointMark(x: .value("日期", point.date), y: .value("体重", point.value))
                                .foregroundStyle(Color.brandAccent)
                        }
                        .frame(height: 220)
                    }
                }
            }
        }
    }

    private var workoutsTabContent: some View {
        VStack(alignment: .leading, spacing: .spacingLG) {
            monthlyStatsBanner
            workoutHeatmapCard
            workoutSessionsCard
        }
    }

    private var caloriesTabContent: some View {
        VStack(alignment: .leading, spacing: .spacingLG) {
            rangePicker

            GNCard {
                VStack(alignment: .leading, spacing: .spacingMD) {
                    Text("热量摄入")
                        .font(.system(size: 20, weight: .semibold))
                    if caloriePoints.isEmpty {
                        emptyCard(
                            icon: "fork.knife",
                            title: "暂无饮食记录",
                            message: "记录饮食后，这里会显示每日热量与目标对比。"
                        )
                    } else {
                        Chart(caloriePoints) { point in
                            BarMark(x: .value("日期", point.date, unit: .day), y: .value("热量", point.value))
                                .foregroundStyle(Color.brandAccent)
                            RuleMark(y: .value("目标", calorieGoal))
                                .foregroundStyle(Color.warning)
                        }
                        .frame(height: 240)
                    }
                }
            }
        }
    }

    private var hydrationTabContent: some View {
        VStack(alignment: .leading, spacing: .spacingLG) {
            GNCard {
                VStack(alignment: .leading, spacing: .spacingMD) {
                    Text("本周饮水完成率")
                        .font(.system(size: 20, weight: .semibold))
                    Text("\(Int(weeklyHydrationCompletion * 100))%")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.brandPrimary)
                    GNProgressBar(value: weeklyHydrationCompletion)
                }
            }

            GNCard {
                VStack(alignment: .leading, spacing: .spacingMD) {
                    Text("最近 7 天饮水")
                        .font(.system(size: 20, weight: .semibold))
                    if hydrationPoints.isEmpty {
                        emptyCard(
                            icon: "drop.fill",
                            title: "暂无饮水记录",
                            message: "记录饮水后，这里会显示最近一周的补水情况。"
                        )
                    } else {
                        Chart(hydrationPoints) { point in
                            BarMark(x: .value("日期", point.date, unit: .day), y: .value("饮水", point.value))
                                .foregroundStyle(Color.info.opacity(0.82))
                            RuleMark(y: .value("目标", Double(profiles.first?.dailyWaterGoalMl ?? 2000)))
                                .foregroundStyle(Color.brandPrimary)
                        }
                        .frame(height: 220)
                    }
                }
            }
        }
    }

    private var rangePicker: some View {
        Picker("范围", selection: $selectedRange) {
            ForEach(Range.allCases) { range in
                Text(range.rawValue).tag(range)
            }
        }
        .pickerStyle(.segmented)
    }

    private var monthlyStatsBanner: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("本月训练摘要")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)

                HStack(spacing: .spacingMD) {
                    summaryStat(title: "训练次数", value: "\(currentMonthWorkouts.count)")
                    summaryStat(title: "消耗热量", value: "\(Int(monthlyCaloriesBurned.rounded())) kcal")
                    summaryStat(title: "活跃天数", value: "\(currentMonthActiveDays)")
                }
            }
        }
    }

    private func summaryStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.textSecondary)
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Color.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var workoutHeatmapCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("训练日历")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: .spacingSM), count: 7), spacing: .spacingSM) {
                    ForEach(currentMonthHeatmapDays) { day in
                        VStack(spacing: 6) {
                            Text(day.label)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(day.isCurrentMonth ? Color.textSecondary : Color.textTertiary)

                            Circle()
                                .fill(day.didWorkout ? Color.brandPrimary : Color.backgroundSecondary)
                                .frame(width: 18, height: 18)
                                .overlay(
                                    Circle().stroke(Color.white.opacity(day.didWorkout ? 0.2 : 0.65), lineWidth: 1)
                                )
                        }
                    }
                }
            }
        }
    }

    private var workoutSessionsCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("最近训练")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)

#if canImport(HealthKit)
                if isLoadingWorkoutHistory {
                    GNSkeleton(height: 88, cornerRadius: .radiusLG)
                    GNSkeleton(height: 88, cornerRadius: .radiusLG)
                } else if healthKitWorkouts.isEmpty {
                    emptyCard(
                        icon: "figure.strengthtraining.traditional",
                        title: "暂无 HealthKit 训练记录",
                        message: "连接 Apple 健康并完成一次训练后，这里会出现详情卡片。"
                    )
                } else {
                    ForEach(healthKitWorkouts, id: \.uuid) { workout in
                        Button {
                            selectedWorkout = SelectedWorkout(workout: workout)
                        } label: {
                            WorkoutSessionCard(workout: workout)
                        }
                        .buttonStyle(.plain)

                        if workout.uuid != healthKitWorkouts.last?.uuid {
                            Divider()
                        }
                    }
                }
#else
                emptyCard(
                    icon: "heart.text.square",
                    title: "当前平台不支持 HealthKit",
                    message: "请在 iPhone 上查看训练历史。"
                )
#endif
            }
        }
    }

    private func bootstrap(force: Bool = false) async {
        if isBootstrapping || force {
            if isBootstrapping {
                try? await Task.sleep(for: .milliseconds(220))
            }
            await loadWorkoutHistory()
            isBootstrapping = false
        }
    }

    private func loadWorkoutHistory() async {
#if canImport(HealthKit)
        isLoadingWorkoutHistory = true
        defer { isLoadingWorkoutHistory = false }
        do {
            healthKitWorkouts = try await healthKitService.fetchRecentHKWorkouts(days: 90)
        } catch {
            healthKitWorkouts = []
        }
#endif
    }

    private func emptyCard(icon: String, title: String, message: String) -> some View {
        GNEmptyState(icon: icon, title: title, message: message)
            .frame(maxWidth: .infinity)
            .padding(.vertical, .spacingSM)
    }

    private var calorieGoal: Double {
        switch profiles.first?.primaryGoal {
        case .some(.loseWeight): 1800
        case .some(.gainMuscle): 2400
        case .some(.recomposition): 2100
        default: 2000
        }
    }

    private var filteredWeightPoints: [ChartPoint] {
        filteredDate(bodyMetrics).compactMap {
            guard let weight = $0.weightKg else { return nil }
            return ChartPoint(date: $0.date, value: weight)
        }
    }

    private var caloriePoints: [ChartPoint] {
        Dictionary(grouping: filteredDate(mealLogs), by: { calendar.startOfDay(for: $0.date) })
            .map { key, value in
                ChartPoint(date: key, value: value.reduce(0) { $0 + ($1.totalCalories ?? 0) })
            }
            .sorted { $0.date < $1.date }
    }

    private var hydrationPoints: [ChartPoint] {
        let last7 = filteredDate(hydrationLogs, range: .seven)
        return Dictionary(grouping: last7, by: { calendar.startOfDay(for: $0.date) })
            .map { key, value in
                ChartPoint(date: key, value: Double(value.reduce(0) { $0 + $1.amountMl }))
            }
            .sorted { $0.date < $1.date }
    }

#if canImport(HealthKit)
    private var currentMonthWorkouts: [HKWorkout] {
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: .now)) ?? .now
        return healthKitWorkouts.filter { $0.endDate >= start }
    }

    private var monthlyCaloriesBurned: Double {
        currentMonthWorkouts.reduce(0) { total, workout in
            total + (workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()) ?? 0)
        }
    }

    private var currentMonthActiveDays: Int {
        Set(currentMonthWorkouts.map { calendar.startOfDay(for: $0.endDate) }).count
    }

    private var currentMonthHeatmapDays: [HeatmapDay] {
        let monthInterval = calendar.dateInterval(of: .month, for: .now)
        let start = monthInterval?.start ?? .now
        let dayCount = calendar.range(of: .day, in: .month, for: .now)?.count ?? 30
        let firstWeekday = max(1, calendar.component(.weekday, from: start))
        let leading = firstWeekday - 1
        let workoutDays = Set(currentMonthWorkouts.map { calendar.startOfDay(for: $0.endDate) })

        var items: [HeatmapDay] = []
        for _ in 0..<leading {
            items.append(HeatmapDay(label: "", date: nil, isCurrentMonth: false, didWorkout: false))
        }

        for day in 0..<dayCount {
            let date = calendar.date(byAdding: .day, value: day, to: start) ?? start
            items.append(
                HeatmapDay(
                    label: "\(calendar.component(.day, from: date))",
                    date: date,
                    isCurrentMonth: true,
                    didWorkout: workoutDays.contains(calendar.startOfDay(for: date))
                )
            )
        }

        return items
    }
#else
    private var currentMonthHeatmapDays: [HeatmapDay] { [] }
#endif

    private var weeklyHydrationCompletion: Double {
        let start = calendar.startOfWeek(for: .now) ?? .now
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? .now
        let weekly = hydrationLogs.filter { $0.date >= start && $0.date < end }
        let total = weekly.reduce(0) { $0 + $1.amountMl }
        let target = Double((profiles.first?.dailyWaterGoalMl ?? 2000) * 7)
        return target == 0 ? 0 : min(1.2, Double(total) / target)
    }

    private func filteredDate<T>(_ items: [T], range: Range? = nil) -> [T] where T: AnyObject {
        let actualRange = range ?? selectedRange
        guard let days = actualRange.days else { return items }
        let start = calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: .now)) ?? .now
        return items.filter { item in
            switch item {
            case let metric as BodyMetric:
                metric.date >= start
            case let meal as MealLog:
                meal.date >= start
            case let workout as WorkoutLog:
                workout.date >= start
            case let hydration as HydrationLog:
                hydration.date >= start
            default:
                true
            }
        }
    }

    private var progressSkeleton: some View {
        VStack(spacing: .spacingLG) {
            GNSkeleton(height: 42, cornerRadius: .radiusMD)
            GNSkeleton(height: 140, cornerRadius: .radiusLG)
            GNSkeleton(height: 220, cornerRadius: .radiusLG)
            GNSkeleton(height: 280, cornerRadius: .radiusLG)
        }
        .redacted(reason: .placeholder)
    }
}

private struct ChartPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}

private struct HeatmapDay: Identifiable {
    let id = UUID()
    let label: String
    let date: Date?
    let isCurrentMonth: Bool
    let didWorkout: Bool
}

#if canImport(HealthKit)
private struct SelectedWorkout: Identifiable {
    let workout: HKWorkout
    var id: UUID { workout.uuid }
}
#endif
