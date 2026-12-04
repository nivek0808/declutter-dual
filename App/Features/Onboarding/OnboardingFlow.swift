import SwiftData
import SwiftUI
import UnstuffCore

/// Under-60-second onboarding: Meet Kip -> Choose Style & Mode -> First Dissolve -> Optional Reminders.
/// Zero login walls before the user's first win.
struct OnboardingFlow: View {
    let existingProfile: UserProfile?
    let onFinished: (UserProfile) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @State private var step = 0
    @State private var selectedMode: ChallengeMode = .classic30
    @State private var dailyTidyGoal: Int = 3
    @State private var selectedStyle: AccountabilityStyle = .clutterTax
    @State private var selectedTier: SkipTier = .tier2
    @State private var dragLook: CGSize = .zero
    @State private var celebrationPulse = 0
    @State private var didFirstDissolve = false

    var body: some View {
        ZStack {
            UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

            VStack(spacing: 20) {
                // Step progress dots
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { idx in
                        Capsule()
                            .fill(idx <= step ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme))
                            .frame(width: idx == step ? 28 : 8, height: 8)
                            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: step)
                    }
                }
                .padding(.top, 16)

                Spacer(minLength: 4)

                Group {
                    switch step {
                    case 0: meetKipStep
                    case 1: chooseStyleStep
                    case 2: firstDissolveStep
                    default: reminderStep
                    }
                }
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))

                Spacer(minLength: 4)
            }
            .padding(.horizontal, 22)
        }
    }

    // MARK: - Step 0: Meet Kip

    private var meetKipStep: some View {
        VStack(spacing: 22) {
            KipMascotView(
                shell: .movingBox,
                mood: .eager,
                size: 210,
                celebrationPulse: celebrationPulse,
                onTap: {
                    HapticsAndAudio.shared.playKipBoop()
                }
            )

            VStack(spacing: 10) {
                Text("Meet Kip.")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))

                Text("He's stuck in an overstuffed moving box. Every item you let go of dissolves away and upgrades Kip's shell — all the way to Liquid Glass on Day 30.")
                    .font(.body)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                HapticsAndAudio.shared.playTap()
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                    step = 1
                }
            } label: {
                Text("Let's Unstuff")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .foregroundStyle(.white)
            }
            .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
            .padding(.top, 8)
        }
    }

    // MARK: - Step 1: Pick Mode & Accountability Style

    private var chooseStyleStep: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text("Pick Your Rules")
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))

                // Challenge Mode
                VStack(alignment: .leading, spacing: 10) {
                    Text("DAILY PACE")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                    ForEach(ChallengeMode.allCases) { mode in
                        selectableCard(
                            title: mode.title,
                            subtitle: mode.subtitle,
                            icon: mode == .classic30 ? "flame.fill" : "leaf.fill",
                            selected: selectedMode == mode
                        ) {
                            selectedMode = mode
                        }
                    }

                    if selectedMode == .dailyTidy {
                        SolidContentCard(cornerRadius: 16, padding: 14) {
                            Stepper("Daily quota: \(dailyTidyGoal) items", value: $dailyTidyGoal, in: 1...5)
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                }

                // Accountability Style
                VStack(alignment: .leading, spacing: 10) {
                    Text("ACCOUNTABILITY STYLE")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                    ForEach(AccountabilityStyle.allCases) { style in
                        let appLockPending = style == .appLock && !ScreenTimeBridge.shared.isEntitlementEnabled
                        selectableCard(
                            title: appLockPending ? "\(style.title) (Unlocking Soon)" : style.title,
                            subtitle: appLockPending
                                ? "Starts in Clutter Tax mode now; automatically lights up once Apple approves Screen Time."
                                : style.subtitle,
                            icon: style == .clutterTax ? "receipt.fill" : "lock.shield.fill",
                            selected: selectedStyle == style
                        ) {
                            selectedStyle = style
                        }
                    }
                }

                // Skip Tax Pain Level
                VStack(alignment: .leading, spacing: 8) {
                    Text("SKIP TAX PAIN LEVEL")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                    HStack(spacing: 8) {
                        ForEach(SkipTier.allCases) { tier in
                            let active = selectedTier == tier
                            Button {
                                HapticsAndAudio.shared.playTap()
                                selectedTier = tier
                            } label: {
                                Text(tier.shortPrice)
                                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .foregroundStyle(active ? .white : UnstuffTheme.ink(for: colorScheme))
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(active ? UnstuffTheme.coral : UnstuffTheme.cardSurface(for: colorScheme))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    HapticsAndAudio.shared.playTap()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        step = 2
                    }
                } label: {
                    Text("Try Your First Dissolve")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                .padding(.top, 6)
            }
        }
    }

    // MARK: - Step 2: Interactive First Dissolve Win

    private var firstDissolveStep: some View {
        VStack(spacing: 18) {
            KipMascotView(
                shell: .movingBox,
                mood: didFirstDissolve ? .celebrating : .eager,
                size: 168,
                lookOffset: dragLook,
                celebrationPulse: celebrationPulse
            )

            Text(didFirstDissolve ? "Poof! Feels good, right?" : "Swipe Up to Let Go")
                .font(.system(.title2, design: .rounded, weight: .bold))
                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))

            Text(didFirstDissolve
                 ? "Day 1 is officially underway. Kip just cleared space in his box."
                 : "Practice with this mystery tangled cable — swipe the card upward to dissolve it.")
                .font(.subheadline)
                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                .multilineTextAlignment(.center)

            if !didFirstDissolve {
                DissolveCardView(
                    onDragChanged: { dragLook = $0 },
                    onDissolveCompleted: {
                        dragLook = .zero
                        didFirstDissolve = true
                        celebrationPulse += 1
                        recordFirstPracticeItem()
                    }
                ) {
                    SolidContentCard(cornerRadius: 26, padding: 22) {
                        VStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(UnstuffTheme.coralSoft)
                                    .frame(width: 78, height: 78)
                                Image(systemName: "cable.connector")
                                    .font(.system(size: 34, weight: .semibold))
                                    .foregroundStyle(UnstuffTheme.coral)
                            }
                            Text("Mystery 2017 Charger Cable")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Label("Swipe up to dissolve", systemImage: "arrow.up.circle.fill")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(UnstuffTheme.coral)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 220)
            } else {
                Button {
                    HapticsAndAudio.shared.playTap()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        step = 3
                    }
                } label: {
                    Text("Continue")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                .padding(.top, 12)
            }
        }
    }

    // MARK: - Step 3: Optional Midnight Reminders (After First Win)

    private var reminderStep: some View {
        VStack(spacing: 22) {
            KipMascotView(shell: .movingBox, mood: .suspicious, size: 176)

            VStack(spacing: 8) {
                Text("Let Kip Watch the Clock")
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))

                Text("Get a calm morning prompt and gentle evening nudges before midnight so you never accidentally pay the Clutter Tax.")
                    .font(.body)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 12) {
                Button {
                    Task {
                        let granted = await NotificationScheduler.shared.requestAuthorization()
                        finishOnboarding(remindersEnabled: granted)
                    }
                } label: {
                    Text("Turn On Midnight Nudges")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                Button("Maybe Later") {
                    finishOnboarding(remindersEnabled: false)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                .padding(.vertical, 6)
            }
        }
    }

    private func selectableCard(
        title: String,
        subtitle: String,
        icon: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            HapticsAndAudio.shared.playTap()
            action()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme).opacity(0.4))
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(UnstuffTheme.cardSurface(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme), lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func recordFirstPracticeItem() {
        let now = Date()
        let item = DeclutteredItem(
            createdAt: now,
            dayNumber: 1,
            dayKey: ChallengeRules.dayKey(for: now),
            quantity: 1,
            category: .tech,
            fate: .recycled,
            lootCents: 0,
            caption: "First warm-up dissolve!",
            isDigital: false,
            thumbnailData: nil
        )
        modelContext.insert(item)
        try? modelContext.save()
    }

    private func finishOnboarding(remindersEnabled: Bool) {
        let profile = existingProfile ?? UserProfile()
        if existingProfile == nil {
            modelContext.insert(profile)
        }
        profile.startDate = Date()
        profile.challengeMode = selectedMode
        profile.dailyTidyGoal = dailyTidyGoal
        profile.accountabilityStyle = selectedStyle
        profile.preferredSkipTier = selectedTier
        profile.remindersEnabled = remindersEnabled
        profile.hasCompletedOnboarding = true
        try? modelContext.save()
        onFinished(profile)
    }
}
