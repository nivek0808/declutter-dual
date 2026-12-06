import SwiftData
import SwiftUI
import UnstuffCore
#if ENABLE_SCREEN_TIME_LOCK
import FamilyControls
#endif

/// Progressive-reveal, benefit-led 7-beat onboarding:
/// 0) Pure Benefit -> 1) Visual Kip Evolution -> 2) Daily Pace
/// -> 3) Choose Accountability Engine (Lock Apps vs. Clutter Tax with progressive unfold)
/// -> 4) 3-Second Interactive Dissolve Win -> 5) Gentle Reminders -> 6) StoreKit 7-Day Free Trial Sheet.
struct OnboardingFlow: View {
    let existingProfile: UserProfile?
    let onFinished: (UserProfile) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @State private var screenTime = ScreenTimeBridge.shared
    @State private var soundEngine = SoundEngine.shared

    @State private var step = 0
    @State private var revealStage = 0
    @State private var selectedMode: ChallengeMode = .microZones
    @State private var selectedStyle: AccountabilityStyle? = nil
    @State private var selectedSkipTier: SkipTier = .tier2
    @State private var selectedTrigger: DailyTriggerAnchor = .afterCoffee
    @State private var remindersEnabled = false
    @State private var showAppPicker = false

    @State private var dragLook: CGSize = .zero
    @State private var celebrationPulse = 0
    @State private var didFirstDissolve = false
    @State private var kipTapped = false

    private let totalSteps = 7

