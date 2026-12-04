import ManagedSettings
import ManagedSettingsUI
import UIKit
import UnstuffCore

/// Custom iOS Screen Time Shield overlay starring Kip's playful accountability nudge.
final class UnstuffShieldConfiguration: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeKipShield(targetName: application.localizedDisplayName ?? "this app")
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        makeKipShield(targetName: application.localizedDisplayName ?? category.localizedDisplayName ?? "this app")
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeKipShield(targetName: webDomain.domain ?? "this site")
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        makeKipShield(targetName: webDomain.domain ?? category.localizedDisplayName ?? "this site")
    }

    private func makeKipShield(targetName: String) -> ShieldConfiguration {
        let snapshot = SharedSnapshot.load()
        let remaining = max(1, snapshot.remainingToday)
        let noun = remaining == 1 ? "item" : "items"

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterial,
            backgroundColor: UIColor(red: 0.980, green: 0.965, blue: 0.941, alpha: 0.96),
            title: ShieldConfiguration.Label(
                text: "Kip locked \(targetName) 🦀",
                color: UIColor(red: 0.12, green: 0.10, blue: 0.09, alpha: 1.0)
            ),
            subtitle: ShieldConfiguration.Label(
                text: "Unstuff \(remaining) \(noun) to unlock for today — or open Unstuff to pay your \(snapshot.preferredSkipTier.shortPrice) Clutter Tax.",
                color: UIColor(red: 0.40, green: 0.36, blue: 0.33, alpha: 1.0)
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: "Go Unstuff Now",
                color: .white
            ),
            primaryButtonBackgroundColor: UIColor(red: 0.949, green: 0.392, blue: 0.286, alpha: 1.0),
            secondaryButtonLabel: ShieldConfiguration.Label(
                text: "Close",
                color: UIColor(red: 0.45, green: 0.41, blue: 0.37, alpha: 1.0)
            )
        )
    }
}
