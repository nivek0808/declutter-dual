import SwiftData
import SwiftUI
import UnstuffCore
#if ENABLE_SCREEN_TIME_LOCK
import FamilyControls
#endif

struct SettingsView: View {
    let profile: UserProfile
    let items: [DeclutteredItem]
    let skips: [SkipEvent]
    @Binding var showPaywall: Bool
    let onStateMutated: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared
    @State private var screenTime = ScreenTimeBridge.shared
    @State private var soundEngine = SoundEngine.shared

    @State private var showResetConfirm = false
    @State private var showAppPicker = false
    @State private var pendingDisableReason: DisableAppLockReason?

    private enum DisableAppLockReason: Identifiable {
        case turnOffToggle
        case unlockNow
        case switchToClutterTax

        var id: Int {
            switch self {
            case .turnOffToggle: 1
            case .unlockNow: 2
            case .switchToClutterTax: 3
            }
        }
    }

    private var dayNumber: Int {
        ChallengeRules.dayNumber(startDate: profile.startDate)
    }

    private var progress: ChallengeProgressSnapshot {
        let loggedByDay = Dictionary(grouping: items, by: \.dayNumber)
            .mapValues { $0.reduce(0) { $0 + $1.quantity } }
        return ChallengeRules.evaluateProgress(
            mode: profile.challengeMode,
            currentDay: dayNumber,
            dailyTidyGoal: profile.dailyTidyGoal,
            loggedByDay: loggedByDay,
            skippedDays: Set(skips.map(\.dayNumber))
        )
    }

    private var clearedDaySet: Set<Int> {
        progress.clearedDays
    }

    private var streakCount: Int {
        progress.streakCount
    }

    private var unlockedShell: KipShellStage {
        KipStateEngine.shellStage(forCompletedDays: clearedDaySet.count)
    }

