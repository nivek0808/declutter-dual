# Enabling Screen Time App Lock (`Family Controls`)

Apple requires manual **Family Controls (Distribution)** approval for every bundle ID that uses `FamilyControls`, `ManagedSettings`, or `DeviceActivity` before TestFlight or App Store upload.

## Submit These 4 Bundle IDs Today (5 Minutes)
Open Apple's Family Controls Distribution Request Form while signed in as your Apple Developer Account Holder:
https://developer.apple.com/contact/request/family-controls-distribution

Submit requests for:
1. `com.kevin.unstuff` (Main iOS App)
2. `com.kevin.unstuff.monitor` (`DeviceActivityMonitor` extension)
3. `com.kevin.unstuff.shield-config` (`ShieldConfiguration` extension)
4. `com.kevin.unstuff.shield-action` (`ShieldAction` extension)

**Suggested Use-Case Description (copy/paste):**
> Unstuff is a personal digital wellbeing and daily decluttering habit app for individual adult users (not parental controls). Users optionally choose distracting apps (such as social media) to shield each morning until they complete their daily decluttering goal inside Unstuff. Users can disable the shield at any time for free or after completing their daily habit. No Screen Time usage data ever leaves the user's device, and there is no analytics, advertising, or backend server.

## Flipping App Lock ON Once Approved
1. In Apple Developer Portal → Identifiers, enable **Family Controls (Distribution)** under Additional Capabilities for all 4 bundle IDs.
2. Add `com.apple.developer.family-controls` (`true`) to `App/Unstuff.entitlements` and the 3 Screen Time extension entitlements.
3. Add `-DENABLE_SCREEN_TIME_LOCK` to `OTHER_SWIFT_FLAGS` in `project.yml` and attach the 3 targets (`UnstuffMonitor`, `UnstuffShieldConfig`, `UnstuffShieldAction`).
4. Add the 3 bundle IDs to `codemagic.yaml`'s `app-store-connect fetch-signing-files` block using the same permanent `CERTIFICATE_PRIVATE_KEY`.
