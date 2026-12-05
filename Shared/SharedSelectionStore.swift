import Foundation
import UnstuffCore
#if ENABLE_SCREEN_TIME_LOCK
import FamilyControls
import ManagedSettings

public enum SharedSelectionStore {
    private static let selectionKey = "unstuff.family.selection.v1"
    private static let enabledKey = "unstuff.applock.enabled.v1"

    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: SharedSnapshot.appGroupID) ?? .standard
    }

    public static func save(_ selection: FamilyActivitySelection) {
        if let data = try? PropertyListEncoder().encode(selection) {
            sharedDefaults.set(data, forKey: selectionKey)
        }
    }

    public static func load() -> FamilyActivitySelection {
        guard
            let data = sharedDefaults.data(forKey: selectionKey),
            let decoded = try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: data)
        else {
            return FamilyActivitySelection()
        }
        return decoded
    }

    public static func isAppLockEnabled() -> Bool {
        sharedDefaults.bool(forKey: enabledKey)
    }

    public static func setAppLockEnabled(_ enabled: Bool) {
        sharedDefaults.set(enabled, forKey: enabledKey)
    }

    public static func isCurrentlyShielded() -> Bool {
        let store = ManagedSettingsStore()
        let hasApps = !(store.shield.applications?.isEmpty ?? true)
        let hasCats = store.shield.applicationCategories != nil
        let hasDomains = !(store.shield.webDomains?.isEmpty ?? true)
        return hasApps || hasCats || hasDomains
    }

    public static func applyShield(using selection: FamilyActivitySelection? = nil) {
        let activeSelection = selection ?? load()
        let store = ManagedSettingsStore()
        store.shield.applications = activeSelection.applicationTokens.isEmpty
            ? nil
            : activeSelection.applicationTokens
        store.shield.applicationCategories = activeSelection.categoryTokens.isEmpty
            ? nil
            : .specific(activeSelection.categoryTokens)
        store.shield.webDomains = activeSelection.webDomainTokens.isEmpty
            ? nil
            : activeSelection.webDomainTokens
    }

    public static func clearShield() {
        let store = ManagedSettingsStore()
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
        store.clearAllSettings()
    }
}
#endif
