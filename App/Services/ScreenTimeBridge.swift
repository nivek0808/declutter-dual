import Foundation
import Observation
import UnstuffCore
#if ENABLE_SCREEN_TIME_LOCK
import DeviceActivity
import FamilyControls
import ManagedSettings
#endif

/// Manages Apple Screen Time (`FamilyControls`, `ManagedSettings`, `DeviceActivity`)
/// for Unstuff's "Declutter to Unlock" App Lock accountability style.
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
    var isAppLockEnabled: Bool = false
    var isShieldingActive: Bool = false
    var selectedAppCount: Int = 0
    var statusMessage: String = "Tap to connect Screen Time."

    #if ENABLE_SCREEN_TIME_LOCK
    var activitySelection: FamilyActivitySelection = SharedSelectionStore.load() {
        didSet {
            SharedSelectionStore.save(activitySelection)
            selectedAppCount = totalSelectedTokens
            if selectedAppCount == 0 {
                disableAppLock()
            } else {
                refreshStatus()
            }
        }
    }

    private var totalSelectedTokens: Int {
        activitySelection.applicationTokens.count
            + activitySelection.categoryTokens.count
            + activitySelection.webDomainTokens.count
    }

    private let activityName = DeviceActivityName("com.kevin.unstuff.dailyLock")
    #endif

    private init() {
        #if ENABLE_SCREEN_TIME_LOCK
        selectedAppCount = totalSelectedTokens
        #endif
        refreshStatus()
    }

    func refreshStatus() {
        #if ENABLE_SCREEN_TIME_LOCK
        isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
        selectedAppCount = totalSelectedTokens
        isShieldingActive = SharedSelectionStore.isCurrentlyShielded()
        isAppLockEnabled = SharedSelectionStore.isAppLockEnabled() || isShieldingActive

        if !isAuthorized {
            statusMessage = "Connect Screen Time to lock distracting apps until you unstuff."
        } else if selectedAppCount == 0 {
            statusMessage = "Screen Time connected! Pick which apps Kip should lock."
        } else if isShieldingActive {
            statusMessage = "\(selectedAppCount) \(selectedAppCount == 1 ? "app/category" : "apps & categories") locked until today's spot is cleared."
        } else if isAppLockEnabled {
            statusMessage = "\(selectedAppCount) \(selectedAppCount == 1 ? "app/category" : "apps & categories") armed for your morning lock schedule."
        } else {
            statusMessage = "App Lock is paused — your apps are unlocked."
        }
        #else
        isAuthorized = false
        isAppLockEnabled = false
        isShieldingActive = false
        statusMessage = "Pending Apple Family Controls entitlement."
        #endif
    }

    func requestAuthorization() async {
        #if ENABLE_SCREEN_TIME_LOCK
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            refreshStatus()
        } catch {
            statusMessage = "Screen Time permission declined: \(error.localizedDescription)"
        }
        #endif
    }

    func scheduleDailyMorningLock(hour: Int, minute: Int) {
        #if ENABLE_SCREEN_TIME_LOCK
        guard isAuthorized, selectedAppCount > 0 else { return }
        SharedSelectionStore.setAppLockEnabled(true)
        isAppLockEnabled = true

        let center = DeviceActivityCenter()
        center.stopMonitoring([activityName])

        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: hour, minute: minute),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true
        )
        do {
            try center.startMonitoring(activityName, during: schedule)
            refreshStatus()
        } catch {
            statusMessage = "Could not schedule App Lock: \(error.localizedDescription)"
        }
        #endif
    }

    func applyShield() {
        #if ENABLE_SCREEN_TIME_LOCK
        guard isAuthorized, selectedAppCount > 0 else { return }
        SharedSelectionStore.setAppLockEnabled(true)
        SharedSelectionStore.save(activitySelection)
        SharedSelectionStore.applyShield(using: activitySelection)
        isAppLockEnabled = true
        isShieldingActive = true
        refreshStatus()
        #endif
    }

    func removeShield() {
        #if ENABLE_SCREEN_TIME_LOCK
        SharedSelectionStore.clearShield()
        isShieldingActive = false
        refreshStatus()
        #endif
    }

    /// Completely turns off App Lock: clears all active Screen Time shields AND stops the daily morning monitor.
    func disableAppLock() {
        #if ENABLE_SCREEN_TIME_LOCK
        SharedSelectionStore.setAppLockEnabled(false)
        DeviceActivityCenter().stopMonitoring([activityName])
        SharedSelectionStore.clearShield()
        isAppLockEnabled = false
        isShieldingActive = false
        refreshStatus()
        #endif
    }
}