    private var morningScheduleDate: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: profile.morningLockHour,
                    minute: profile.morningLockMinute,
                    second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                profile.morningLockHour = comps.hour ?? 8
                profile.morningLockMinute = comps.minute ?? 0
                try? modelContext.save()
                if screenTime.isAppLockEnabled && store.isPro {
                    screenTime.scheduleDailyMorningLock(hour: profile.morningLockHour, minute: profile.morningLockMinute)
                }
                onStateMutated()
            }
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        shellGallerySection
                        appLockSection
                        rulesSection
                        proSection
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                screenTime.refreshStatus()
            }
            .alert("Start a Fresh Season?", isPresented: $showResetConfirm) {
                Button("Reset to Day 1", role: .destructive) {
                    profile.startDate = Date()
                    profile.missionSwapOffset = 0
                    try? modelContext.save()
                    onStateMutated()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This restarts your day counter to Day 1 while keeping your Clutter Receipt archive intact.")
            }
            .sheet(item: $pendingDisableReason) { reason in
                AppLockGuiltSheet(
                    shell: unlockedShell,
                    lockedCount: screenTime.isShieldingActive ? screenTime.selectedAppCount : 0,
                    isSwitchingToTax: reason == .switchToClutterTax,
                    onKeepOn: {
                        // User chose Kip! Keep App Lock armed.
                    },
                    onConfirmDisable: {
                        performReliableDisable(for: reason)
                    }
                )
                .presentationDetents([.large])
            }
            #if ENABLE_SCREEN_TIME_LOCK
            .familyActivityPicker(isPresented: $showAppPicker, selection: $screenTime.activitySelection)
            .onChange(of: screenTime.selectedAppCount) { _, newCount in
                if newCount > 0 && screenTime.isAuthorized && store.isPro {
                    profile.accountabilityStyle = .appLock
                    try? modelContext.save()
                    screenTime.scheduleDailyMorningLock(hour: profile.morningLockHour, minute: profile.morningLockMinute)
                    onStateMutated()
                } else if newCount == 0 {
                    screenTime.disableAppLock()
                    profile.isAppLockShielded = false
                    try? modelContext.save()
                    onStateMutated()
                }
            }
            #endif
        }
    }

    // MARK: - Kip Shell Evolution Gallery

    private var shellGallerySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("KIP'S SHELL EVOLUTION")
                .font(.caption.weight(.heavy))
                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(KipShellStage.allCases) { stage in
                        let proLocked = ChallengeRules.requiresPro(forShell: stage, isPro: store.isPro)
                        let isUnlocked = (stage <= unlockedShell) && !proLocked
                        Button {
                            if proLocked {
                                HapticsAndAudio.shared.playTap()
                                showPaywall = true
                            } else if isUnlocked {
                                HapticsAndAudio.shared.playKipBoop()
                            }
                        } label: {
                            SolidContentCard(cornerRadius: 22, padding: 14) {
                                VStack(spacing: 8) {
                                    KipMascotView(
                                        shell: stage,
                                        mood: isUnlocked ? .zen : .suspicious,
                                        size: 108,
                                        interactive: false
                                    )
                                    .opacity(isUnlocked ? 1.0 : 0.42)
                                    .saturation(isUnlocked ? 1.0 : 0.25)

                                    Text(stage.title)
                                        .font(.system(.footnote, design: .rounded, weight: .bold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        .multilineTextAlignment(.center)
                                        .lineLimit(2)

                                    Text(proLocked ? "PRO · Day \(stage.unlockDay)" : (isUnlocked ? "Unlocked" : "Day \(stage.unlockDay)"))
                                        .font(.caption2.weight(.heavy))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(
                                            (proLocked ? UnstuffTheme.coral : (isUnlocked ? UnstuffTheme.sage : UnstuffTheme.mutedInk(for: colorScheme))).opacity(0.14),
                                            in: Capsule()
                                        )
                                        .foregroundStyle(proLocked ? UnstuffTheme.coral : (isUnlocked ? UnstuffTheme.sage : UnstuffTheme.mutedInk(for: colorScheme)))
                                }
                                .frame(width: 136)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - App Lock (Pro-Only + Live Synced Shield + Reliable Disable w/ Kip Guilt Sheet)

    private var appLockSection: some View {
        SolidContentCard(cornerRadius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("App Lock (Declutter to Unlock)", systemImage: "lock.shield.fill")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Spacer()
                    Text(appLockStatusBadge)
                        .font(.caption2.weight(.heavy))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(appLockBadgeColor.opacity(0.18), in: Capsule())
                        .foregroundStyle(appLockBadgeColor)
                }

                if !store.isPro {
                    Text("Lock TikTok, Instagram, and distracting apps every morning until you tidy today's spot. Included in your 7-day free trial.")
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                    Button {
                        HapticsAndAudio.shared.playTap()
                        showPaywall = true
                    } label: {
                        Label("Unlock App Lock (7-Day Free Trial)", systemImage: "sparkles")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .foregroundStyle(.white)
                    }
                    .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                } else {
                    Text(screenTime.statusMessage)
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                    if screenTime.isEntitlementEnabled {
                        if !screenTime.isAuthorized {
                            Button {
                                HapticsAndAudio.shared.playTap()
                                Task { await screenTime.requestAuthorization() }
                            } label: {
                                Label("Connect Screen Time", systemImage: "checkmark.shield.fill")
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .foregroundStyle(.white)
                            }
                            .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                        } else {
                            // Master App Lock switch (with Kip guilt sheet when turning off!)
                            if screenTime.selectedAppCount > 0 {
                                Toggle("Daily App Lock Active", isOn: Binding(
                                    get: { screenTime.isAppLockEnabled || screenTime.isShieldingActive },
                                    set: { newValue in
                                        if newValue {
                                            HapticsAndAudio.shared.playTap()
                                            profile.accountabilityStyle = .appLock
                                            try? modelContext.save()
                                            screenTime.scheduleDailyMorningLock(
                                                hour: profile.morningLockHour,
                                                minute: profile.morningLockMinute
                                            )
                                            onStateMutated()
                                        } else {
                                            pendingDisableReason = .turnOffToggle
                                        }
                                    }
                                ))
                                .tint(UnstuffTheme.coral)
                            }

                            HStack(spacing: 10) {
                                Button {
                                    HapticsAndAudio.shared.playTap()
                                    showAppPicker = true
                                } label: {
                                    Label(
                                        screenTime.selectedAppCount == 0 ? "Choose Apps to Lock" : "Edit Apps (\(screenTime.selectedAppCount))",
                                        systemImage: "apps.iphone"
                                    )
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .foregroundStyle(.white)
                                }
                                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                                if screenTime.selectedAppCount > 0 {
                                    Button {
                                        HapticsAndAudio.shared.playTap()
                                        if screenTime.isShieldingActive {
                                            pendingDisableReason = .unlockNow
                                        } else {
                                            profile.accountabilityStyle = .appLock
                                            screenTime.applyShield()
                                            profile.isAppLockShielded = true
                                            try? modelContext.save()
                                            onStateMutated()
                                        }
                                    } label: {
                                        Text(screenTime.isShieldingActive ? "Unlock" : "Lock Now")
                                            .font(.subheadline.weight(.bold))
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 12)
                                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                    }
                                    .glassEffect(.regular.interactive(), in: Capsule())
                                }
                            }

                            if screenTime.selectedAppCount > 0 && (screenTime.isAppLockEnabled || screenTime.isShieldingActive) {
                                DatePicker(
                                    "Daily Morning Lock",
                                    selection: morningScheduleDate,
                                    displayedComponents: .hourAndMinute
                                )
                                .font(.subheadline.weight(.medium))
                                .padding(.top, 4)
                            }
                        }
                    }
                }
            }
        }
    }

    private var appLockStatusBadge: String {
        if !store.isPro { return "PRO" }
        if !screenTime.isAuthorized { return "SETUP" }
        if screenTime.isShieldingActive { return "LOCKED" }
        if screenTime.isAppLockEnabled && screenTime.selectedAppCount > 0 { return "ARMED" }
        return "OFF"
    }

    private var appLockBadgeColor: Color {
        if !store.isPro || screenTime.isShieldingActive { return UnstuffTheme.coral }
        if screenTime.isAppLockEnabled && screenTime.selectedAppCount > 0 { return UnstuffTheme.sage }
        return UnstuffTheme.mutedInk(for: colorScheme)
    }

    private func performReliableDisable(for reason: DisableAppLockReason) {
        switch reason {
        case .unlockNow:
            // Clear active shields immediately while keeping morning schedule armed if desired, OR disable cleanly
            screenTime.removeShield()
            profile.isAppLockShielded = false
        case .turnOffToggle:
            screenTime.disableAppLock()
            profile.isAppLockShielded = false
        case .switchToClutterTax:
            screenTime.disableAppLock()
            profile.isAppLockShielded = false
            profile.accountabilityStyle = .clutterTax
        }
        try? modelContext.save()
        onStateMutated()
    }

    // MARK: - Pace, Accountability, Audio & Streak-Locked Clutter Tax

    private var rulesSection: some View {
        SolidContentCard(cornerRadius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Text("PACE, ACCOUNTABILITY & SOUND")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                VStack(spacing: 8) {
                    ForEach(ChallengeMode.allCases) { mode in
                        let active = profile.challengeMode == mode
                        let proLocked = ChallengeRules.requiresPro(forMode: mode, isPro: store.isPro)
                        Button {
                            HapticsAndAudio.shared.playTap()
                            if proLocked {
                                showPaywall = true
                            } else {
                                profile.challengeMode = mode
                                try? modelContext.save()
                                onStateMutated()
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: mode.symbolName)
                                    .foregroundStyle(active ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 6) {
                                        Text(mode.title)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        if proLocked {
                                            Text("PRO")
                                                .font(.system(size: 9, weight: .heavy, design: .rounded))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                                                .foregroundStyle(UnstuffTheme.coral)
                                        }
                                    }
                                    Text(mode.badgeText)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                }
                                Spacer()
                                Image(systemName: proLocked ? "lock.fill" : (active ? "checkmark.circle.fill" : "circle"))
                                    .foregroundStyle((active || proLocked) ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme).opacity(0.35))
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(active ? UnstuffTheme.coral.opacity(0.10) : UnstuffTheme.canvas(for: colorScheme))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Accountability Engine")
                        .font(.subheadline.weight(.semibold))
                    Text(store.isPro
                         ? "Switch anytime — Unstuff Pro covers both modes."
                         : "Clutter Tax is free forever. App Lock unlocks with Pro (7-day free trial).")
                        .font(.caption)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    Picker("Accountability", selection: Binding(
                        get: { profile.accountabilityStyle },
                        set: { newStyle in
                            if newStyle == .appLock && !store.isPro {
                                HapticsAndAudio.shared.playTap()
                                showPaywall = true
                                return
                            }
                            if newStyle == .clutterTax && (screenTime.isAppLockEnabled || screenTime.isShieldingActive) {
                                pendingDisableReason = .switchToClutterTax
                                return
                            }
                            HapticsAndAudio.shared.playTap()
                            profile.accountabilityStyle = newStyle
                            if newStyle == .clutterTax {
                                screenTime.disableAppLock()
                                profile.isAppLockShielded = false
                            } else if screenTime.isAuthorized && screenTime.selectedAppCount > 0 {
                                screenTime.scheduleDailyMorningLock(
                                    hour: profile.morningLockHour,
                                    minute: profile.morningLockMinute
                                )
                            }
                            try? modelContext.save()
                            onStateMutated()
                        }
                    )) {
                        ForEach(AccountabilityStyle.allCases) { style in
                            Text(style.shortTitle).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Divider()

                Toggle("Cozy Background Music", isOn: $soundEngine.musicEnabled)
                    .tint(UnstuffTheme.coral)

                Toggle("Sound Effects (Kip Pops & Chimes)", isOn: $soundEngine.isEnabled)
                    .tint(UnstuffTheme.coral)
                    .onChange(of: soundEngine.isEnabled) { _, on in
                        if on {
                            HapticsAndAudio.shared.playKipBoop()
                        }
                    }

                Divider()

                // Streak-Locked Clutter Tax Tier
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Streak Clutter Tax Stake")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        if streakCount > 0 {
                            Label("LOCKED", systemImage: "lock.fill")
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                                .foregroundStyle(UnstuffTheme.coral)
                        }
                    }
                    Text(streakCount > 0
                         ? "Locked at \(profile.preferredSkipTier.shortPrice) for your \(streakCount)-day streak. Adjustable when starting fresh."
                         : "Set your stake before your streak begins — locked for the entire streak ($0 extra when on track).")
                        .font(.caption)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    Picker("Skip Tier", selection: Binding(
                        get: { profile.preferredSkipTier },
                        set: {
                            HapticsAndAudio.shared.playTap()
                            profile.preferredSkipTier = $0
                            try? modelContext.save()
                            onStateMutated()
                        }
                    )) {
                        ForEach(SkipTier.allCases) { tier in
                            Text(tier.shortPrice).tag(tier)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(streakCount > 0)
                    .opacity(streakCount > 0 ? 0.55 : 1.0)
                }

                Divider()

                // Implementation Intention: Daily Routine Anchor
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Daily Routine Trigger")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(profile.triggerAnchor.timeLabel)
                            .font(.system(.caption, design: .rounded, weight: .heavy))
                            .foregroundStyle(UnstuffTheme.coral)
                    }
                    Text("Anchors Kip's daily cue to an existing routine so you follow through without willpower.")
                        .font(.caption)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(DailyTriggerAnchor.allCases) { anchor in
                            let active = profile.triggerAnchor == anchor
                            Button {
                                HapticsAndAudio.shared.playTap()
                                profile.triggerAnchor = anchor
                                try? modelContext.save()
                                onStateMutated()
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: anchor.symbolName)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(active ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                                    Text(anchor.shortLabel)
                                        .font(.system(.caption, design: .rounded, weight: .bold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(active ? UnstuffTheme.coral.opacity(0.12) : UnstuffTheme.canvas(for: colorScheme))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(active ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme), lineWidth: active ? 1.5 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Toggle("Daily Routine & Evening Nudges", isOn: Binding(
                    get: { profile.remindersEnabled },
                    set: { newValue in
                        Task {
                            if newValue {
                                let ok = await NotificationScheduler.shared.requestAuthorization()
                                profile.remindersEnabled = ok
                            } else {
                                profile.remindersEnabled = false
                            }
                            try? modelContext.save()
                            onStateMutated()
                        }
                    }
                ))
                .tint(UnstuffTheme.coral)

                Toggle("Lock Screen Live Activity", isOn: Binding(
                    get: { profile.liveActivityEnabled },
                    set: { newValue in
                        HapticsAndAudio.shared.playTap()
                        profile.liveActivityEnabled = newValue
                        try? modelContext.save()
                        if !newValue {
                            Task { await LiveActivityController.shared.endAll() }
                        }
                        onStateMutated()
                    }
                ))
                .tint(UnstuffTheme.coral)

                Button("Start New Season (Reset Day Counter)") {
                    HapticsAndAudio.shared.playTap()
                    showResetConfirm = true
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(UnstuffTheme.coral)
            }
        }
    }

    // MARK: - Unstuff Pro & Legal

    private var proSection: some View {
        SolidContentCard(cornerRadius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.isPro ? "Unstuff Pro Active" : "Upgrade to Unstuff Pro")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                        Text(store.isPro ? "App Lock, unlimited AI Room Scans, all 5 Kip shells & exports active." : "7-day free trial, then $19.99/yr or $1.99/mo.")
                            .font(.caption)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    }
                    Spacer()
                    if !store.isPro {
                        Button("Upgrade") {
                            HapticsAndAudio.shared.playTap()
                            showPaywall = true
                        }
                        .font(.footnote.weight(.bold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .foregroundStyle(.white)
                        .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                    }
                }

                Divider()

                HStack(spacing: 16) {
                    Button("Restore Purchases") {
                        Task { await store.restorePurchases() }
                    }
                    Spacer()
                    Link("Privacy", destination: URL(string: "https://nivek0808.github.io/declutter-dual/privacy.html")!)
                    Link("Terms", destination: URL(string: "https://nivek0808.github.io/declutter-dual/terms.html")!)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
            }
        }
    }
}
