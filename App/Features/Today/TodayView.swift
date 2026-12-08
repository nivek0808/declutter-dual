import SwiftData
import SwiftUI
import UIKit
import UnstuffCore

/// Calm, freeform single-screen Today homepage:
/// Kip + open-ended "Log Today's Win" card + optional "Can't decide? Get Inspiration" helper.
struct TodayView: View {
    let profile: UserProfile
    let items: [DeclutteredItem]
    let skips: [SkipEvent]
    var referenceDate: Date = Date()
    @Binding var showCaptureSheet: Bool
    @Binding var showSkipSheet: Bool
    @Binding var showPaywall: Bool
    let onStateMutated: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared
    @State private var screenTime = ScreenTimeBridge.shared

    @State private var celebrationPulse = 0
    @State private var justDissolved = false
    @State private var customTapQuip: String?
    @State private var tapSeed = 0
    @State private var celebrationEvent: CelebrationPayload?
    @State private var showInspiration = false
    @State private var showFocusTimer = false
    @State private var activeIdeaRecord: ActiveScannedMission?
    @State private var activeBeforeImage: UIImage?

    private struct CelebrationPayload: Identifiable {
        let id = UUID()
        let dayNumber: Int
        let streakCount: Int
        let totalItems: Int
        let currentShell: KipShellStage
        let upgradedShell: KipShellStage?
        let nextShell: KipShellStage?
        let daysUntilNextShell: Int?
        let challengeMode: ChallengeMode
        let bankedSurplus: Int
        let justUnlockedApps: Bool
    }

    private struct WeekDaySlot: Identifiable {
        let id: String
        let label: String
        let isToday: Bool
        let isCleared: Bool
        let isSkipped: Bool
        let isFuture: Bool
    }

    private var now: Date { referenceDate }
    private var dayNumber: Int { ChallengeRules.dayNumber(startDate: profile.startDate, now: now) }
    private var todayKey: String { ChallengeRules.dayKey(for: now) }

    private var activeIdea: DailyMission? {
        activeIdeaRecord?.toDailyMission(dayNumber: dayNumber)
    }

    private var itemsByDay: [Int: [DeclutteredItem]] {
        Dictionary(grouping: items, by: \.dayNumber)
    }

    private var loggedByDay: [Int: Int] {
        itemsByDay.mapValues { $0.reduce(0) { $0 + $1.quantity } }
    }

    private var itemsByDayKey: [String: [DeclutteredItem]] {
        Dictionary(grouping: items, by: \.dayKey)
    }

    private var skippedDayKeys: Set<String> {
        Set(skips.map(\.dayKey))
    }

    private var skippedDaySet: Set<Int> {
        Set(skips.map(\.dayNumber))
    }

    private var progress: ChallengeProgressSnapshot {
        ChallengeRules.evaluateProgress(
            mode: profile.challengeMode,
            currentDay: dayNumber,
            dailyTidyGoal: profile.dailyTidyGoal,
            loggedByDay: loggedByDay,
            skippedDays: skippedDaySet
        )
    }

    private var quotaToday: Int {
        progress.effectiveQuotaToday
    }

    private var todayItems: [DeclutteredItem] {
        itemsByDayKey[todayKey] ?? []
    }

    private var completedToday: Int {
        todayItems.reduce(0) { $0 + $1.quantity }
    }

    private var remainingToday: Int {
        progress.remainingToday
    }

    private var isDoneToday: Bool {
        remainingToday == 0 || skippedToday
    }

    private var totalItemsCleared: Int {
        items.reduce(0) { $0 + $1.quantity }
    }

    private var skippedToday: Bool {
        skippedDayKeys.contains(todayKey)
    }

    private var clearedDaySet: Set<Int> {
        progress.clearedDays
    }

    private var streakCount: Int {
        progress.streakCount
    }

