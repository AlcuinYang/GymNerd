// GymNerd · Progress · 训练详情
import SwiftUI
import Charts
#if canImport(HealthKit)
import HealthKit

struct WorkoutDetailView: View {
    let workout: HKWorkout
    let userProfile: UserProfile?

    @Environment(\.dismiss) private var dismiss
    @State private var heartRateSamples: [(date: Date, bpm: Double)] = []
    @State private var milestone: (monthCount: Int, yearCount: Int) = (0, 0)
    @State private var isLoading = true

    private let healthKitService = HealthKitService()

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color.brandLight.opacity(0.55), Color.backgroundSecondary, Color.backgroundPrimary],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: .spacingLG) {
                        heroSection
                        milestoneSection
                        metricsGrid
                        heartRateChartSection
                        zonesSection
                        sourceBadge
                    }
                    .padding(.horizontal, .spacingLG)
                    .padding(.top, .spacingLG)
                    .padding(.bottom, .spacing3XL)
                }
            }
            .toolbar(.hidden, for: .tabBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
            }
            .task {
                await loadDetails()
            }
        }
    }

    private var heroSection: some View {
        GNCard {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: .spacingSM) {
                    Text("\(Int(caloriesBurned.rounded()))")
                        .font(.system(size: 88, weight: .black, design: .rounded))
                        .foregroundStyle(Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("千卡")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.textSecondary)
                    Text(activityName)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.textPrimary)
                    Text(dateRangeText)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                }

                Spacer()

                ZStack {
                    Circle()
                        .fill(Color.brandLight)
                    Text(activityEmoji)
                        .font(.system(size: 40))
                }
                .frame(width: 78, height: 78)
            }
        }
    }

    private var milestoneSection: some View {
        HStack(spacing: .spacingMD) {
            milestoneCard(
                icon: "🏆",
                title: "本月第 \(max(1, milestone.monthCount)) 次",
                subtitle: "持续训练正在累积",
                fillCount: min(max(1, milestone.monthCount), 30)
            )

            milestoneCard(
                icon: "📈",
                title: "全年第 \(max(1, milestone.yearCount)) 次",
                subtitle: "年度活跃记录",
                fillCount: min(max(1, milestone.yearCount), 30)
            )
        }
    }

    private func milestoneCard(icon: String, title: String, subtitle: String, fillCount: Int) -> some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text(icon)
                    .font(.system(size: 24))
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.textPrimary)
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.textSecondary)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 4) {
                    ForEach(0..<30, id: \.self) { index in
                        Circle()
                            .fill(index < fillCount ? Color.brandPrimary : Color.backgroundSecondary)
                            .frame(width: 8, height: 8)
                    }
                }
            }
        }
    }

    private var metricsGrid: some View {
        let items: [(String, String)] = [
            ("热量消耗", "\(Int(caloriesBurned.rounded())) kcal"),
            ("训练时长", durationText),
            ("强度指数", intensityText),
            ("同等消耗", equivalentText),
            ("平均心率", averageHeartRateText),
            ("最大心率", maxHeartRateText)
        ]

        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: .spacingMD), count: 2), spacing: .spacingMD) {
            ForEach(items, id: \.0) { item in
                GNCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.0)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.textSecondary)
                        Text(item.1)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.textPrimary)
                    }
                }
            }
        }
    }

    private var heartRateChartSection: some View {
        GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("心率时间线")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)

                if isLoading {
                    GNSkeleton(height: 180, cornerRadius: .radiusLG)
                } else if heartRateSamples.isEmpty {
                    Text("这次训练没有可用的心率样本。")
                        .foregroundStyle(Color.textSecondary)
                } else {
                    Chart(heartRateSamples, id: \.date) { sample in
                        AreaMark(
                            x: .value("时间", sample.date),
                            y: .value("心率", sample.bpm)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.brandAccent.opacity(0.25), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("时间", sample.date),
                            y: .value("心率", sample.bpm)
                        )
                        .foregroundStyle(Color.brandPrimary)
                    }
                    .frame(height: 180)
                }
            }
        }
    }

    private var zonesSection: some View {
        let zones = zoneRows
        return GNCard {
            VStack(alignment: .leading, spacing: .spacingMD) {
                Text("心率区间")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)

                ForEach(zones, id: \.title) { zone in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(zone.icon)
                            Text(zone.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color.textPrimary)
                            Spacer()
                            Text("\(Int(zone.minutes.rounded())) 分钟")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color.textSecondary)
                        }

                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.backgroundSecondary)
                                Capsule()
                                    .fill(zone.color)
                                    .frame(width: max(8, proxy.size.width * zone.progress))
                            }
                        }
                        .frame(height: 10)
                    }
                }
            }
        }
    }

    private var sourceBadge: some View {
        GNCard {
            HStack(spacing: .spacingSM) {
                Image(systemName: workout.device == nil ? "pencil.circle.fill" : "applewatch")
                    .foregroundStyle(Color.brandPrimary)
                Text(workout.device == nil ? "手动记录或无设备来源" : "由 Apple Watch 追踪")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
            }
        }
    }

    private func loadDetails() async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let heart = healthKitService.fetchHeartRateSamples(during: workout)
            async let mark = healthKitService.fetchWorkoutMilestone(type: workout.workoutActivityType, workout: workout)
            heartRateSamples = try await heart
            milestone = try await mark
        } catch {
            heartRateSamples = []
            milestone = (0, 0)
        }
    }

    private var caloriesBurned: Double {
        workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()) ?? 0
    }

    private var durationText: String {
        let minutes = Int(workout.duration / 60)
        let seconds = Int(workout.duration) % 60
        return "\(minutes):" + String(format: "%02d", seconds)
    }

    private var averageHeartRate: Double? {
        guard heartRateSamples.isEmpty == false else { return nil }
        return heartRateSamples.map(\.bpm).reduce(0, +) / Double(heartRateSamples.count)
    }

    private var maxHeartRate: Double? {
        heartRateSamples.map(\.bpm).max()
    }

    private var intensityText: String {
        guard let averageHeartRate else { return "--" }
        let score = maxHeartRateEstimate == 0 ? 0 : (averageHeartRate / maxHeartRateEstimate) * 10
        return String(format: "%.1f 中度", score)
    }

    private var equivalentText: String {
        let minutes = Int((caloriesBurned / 7.0).rounded())
        return "\(max(1, minutes)) 分钟快走"
    }

    private var averageHeartRateText: String {
        guard let averageHeartRate else { return "--" }
        return "\(Int(averageHeartRate.rounded())) BPM"
    }

    private var maxHeartRateText: String {
        guard let maxHeartRate else { return "--" }
        return "\(Int(maxHeartRate.rounded())) BPM"
    }

    private var maxHeartRateEstimate: Double {
        let age = estimatedAge
        return max(120, 220 - Double(age))
    }

    private var estimatedAge: Int {
        guard let birthDate = userProfile?.birthDate else { return 30 }
        return max(12, Calendar.current.dateComponents([.year], from: birthDate, to: .now).year ?? 30)
    }

    private var breakdown: HRZoneBreakdown {
        HRZoneBreakdown.calculate(from: heartRateSamples, maxHR: maxHeartRateEstimate)
    }

    private var zoneRows: [(icon: String, title: String, color: Color, minutes: Double, progress: Double)] {
        let total = max(1, breakdown.totalMinutes)
        return [
            ("⚪️", "区间1 轻松", Color.gray.opacity(0.6), breakdown.zone1Minutes, breakdown.zone1Minutes / total),
            ("🔵", "区间2 热身活动", Color.info.opacity(0.8), breakdown.zone2Minutes, breakdown.zone2Minutes / total),
            ("🟡", "区间3 燃脂减肥", Color.warning.opacity(0.85), breakdown.zone3Minutes, breakdown.zone3Minutes / total),
            ("🟠", "区间4 有氧健身", Color.orange.opacity(0.9), breakdown.zone4Minutes, breakdown.zone4Minutes / total),
            ("🔴", "峰值极限", Color.negative.opacity(0.9), breakdown.peakMinutes, breakdown.peakMinutes / total)
        ]
    }

    private var activityEmoji: String {
        switch workout.workoutActivityType {
        case .running, .walking, .cycling:
            "🏃"
        case .yoga, .cooldown:
            "🧘"
        case .traditionalStrengthTraining, .functionalStrengthTraining:
            "🏋️"
        default:
            "🔥"
        }
    }

    private var activityName: String {
        switch workout.workoutActivityType {
        case .running:
            "跑步"
        case .walking:
            "步行"
        case .cycling:
            "骑行"
        case .yoga:
            "瑜伽"
        case .traditionalStrengthTraining, .functionalStrengthTraining:
            "力量训练"
        case .cooldown:
            "恢复训练"
        default:
            "运动"
        }
    }

    private var dateRangeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日  HH:mm"
        let start = formatter.string(from: workout.startDate)
        formatter.dateFormat = "HH:mm"
        let end = formatter.string(from: workout.endDate)
        return "\(start)–\(end)"
    }
}
#endif
