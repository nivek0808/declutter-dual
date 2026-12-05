import SwiftData
import SwiftUI
import UIKit
import UnstuffCore

/// Calm, single-screen Today homepage:
/// Kip + reactive speech bubble + Today's 1 Spot (with Swap & "Where Do I Start?" AI Room Scan) + primary CTA.
/// The 30-day winding timeline now lives cleanly on its own dedicated Path tab.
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
    @State private var screenTime = ScreenTimeBridge.shared

    @State private var celebrationPulse = 0
    @State private var justDissolved = false
    @State private var customTapQuip: String?
    @State private var tapSeed = 0
    @State private var celebrationEvent: CelebrationPayload?
    @State private var showRoomScan = false
    @State private var activeScannedRecord: ActiveScannedMission?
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
    }

    private var now: Date { Date() }
    private var dayNumber: Int { ChallengeRules.dayNumber(startDate: profile.startDate, now: now) }
    private var todayKey: String { ChallengeRules.dayKey(for: now) }
    private var quotaToday: Int {
        ChallengeRules.quota(mode: profile.challengeMode, dayNumber: dayNumber, dailyTidyGoal: profile.dailyTidyGoal)
    }

    private var todaysMission: DailyMission {
        if let activeScannedRecord {
            return activeScannedRecord.toDailyMission(dayNumber: dayNumber)
        }
        return MissionLibrary.mission(forDay: dayNumber, swapOffset: profile.missionSwapOffset)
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
                    VStack(spacing: 16) {
                        compactTopStatus
                        kipHeroStage
                        todaysMissionCard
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
                loadActiveScannedMission()
            }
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
                    mission: (profile.challengeMode == .microZones || activeScannedRecord != nil) ? todaysMission : nil,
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
            .sheet(isPresented: $showRoomScan) {
                RoomScanSheet(
                    isPro: store.isPro,
                    onSelectTask: { task, beforeImg in
                        ActiveScannedMissionStore.save(task: task, beforeImage: beforeImg, dayKey: todayKey)
                        loadActiveScannedMission()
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
                    daysUntilNextShell: event.daysUntilNextShell
                )
            }
        }
    }

    private func loadActiveScannedMission() {
        activeScannedRecord = ActiveScannedMissionStore.load(forDayKey: todayKey)
        activeBeforeImage = ActiveScannedMissionStore.loadBeforeImage(forDayKey: todayKey)
    }

    // MARK: - Compact Status Strip

    private var compactTopStatus: some View {
        HStack {
            Text("DAY \(dayNumber) · \(profile.challengeMode.title.uppercased())")
                .font(.caption.weight(.heavy))
                .foregroundStyle(UnstuffTheme.coral)
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "clock")
                    .font(.caption2.weight(.bold))
                Text(ChallengeRules.nextMidnight(from: now), style: .relative)
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .monospacedDigit()
            }
            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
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
                        Text("\(screenTime.selectedAppCount) \(screenTime.selectedAppCount == 1 ? "app" : "apps") locked · Clear today's spot to unlock")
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

    // MARK: - Compact Today's Spot Card (+ "Where Do I Start?" AI Room Scan)

    private var todaysMissionCard: some View {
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
                            Text("Today's Spot Cleared!")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.sage)
                            Text("Kip is thrilled. Check your 30-Day Path tab or log a bonus win anytime.")
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        } else if profile.challengeMode == .microZones || activeScannedRecord != nil {
                            HStack(spacing: 6) {
                                Text(activeScannedRecord != nil ? "ACTIVE AI PICK · ~2 MIN" : "TODAY'S ~\(todaysMission.estimatedMinutes) MIN SPOT")
                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                                    .foregroundStyle(UnstuffTheme.coral)
                                Spacer()
                                Button {
                                    HapticsAndAudio.shared.playTap()
                                    if activeScannedRecord != nil {
                                        ActiveScannedMissionStore.clear()
                                        loadActiveScannedMission()
                                    } else {
                                        profile.missionSwapOffset += 1
                                        try? modelContext.save()
                                    }
                                } label: {
                                    Label(activeScannedRecord != nil ? "Reset" : "Swap", systemImage: "arrow.triangle.2.circlepath")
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

                            Text("Tidy this spot first, then tap below to snap your after photo.")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(UnstuffTheme.sage)
                                .padding(.top, 2)
                        } else {
                            Text("\(remainingToday) \(remainingToday == 1 ? "item" : "items") left today")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Text(profile.challengeMode == .dailyFive
                                 ? "Snap one pile of 5 (single photo!) or clear items one at a time."
                                 : "Classic 30: snap items or clear piles until Day \(dayNumber) hits \(quotaToday).")
                                .font(.footnote)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        }
                    }
                    Spacer(minLength: 0)
                }

                // "Where Do I Start?" AI Room Scan quick chip (1 free/week, unlimited Pro)
                if remainingToday > 0 && !skippedToday {
                    Divider()
                    Button {
                        HapticsAndAudio.shared.playTap()
                        showRoomScan = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "camera.viewfinder")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(UnstuffTheme.coral)
                            Text(activeScannedRecord != nil ? "Scan a different messy spot" : "Overwhelmed? Scan a messy spot")
                                .font(.system(.footnote, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            Spacer()
                            Text(store.isPro ? "AI COACH" : (RoomScannerService.shared.canScan(isPro: false) ? "1 FREE" : "PRO"))
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                                .foregroundStyle(UnstuffTheme.coral)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        }
                    }
                    .buttonStyle(.plain)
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
        return (profile.challengeMode == .microZones || activeScannedRecord != nil)
            ? "I'm Done — Snap Proof"
            : "Log Cleared Item"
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

        ActiveScannedMissionStore.clear()
        loadActiveScannedMission()
        customTapQuip = nil
        justDissolved = true
        celebrationPulse += 1
        onStateMutated()

        let newCompletedToday = completedToday + quantity
        if !wasClearedBefore && newCompletedToday >= quotaToday {
            let newClearedCount = clearedDaySet.contains(dayNumber) ? clearedDaySet.count : (clearedDaySet.count + 1)
            let rawShellAfter = KipStateEngine.shellStage(forCompletedDays: newClearedCount)
            let shellAfter: KipShellStage = (!store.isPro && ChallengeRules.requiresPro(forShell: rawShellAfter, isPro: false))
                ? .shoebox
                : rawShellAfter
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
