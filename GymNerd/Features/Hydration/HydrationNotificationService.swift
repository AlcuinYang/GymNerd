// GymNerd · Hydration · 饮水提醒服务
import Foundation
import UserNotifications

struct HydrationNotificationService {
    private let center = UNUserNotificationCenter.current()

    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    func scheduleReminders(profile: UserProfile, consumedTodayMl: Int) async {
        center.removePendingNotificationRequests(withIdentifiers: reminderIdentifiers())

        guard profile.hydrationReminderEnabled, consumedTodayMl < profile.dailyWaterGoalMl else { return }
        guard await requestAuthorizationIfNeeded() else { return }

        let intervalMinutes = max(30, profile.hydrationReminderIntervalMin)
        let remaining = max(0, profile.dailyWaterGoalMl - consumedTodayMl)
        let startMinutes = max(0, min(23, profile.hydrationReminderStartHour)) * 60
        let endMinutes = max(startMinutes, max(0, min(23, profile.hydrationReminderEndHour)) * 60)
        let offsets = stride(from: startMinutes, through: endMinutes, by: intervalMinutes)

        for totalMinutes in offsets {
            let content = UNMutableNotificationContent()
            content.title = "GymNerd"
            content.body = reminderPool(remainingMl: remaining, intervalMinutes: intervalMinutes).randomElement() ?? "距离上次喝水已超过\(max(1, intervalMinutes / 60))小时，补充一杯吧"
            content.sound = .default

            var components = DateComponents()
            components.hour = totalMinutes / 60
            components.minute = totalMinutes % 60

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(identifier: "hydration-\(totalMinutes)", content: content, trigger: trigger)
            try? await add(request)
        }
    }

    func resetCountdownAfterHydration(profile: UserProfile, consumedTodayMl: Int) async {
        await scheduleReminders(profile: profile, consumedTodayMl: consumedTodayMl)
    }

    private func reminderIdentifiers() -> [String] {
        stride(from: 0, through: 24 * 60, by: 15).map { "hydration-\($0)" }
    }

    private func reminderPool(remainingMl: Int, intervalMinutes: Int) -> [String] {
        [
            "距离上次喝水已超过\(max(1, intervalMinutes / 60))小时，补充一杯吧",
            "今天还差 \(remainingMl)ml，keep going",
            "训练结束后别忘了补水",
            "下午容易忘记喝水，现在来一杯？"
        ]
    }

    private func add(_ request: UNNotificationRequest) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            center.add(request) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }
}
