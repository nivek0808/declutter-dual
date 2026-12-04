#if ENABLE_SCREEN_TIME_LOCK
import ManagedSettings
import ManagedSettingsUI
import UIKit
import UnstuffCore

/// Custom iOS Shield screen shown when the user opens a locked app (e.g. TikTok/Instagram)
/// before completing today's declutter quota.
final class UnstuffShieldConfiguration: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeKipShield(appName: application.localizedDisplayName ?? "this app")
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        makeKipShield(appName: application.localizedDisplayName ?? "this app")
    }

    private func makeKipShield(appName: String) -> ShieldConfiguration {
        let snapshot = SharedSnapshot.load()
        let remaining = max(1, snapshot.remainingToday)
        let noun = remaining == 1 ? "item" : "items"

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterial,
            backgroundColor: UIColor(red: 0.980, green: 0.965, blue: 0.941, alpha: 0.95),
            title: ShieldConfiguration.Label(
                text: "Kip locked \(appName)",
                color: UIColor(red: 0.12, green: 0.10, blue: 0.09, alpha: 1.0)
            ),
            subtitle: ShieldConfiguration.Label(
                text: "Unstuff \(remaining) \(noun) to unlock for today — or pay your \(snapshot.preferredSkipTier.shortPrice) Clutter Tax.",
                color: UIColor(red: 0.40, green: 0.36, blue: 0.33, alpha: 1.0)
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: "Open Unstuff",
                color: .white
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.949, green: 0.392, blue: 0.286, alpha: 1.0),
            secondaryButtonLabel: ShieldConfiguration.Label(
                text: "Close App",
                color: UIColor(red: 0.45, green: 0.41, blue: 0.37, alpha: 1.0)
            )
        )
    }
}
#endif
