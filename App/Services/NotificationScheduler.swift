import Foundation
import UnstuffCore
import UserNotifications

@MainActor
final class NotificationScheduler {
    static let shared = NotificationScheduler()
    private let center = UNUserNotificationCenter.current()

    private init() {}

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func rescheduleDailyNudges(
        enabled: Bool,
        dayNumber: Int,
        remainingToday: Int,
        skipTier: SkipTier
    ) async {
        center.removeAllPendingNotificationRequests()
        guard enabled else { return }

        // Morning nudge for tomorrow (9:00 AM)
        scheduleCalendarNotification(
            id: "unstuff.morning",
            hour: 9,
            minute: 0,
            title: "Kip is awake 🦀",
            body: "New day, lighter shell. Open Unstuff and see today's quota."
        )

        // Escalating evening nudges if items still remain today
        guard remainingToday > 0 else { return }
        let noun = remainingToday == 1 ? "item" : "items"

        scheduleTodayReminder(
            id: "unstuff.evening.19",
            hour: 19,
            minute: 0,
            title: "Day \(dayNumber): \(remainingToday) \(noun) left",
            body: "Kip is giving you the side-eye. Snap \(remainingToday) \(noun) before midnight."
        )

        scheduleTodayReminder(
            id: "unstuff.evening.22",
            hour: 22,
            minute: 0,
            title: "2 hours left before midnight",
            body: "Unstuff \(remainingToday) \(noun) now — or prepare to pay the \(skipTier.shortPrice) Clutter Tax."
        )

        scheduleTodayReminder(
            id: "unstuff.evening.2330",
            hour: 23,
            minute: 30,
            title: "30 minutes left! ⏰",
            body: "Quick save: grab \(remainingToday) \(noun) from your nightstand or junk drawer before midnight."
        )
    }

    private func scheduleCalendarNotification(
        id: String,
        hour: Int,
        minute: Int,
        title: String,
        body: String
    ) {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        center.add(request)
    }

    private func scheduleTodayReminder(
        id: String,
        hour: Int,
        minute: Int,
        title: String,
        body: String
    ) {
        let now = Date()
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: now)
        comps.hour = hour
        comps.minute = minute
        guard let fireDate = Calendar.current.date(from: comps), fireDate > now else { return }

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate),
            repeats: false
        )
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        center.add(request)
    }
}
