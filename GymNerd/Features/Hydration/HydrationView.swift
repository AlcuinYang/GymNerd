// GymNerd · Hydration · 饮水记录与提醒
import SwiftUI
import SwiftData

struct HydrationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \HydrationLog.date, order: .reverse) private var hydrationLogs: [HydrationLog]
    @Query private var profiles: [UserProfile]
    @State private var isScheduling = false

    private let calendar = Calendar.current

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: .spacingLG) {
                    GNCard {
                        VStack(spacing: .spacingLG) {
                            HStack {
                                GNChip(title: "今日补水", tint: Color.brandLight, foreground: Color.brandPrimary)
                                Spacer()
                                Text(progressLabel)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.textSecondary)
                            }

                            ZStack {
                                Circle()
                                    .stroke(Color.backgroundSecondary, lineWidth: 16)
                                Circle()
                                    .trim(from: 0, to: min(progress, 1))
                                    .stroke(Color.brandPrimary, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                VStack(spacing: .spacingXS) {
                                    Text("\(todayHydrationMl)")
                                        .font(.system(size: 36, weight: .bold, design: .rounded))
                                    Text("/ \(waterGoalMl) ml")
                                        .foregroundStyle(Color.textSecondary)
                                }
                            }
                            .frame(width: 220, height: 220)

                            HStack(spacing: .spacingSM) {
                                quickAddButton(200)
                                quickAddButton(300)
                                quickAddButton(500)
                            }
                        }
                    }

                    GNCard {
                        VStack(alignment: .leading, spacing: .spacingMD) {
                            HStack {
                                Text("提醒设置")
                                    .font(.system(size: 20, weight: .semibold))
                                Spacer()
                                if isScheduling {
                                    SwiftUI.ProgressView()
                                        .controlSize(.small)
                                }
                            }
                            Toggle("开启饮水提醒", isOn: reminderEnabledBinding)
                                .tint(Color.brandPrimary)
                            Text("每 \(activeProfile?.hydrationReminderIntervalMin ?? 60) 分钟提醒一次，时间窗 \(formattedHour(activeProfile?.hydrationReminderStartHour ?? 8)):00 - \(formattedHour(activeProfile?.hydrationReminderEndHour ?? 22)):00")
                                .font(.footnote)
                                .foregroundStyle(Color.textSecondary)
                        }
                    }

                    GNCard {
                        VStack(alignment: .leading, spacing: .spacingMD) {
                            Text("今日记录")
                                .font(.system(size: 20, weight: .semibold))
                            if todayLogs.isEmpty {
                                Text("今天还没有饮水记录")
                                    .foregroundStyle(Color.textSecondary)
                            } else {
                                ForEach(todayLogs, id: \.persistentModelID) { log in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(log.amountMl) ml")
                                            Text(log.date.formatted(date: .omitted, time: .shortened))
                                                .font(.footnote)
                                                .foregroundStyle(Color.textSecondary)
                                        }
                                        Spacer()
                                        Text(log.source.displayName)
                                            .font(.footnote)
                                            .foregroundStyle(Color.textSecondary)
                                    }
                                    if log.persistentModelID != todayLogs.last?.persistentModelID {
                                        Divider()
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, .spacingLG)
                .padding(.vertical, .spacingLG)
            }
            .background(Color.backgroundSecondary.ignoresSafeArea())
            .navigationTitle("饮水")
            .task {
                _ = await HydrationNotificationService().requestAuthorizationIfNeeded()
            }
        }
    }

    private var activeProfile: UserProfile? { profiles.first }

    private var todayLogs: [HydrationLog] {
        hydrationLogs.filter { calendar.isDateInToday($0.date) }
    }

    private var todayHydrationMl: Int {
        todayLogs.reduce(0) { $0 + $1.amountMl }
    }

    private var waterGoalMl: Int {
        activeProfile?.dailyWaterGoalMl ?? 2000
    }

    private var progress: Double {
        waterGoalMl == 0 ? 0 : Double(todayHydrationMl) / Double(waterGoalMl)
    }

    private var reminderEnabledBinding: Binding<Bool> {
        Binding(
            get: { activeProfile?.hydrationReminderEnabled ?? false },
            set: { newValue in
                guard let profile = activeProfile else { return }
                profile.hydrationReminderEnabled = newValue
                try? modelContext.save()
                Task { await rescheduleNotifications() }
            }
        )
    }

    private func quickAddButton(_ amount: Int) -> some View {
        Button("+\(amount)ml") {
            addWater(amount)
        }
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(Color.brandPrimary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, .spacingMD)
        .background(Color.brandLight)
        .clipShape(Capsule())
    }

    private func addWater(_ amount: Int) {
        let log = HydrationLog(date: .now, amountMl: amount, source: .manual)
        modelContext.insert(log)
        try? modelContext.save()
        Task {
            try? await HealthKitService().writeDietaryWater(Double(amount), date: log.date)
            await rescheduleNotifications()
        }
    }

    @MainActor
    private func rescheduleNotifications() async {
        guard let profile = activeProfile else { return }
        isScheduling = true
        defer { isScheduling = false }
        await HydrationNotificationService().scheduleReminders(profile: profile, consumedTodayMl: todayHydrationMl)
    }

    private func formattedHour(_ hour: Int) -> String {
        String(format: "%02d", hour)
    }

    private var progressLabel: String {
        switch progress {
        case ..<0.4: "进度偏低"
        case ..<0.85: "进行中"
        case ...1.05: "接近目标"
        default: "已达成"
        }
    }
}
