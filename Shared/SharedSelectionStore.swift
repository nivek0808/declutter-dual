import Foundation
import UnstuffCore
#if ENABLE_SCREEN_TIME_LOCK
import FamilyControls
import ManagedSettings

public enum SharedSelectionStore {
    private static let selectionKey = "unstuff.family.selection.v1"

    public static func save(_ selection: FamilyActivitySelection) {
        let defaults = UserDefaults(suiteName: SharedSnapshot.appGroupID) ?? .standard
        if let data = try? PropertyListEncoder().encode(selection) {
            defaults.set(data, forKey: selectionKey)
        }
    }

    public static func load() -> FamilyActivitySelection {
        let defaults = UserDefaults(suiteName: SharedSnapshot.appGroupID) ?? .standard
        guard
            let data = defaults.data(forKey: selectionKey),
            let decoded = try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: data)
        else {
            return FamilyActivitySelection()
        }
        return decoded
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
        store.clearAllSettings()
    }
}
#endif
