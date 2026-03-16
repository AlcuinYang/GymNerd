// GymNerd · Progress · 数据趋势
import SwiftUI
import SwiftData
import Charts

struct ProgressView: View {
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
    @State private var selectedRange: Range = .seven
    @State private var isBootstrapping = true
    private let calendar = Calendar.current

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if isBootstrapping {
                        progressSkeleton
                    } else if hasEnoughTrendData {
                        VStack(alignment: .leading, spacing: .spacingLG) {
                            Picker("范围", selection: $selectedRange) {
                                ForEach(Range.allCases) { range in
                                    Text(range.rawValue).tag(range)
                                }
                            }
                            .pickerStyle(.segmented)

                            GNCard {
                                VStack(alignment: .leading, spacing: .spacingMD) {
                                    Text("体重趋势")
                                        .font(.system(size: 20, weight: .semibold))
                                    if filteredWeightPoints.isEmpty {
                                        GNEmptyState(
                                            icon: "scalemass",
                                            title: "暂无体重记录",
                                            message: "在「对话」中告诉我你的体重，或手动记录后这里就会显示趋势图。"
                                        )
                                    } else {
                                        Chart(filteredWeightPoints) { point in
                                            LineMark(x: .value("日期", point.date), y: .value("体重", point.value))
                                                .foregroundStyle(Color.brandPrimary)
                                            PointMark(x: .value("日期", point.date), y: .value("体重", point.value))
                                                .foregroundStyle(Color.brandAccent)
                                        }
                                        .frame(height: 200)
                                    }
                                }
                            }

                            GNCard {
                                VStack(alignment: .leading, spacing: .spacingMD) {
                                    Text("热量摄入")
                                        .font(.system(size: 20, weight: .semibold))
                                    if caloriePoints.isEmpty {
                                        GNEmptyState(
                                            icon: "fork.knife",
                                            title: "暂无饮食记录",
                                            message: "记录一餐后，这里会显示热量摄入与目标的对比。"
                                        )
                                    } else {
                                        Chart(caloriePoints) { point in
                                            BarMark(x: .value("日期", point.date, unit: .day), y: .value("热量", point.value))
                                                .foregroundStyle(Color.brandAccent)
                                            RuleMark(y: .value("目标", calorieGoal))
                                                .foregroundStyle(Color.warning)
                                        }
                                        .frame(height: 220)
                                    }
                                }
                            }

                            GNCard {
                                VStack(alignment: .leading, spacing: .spacingMD) {
                                    Text("训练频率")
                                        .font(.system(size: 20, weight: .semibold))
                                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: .spacingSM) {
                                        ForEach(weeklyWorkoutDots) { dot in
                                            VStack(spacing: .spacingXS) {
                                                Text(dot.label)
                                                    .font(.system(size: 12, weight: .medium))
                                                    .foregroundStyle(Color.textSecondary)
                                                Text(dot.didWorkout ? "●" : "○")
                                                    .font(.system(size: 22))
                                                    .foregroundStyle(dot.didWorkout ? Color.positive : Color.textSecondary)
                                            }
                                        }
                                    }
                                }
                            }

                            GNCard {
                                VStack(alignment: .leading, spacing: .spacingMD) {
                                    Text("本周饮水完成率")
                                        .font(.system(size: 20, weight: .semibold))
                                    Text("\(Int(weeklyHydrationCompletion * 100))%")
                                        .font(.system(size: 28, weight: .bold, design: .rounded))
                                        .foregroundStyle(Color.brandPrimary)
                                    GNProgressBar(value: weeklyHydrationCompletion)
                                }
                            }
                        }
                    } else {
                        GNEmptyState(
                            icon: "chart.line.uptrend.xyaxis",
                            title: "记录 7 天后这里会出现趋势图",
                            message: "先连续记录饮食、训练、体重或饮水，GymNerd 会在这里生成你的变化趋势。"
                        )
                    }
                }
                .padding(.horizontal, .spacingLG)
                .padding(.vertical, .spacingLG)
            }
            .background(Color.backgroundSecondary.ignoresSafeArea())
            .navigationTitle("进度")
            .toolbarTitleDisplayMode(.inline)
            .task {
                guard isBootstrapping else { return }
                try? await Task.sleep(for: .milliseconds(220))
                isBootstrapping = false
            }
        }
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

    private var weeklyWorkoutDots: [WorkoutDot] {
        let start = calendar.startOfWeek(for: .now) ?? .now
        return (0..<7).map { offset in
            let date = calendar.date(byAdding: .day, value: offset, to: start) ?? .now
            return WorkoutDot(
                label: Weekday(date: date).shortLabel,
                didWorkout: workoutLogs.contains { calendar.isDate($0.date, inSameDayAs: date) }
            )
        }
    }

    private var weeklyHydrationCompletion: Double {
        let start = calendar.startOfWeek(for: .now) ?? .now
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? .now
        let weekly = hydrationLogs.filter { $0.date >= start && $0.date < end }
        let total = weekly.reduce(0) { $0 + $1.amountMl }
        let target = Double((profiles.first?.dailyWaterGoalMl ?? 2000) * 7)
        return target == 0 ? 0 : Double(total) / target
    }

    private var hasEnoughTrendData: Bool {
        trackedDays.count >= 7
    }

    private var trackedDays: Set<Date> {
        let bodyDays = bodyMetrics.map { calendar.startOfDay(for: $0.date) }
        let mealDays = mealLogs.map { calendar.startOfDay(for: $0.date) }
        let workoutDays = workoutLogs.map { calendar.startOfDay(for: $0.date) }
        let hydrationDays = hydrationLogs.map { calendar.startOfDay(for: $0.date) }
        return Set(bodyDays + mealDays + workoutDays + hydrationDays)
    }

    private func filteredDate<T>(_ items: [T]) -> [T] where T: AnyObject {
        guard let days = selectedRange.days else { return items }
        let start = calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: .now)) ?? .now
        return items.filter { item in
            switch item {
            case let metric as BodyMetric:
                metric.date >= start
            case let meal as MealLog:
                meal.date >= start
            default:
                true
            }
        }
    }

    private var progressSkeleton: some View {
        VStack(spacing: .spacingLG) {
            GNSkeleton(height: 36, cornerRadius: .radiusMD)
            GNSkeleton(height: 260, cornerRadius: .radiusLG)
            GNSkeleton(height: 280, cornerRadius: .radiusLG)
            GNSkeleton(height: 176, cornerRadius: .radiusLG)
            GNSkeleton(height: 136, cornerRadius: .radiusLG)
        }
        .redacted(reason: .placeholder)
    }
}

private struct ChartPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}

private struct WorkoutDot: Identifiable {
    let id = UUID()
    let label: String
    let didWorkout: Bool
}
