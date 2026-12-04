import SwiftData
import SwiftUI
import UIKit
import UnstuffCore

struct TodayView: View {
    let profile: UserProfile
    let items: [DeclutteredItem]
    let skips: [SkipEvent]
    @Binding var showCaptureSheet: Bool
    @Binding var showSkipSheet: Bool
    @Binding var showPaywall: Bool
    let onStateMutated: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared

    @State private var celebrationPulse = 0
    @State private var justDissolved = false
    @State private var customTapQuip: String?
    @State private var tapSeed = 0
    @State private var celebrationEvent: CelebrationPayload?

    private struct CelebrationPayload: Identifiable {
        let id = UUID()
        let dayNumber: Int
        let streakCount: Int
        let totalItems: Int
        let currentShell: KipShellStage
        let upgradedShell: KipShellStage?
        let nextShell: KipShellStage?
        let daysUntilNextShell: Int?
    }

    private var now: Date { Date() }
    private var dayNumber: Int { ChallengeRules.dayNumber(startDate: profile.startDate, now: now) }
    private var todayKey: String { ChallengeRules.dayKey(for: now) }
    private var quotaToday: Int {
        ChallengeRules.quota(mode: profile.challengeMode, dayNumber: dayNumber, dailyTidyGoal: profile.dailyTidyGoal)
    }

    private var todaysMission: DailyMission {
        MissionLibrary.mission(forDay: dayNumber, swapOffset: profile.missionSwapOffset)
    }

    private var itemsByDay: [Int: [DeclutteredItem]] {
        Dictionary(grouping: items, by: \.dayNumber)
    }

    private var todayItems: [DeclutteredItem] {
        items.filter { $0.dayKey == todayKey }
    }

    private var completedToday: Int {
        todayItems.reduce(0) { $0 + $1.quantity }
    }

    private var remainingToday: Int {
        max(0, quotaToday - completedToday)
    }

    private var totalItemsCleared: Int {
        items.reduce(0) { $0 + $1.quantity }
    }

    private var skippedToday: Bool {
        skips.contains { $0.dayKey == todayKey }
    }

    private var skippedDaySet: Set<Int> {
        Set(skips.map(\.dayNumber))
    }

    private var clearedDaySet: Set<Int> {
        var set = Set<Int>()
        for (day, dayItems) in itemsByDay {
            let count = dayItems.reduce(0) { $0 + $1.quantity }
            let q = ChallengeRules.quota(mode: profile.challengeMode, dayNumber: day, dailyTidyGoal: profile.dailyTidyGoal)
            if count >= q { set.insert(day) }
        }
        for s in skips { set.insert(s.dayNumber) }
        return set
    }

    private var streakCount: Int {
        ChallengeRules.computeStreak(completedOrSkippedDays: clearedDaySet, todayDayNumber: dayNumber)
    }

    private var kipState: KipPresentation {
        let hour = Calendar.current.component(.hour, from: now)
        return KipStateEngine.evaluate(
            daysCompleted: clearedDaySet.count,
            completedToday: completedToday,
            quotaToday: quotaToday,
            hourOfDay: hour,
            skippedToday: skippedToday,
            justDissolved: justDissolved
        )
    }

