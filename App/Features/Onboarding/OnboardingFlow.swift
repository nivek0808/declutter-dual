import SwiftData
import SwiftUI
import UnstuffCore

/// Story-first, zero-premature-price onboarding:
/// 0) Meet Kip & The Promise -> 1) How It Works -> 2) Choose 1 of 3 Methods
/// -> 3) Choose Accountability Style (plain English, no price grid!) -> 4) First Dissolve Win & Gentle Nudges.
struct OnboardingFlow: View {
    let existingProfile: UserProfile?
    let onFinished: (UserProfile) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @State private var screenTime = ScreenTimeBridge.shared

    @State private var step = 0
    @State private var selectedMode: ChallengeMode = .microZones
    @State private var selectedStyle: AccountabilityStyle = .gentleStreak
    @State private var dragLook: CGSize = .zero
    @State private var celebrationPulse = 0
    @State private var didFirstDissolve = false
    @State private var kipIntroLine = "Hi! I'm Kip — tap me! I'm stuck in an overstuffed moving box."

    private let totalSteps = 5

    var body: some View {
        ZStack {
            UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

            VStack(spacing: 16) {
                // Top navigation & progress pills
                HStack {
                    if step > 0 && !didFirstDissolve {
                        Button {
                            HapticsAndAudio.shared.playTap()
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                step -= 1
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.subheadline.weight(.bold))
                                .frame(width: 36, height: 36)
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        }
                        .glassEffect(.regular.interactive(), in: Circle())
                    } else {
                        Spacer().frame(width: 36, height: 36)
                    }

                    Spacer()

                    HStack(spacing: 7) {
                        ForEach(0..<totalSteps, id: \.self) { idx in
                            Capsule()
                                .fill(idx <= step ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme))
                                .frame(width: idx == step ? 26 : 8, height: 8)
                                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: step)
                        }
                    }

                    Spacer()
                    Spacer().frame(width: 36, height: 36)
                }
                .padding(.top, 12)

                Spacer(minLength: 2)

                Group {
                    switch step {
                    case 0: meetKipStep
                    case 1: howItWorksStep
                    case 2: chooseMethodStep
                    case 3: chooseStyleStep
                    default: firstDissolveStep
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))

