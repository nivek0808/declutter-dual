import SwiftData
import SwiftUI
import UnstuffCore

struct SettingsView: View {
    let profile: UserProfile
    let items: [DeclutteredItem]
    let skips: [SkipEvent]
    @Binding var showPaywall: Bool
    let onStateMutated: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared
    var screenTime = ScreenTimeBridge.shared

    @State private var showResetConfirm = false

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

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        shellGallerySection
                        rulesSection
                        appLockSection
                        proSection
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Shells & Rules")
            .alert("Start a Fresh Season?", isPresented: $showResetConfirm) {
                Button("Reset to Day 1", role: .destructive) {
                    profile.startDate = Date()
                    try? modelContext.save()
                    onStateMutated()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This restarts your day counter to Day 1 while keeping your Clutter Receipt archive intact.")
            }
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
                                    interactive: false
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

    // MARK: - Challenge & Accountability Rules

    private var rulesSection: some View {
        SolidContentCard(cornerRadius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                Text("CHALLENGE SETTINGS")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                Picker("Challenge Mode", selection: Binding(
                    get: { profile.challengeMode },
                    set: {
                        profile.challengeMode = $0
                        try? modelContext.save()
                        onStateMutated()
                    }
                )) {
                    ForEach(ChallengeMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                if profile.challengeMode == .dailyTidy {
                    Stepper(
                        "Daily Tidy Goal: \(profile.dailyTidyGoal) items",
                        value: Binding(
                            get: { profile.dailyTidyGoal },
                            set: {
                                profile.dailyTidyGoal = $0
                                try? modelContext.save()
                                onStateMutated()
                            }
                        ),
                        in: 1...5
                    )
                    .font(.subheadline.weight(.medium))
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Default Clutter Tax Tier")
                        .font(.subheadline.weight(.semibold))
                    Picker("Skip Tier", selection: Binding(
                        get: { profile.preferredSkipTier },
                        set: {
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
                    showResetConfirm = true
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(UnstuffTheme.coral)
            }
        }
    }

    // MARK: - App Lock (Screen Time Entitlement Bridge)

    private var appLockSection: some View {
        SolidContentCard(cornerRadius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("App Lock (Declutter to Unlock)", systemImage: "lock.shield.fill")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Spacer()
                    Text(screenTime.isEntitlementEnabled ? "READY" : "PENDING APPLE")
                        .font(.caption2.weight(.heavy))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            (screenTime.isEntitlementEnabled ? UnstuffTheme.sage : UnstuffTheme.gold).opacity(0.20),
                            in: Capsule()
                        )
                        .foregroundStyle(screenTime.isEntitlementEnabled ? UnstuffTheme.sage : UnstuffTheme.kraftDark)
                }

                Text(screenTime.statusMessage)
                    .font(.footnote)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                if screenTime.isEntitlementEnabled {
                    Button {
                        Task { await screenTime.requestAuthorization() }
                    } label: {
                        Text(screenTime.isAuthorized ? "Screen Time Connected" : "Connect Screen Time")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundStyle(.white)
                    }
                    .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                }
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