    private var isProLockedDay: Bool {
        ChallengeRules.requiresProForDay(dayNumber: dayNumber, isPro: store.isPro)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        momentumHeaderRow
                        kipHeroStage
                        todaysMissionCard
                        JourneyPathView(
                            currentDay: dayNumber,
                            mode: profile.challengeMode,
                            clearedDays: clearedDaySet,
                            skippedDays: skippedDaySet,
                            itemsByDay: itemsByDay,
                            currentShell: kipState.shell,
                            onStartToday: { triggerPrimaryAction() }
                        )
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 120)
                }

                floatingActionBar
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
            }
            .navigationTitle("Unstuff")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(UnstuffTheme.coral)
                        Text("\(streakCount)")
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: Capsule())
                }

                ToolbarItem(placement: .topBarTrailing) {
                    if !store.isPro {
                        Button {
                            HapticsAndAudio.shared.playTap()
                            showPaywall = true
                        } label: {
                            Label("Pro", systemImage: "sparkles")
                                .font(.caption.weight(.bold))
                        }
                    }
                }
            }
            .sheet(isPresented: $showCaptureSheet) {
                CaptureFlowView(
                    dayNumber: dayNumber,
                    mode: profile.challengeMode,
                    remainingToday: max(1, remainingToday),
                    mission: profile.challengeMode == .microZones ? todaysMission : nil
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
            .sheet(isPresented: $showSkipSheet) {
                SkipTaxSheet(
                    dayNumber: dayNumber,
                    remainingItems: max(1, remainingToday),
                    preferredTier: profile.preferredSkipTier,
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
                    daysUntilNextShell: event.daysUntilNextShell
                )
            }
        }
    }

    // MARK: - Top Momentum Header

    private var momentumHeaderRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("DAY \(dayNumber) · \(profile.challengeMode.title.uppercased())")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(UnstuffTheme.coral)
                Text(MissionLibrary.bagEquivalentText(forItems: totalItemsCleared))
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("MIDNIGHT IN")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                Text(ChallengeRules.nextMidnight(from: now), style: .relative)
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
            }
        }
    }

    // MARK: - Kip 2.0 Hero Stage + Comic Speech Bubble

    private var kipHeroStage: some View {
        SolidContentCard(cornerRadius: 28, padding: 18) {
            VStack(spacing: 10) {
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

                if let next = kipState.nextShell, let daysLeft = kipState.daysUntilNextShell {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption2)
                            .foregroundStyle(UnstuffTheme.coral)
                        Text("\(daysLeft) \(daysLeft == 1 ? "day" : "days") until Kip's \(next.title)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    }
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Today's Guided Mission & Progress Card

    private var todaysMissionCard: some View {
        let ratio = min(1.0, Double(completedToday) / Double(max(1, quotaToday)))
        return SolidContentCard(cornerRadius: 24, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    ZStack {
                        Circle()
                            .stroke(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 9)
                        Circle()
                            .trim(from: 0, to: ratio)
                            .stroke(
                                remainingToday == 0 ? UnstuffTheme.sage : UnstuffTheme.coral,
                                style: StrokeStyle(lineWidth: 9, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: ratio)

                        if remainingToday == 0 {
                            Image(systemName: "checkmark")
                                .font(.title3.weight(.black))
                                .foregroundStyle(UnstuffTheme.sage)
                        } else if profile.challengeMode == .microZones {
                            Image(systemName: todaysMission.symbolName)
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
                    .frame(width: 68, height: 68)

                    VStack(alignment: .leading, spacing: 4) {
                        if skippedToday {
                            Text("Day \(dayNumber) Skipped (Streak Safe)")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.coral)
                            Text("Stamped on your Clutter Receipt. Zero shame — fresh mission tomorrow!")
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        } else if remainingToday == 0 {
                            Text("Today's Goal Cleared!")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.sage)
                            Text("Kip is thrilled. Log bonus items anytime or admire your 30-day path below.")
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        } else if profile.challengeMode == .microZones {
                            HStack(spacing: 6) {
                                Text("TODAY'S ~\(todaysMission.estimatedMinutes) MIN MISSION")
                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                                    .foregroundStyle(UnstuffTheme.coral)
                                Spacer()
                                Button {
                                    HapticsAndAudio.shared.playTap()
                                    profile.missionSwapOffset += 1
                                    try? modelContext.save()
                                } label: {
                                    Label("Swap", systemImage: "arrow.triangle.2.circlepath")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(UnstuffTheme.canvas(for: colorScheme), in: Capsule())
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                }
                                .buttonStyle(.plain)
                            }
                            Text(todaysMission.title)
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Text(todaysMission.actionPrompt)
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("\(remainingToday) \(remainingToday == 1 ? "item" : "items") left today")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Text(profile.challengeMode == .dailyFive
                                 ? "Snap one pile of 5 (single photo!) or clear items one at a time."
                                 : "Classic 30 Hardcore: snap items or clear piles until Day \(dayNumber) hits \(quotaToday).")
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    // MARK: - Floating Liquid Glass Action Bar

    private var floatingActionBar: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    triggerPrimaryAction()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: isProLockedDay ? "lock.fill" : (remainingToday == 0 ? "plus.circle.fill" : "camera.fill"))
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
        if isProLockedDay {
            return "Unlock Day \(dayNumber) (Pro)"
        }
        if remainingToday == 0 {
            return "Log Bonus Win"
        }
        return profile.challengeMode == .microZones ? "Done! Snap Proof" : "Unstuff Item"
    }

    private func triggerPrimaryAction() {
        HapticsAndAudio.shared.playTap()
        if isProLockedDay {
            showPaywall = true
        } else {
            showCaptureSheet = true
        }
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
        let wasClearedBefore = completedToday >= quotaToday
        let shellBefore = KipStateEngine.shellStage(forCompletedDays: clearedDaySet.count)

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

        customTapQuip = nil
        justDissolved = true
        celebrationPulse += 1
        onStateMutated()

        let newCompletedToday = completedToday + quantity
        if !wasClearedBefore && newCompletedToday >= quotaToday {
            let newClearedCount = clearedDaySet.contains(dayNumber) ? clearedDaySet.count : (clearedDaySet.count + 1)
            let shellAfter = KipStateEngine.shellStage(forCompletedDays: newClearedCount)
            let upgraded = shellAfter > shellBefore ? shellAfter : nil
            let nextInfo = KipStateEngine.nextShellInfo(forCompletedDays: newClearedCount)
            let updatedClearedSet = clearedDaySet.union([dayNumber])
            let newStreak = ChallengeRules.computeStreak(completedOrSkippedDays: updatedClearedSet, todayDayNumber: dayNumber)

            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(320))
                celebrationEvent = CelebrationPayload(
                    dayNumber: dayNumber,
                    streakCount: newStreak,
                    totalItems: totalItemsCleared + quantity,
                    currentShell: shellAfter,
                    upgradedShell: upgraded,
                    nextShell: nextInfo?.0,
                    daysUntilNextShell: nextInfo?.1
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