    var body: some View {
        ZStack {
            UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

            if step == 6 {
                PaywallView(isOnboarding: true) {
                    finishOnboarding()
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                VStack(spacing: 14) {
                    headerBar
                        .padding(.top, 10)

                    Spacer(minLength: 4)

                    Group {
                        switch step {
                        case 0: benefitBeat
                        case 1: visualRewardBeat
                        case 2: pacePickerBeat
                        case 3: accountabilityBeat
                        case 4: firstDissolveBeat
                        default: remindersBeat
                        }
                    }
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))

                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 22)
            }
        }
        .task(id: step) {
            revealStage = 0
            for stage in 1...4 {
                withAnimation(.spring(response: 0.44, dampingFraction: 0.84)) {
                    revealStage = stage
                }
                try? await Task.sleep(for: .milliseconds(175))
            }
        }
        #if ENABLE_SCREEN_TIME_LOCK
        .familyActivityPicker(isPresented: $showAppPicker, selection: $screenTime.activitySelection)
        #endif
    }

    // MARK: - Persistent Minimal Header (Progress Bar + Back + Music Mute)

    private var headerBar: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button {
                    HapticsAndAudio.shared.playTap()
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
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

            // Duolingo-style thin progress bar
            GeometryReader { geo in
                let fraction = CGFloat(step + 1) / CGFloat(totalSteps)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(UnstuffTheme.cardBorder(for: colorScheme))
                    Capsule()
                        .fill(UnstuffTheme.coral)
                        .frame(width: max(18, geo.size.width * fraction))
                        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: step)
                }
            }
            .frame(height: 8)

            // 1-tap Cozy Music toggle
            Button {
                HapticsAndAudio.shared.playTap()
                soundEngine.musicEnabled.toggle()
            } label: {
                Image(systemName: soundEngine.musicEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.caption.weight(.bold))
                    .frame(width: 36, height: 36)
                    .foregroundStyle(soundEngine.musicEnabled ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
            }
            .glassEffect(.regular.interactive(), in: Circle())
            .accessibilityLabel(soundEngine.musicEnabled ? "Mute background music" : "Unmute background music")
        }
    }

    // MARK: - Beat 0: Pure Benefit

    private var benefitBeat: some View {
        VStack(spacing: 22) {
            KipMascotView(
                shell: .movingBox,
                mood: kipTapped ? .celebrating : .eager,
                size: 215,
                celebrationPulse: celebrationPulse,
                onTap: {
                    HapticsAndAudio.shared.playKipBoop()
                    kipTapped = true
                    celebrationPulse += 1
                }
            )
            .opacity(revealStage >= 1 ? 1 : 0)
            .scaleEffect(revealStage >= 1 ? 1 : 0.88)

            VStack(spacing: 10) {
                Text("A calmer home in 2 minutes a day.")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(revealStage >= 2 ? 1 : 0)
                    .offset(y: revealStage >= 2 ? 0 : 16)

                Text("No weekend marathons. Just one tiny physical win each day.")
                    .font(.body.weight(.medium))
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
                    .opacity(revealStage >= 3 ? 1 : 0)
                    .offset(y: revealStage >= 3 ? 0 : 12)
            }

            primaryButton("Get Started") {
                advance(to: 1)
            }
            .padding(.top, 8)
            .opacity(revealStage >= 4 ? 1 : 0)
            .offset(y: revealStage >= 4 ? 0 : 12)
        }
    }

    // MARK: - Beat 1: Visual Reward (Show, Don't Tell)

    private var visualRewardBeat: some View {
        VStack(spacing: 22) {
            KipSpeechBubble(text: "Every spot you clear upgrades my home too!")
                .opacity(revealStage >= 1 ? 1 : 0)
                .offset(y: revealStage >= 1 ? 0 : 10)

            // Visual Shell Glow-Up Strip using real Duolingo Kip sprites
            SolidContentCard(cornerRadius: 26, padding: 18) {
                VStack(spacing: 14) {
                    HStack(spacing: 8) {
                        evolutionBadge(imageName: "kip_box_eager", label: "Day 1")
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(UnstuffTheme.coral.opacity(0.65))
                        evolutionBadge(imageName: "kip_shell_ceramic", label: "Day 21")
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(UnstuffTheme.coral.opacity(0.65))
                        evolutionBadge(imageName: "kip_shell_glass", label: "Day 30")
                    }
                    .frame(maxWidth: .infinity)

                    Text("Research shows visual clutter spikes daily stress. Clear one spot a day and watch your space — and Kip — transform.")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .multilineTextAlignment(.center)
                }
            }
            .opacity(revealStage >= 2 ? 1 : 0)
            .offset(y: revealStage >= 2 ? 0 : 16)

            // Three concise scannable chips
            HStack(spacing: 10) {
                microChip(icon: "camera.fill", label: "10-sec photo")
                microChip(icon: "sparkles", label: "Swipe away")
                microChip(icon: "crown.fill", label: "Kip evolves")
            }
            .opacity(revealStage >= 3 ? 1 : 0)
            .offset(y: revealStage >= 3 ? 0 : 12)

            primaryButton("Pick Your Method") {
                advance(to: 2)
            }
            .padding(.top, 4)
            .opacity(revealStage >= 4 ? 1 : 0)
            .offset(y: revealStage >= 4 ? 0 : 10)
        }
    }

    // MARK: - Beat 2: Pick a Science-Backed Method

    private var pacePickerBeat: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pick your method.")
                        .font(.system(.title, design: .rounded, weight: .heavy))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text("Three proven habit frameworks. Switch anytime without losing your streak.")
                        .font(.subheadline)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                }
                .opacity(revealStage >= 1 ? 1 : 0)
                .offset(y: revealStage >= 1 ? 0 : 12)

                VStack(spacing: 12) {
                    paceCard(
                        mode: .microZones,
                        tag: ChallengeMode.microZones.badgeText,
                        shortLine: ChallengeMode.microZones.subtitle
                    )
                    .opacity(revealStage >= 2 ? 1 : 0)
                    .offset(y: revealStage >= 2 ? 0 : 14)

                    paceCard(
                        mode: .dailyFive,
                        tag: ChallengeMode.dailyFive.badgeText,
                        shortLine: ChallengeMode.dailyFive.subtitle
                    )
                    .opacity(revealStage >= 3 ? 1 : 0)
                    .offset(y: revealStage >= 3 ? 0 : 14)

                    paceCard(
                        mode: .classic30,
                        tag: ChallengeMode.classic30.badgeText,
                        shortLine: ChallengeMode.classic30.subtitle
                    )
                    .opacity(revealStage >= 3 ? 1 : 0)
                    .offset(y: revealStage >= 3 ? 0 : 18)
                }

                primaryButton("Continue") {
                    advance(to: 3)
                }
                .padding(.top, 8)
                .opacity(revealStage >= 4 ? 1 : 0)
                .offset(y: revealStage >= 4 ? 0 : 10)
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: - Beat 3: Accountability Engine (Lock Apps OR Clutter Tax + Progressive Unfold!)

    private var accountabilityBeat: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("How should Kip keep you on track?")
                        .font(.system(.title2, design: .rounded, weight: .heavy))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text("Pick the nudge that works for your brain. Switch anytime.")
                        .font(.subheadline)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                }
                .opacity(revealStage >= 1 ? 1 : 0)
                .offset(y: revealStage >= 1 ? 0 : 12)

                VStack(spacing: 12) {
                    accountabilityCard(
                        style: .appLock,
                        symbolName: "lock.shield.fill",
                        badge: "PRO · 7-DAY FREE TRIAL",
                        headline: "Lock Distracting Apps",
                        line: "Block TikTok & Instagram each morning until today's win is logged."
                    )
                    .opacity(revealStage >= 2 ? 1 : 0)
                    .offset(y: revealStage >= 2 ? 0 : 14)

                    accountabilityCard(
                        style: .clutterTax,
                        symbolName: "receipt.fill",
                        badge: "FREE FOREVER",
                        headline: "Pay the Clutter Tax",
                        line: "Apps stay open. Set one stake for your entire streak. Stay on track and pay $0 extra."
                    )
                    .opacity(revealStage >= 3 ? 1 : 0)
                    .offset(y: revealStage >= 3 ? 0 : 14)
                }

                // Progressive Disclosure: tailored quick setup unfolds ONLY after tapping a choice!
                if let style = selectedStyle {
                    Group {
                        if style == .appLock {
                            appLockInlineSetup
                        } else {
                            clutterTaxInlineSetup
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                primaryButton(selectedStyle == nil ? "Pick an Option Above" : "Continue") {
                    guard selectedStyle != nil else { return }
                    advance(to: 4)
                }
                .opacity(selectedStyle == nil ? 0.45 : 1.0)
                .disabled(selectedStyle == nil)
                .padding(.top, 8)
                .opacity(revealStage >= 4 ? 1 : 0)
            }
            .padding(.vertical, 6)
        }
    }

    private var appLockInlineSetup: some View {
        SolidContentCard(cornerRadius: 20, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.title3)
                        .foregroundStyle(UnstuffTheme.coral)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(screenTime.isAuthorized ? "Screen Time Connected!" : "Quick Setup (Optional Now)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        Text(screenTime.selectedAppCount > 0
                             ? "\(screenTime.selectedAppCount) distracting apps ready to lock each morning."
                             : "Pick which apps pause each morning, or set it up later.")
                            .font(.caption)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    }
                }

                if screenTime.isEntitlementEnabled {
                    if !screenTime.isAuthorized {
                        Button {
                            HapticsAndAudio.shared.playTap()
                            Task { await screenTime.requestAuthorization() }
                        } label: {
                            Label("Connect Screen Time", systemImage: "lock.shield.fill")
                                .font(.footnote.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .foregroundStyle(.white)
                        }
                        .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                    } else {
                        Button {
                            HapticsAndAudio.shared.playTap()
                            showAppPicker = true
                        } label: {
                            Label(
                                screenTime.selectedAppCount == 0 ? "Choose Apps to Lock" : "Edit Apps (\(screenTime.selectedAppCount))",
                                systemImage: "apps.iphone"
                            )
                            .font(.footnote.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .foregroundStyle(.white)
                        }
                        .glassEffect(.regular.tint(UnstuffTheme.sage).interactive(), in: Capsule())
                    }
                }
            }
        }
    }

    private var clutterTaxInlineSetup: some View {
        SolidContentCard(cornerRadius: 20, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Pick your streak Clutter Tax")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                Text("Locked for your entire streak. Stay on track and pay $0 extra.")
                    .font(.caption)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                HStack(spacing: 10) {
                    ForEach(SkipTier.allCases) { tier in
                        let active = selectedSkipTier == tier
                        Button {
                            HapticsAndAudio.shared.playTap()
                            selectedSkipTier = tier
                        } label: {
                            Text(tier.shortPrice)
                                .font(.system(.subheadline, design: .rounded, weight: .heavy))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .foregroundStyle(active ? .white : UnstuffTheme.ink(for: colorScheme))
                                .background(
                                    Capsule().fill(active ? UnstuffTheme.coral : UnstuffTheme.canvas(for: colorScheme))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Beat 4: Interactive 3-Second Win

    private var firstDissolveBeat: some View {
        VStack(spacing: 18) {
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
            .opacity(revealStage >= 1 ? 1 : 0)
            .scaleEffect(revealStage >= 1 ? 1 : 0.90)

            KipSpeechBubble(
                text: didFirstDissolve
                    ? "Feels good, right? That's the whole habit!"
                    : "Try one right now — swipe this charger upward!"
            )
            .opacity(revealStage >= 2 ? 1 : 0)

            if !didFirstDissolve {
                DissolveCardView(
                    onDragChanged: { dragLook = $0 },
                    onDissolveCompleted: {
                        dragLook = .zero
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) {
                            didFirstDissolve = true
                        }
                        celebrationPulse += 1
                        HapticsAndAudio.shared.playSuccessChime()
                    }
                ) {
                    SolidContentCard(cornerRadius: 26, padding: 22) {
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(UnstuffTheme.coralSoft)
                                    .frame(width: 74, height: 74)
                                Image(systemName: "cable.connector")
                                    .font(.system(size: 32, weight: .semibold))
                                    .foregroundStyle(UnstuffTheme.coral)
                            }
                            Text("Old Tangled Charger")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Label("Swipe up to dissolve", systemImage: "arrow.up.circle.fill")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(UnstuffTheme.coral)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 210)
                .opacity(revealStage >= 3 ? 1 : 0)
                .offset(y: revealStage >= 3 ? 0 : 14)
            } else {
                VStack(spacing: 14) {
                    Text("One tiny dissolve a day keeps clutter from ever piling back up.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)

                    primaryButton("Continue") {
                        advance(to: 5)
                    }
                }
                .padding(.top, 8)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    // MARK: - Beat 5: Implementation Intention (Routine Anchor + Reminders)

    private var remindersBeat: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                KipMascotView(
                    shell: .shoebox,
                    mood: .eager,
                    size: 138,
                    onTap: {
                        HapticsAndAudio.shared.playKipBoop()
                    }
                )
                .opacity(revealStage >= 1 ? 1 : 0)
                .scaleEffect(revealStage >= 1 ? 1 : 0.90)

                VStack(spacing: 6) {
                    Text("When will you do your 2 minutes?")
                        .font(.system(.title2, design: .rounded, weight: .heavy))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        .multilineTextAlignment(.center)
                        .opacity(revealStage >= 2 ? 1 : 0)
                        .offset(y: revealStage >= 2 ? 0 : 12)

                    Text("Tying a new habit to an existing daily routine makes you 2x more likely to follow through.")
                        .font(.subheadline)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                        .opacity(revealStage >= 2 ? 1 : 0)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(DailyTriggerAnchor.allCases) { anchor in
                        let selected = selectedTrigger == anchor
                        Button {
                            HapticsAndAudio.shared.playTap()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                selectedTrigger = anchor
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: anchor.symbolName)
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.kraftDark)
                                    Spacer()
                                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                        .font(.subheadline)
                                        .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme).opacity(0.35))
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(anchor.title)
                                        .font(.system(.footnote, design: .rounded, weight: .bold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        .lineLimit(2)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(anchor.timeLabel)
                                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                                        .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(13)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(UnstuffTheme.cardSurface(for: colorScheme))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(
                                        selected ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme),
                                        lineWidth: selected ? 2 : 1
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .opacity(revealStage >= 3 ? 1 : 0)
                .offset(y: revealStage >= 3 ? 0 : 12)

                VStack(spacing: 8) {
                    primaryButton("Remind Me \(selectedTrigger.shortLabel)") {
                        Task {
                            remindersEnabled = await NotificationScheduler.shared.requestAuthorization()
                            advance(to: 6)
                        }
                    }

                    Button("Skip Reminders") {
                        remindersEnabled = false
                        advance(to: 6)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .padding(.vertical, 6)
                }
                .padding(.top, 2)
                .opacity(revealStage >= 4 ? 1 : 0)
                .offset(y: revealStage >= 4 ? 0 : 10)
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Shared UI Components

    private func advance(to next: Int) {
        HapticsAndAudio.shared.playTap()
        withAnimation(.spring(response: 0.40, dampingFraction: 0.85)) {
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

    private func evolutionBadge(imageName: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(imageName)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 78, height: 78)
            Text(label)
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
        }
        .frame(maxWidth: .infinity)
    }

    private func microChip(icon: String, label: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(UnstuffTheme.coral)
            Text(label)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(UnstuffTheme.cardSurface(for: colorScheme))
                .overlay(Capsule().strokeBorder(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 1))
        )
    }

    private func paceCard(mode: ChallengeMode, tag: String, shortLine: String) -> some View {
        let selected = selectedMode == mode
        return Button {
            HapticsAndAudio.shared.playTap()
            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                selectedMode = mode
            }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill((selected ? UnstuffTheme.coral : UnstuffTheme.kraft).opacity(0.15))
                        .frame(width: 42, height: 42)
                    Image(systemName: mode.symbolName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.kraftDark)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(tag)
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(selected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                    Text(mode.title)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text(shortLine)
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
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

    private func accountabilityCard(
        style: AccountabilityStyle,
        symbolName: String,
        badge: String,
        headline: String,
        line: String
    ) -> some View {
        let selected = selectedStyle == style
        return Button {
            HapticsAndAudio.shared.playTap()
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                selectedStyle = style
            }
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: symbolName)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(style == .appLock ? UnstuffTheme.coral : UnstuffTheme.sage)
                    .frame(width: 40, height: 40)
                    .background((style == .appLock ? UnstuffTheme.coral : UnstuffTheme.sage).opacity(0.14), in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(badge)
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(style == .appLock ? UnstuffTheme.coral : UnstuffTheme.sage)
                    Text(headline)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    Text(line)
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

    // MARK: - Save & Complete

    private func finishOnboarding() {
        let profile = existingProfile ?? UserProfile()
        if existingProfile == nil {
            modelContext.insert(profile)
        }

        let isPro = StoreManager.shared.isPro
        let effectiveMode: ChallengeMode = (!isPro && ChallengeRules.requiresPro(forMode: selectedMode, isPro: false))
            ? .microZones
            : selectedMode
        let requestedStyle = selectedStyle ?? .clutterTax
        let effectiveStyle: AccountabilityStyle = (!isPro && requestedStyle == .appLock)
            ? .clutterTax
            : requestedStyle

        profile.startDate = Date()
        profile.challengeMode = effectiveMode
        profile.dailyTidyGoal = 5
        profile.accountabilityStyle = effectiveStyle
        profile.preferredSkipTier = selectedSkipTier
        profile.triggerAnchor = selectedTrigger
        profile.remindersEnabled = remindersEnabled
        profile.hasCompletedOnboarding = true
        try? modelContext.save()

        if effectiveStyle == .appLock && isPro && screenTime.isAuthorized && screenTime.selectedAppCount > 0 {
            screenTime.scheduleDailyMorningLock(hour: profile.morningLockHour, minute: profile.morningLockMinute)
        } else {
            screenTime.disableAppLock()
        }

        onFinished(profile)
    }
}
