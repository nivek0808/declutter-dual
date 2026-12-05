import DeviceActivity
import FamilyControls
import ManagedSettings
import UnstuffCore

/// Runs on the user's daily morning schedule to automatically shield selected distracting apps
/// until today's Unstuff declutter quota is cleared (or Clutter Tax is paid).
final class UnstuffDeviceActivityMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        let snapshot = SharedSnapshot.load()
        guard SharedSelectionStore.isAppLockEnabled(),
              snapshot.style == .appLock,
              !snapshot.isQuotaMet
        else {
            SharedSelectionStore.clearShield()
            return
        }
        SharedSelectionStore.applyShield()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        SharedSelectionStore.clearShield()
    }
}