    /// Current Monday-through-Sunday 7-day strip showing exact completed/skipped/pending status.
    private var currentWeekSlots: [WeekDaySlot] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        cal.firstWeekday = 2 // Monday
        let todayStart = cal.startOfDay(for: now)
        let weekday = cal.component(.weekday, from: todayStart)
        let daysFromMonday = (weekday + 5) % 7
        guard let monday = cal.date(byAdding: .day, value: -daysFromMonday, to: todayStart) else {
            return []
        }

        let labels = ["M", "T", "W", "T", "F", "S", "S"]
        return (0..<7).compactMap { offset in
            guard let date = cal.date(byAdding: .day, value: offset, to: monday) else { return nil }
            let key = ChallengeRules.dayKey(for: date, calendar: cal)
            let isToday = (key == todayKey)
            let isFuture = date > todayStart
            let loggedQty = (itemsByDayKey[key] ?? []).reduce(0) { $0 + $1.quantity }
            let isSkipped = skippedDayKeys.contains(key)
            let dayNum = ChallengeRules.dayNumber(startDate: profile.startDate, now: date, calendar: cal)
            let isCleared = loggedQty > 0 && clearedDaySet.contains(dayNum) && !isSkipped

            return WeekDaySlot(
                id: key,
                label: labels[offset],
                isToday: isToday,
                isCleared: isCleared,
                isSkipped: isSkipped,
                isFuture: isFuture
            )
        }
    }

    private var kipState: KipPresentation {
        let hour = Calendar.current.component(.hour, from: now)
        let raw = KipStateEngine.evaluate(
            daysCompleted: clearedDaySet.count,
            completedToday: completedToday,
            quotaToday: quotaToday,
            hourOfDay: hour,
            skippedToday: skippedToday,
            justDissolved: justDissolved
        )
        let cappedShell: KipShellStage = (!store.isPro && ChallengeRules.requiresPro(forShell: raw.shell, isPro: false))
            ? .shoebox
            : raw.shell
        return KipPresentation(
            shell: cappedShell,
            mood: raw.mood,
            quip: raw.quip,
            nextShell: raw.nextShell,
            daysUntilNextShell: raw.daysUntilNextShell
        )
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        weekStreakCard
                        kipHeroStage
                        todaysActivityCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 118)
                }

                floatingActionBar
                    .padding(.horizontal, 20)
                    .padding(.bottom, 14)
            }
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                loadActiveIdea()
            }
            .onChange(of: referenceDate) { _, _ in
                loadActiveIdea()
                customTapQuip = nil
            }
            .sheet(isPresented: $showFocusTimer) {
                FocusTimerSheet(
                    shell: kipState.shell,
                    activeIdeaTitle: activeIdea?.title,
                    onSnapProof: {
                        showCaptureSheet = true
                    }
                )
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !store.isPro {
                        Button {
                            HapticsAndAudio.shared.playTap()
                            showPaywall = true
                        } label: {
                            Label("Pro", systemImage: "sparkles")
                                .font(.caption.weight(.bold))
                        }
                    } else {
                        Text("Day \(dayNumber)")
                            .font(.system(.caption, design: .rounded, weight: .heavy))
                            .foregroundStyle(UnstuffTheme.coral)
                    }
                }
            }
            .sheet(isPresented: $showCaptureSheet) {
                CaptureFlowView(
                    dayNumber: dayNumber,
                    mode: profile.challengeMode,
                    remainingToday: max(1, remainingToday),
                    activeIdea: activeIdea,
                    beforeImage: activeBeforeImage
                ) { qty, cat, fate, loot, caption, isDigital, thumb in
                    insertItem(
                        quantity: qty,
                        category: cat,
                        fate: fate,
                        lootCents: loot,
                        caption: caption,
                        isDigital: isDigital,
                        thumbnailData: thumb
                    )
                }
            }
            .sheet(isPresented: $showInspiration) {
                InspirationSheet(
                    dayNumber: dayNumber,
                    isPro: store.isPro,
                    onPickIdea: { idea in
                        let task = RoomScanTask(
                            title: idea.title,
                            action: idea.actionPrompt,
                            estimatedMinutes: idea.estimatedMinutes,
                            category: idea.suggestedCategory,
                            symbolName: idea.symbolName
                        )
                        ActiveScannedMissionStore.clear()
                        ActiveScannedMissionStore.save(task: task, beforeImage: nil, dayKey: todayKey)
                        loadActiveIdea()
                        customTapQuip = "Love it! Clear “\(idea.title)” and tap below when you're done!"
                    },
                    onPickScannedTask: { task, beforeImg in
                        ActiveScannedMissionStore.save(task: task, beforeImage: beforeImg, dayKey: todayKey)
                        loadActiveIdea()
                        customTapQuip = "Awesome pick! Go clear “\(task.title)” — tap below when you're done!"
                        HapticsAndAudio.shared.playKipBoop()
                    },
                    onRequestUpgrade: {
                        showPaywall = true
                    }
                )
            }
            .sheet(isPresented: $showSkipSheet) {
                SkipTaxSheet(
                    dayNumber: dayNumber,
                    remainingItems: max(1, remainingToday),
                    lockedTier: profile.preferredSkipTier,
                    onPaidSkip: { tier, cents in
                        recordPaidSkip(tier: tier, amountCents: cents)
                    },
                    onFreeEscape: {
                        recordFreeEscape()
                    }
                )
            }
            .sheet(item: $celebrationEvent) { event in
                DayCelebrationSheet(
                    dayNumber: event.dayNumber,
                    streakCount: event.streakCount,
                    totalItemsCleared: event.totalItems,
                    currentShell: event.currentShell,
                    upgradedShell: event.upgradedShell,
                    nextShell: event.nextShell,
                    daysUntilNextShell: event.daysUntilNextShell,
                    challengeMode: event.challengeMode,
                    bankedSurplus: event.bankedSurplus,
                    isPro: store.isPro,
                    justUnlockedApps: event.justUnlockedApps,
                    onRequestPro: {
                        showPaywall = true
                    }
                )
            }
        }
    }

    private func loadActiveIdea() {
        activeIdeaRecord = ActiveScannedMissionStore.load(forDayKey: todayKey)
        activeBeforeImage = ActiveScannedMissionStore.loadBeforeImage(forDayKey: todayKey)
    }

    // MARK: - Option A: 7-Day Week Strip + Explicit Streak & Done-Today Card

    private var weekStreakCard: some View {
        SolidContentCard(cornerRadius: 22, padding: 14) {
            VStack(spacing: 11) {
                HStack(spacing: 8) {
                    HStack(spacing: 5) {
                        Image(systemName: isDoneToday ? "flame.fill" : "flame")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isDoneToday ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                        Text(streakCount == 0 ? "Start Your Streak" : "\(streakCount)-Day Streak")
                            .font(.system(.subheadline, design: .rounded, weight: .heavy))
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            .contentTransition(.numericText())
                    }

                    Spacer()

                    HStack(spacing: 4) {
                        Image(systemName: isDoneToday ? "checkmark.circle.fill" : "clock.fill")
                            .font(.caption2.weight(.bold))
                        Text(skippedToday ? "Streak Protected" : (isDoneToday ? "Done Today" : "Not Done Today"))
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background((isDoneToday && !skippedToday ? UnstuffTheme.sage : UnstuffTheme.coral).opacity(0.14), in: Capsule())
                    .foregroundStyle(isDoneToday && !skippedToday ? UnstuffTheme.sage : UnstuffTheme.coral)
                }

                HStack(spacing: 0) {
                    ForEach(currentWeekSlots) { slot in
                        VStack(spacing: 5) {
                            Text(slot.label)
                                .font(.system(size: 11, weight: slot.isToday ? .heavy : .semibold, design: .rounded))
                                .foregroundStyle(slot.isToday ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))

                            ZStack {
                                if slot.isCleared {
                                    Circle()
                                        .fill(UnstuffTheme.sage)
                                        .frame(width: 28, height: 28)
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .black))
                                        .foregroundStyle(.white)
                                } else if slot.isSkipped {
                                    Circle()
                                        .fill(UnstuffTheme.coralSoft)
                                        .frame(width: 28, height: 28)
                                    Image(systemName: "receipt")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(UnstuffTheme.coral)
                                } else if slot.isToday {
                                    Circle()
                                        .strokeBorder(
                                            UnstuffTheme.coral,
                                            style: StrokeStyle(lineWidth: 2, dash: [4, 3])
                                        )
                                        .frame(width: 28, height: 28)
                                    Circle()
                                        .fill(UnstuffTheme.coral)
                                        .frame(width: 6, height: 6)
                                } else {
                                    Circle()
                                        .strokeBorder(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 1.5)
                                        .frame(width: 28, height: 28)
                                        .opacity(slot.isFuture ? 0.55 : 0.9)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    // MARK: - Kip Hero Stage

    private var kipHeroStage: some View {
        SolidContentCard(cornerRadius: 28, padding: 18) {
            VStack(spacing: 10) {
                if screenTime.isShieldingActive && remainingToday > 0 && !skippedToday {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                            .font(.caption.weight(.bold))
                        Text("\(screenTime.selectedAppCount) \(screenTime.selectedAppCount == 1 ? "app" : "apps") locked · Log today's win to unlock")
                            .font(.caption.weight(.bold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                    .foregroundStyle(UnstuffTheme.coral)
                }

                KipMascotView(
                    shell: kipState.shell,
                    mood: kipState.mood,
                    size: 196,
                    celebrationPulse: celebrationPulse,
                    onTap: {
                        HapticsAndAudio.shared.playKipBoop()
                        tapSeed += 1
                        customTapQuip = KipStateEngine.tapQuip(for: kipState.mood, seed: tapSeed)
                    }
                )

                KipSpeechBubble(text: customTapQuip ?? kipState.quip)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Freeform Activity Card (+ Optional "Need Inspiration?")

    private var todaysActivityCard: some View {
        let ratio = min(1.0, Double(completedToday) / Double(max(1, quotaToday)))
        return SolidContentCard(cornerRadius: 24, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    if let beforeImg = activeBeforeImage, remainingToday > 0, !skippedToday {
                        ZStack(alignment: .bottom) {
                            Image(uiImage: beforeImg)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 62, height: 62)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(UnstuffTheme.coral, lineWidth: 2)
                                )
                            Text("BEFORE")
                                .font(.system(size: 8, weight: .heavy, design: .rounded))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(.black.opacity(0.68), in: Capsule())
                                .foregroundStyle(.white)
                                .padding(.bottom, 3)
                        }
                    } else {
                        ZStack {
                            Circle()
                                .stroke(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 8)
                            Circle()
                                .trim(from: 0, to: ratio)
                                .stroke(
                                    remainingToday == 0 ? UnstuffTheme.sage : UnstuffTheme.coral,
                                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: ratio)

                            if remainingToday == 0 {
                                Image(systemName: "checkmark")
                                    .font(.title3.weight(.black))
                                    .foregroundStyle(UnstuffTheme.sage)
                            } else if let idea = activeIdea {
                                Image(systemName: idea.symbolName)
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(UnstuffTheme.coral)
                            } else if profile.challengeMode == .microZones {
                                Image(systemName: "sparkles")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(UnstuffTheme.coral)
                            } else {
                                VStack(spacing: 0) {
                                    Text("\(completedToday)")
                                        .font(.system(.title3, design: .rounded, weight: .heavy))
                                        .monospacedDigit()
                                        .contentTransition(.numericText())
                                    Text("of \(quotaToday)")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                }
                            }
                        }
                        .frame(width: 62, height: 62)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        if skippedToday {
                            Text("Day \(dayNumber) Skipped (Streak Safe)")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.coral)
                            Text("Stamped on your Clutter Receipt. Fresh start tomorrow!")
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        } else if remainingToday == 0 {
                            Text("Today's Win Logged!")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.sage)
                            Text(profile.challengeMode.stoppingCue)
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .fixedSize(horizontal: false, vertical: true)
                            if profile.challengeMode == .classic30 && progress.bankedAfterToday > 0 {
                                Label("Sprint Bank: +\(progress.bankedAfterToday) ready", systemImage: "bolt.fill")
                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(UnstuffTheme.sage.opacity(0.14), in: Capsule())
                                    .foregroundStyle(UnstuffTheme.sage)
                                    .padding(.top, 2)
                            }
                        } else if let idea = activeIdea {
                            HStack(spacing: 6) {
                                Text("INSPIRATION PICK · ~\(idea.estimatedMinutes) MIN")
                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                                    .foregroundStyle(UnstuffTheme.coral)
                                Spacer()
                                Button {
                                    HapticsAndAudio.shared.playTap()
                                    ActiveScannedMissionStore.clear()
                                    loadActiveIdea()
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption2.weight(.bold))
                                        .padding(6)
                                        .background(UnstuffTheme.canvas(for: colorScheme), in: Circle())
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Clear inspiration pick")
                            }
                            Text(idea.title)
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Text(idea.actionPrompt)
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Tidy this spot first, then tap below to snap your proof photo.")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(UnstuffTheme.sage)
                                .padding(.top, 2)
                        } else if profile.challengeMode == .microZones {
                            Text("Clear anything in your space")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Text("Tidy one small spot or grab items you're ready to let go of, then snap a quick proof photo.")
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("\(remainingToday) \(remainingToday == 1 ? "item" : "items") left today")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Text(profile.challengeMode == .dailyFive
                                 ? "Snap one pile of 5 (single photo!) or clear items one at a time. Stop at 5!"
                                 : (progress.bankAppliedToday > 0
                                    ? "Momentum Sprint: \(progress.bankAppliedToday) banked \(progress.bankAppliedToday == 1 ? "item" : "items") applied! Log \(remainingToday) more for Day \(dayNumber)."
                                    : "Momentum Sprint: log \(quotaToday) \(quotaToday == 1 ? "item" : "items") for Day \(dayNumber). Extra items bank forward!"))
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .fixedSize(horizontal: false, vertical: true)
                            if profile.challengeMode == .classic30 && progress.bankedBeforeToday > 0 {
                                Label("+\(progress.bankedBeforeToday) in Sprint Bank", systemImage: "bolt.fill")
                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                                    .foregroundStyle(UnstuffTheme.coral)
                                    .padding(.top, 2)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }

                // Optional Helpers: 2-Min Focus Timer + Inspiration (Quick Ideas & AI Room Scan)
                if remainingToday > 0 && !skippedToday {
                    Divider()
                    HStack(spacing: 10) {
                        Button {
                            HapticsAndAudio.shared.playTap()
                            showFocusTimer = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "timer")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(UnstuffTheme.sage)
                                Text("2-Min Timer")
                                    .font(.system(.footnote, design: .rounded, weight: .bold))
                                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(UnstuffTheme.sage.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            HapticsAndAudio.shared.playTap()
                            showInspiration = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(UnstuffTheme.coral)
                                Text(activeIdea != nil ? "New Idea · AI" : "Inspiration · AI")
                                    .font(.system(.footnote, design: .rounded, weight: .bold))
                                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(UnstuffTheme.coral.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Floating Liquid Glass Action Bar

    private var floatingActionBar: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    HapticsAndAudio.shared.playTap()
                    showCaptureSheet = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: remainingToday == 0 ? "plus.circle.fill" : "camera.fill")
                            .font(.headline)
                        Text(primaryCTATitle)
                            .font(.system(.headline, design: .rounded, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(remainingToday == 0 ? UnstuffTheme.sage : UnstuffTheme.coral).interactive(), in: Capsule())

                if remainingToday > 0 && !skippedToday {
                    Button {
                        HapticsAndAudio.shared.playTap()
                        showSkipSheet = true
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.subheadline.weight(.bold))
                            .frame(width: 54, height: 54)
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    }
                    .glassEffect(.regular.interactive(), in: Circle())
                    .accessibilityLabel("Need to skip today?")
                }
            }
        }
    }

    private var primaryCTATitle: String {
        if remainingToday == 0 {
            return "Log Bonus Win"
        }
        if activeIdea != nil {
            return "I'm Done — Snap Proof"
        }
        return profile.challengeMode == .microZones ? "Log Today's Win" : "Log Cleared Item"
    }

    // MARK: - Mutations

    private func insertItem(
        quantity: Int,
        category: ItemCategory,
        fate: ItemFate,
        lootCents: Int,
        caption: String,
        isDigital: Bool,
        thumbnailData: Data?
    ) {
        let wasClearedBefore = progress.clearedDays.contains(dayNumber) || skippedToday
        let wasShieldedBefore = screenTime.isShieldingActive
        let shellBefore = KipStateEngine.shellStage(forCompletedDays: clearedDaySet.count)

        var updatedLoggedByDay = loggedByDay
        updatedLoggedByDay[dayNumber, default: 0] += quantity
        let afterProgress = ChallengeRules.evaluateProgress(
            mode: profile.challengeMode,
            currentDay: dayNumber,
            dailyTidyGoal: profile.dailyTidyGoal,
            loggedByDay: updatedLoggedByDay,
            skippedDays: skippedDaySet
        )

        let item = DeclutteredItem(
            createdAt: Date(),
            dayNumber: dayNumber,
            dayKey: todayKey,
            quantity: quantity,
            category: category,
            fate: fate,
            lootCents: lootCents,
            caption: caption,
            isDigital: isDigital,
            thumbnailData: thumbnailData
        )
        modelContext.insert(item)
        try? modelContext.save()

        ActiveScannedMissionStore.clear()
        loadActiveIdea()
        customTapQuip = nil
        justDissolved = true
        celebrationPulse += 1
        onStateMutated()

        if !wasClearedBefore && afterProgress.clearedDays.contains(dayNumber) {
            let newClearedCount = afterProgress.clearedDays.count
            let rawShellAfter = KipStateEngine.shellStage(forCompletedDays: newClearedCount)
            let shellAfter: KipShellStage = (!store.isPro && ChallengeRules.requiresPro(forShell: rawShellAfter, isPro: false))
                ? .shoebox
                : rawShellAfter
            let upgraded = shellAfter > shellBefore ? shellAfter : nil
            let nextInfo = KipStateEngine.nextShellInfo(forCompletedDays: newClearedCount)

            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(320))
                celebrationEvent = CelebrationPayload(
                    dayNumber: dayNumber,
                    streakCount: afterProgress.streakCount,
                    totalItems: totalItemsCleared + quantity,
                    currentShell: shellAfter,
                    upgradedShell: upgraded,
                    nextShell: nextInfo?.0,
                    daysUntilNextShell: nextInfo?.1,
                    challengeMode: profile.challengeMode,
                    bankedSurplus: afterProgress.bankedAfterToday,
                    justUnlockedApps: wasShieldedBefore
                )
            }
        }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            justDissolved = false
        }
    }

    private func recordPaidSkip(tier: SkipTier, amountCents: Int) {
        let event = SkipEvent(
            createdAt: Date(),
            dayNumber: dayNumber,
            dayKey: todayKey,
            tier: tier,
            amountCents: amountCents,
            reason: "Clutter Tax Paid (\(tier.shortPrice))"
        )
        modelContext.insert(event)
        try? modelContext.save()
        customTapQuip = nil
        HapticsAndAudio.shared.playGuiltySigh()
        onStateMutated()
    }

    private func recordFreeEscape() {
        profile.lastFreeEscapeDayKey = todayKey
        ScreenTimeBridge.shared.removeShield()
        profile.isAppLockShielded = false
        try? modelContext.save()
        onStateMutated()
    }
}
