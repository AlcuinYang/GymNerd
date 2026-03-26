// GymNerd · Dashboard · 今日概览
import SwiftUI
import SwiftData
import Charts
import HealthKit

struct DashboardView: View {
    @EnvironmentObject private var appContainer: AppContainer
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MealLog.date, order: .reverse) private var mealLogs: [MealLog]
    @Query(sort: \WorkoutLog.date, order: .reverse) private var workoutLogs: [WorkoutLog]
    @Query(sort: \HydrationLog.date, order: .reverse) private var hydrationLogs: [HydrationLog]
    @Query(sort: \BodyMetric.date, order: .forward) private var bodyMetrics: [BodyMetric]
    @Query private var profiles: [UserProfile]
    @State private var dailyTip: String?
    @State private var isLoadingTip = false
    @State private var isBootstrapping = true
    @State private var lastNightVitals: LastNightVitals?
    @State private var todaySteps: Int?
    @State private var todayActiveCalories: Double?
    @State private var recentHKWorkouts: [HKWorkout] = []

    private let calendar = Calendar.current

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if isBootstrapping {
                        dashboardSkeleton
                    } else {
                        VStack(alignment: .leading, spacing: .spacingLG) {
                            header

                            if hasAnyRecordToday {
                                calorieHeroCard
                            } else {
                                GNEmptyState(
                                    icon: "bubble.left.and.bubble.right",
                                    title: "今天还没有记录，说点什么？",
                                    message: "去对话里告诉 GymNerd 今天吃了什么、练了什么，首页会立刻开始汇总。"
                                )
                            }

                            quickActionsRow

                            HStack(alignment: .top, spacing: .spacingLG) {
                                workoutCard
                                hydrationCard
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            HStack(alignment: .top, spacing: .spacingLG) {
                                todayStepsCard
                                todayActiveCaloriesCard
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            recentWorkoutsSection

                            lastNightVitalsSection

                            GNCard {
                                VStack(alignment: .leading, spacing: .spacingMD) {
                                    Text("近 7 天体重趋势")
                                        .font(.system(size: 20, weight: .semibold))
                                    if weightTrend.isEmpty {
                                        dashboardEmptyState("还没有体重数据")
                                    } else {
                                        Chart(weightTrend) { point in
                                            LineMark(
                                                x: .value("日期", point.date),
                                                y: .value("体重", point.weightKg)
                                            )
                                            .foregroundStyle(Color.brandPrimary)
                                            PointMark(
                                                x: .value("日期", point.date),
                                                y: .value("体重", point.weightKg)
                                            )
                                            .foregroundStyle(Color.brandAccent)
                                        }
                                        .frame(height: 180)
                                    }
                                }
                            }

                            GNCard {
                                VStack(alignment: .leading, spacing: .spacingMD) {
                                    HStack {
                                        Text("AI 每日建议")
                                            .font(.system(size: 20, weight: .semibold))
                                        Spacer()
                                        if isLoadingTip {
                                            SwiftUI.ProgressView()
                                                .controlSize(.small)
                                        }
                                    }

                                    if let dailyTip {
                                        Text(dailyTip)
                                            .foregroundStyle(Color.textPrimary)
                                    } else if isLoadingTip {
                                        GNSkeleton(height: 14, cornerRadius: .radiusSM)
                                        HStack {
                                            GNSkeleton(height: 14, cornerRadius: .radiusSM)
                                            Spacer().frame(width: 80)
                                        }
                                    } else {
                                        Text("暂无建议")
                                            .foregroundStyle(Color.textTertiary)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, .spacingLG)
                .padding(.vertical, .spacingLG)
            }
            .toolbar(.hidden, for: .tabBar)
            .background(Color.backgroundSecondary.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .task {
                if isBootstrapping {
                    try? await Task.sleep(for: .milliseconds(280))
                    isBootstrapping = false
                }
                await loadDailyTipIfNeeded()
                await loadHealthSnapshot()
            }
            .refreshable {
                await loadDailyTipIfNeeded(force: true)
                await loadHealthSnapshot()
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: .spacingXS) {
                Text(greeting)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)
                Text(headerSubtitle)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.brandPrimary.opacity(0.14), Color.brandAccent.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "bell.badge")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.brandPrimary)
            }
            .frame(width: 46, height: 46)
        }
    }

    private var calorieHeroCard: some View {
        VStack(alignment: .leading, spacing: .spacingLG) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: .spacingSM) {
                    HStack(spacing: .spacingSM) {
                        GNChip(title: "今日总览", tint: Color.white.opacity(0.18), foreground: .white)
                        Text(progressSummary)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.84))
                    }
                    Text("今日热量")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.76))
                    Text("\(Int(todayCalories))")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("/ \(dailyCalorieGoal) kcal")
                        .foregroundStyle(Color.white.opacity(0.74))
                }
                Spacer()
                NavigationLink {
                    MealLogView()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color.brandPrimary)
                        .frame(width: 40, height: 40)
                        .background(.white)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            GNProgressBar(value: dailyCalorieGoal == 0 ? 0 : todayCalories / Double(dailyCalorieGoal))

            HStack(spacing: .spacingMD) {
                macroColumn(title: "蛋白质", value: todayProtein, goal: proteinGoal, unit: "g")
                macroColumn(title: "碳水", value: todayCarbs, goal: carbGoal, unit: "g")
                macroColumn(title: "脂肪", value: todayFat, goal: fatGoal, unit: "g")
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
        .overlay(
            RoundedRectangle(cornerRadius: .radiusMD, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: Color.brandPrimary.opacity(0.25), radius: 16, x: 0, y: 8)
    }

    private func macroColumn(title: String, value: Double, goal: Double, unit: String) -> some View {
        VStack(alignment: .leading, spacing: .spacingXS) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.75))
            Text("\(Int(value))\(unit)")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
            Text("目标 \(Int(goal))\(unit)")
                .font(.system(size: 12))
                .foregroundStyle(Color.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var quickActionsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: .spacingSM) {
                dashboardQuickAction(
                    title: "记一餐",
                    subtitle: "补充热量",
                    icon: "fork.knife",
                    tint: Color.brandLight
                ) {
                    appContainer.selectedTab = .chat
                }

                dashboardQuickAction(
                    title: "喝水 300ml",
                    subtitle: "立即记录",
                    icon: "drop.fill",
                    tint: Color.info.opacity(0.12)
                ) {
                    let log = HydrationLog(date: .now, amountMl: 300, source: .manual)
                    modelContext.insert(log)
                    try? modelContext.save()
                    AppTheme.hapticSuccess()
                }

                dashboardQuickAction(
                    title: "看计划",
                    subtitle: "安排今天",
                    icon: "calendar",
                    tint: Color.warning.opacity(0.12)
                ) {
                    appContainer.selectedTab = .plan
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func dashboardQuickAction(
        title: String,
        subtitle: String,
        icon: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: .spacingSM) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.brandPrimary)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.82))
                    .clipShape(Circle())
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(.spacingMD)
            .frame(width: 134, alignment: .leading)
            .background(tint)
            .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: .radiusLG, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.5), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var workoutCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("今日训练")
                    .font(.system(size: 18, weight: .semibold))
                if let todayWorkoutCard {
                    Text(todayWorkoutCard.sessionTitle)
                        .font(.system(size: 17, weight: .medium))
                    Text("预计 \(todayWorkoutCard.plannedDurationMin) 分钟")
                        .foregroundStyle(Color.textSecondary)
                    NavigationLink {
                        WorkoutLogView(prefilledCard: todayWorkoutCard)
                    } label: {
                        Text("开始训练")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, .spacingMD)
                            .background(Color.brandPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
                    }
                    .buttonStyle(.plain)
                } else if let logged = todayWorkoutLogs.first {
                    Text(logged.workoutType.displayName)
                        .font(.system(size: 17, weight: .medium))
                    Text("已记录 \(logged.durationMin) 分钟")
                        .foregroundStyle(Color.positive)
                } else {
                    dashboardEmptyState("今天还没有训练安排")
                }
            }
        }
    }

    private var hydrationCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("今日饮水")
                    .font(.system(size: 18, weight: .semibold))
                Text("\(todayHydrationMl) / \(waterGoalMl) ml")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)
                GNProgressBar(value: waterGoalMl == 0 ? 0 : Double(todayHydrationMl) / Double(waterGoalMl))
                NavigationLink {
                    HydrationView()
                } label: {
                    Text("+300ml")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.brandPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, .spacingMD)
                        .background(Color.brandLight)
                        .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var recentWorkoutsSection: some View {
        VStack(alignment: .leading, spacing: .spacingMD) {
            HStack {
                Text("最近运动")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                Button("查看全部") {
                    appContainer.selectedTab = .progress
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.brandPrimary)
                .buttonStyle(.plain)
            }

            if recentHKWorkouts.isEmpty {
                GNCard {
                    GNEmptyState(
                        icon: "figure.run",
                        title: "还没有运动记录",
                        message: "用 Apple Watch 开始训练，数据会自动同步到这里"
                    )
                }
            } else {
                VStack(spacing: .spacingSM) {
                    ForEach(recentHKWorkouts.prefix(4), id: \.uuid) { workout in
                        hkWorkoutRow(workout)
                    }
                }
            }
        }
    }

    private func hkWorkoutRow(_ workout: HKWorkout) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.brandLight)
                Image(systemName: hkWorkoutSFSymbol(workout.workoutActivityType))
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.brandPrimary)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(hkWorkoutDisplayName(workout.workoutActivityType))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.textSecondary)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(hkPrimaryMetric(for: workout))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.textPrimary)
                    Text(hkPrimaryUnit(for: workout))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.textSecondary)
                    Text("│").foregroundStyle(.tertiary)
                        .font(.system(size: 13))
                    Text(hkDurationText(workout.duration))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.textSecondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(relativeDateText(workout.startDate))
                    .font(.system(size: 13))
                    .foregroundStyle(Color.textSecondary)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .background(Color.backgroundPrimary.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.04), radius: 10, x: 0, y: 4)
    }

    private func hkPrimaryMetric(for workout: HKWorkout) -> String {
        let distanceTypes: Set<HKWorkoutActivityType> = [.walking, .running, .cycling, .hiking, .swimming]
        if distanceTypes.contains(workout.workoutActivityType),
           let dist = workout.totalDistance?.doubleValue(for: .meter()) {
            return String(format: "%.2f", dist / 1000)
        }
        let kcal = workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()) ?? 0
        return "\(Int(kcal))"
    }

    private func hkPrimaryUnit(for workout: HKWorkout) -> String {
        let distanceTypes: Set<HKWorkoutActivityType> = [.walking, .running, .cycling, .hiking, .swimming]
        if distanceTypes.contains(workout.workoutActivityType), workout.totalDistance != nil {
            return "公里"
        }
        return "千卡"
    }

    private func hkDurationText(_ seconds: TimeInterval) -> String {
        let min = Int(seconds) / 60
        if min < 60 { return "\(min) 分钟" }
        return "\(min / 60)h \(min % 60)m"
    }

    private func hkWorkoutDisplayName(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .traditionalStrengthTraining, .functionalStrengthTraining: return "力量训练"
        case .running:   return "户外跑步"
        case .walking:   return "户外步行"
        case .cycling:   return "骑行"
        case .swimming:  return "游泳"
        case .yoga:      return "瑜伽"
        case .hiking:    return "徒步"
        case .elliptical: return "椭圆机"
        case .rowing:    return "划船机"
        case .tennis:    return "网球"
        case .basketball: return "篮球"
        case .soccer:    return "足球"
        case .highIntensityIntervalTraining: return "HIIT"
        case .coreTraining: return "核心训练"
        default:         return "运动"
        }
    }

    private func hkWorkoutSFSymbol(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .traditionalStrengthTraining, .functionalStrengthTraining:
            return "figure.strengthtraining.traditional"
        case .running:   return "figure.run"
        case .walking:   return "figure.walk"
        case .cycling:   return "figure.outdoor.cycle"
        case .swimming:  return "figure.pool.swim"
        case .yoga:      return "figure.yoga"
        case .hiking:    return "figure.hiking"
        case .highIntensityIntervalTraining: return "figure.hiit"
        case .coreTraining: return "figure.core.training"
        default:         return "figure.mixed.cardio"
        }
    }

    private var todayStepsCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("今日步数")
                    .font(.system(size: 18, weight: .semibold))

                Text(todaySteps.map { "\($0.formatted()) 步" } ?? "--")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)

                Text("目标 \(stepGoalText)")
                    .foregroundStyle(Color.textSecondary)

                if todaySteps == nil {
                    healthPermissionButton
                }
            }
        }
    }

    private var todayActiveCaloriesCard: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("主动消耗")
                    .font(.system(size: 18, weight: .semibold))

                Text(todayActiveCalories.map { "\(Int($0)) kcal" } ?? "--")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.brandPrimary)

                Text(todayActiveCalories == nil ? "读取今日活动热量" : "来自 Apple 健康")
                    .foregroundStyle(Color.textSecondary)

                if todayActiveCalories == nil {
                    healthPermissionButton
                }
            }
        }
    }

    private var healthPermissionButton: some View {
        Button {
            Task {
                await requestHealthPermissionsAndReload()
            }
        } label: {
            Text("开启权限")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.brandPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, .spacingMD)
                .background(Color.brandLight)
                .clipShape(RoundedRectangle(cornerRadius: .radiusLG, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var lastNightVitalsSection: some View {
        VStack(alignment: .leading, spacing: .spacingMD) {
            Text("昨晚生命体征")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.textPrimary)

            HStack(spacing: .spacingSM) {
                vitalSubCard(
                    icon: "bed.double.fill",
                    iconColor: Color(red: 0.40, green: 0.60, blue: 0.90),
                    title: "睡眠时长",
                    value: {
                        guard let h = lastNightVitals?.sleepHours else { return "--" }
                        let hours = Int(h)
                        let minutes = Int((h - Double(hours)) * 60)
                        return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
                    }()
                )
                vitalSubCard(
                    icon: "heart.fill",
                    iconColor: Color(red: 0.90, green: 0.35, blue: 0.45),
                    title: "睡眠心率",
                    value: lastNightVitals?.sleepHeartRateBpm.map { "\(Int($0)) bpm" } ?? "--"
                )
                vitalSubCard(
                    icon: "thermometer.medium",
                    iconColor: Color(red: 0.35, green: 0.70, blue: 0.95),
                    title: "腕温偏差",
                    value: lastNightVitals?.wristTempOffset.map { String(format: "%+.1f°C", $0) } ?? "--"
                )
            }
        }
    }

    private func vitalSubCard(icon: String, iconColor: Color, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: .spacingSM) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(iconColor)
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(value == "--" ? Color.textTertiary : Color.textPrimary)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.spacingMD)
        .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
        .background(Color.backgroundPrimary.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: .radiusMD, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: .radiusMD, style: .continuous)
                .strokeBorder(Color.white.opacity(0.6), lineWidth: 1)
        )
    }

    private func dashboardEmptyState(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(Color.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, .spacingSM)
    }

    private var dashboardSkeleton: some View {
        VStack(alignment: .leading, spacing: .spacingLG) {
            GNSkeleton(height: 72, cornerRadius: .radiusLG)
            GNSkeleton(height: 210, cornerRadius: .radiusLG)
            HStack(spacing: .spacingLG) {
                GNSkeleton(height: 168, cornerRadius: .radiusLG)
                GNSkeleton(height: 168, cornerRadius: .radiusLG)
            }
            GNSkeleton(height: 220, cornerRadius: .radiusLG)
            GNSkeleton(height: 140, cornerRadius: .radiusLG)
        }
        .redacted(reason: .placeholder)
    }

    private var activeProfile: UserProfile? { profiles.first }

    private var headerSubtitle: String {
        Date.now.formatted(date: .abbreviated, time: .omitted)
    }

    private var greeting: String {
        let hour = calendar.component(.hour, from: .now)
        let name = activeProfile?.nickname.isEmpty == false ? activeProfile?.nickname ?? "" : "训练者"
        switch hour {
        case 6..<12: return "早上好，\(name)"
        case 12..<18: return "下午好，\(name)"
        case 18..<24: return "晚上好，\(name)"
        default: return "你好，\(name)"
        }
    }

    private var todayMealLogs: [MealLog] {
        mealLogs.filter { calendar.isDateInToday($0.date) }
    }

    private var todayWorkoutLogs: [WorkoutLog] {
        workoutLogs.filter { calendar.isDateInToday($0.date) }
    }

    private var todayHydrationLogs: [HydrationLog] {
        hydrationLogs.filter { calendar.isDateInToday($0.date) }
    }

    private var todayCalories: Double {
        todayMealLogs.reduce(0) { $0 + ($1.totalCalories ?? 0) }
    }

    private var todayProtein: Double {
        todayMealLogs.reduce(0) { $0 + ($1.proteinG ?? 0) }
    }

    private var todayCarbs: Double {
        todayMealLogs.reduce(0) { $0 + ($1.carbsG ?? 0) }
    }

    private var todayFat: Double {
        todayMealLogs.reduce(0) { $0 + ($1.fatG ?? 0) }
    }

    private var todayHydrationMl: Int {
        todayHydrationLogs.reduce(0) { $0 + $1.amountMl }
    }

    private var hasAnyRecordToday: Bool {
        todayMealLogs.isEmpty == false || todayWorkoutLogs.isEmpty == false || todayHydrationLogs.isEmpty == false
    }

    private var waterGoalMl: Int {
        activeProfile?.dailyWaterGoalMl ?? 2000
    }

    private var stepGoal: Int {
        max(activeProfile?.dailyStepGoal ?? 10_000, 10_000)
    }

    private var stepGoalText: String {
        if let configuredGoal = activeProfile?.dailyStepGoal, configuredGoal > 0 {
            return "\(stepGoal.formatted()) 步"
        }
        return "走路 10,000 步"
    }

    private var dailyCalorieGoal: Int {
        switch activeProfile?.primaryGoal {
        case .some(.loseWeight): 1800
        case .some(.gainMuscle): 2400
        case .some(.recomposition): 2100
        default: 2000
        }
    }

    private var progressSummary: String {
        let ratio = dailyCalorieGoal == 0 ? 0 : todayCalories / Double(dailyCalorieGoal)
        switch ratio {
        case ..<0.35:
            return "刚开始"
        case ..<0.8:
            return "进行中"
        case ...1.05:
            return "接近目标"
        default:
            return "超出目标"
        }
    }

    private var proteinGoal: Double {
        switch activeProfile?.primaryGoal {
        case .some(.gainMuscle): 140
        case .some(.loseWeight): 120
        default: 110
        }
    }

    private var carbGoal: Double {
        switch activeProfile?.primaryGoal {
        case .some(.loseWeight): 180
        case .some(.gainMuscle): 260
        default: 220
        }
    }

    private var fatGoal: Double {
        switch activeProfile?.primaryGoal {
        case .some(.loseWeight): 60
        case .some(.gainMuscle): 75
        default: 65
        }
    }

    private var todayWorkoutCard: WorkoutCard? {
        let today = Weekday(date: .now)
        return activePlan?.workoutCards
            .filter { $0.weekday == today }
            .sorted { $0.sortOrder < $1.sortOrder }
            .first
    }

    private var activePlan: Plan? {
        appContainer.modelContainer.mainContext
            .fetchActivePlan()
    }

    private var weightTrend: [WeightPoint] {
        let recent = bodyMetrics
            .filter { metric in
                guard let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: .now)) else {
                    return false
                }
                return metric.date >= start && metric.weightKg != nil
            }
            .sorted { $0.date < $1.date }

        return recent.compactMap { metric in
            guard let weight = metric.weightKg else { return nil }
            return WeightPoint(date: metric.date, weightKg: weight)
        }
    }

    @MainActor
    private func loadDailyTipIfNeeded(force: Bool = false) async {
        if dailyTip != nil && force == false { return }
        isLoadingTip = true
        defer { isLoadingTip = false }

        if appContainer.llmRouter.primaryProvider != nil {
            let summary = """
            今日摄入热量：\(Int(todayCalories)) / \(dailyCalorieGoal)
            今日饮水：\(todayHydrationMl) / \(waterGoalMl) ml
            今日训练记录：\(todayWorkoutLogs.count) 条
            """
            let messages = [
                ChatMessage(role: .system, content: "你是 GymNerd 的每日建议助手，请用不超过 60 字的中文给出 1 条今天最有用的建议。"),
                ChatMessage(role: .user, content: summary)
            ]
            do {
                var result = ""
                for try await event in appContainer.llmRouter.chat(messages: messages) {
                    switch event {
                    case .text(let text): result += text
                    case .toolCall, .toolCallDelta, .done: break
                    }
                }
                dailyTip = result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallbackTip : result.trimmingCharacters(in: .whitespacesAndNewlines)
                return
            } catch {
                dailyTip = fallbackTip
                return
            }
        }

        dailyTip = fallbackTip
    }

    private var fallbackTip: String {
        if todayHydrationMl < waterGoalMl / 2 {
            return "今天饮水进度偏慢，先补 300ml，再继续看晚餐安排。"
        }
        if todayProtein < proteinGoal * 0.6 {
            return "蛋白质还没跟上，下一餐优先补鸡蛋、酸奶或鸡胸肉。"
        }
        if todayWorkoutLogs.isEmpty, todayWorkoutCard != nil {
            return "今天还有训练计划没完成，建议先把 20 分钟热身安排上。"
        }
        return "今天节奏稳定，继续把晚间饮食控制在目标范围内。"
    }

    @MainActor
    private func loadHealthSnapshot() async {
        let hkService = HealthKitService()
        guard hkService.isAvailable else { return }

        async let steps = hkService.fetchTodayStepCount()
        async let calories = hkService.fetchTodayActiveCalories()
        async let vitals = hkService.fetchLastNightVitals()

        let (resolvedSteps, resolvedCalories, resolvedVitals) = await (steps, calories, vitals)
        todaySteps = resolvedSteps
        todayActiveCalories = resolvedCalories
        lastNightVitals = resolvedVitals

        if let workouts = try? await hkService.fetchRecentHKWorkouts(days: 14) {
            recentHKWorkouts = Array(workouts.prefix(4))
        }
    }

    @MainActor
    private func requestHealthPermissionsAndReload() async {
        let hkService = HealthKitService()
        do {
            try await hkService.requestAuthorization()
            activeProfile?.healthKitConnected = true
            activeProfile?.updatedAt = .now
            try? modelContext.save()
            await loadHealthSnapshot()
        } catch {
            appContainer.present(error: .invalidResponse("HealthKit 授权失败：\(error.localizedDescription)"))
        }
    }

    private func relativeDateText(_ date: Date) -> String {
        if calendar.isDateInToday(date) {
            return "今天"
        }
        if calendar.isDateInYesterday(date) {
            return "昨天"
        }
        let components = calendar.dateComponents([.month, .day], from: date)
        return "\(components.month ?? 0)月\(components.day ?? 0)日"
    }

    private func durationText(_ min: Int) -> String {
        if min < 60 {
            return "\(min) 分钟"
        }
        return "\(min / 60)h \(min % 60)m"
    }
}

private struct WeightPoint: Identifiable {
    let id = UUID()
    let date: Date
    let weightKg: Double
}
