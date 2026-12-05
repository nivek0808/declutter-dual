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

    private var clearedDayCount: Int {
        var set = Set<Int>()
        let grouped = Dictionary(grouping: items, by: \.dayNumber)
        for (day, dayItems) in grouped {
            let count = dayItems.reduce(0) { $0 + $1.quantity }
            let q = ChallengeRules.quota(mode: profile.challengeMode, dayNumber: day, dailyTidyGoal: profile.dailyTidyGoal)
            if count >= q { set.insert(day) }
        }
        for s in skips { set.insert(s.dayNumber) }
        return set.count
    }

    private var unlockedShell: KipShellStage {
        KipStateEngine.shellStage(forCompletedDays: clearedDayCount)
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
                screenTime.scheduleDailyMorningLock(hour: profile.morningLockHour, minute: profile.morningLockMinute)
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
            .navigationTitle("Shells & Rules")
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
            #if ENABLE_SCREEN_TIME_LOCK
            .familyActivityPicker(isPresented: $showAppPicker, selection: $screenTime.activitySelection)
            .onChange(of: screenTime.selectedAppCount) { _, newCount in
                if newCount > 0 && screenTime.isAuthorized {
                    profile.accountabilityStyle = .appLock
                    try? modelContext.save()
                    screenTime.scheduleDailyMorningLock(hour: profile.morningLockHour, minute: profile.morningLockMinute)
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
                        let isUnlocked = stage <= unlockedShell
                        SolidContentCard(cornerRadius: 22, padding: 14) {
                            VStack(spacing: 8) {
                                KipMascotView(
                                    shell: stage,
                                    mood: isUnlocked ? .zen : .suspicious,
                                    size: 112,
                                    interactive: isUnlocked,
                                    onTap: { HapticsAndAudio.shared.playKipBoop() }
                                )
                                .opacity(isUnlocked ? 1.0 : 0.42)
                                .saturation(isUnlocked ? 1.0 : 0.25)

                                Text(stage.title)
                                    .font(.system(.footnote, design: .rounded, weight: .bold))
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)

                                Text(isUnlocked ? "Unlocked" : "Day \(stage.unlockDay)")
                                    .font(.caption2.weight(.heavy))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(
                                        (isUnlocked ? UnstuffTheme.sage : UnstuffTheme.mutedInk(for: colorScheme)).opacity(0.14),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(isUnlocked ? UnstuffTheme.sage : UnstuffTheme.mutedInk(for: colorScheme))
                            }
                            .frame(width: 136)
                        }
                    }
                }
            }
        }
    }

    // MARK: - App Lock (Live Family Controls & Shield Controls)

    private var appLockSection: some View {
        SolidContentCard(cornerRadius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("App Lock (Declutter to Unlock)", systemImage: "lock.shield.fill")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Spacer()
                    Text(screenTime.isAuthorized ? (screenTime.isShieldingActive ? "LOCKED" : "ARMED") : "SETUP")
                        .font(.caption2.weight(.heavy))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            (screenTime.isShieldingActive ? UnstuffTheme.coral : UnstuffTheme.sage).opacity(0.18),
                            in: Capsule()
                        )
                        .foregroundStyle(screenTime.isShieldingActive ? UnstuffTheme.coral : UnstuffTheme.sage)
                }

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
                                        screenTime.removeShield()
                                        profile.isAppLockShielded = false
                                    } else {
                                        screenTime.applyShield()
                                        profile.isAppLockShielded = true
                                    }
                                    try? modelContext.save()
                                    onStateMutated()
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

                        if screenTime.selectedAppCount > 0 {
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

    // MARK: - 3-Tier Challenge Method, Sound & Accountability Rules

    private var rulesSection: some View {
        SolidContentCard(cornerRadius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Text("METHOD & SOUND")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                VStack(spacing: 8) {
                    ForEach(ChallengeMode.allCases) { mode in
                        let active = profile.challengeMode == mode
                        Button {
                            HapticsAndAudio.shared.playTap()
                            profile.challengeMode = mode
                            try? modelContext.save()
                            onStateMutated()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: mode.symbolName)
                                    .foregroundStyle(active ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(mode.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                    Text(mode.badgeText)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                }
                                Spacer()
                                Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(active ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme).opacity(0.35))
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
                    Text("Switch anytime — Unstuff Pro covers both modes equally.")
                        .font(.caption)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    Picker("Accountability", selection: Binding(
                        get: { profile.accountabilityStyle },
                        set: {
                            HapticsAndAudio.shared.playTap()
                            profile.accountabilityStyle = $0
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

                VStack(alignment: .leading, spacing: 6) {
                    Text("Skip Clutter Tax Tier")
                        .font(.subheadline.weight(.semibold))
                    Text("Only charged if you skip a day to preserve your streak ($0 extra when on track).")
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
                }

                Divider()

                Toggle("Midnight & Evening Nudges", isOn: Binding(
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
                        Text(store.isPro ? "All shells, unlimited seasons & receipt exports unlocked." : "7-day free trial or Launch Lifetime deal.")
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
