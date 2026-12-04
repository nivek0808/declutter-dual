import Foundation
import ManagedSettings
import UnstuffCore
import UserNotifications

/// Handles button taps on the iOS Screen Time Shield.
/// Since iOS shield extensions cannot open URLs directly, tapping "Go Unstuff Now"
/// posts an immediate tap-to-open local notification and closes the blocked app cleanly.
final class UnstuffShieldAction: ShieldActionDelegate {
    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldButton(action: action, completionHandler: completionHandler)
    }

    override func handle(
        action: ShieldAction,
        for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldButton(action: action, completionHandler: completionHandler)
    }

    override func handle(
        action: ShieldAction,
        for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldButton(action: action, completionHandler: completionHandler)
    }

    private func handleShieldButton(
        action: ShieldAction,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        switch action {
        case .primaryButtonPressed:
            let snapshot = SharedSnapshot.load()
            let remaining = max(1, snapshot.remainingToday)
            let content = UNMutableNotificationContent()
            content.title = "Tap to open Unstuff 🦀"
            content.body = "Dissolve \(remaining) \(remaining == 1 ? "item" : "items") to unlock your apps — or pay your \(snapshot.preferredSkipTier.shortPrice) Clutter Tax."
            content.sound = .default

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.5, repeats: false)
            let request = UNNotificationRequest(
                identifier: "unstuff.shield.open.\(UUID().uuidString)",
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(request)
            completionHandler(.close)
        case .secondaryButtonPressed:
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }
}
