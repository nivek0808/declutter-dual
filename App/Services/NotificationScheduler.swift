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
        skipTier: SkipTier,
        triggerAnchor: DailyTriggerAnchor = .afterCoffee
    ) async {
        center.removeAllPendingNotificationRequests()
        guard enabled else {
            center.removeAllDeliveredNotifications()
            try? await center.setBadgeCount(0)
            return
        }

        // Implementation Intention ("if-then") routine anchor nudge every day
        scheduleCalendarNotification(
            id: "unstuff.anchor",
            hour: triggerAnchor.defaultHour,
            minute: triggerAnchor.defaultMinute,
            title: triggerAnchor.notificationTitle,
            body: triggerAnchor.notificationBody
        )

        // Next-day fallback evening nudges so users who forget to open the app tomorrow still get streak savers!
        scheduleTomorrowReminder(
            id: "unstuff.tomorrow.1930",
            hour: 19,
            minute: 30,
            title: "Kip is peeking out of his box",
            body: "2 minutes to clear one tiny spot keeps your streak alive before midnight."
        )

        scheduleTomorrowReminder(
            id: "unstuff.tomorrow.2230",
            hour: 22,
            minute: 30,
            title: "90 minutes left today",
            body: "Grab one quick thing you don't need — snap a 10-second proof photo to save your streak."
        )

        // Clear any already-delivered notifications from Notification Center once today's goal is complete!
        guard remainingToday > 0 else {
            center.removeAllDeliveredNotifications()
            try? await center.setBadgeCount(0)
            return
        }
        let noun = remainingToday == 1 ? "item" : "items"

        scheduleTodayReminder(
            id: "unstuff.evening.19",
            hour: 19,
            minute: 0,
            title: "Day \(dayNumber): \(remainingToday) \(noun) left",
            body: "Kip is giving you the side-eye. Clear \(remainingToday) \(noun) before midnight."
        )

        scheduleTodayReminder(
            id: "unstuff.evening.22",
            hour: 22,
            minute: 0,
            title: "2 hours left before midnight",
            body: "Unstuff \(remainingToday) \(noun) now — or prepare to pay your \(skipTier.shortPrice) Clutter Tax."
        )

        scheduleTodayReminder(
            id: "unstuff.evening.2330",
            hour: 23,
            minute: 30,
            title: "30 minutes left!",
            body: "Quick save: grab \(remainingToday) \(noun) from your nightstand or junk drawer before midnight."
        )
    }

    private func scheduleTomorrowReminder(
        id: String,
        hour: Int,
        minute: Int,
        title: String,
        body: String
    ) {
        let cal = Calendar.current
        guard let tomorrow = cal.date(byAdding: .day, value: 1, to: Date()) else { return }
        var comps = cal.dateComponents([.year, .month, .day], from: tomorrow)
        comps.hour = hour
        comps.minute = minute
        guard let fireDate = cal.date(from: comps) else { return }

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate),
            repeats: false
        )
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        center.add(request)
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