                Spacer(minLength: 2)
            }
            .padding(.horizontal, 22)
        }
    }

    // MARK: - Step 0: Meet Kip & The Promise

    private var meetKipStep: some View {
        VStack(spacing: 20) {
            KipMascotView(
                shell: .movingBox,
                mood: .eager,
                size: 210,
                celebrationPulse: celebrationPulse,
                onTap: {
                    HapticsAndAudio.shared.playKipBoop()
                    kipIntroLine = "Snip snap! Help me clear space and earn a Liquid Glass shell!"
                }
            )

            KipSpeechBubble(text: kipIntroLine)

            VStack(spacing: 10) {
                Text("Clear the Clutter in 2 Minutes a Day")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    .multilineTextAlignment(.center)

                Text("No giant weekend overhauls. No tedious item spreadsheets. Just one small daily win that visibly transforms your home — and upgrades Kip's shell along the way.")
                    .font(.body)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            primaryButton("How It Works") {
                advance(to: 1)
            }
            .padding(.top, 6)
        }
    }

    // MARK: - Step 1: Visual 3-Step Story (Zero Prices!)

    private var howItWorksStep: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text("Simple by Design")
                    .font(.system(.title, design: .rounded, weight: .heavy))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                Text("Grounded in proven tiny-habit decluttering methods.")
                    .font(.subheadline)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 12) {
                storyCard(
                    stepNumber: "1",
                    icon: "sparkles",
                    title: "Get 1 Bite-Sized Daily Goal",
                    body: "Each day gives you a doable 2–5 minute spot (like your nightstand or 3 expired fridge items) — or a quick pile."
                )
                storyCard(
                    stepNumber: "2",
                    icon: "camera.fill",
                    title: "Snap 1 Proof Photo & Swipe",
                    body: "No tedious categorizing! Snap the pile or cleared spot and swipe upward to dissolve it away with sound & haptics."
                )
                storyCard(
                    stepNumber: "3",
                    icon: "map.fill",
                    title: "Climb Your 30-Day Path",
                    body: "Watch your scrollable timeline light up day by day as Kip upgrades from a messy moving box to an iridescent Liquid Glass shell."
                )
            }

            primaryButton("Pick Your Pace") {
                advance(to: 2)
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Step 2: 3 Visible Declutter Tiers (Gentle -> Steady -> Hardcore)

    private var chooseMethodStep: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Choose Your Pace")
                        .font(.system(.title, design: .rounded, weight: .heavy))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text("You can switch methods anytime without losing your progress.")
                        .font(.subheadline)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                }

                ForEach(ChallengeMode.allCases) { mode in
                    methodCard(mode: mode, selected: selectedMode == mode) {
                        HapticsAndAudio.shared.playTap()
                        selectedMode = mode
                    }
                }

                primaryButton("Next: Stay Motivated") {
                    advance(to: 3)
                }
                .padding(.top, 8)
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: - Step 3: Accountability Styles (Plain English, ZERO Dollar Prices!)

    private var chooseStyleStep: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("How Should Kip Cheer You On?")
                        .font(.system(.title2, design: .rounded, weight: .heavy))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text("Pick the accountability style that fits your brain. Everything is optional and adjustable anytime.")
                        .font(.subheadline)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                }

                ForEach(AccountabilityStyle.allCases) { style in
                    styleCard(style: style, selected: selectedStyle == style) {
                        HapticsAndAudio.shared.playTap()
                        selectedStyle = style
                    }
                }

                if selectedStyle == .appLock && screenTime.isEntitlementEnabled && !screenTime.isAuthorized {
                    SolidContentCard(cornerRadius: 18, padding: 14) {
                        HStack(spacing: 12) {
                            Image(systemName: "lock.shield.fill")
                                .font(.title3)
                                .foregroundStyle(UnstuffTheme.coral)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Connect Screen Time (Optional)")
                                    .font(.subheadline.weight(.bold))
                                Text("You can connect now or set it up later in Shells & Rules.")
                                    .font(.caption)
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                            }
                            Spacer()
                            Button("Connect") {
                                Task { await screenTime.requestAuthorization() }
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .foregroundStyle(.white)
                            .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                        }
                    }
                }

                primaryButton("Try Your First Dissolve") {
                    advance(to: 4)
                }
                .padding(.top, 8)
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: - Step 4: Interactive First Win + Post-Win Reminder Ask

    private var firstDissolveStep: some View {
        VStack(spacing: 16) {
            KipMascotView(
                shell: .movingBox,
                mood: didFirstDissolve ? .celebrating : .eager,
                size: 176,
                lookOffset: dragLook,
                celebrationPulse: celebrationPulse,
                onTap: {
                    HapticsAndAudio.shared.playKipBoop()
                }
            )

            KipSpeechBubble(
                text: didFirstDissolve
                    ? "WOOHOO! Feels lighter already, right? You're officially on Day 1!"
                    : "Swipe that mystery cable card straight up to dissolve it!"
            )

            if !didFirstDissolve {
                DissolveCardView(
                    onDragChanged: { dragLook = $0 },
                    onDissolveCompleted: {
                        dragLook = .zero
                        didFirstDissolve = true
                        celebrationPulse += 1
                        HapticsAndAudio.shared.playSuccessChime()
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
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(UnstuffTheme.coral)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 216)
            } else {
                VStack(spacing: 12) {
                    Text("Want a calm daily nudge from Kip so you never lose momentum?")
                        .font(.subheadline)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)

                    primaryButton("Turn On Gentle Nudges & Start") {
                        Task {
                            let granted = await NotificationScheduler.shared.requestAuthorization()
                            finishOnboarding(remindersEnabled: granted)
                        }
                    }

                    Button("Start Without Notifications") {
                        HapticsAndAudio.shared.playTap()
                        finishOnboarding(remindersEnabled: false)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .padding(.vertical, 6)
                }
                .padding(.top, 8)
            }
        }
    }

    // MARK: - Helpers

    private func advance(to next: Int) {
        HapticsAndAudio.shared.playTap()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.84)) {
            step = next
        }
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .foregroundStyle(.white)
        }
        .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
    }

    private func storyCard(stepNumber: String, icon: String, title: String, body: String) -> some View {
        SolidContentCard(cornerRadius: 20, padding: 15) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(UnstuffTheme.coral.opacity(0.14))
                        .frame(width: 42, height: 42)
                    Image(systemName: icon)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(UnstuffTheme.coral)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("STEP \(stepNumber) · \(title)")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text(body)
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func methodCard(mode: ChallengeMode, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill((selected ? UnstuffTheme.coral : UnstuffTheme.kraft).opacity(0.15))
                        .frame(width: 42, height: 42)
                    Image(systemName: mode.symbolName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.kraftDark)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(mode.badgeText)
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                    Text(mode.title)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text(mode.subtitle)
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme).opacity(0.35))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(UnstuffTheme.cardSurface(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(selected ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme), lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func styleCard(style: AccountabilityStyle, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: style.symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                    .frame(width: 30)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 4) {
                    Text(style.title)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text(style.subtitle)
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme).opacity(0.35))
            }
            .padding(15)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(UnstuffTheme.cardSurface(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(selected ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme), lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func finishOnboarding(remindersEnabled: Bool) {
        let profile = existingProfile ?? UserProfile()
        if existingProfile == nil {
            modelContext.insert(profile)
        }
        profile.startDate = Date()
        profile.challengeMode = selectedMode
        profile.dailyTidyGoal = 5
        profile.accountabilityStyle = selectedStyle
        profile.remindersEnabled = remindersEnabled
        profile.hasCompletedOnboarding = true
        try? modelContext.save()
        onFinished(profile)
    }
}
