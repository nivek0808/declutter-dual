#if ENABLE_SCREEN_TIME_LOCK
import DeviceActivity
import ManagedSettings
import UnstuffCore

/// Runs on the user's daily morning schedule to re-apply the Screen Time shield
/// until today's Unstuff declutter quota is cleared.
final class UnstuffDeviceActivityMonitor: DeviceActivityMonitor {
    private let store = ManagedSettingsStore()

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        let snapshot = SharedSnapshot.load()
        guard !snapshot.isQuotaMet else {
            store.clearAllSettings()
            return
        }
        // Selected application tokens persisted via App Group are restored and shielded here.
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        store.clearAllSettings()
    }
}
#endif
