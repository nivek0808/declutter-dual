import Foundation
import Observation
#if ENABLE_SCREEN_TIME_LOCK
import DeviceActivity
import FamilyControls
import ManagedSettings
#endif

/// Bridges Apple's Screen Time API behind `ENABLE_SCREEN_TIME_LOCK`.
/// Ships cleanly without Family Controls distribution entitlement while Apple reviews the request,
/// then lights up full app shielding the moment `ENABLE_SCREEN_TIME_LOCK` is enabled.
@MainActor
@Observable
final class ScreenTimeBridge {
    static let shared = ScreenTimeBridge()

    var isEntitlementEnabled: Bool {
        #if ENABLE_SCREEN_TIME_LOCK
        true
        #else
        false
        #endif
    }

    var isAuthorized: Bool = false
    var isShieldingActive: Bool = false
    var selectedAppCount: Int = 0
    var statusMessage: String = "Ready when Apple approves Family Controls."

    #if ENABLE_SCREEN_TIME_LOCK
    var activitySelection = FamilyActivitySelection()
    private let store = ManagedSettingsStore()
    #endif

    private init() {
        refreshStatus()
    }

    func refreshStatus() {
        #if ENABLE_SCREEN_TIME_LOCK
        isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
        selectedAppCount = activitySelection.applicationTokens.count + activitySelection.categoryTokens.count
        statusMessage = isAuthorized
            ? (isShieldingActive ? "Apps shielded until you unstuff today's quota." : "Apps unlocked for today.")
            : "Tap to grant Screen Time access."
        #else
        isAuthorized = false
        isShieldingActive = false
        statusMessage = "Pending Apple Family Controls entitlement — Clutter Tax mode is active now."
        #endif
    }

    func requestAuthorization() async {
        #if ENABLE_SCREEN_TIME_LOCK
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            refreshStatus()
        } catch {
            statusMessage = "Screen Time authorization failed: \(error.localizedDescription)"
        }
        #else
        statusMessage = "App Lock unlocks automatically once Apple approves Family Controls."
        #endif
    }

    func applyShield() {
        #if ENABLE_SCREEN_TIME_LOCK
        guard isAuthorized else { return }
        store.shield.applications = activitySelection.applicationTokens.isEmpty ? nil : activitySelection.applicationTokens
        store.shield.applicationCategories = activitySelection.categoryTokens.isEmpty
            ? nil
            : .specific(activitySelection.categoryTokens)
        isShieldingActive = true
        refreshStatus()
        #endif
    }

    func removeShield() {
        #if ENABLE_SCREEN_TIME_LOCK
        store.clearAllSettings()
        isShieldingActive = false
        refreshStatus()
        #endif
    }
}
