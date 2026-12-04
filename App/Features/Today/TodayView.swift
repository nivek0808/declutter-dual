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

    private var now: Date { Date() }
    private var dayNumber: Int { ChallengeRules.dayNumber(startDate: profile.startDate, now: now) }
    private var todayKey: String { ChallengeRules.dayKey(for: now) }
    private var quotaToday: Int {
        ChallengeRules.quota(mode: profile.challengeMode, dayNumber: dayNumber, dailyTidyGoal: profile.dailyTidyGoal)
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

    private var skippedToday: Bool {
        skips.contains { $0.dayKey == todayKey }
    }

    private var clearedDaySet: Set<Int> {
        var set = Set<Int>()
        let grouped = Dictionary(grouping: items, by: \.dayNumber)
        for (day, dayItems) in grouped {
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
                        headerStatsRow
                        kipHeroStage
                        progressCard
                        todayGallerySection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 118)
                }

                // Floating Liquid Glass primary action bar (HIG functional layer)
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
                            showPaywall = true
                        } label: {
                            Label("Pro", systemImage: "sparkles")
                                .font(.caption.weight(.bold))
                        }
                    }
                }
            }
            .sheet(isPresented: $showCaptureSheet) {
                CaptureFlowView(dayNumber: dayNumber, remainingToday: max(1, remainingToday)) { qty, cat, fate, loot, caption, isDigital, thumb in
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
        }
    }

    // MARK: - Subviews

    private var headerStatsRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("DAY \(dayNumber) · \(profile.challengeMode.title.uppercased())")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(UnstuffTheme.coral)
                Text(kipState.shell.title)
                    .font(.system(.title3, design: .rounded, weight: .bold))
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

    private var kipHeroStage: some View {
        SolidContentCard(cornerRadius: 28, padding: 18) {
            VStack(spacing: 12) {
                KipMascotView(
                    shell: kipState.shell,
                    mood: kipState.mood,
                    size: 184,
                    celebrationPulse: celebrationPulse,
                    onTap: {
                        HapticsAndAudio.shared.playKipBoop()
                        tapSeed += 1
                        customTapQuip = KipStateEngine.tapQuip(for: kipState.mood, seed: tapSeed)
                    }
                )

                Text(customTapQuip ?? kipState.quip)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 10)
                    .animation(.easeInOut(duration: 0.2), value: customTapQuip)

                if let next = kipState.nextShell, let daysLeft = kipState.daysUntilNextShell {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption2)
                            .foregroundStyle(UnstuffTheme.coral)
                        Text("\(daysLeft) \(daysLeft == 1 ? "day" : "days") until \(next.title)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(UnstuffTheme.canvas(for: colorScheme), in: Capsule())
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var progressCard: some View {
        let ratio = min(1.0, Double(completedToday) / Double(max(1, quotaToday)))
        return SolidContentCard(cornerRadius: 24, padding: 18) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: ratio)
                        .stroke(
                            remainingToday == 0 ? UnstuffTheme.sage : UnstuffTheme.coral,
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: ratio)

                    VStack(spacing: 0) {
                        Text("\(completedToday)")
                            .font(.system(.title2, design: .rounded, weight: .heavy))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("of \(quotaToday)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    }
                }
                .frame(width: 78, height: 78)

                VStack(alignment: .leading, spacing: 6) {
                    if skippedToday {
                        Text("Skipped via Clutter Tax")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(UnstuffTheme.coral)
                        Text("Your streak is safe today. Receipt updated.")
                            .font(.footnote)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    } else if remainingToday == 0 {
                        Text("Today's Quota Cleared!")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(UnstuffTheme.sage)
                        Text("You can keep dissolving bonus items anytime.")
                            .font(.footnote)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    } else {
                        Text("\(remainingToday) \(remainingToday == 1 ? "item" : "items") to go")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        Text("Snap physical clutter or clear digital photos & apps.")
                            .font(.footnote)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    }
                }
                Spacer()
            }
        }
    }

    private var todayGallerySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("LET GO TODAY")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                Spacer()
                let totalLoot = todayItems.reduce(0) { $0 + $1.lootCents }
                if totalLoot > 0 {
                    Text("Loot: \(ReceiptSummary.formatCurrency(cents: totalLoot))")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(UnstuffTheme.sage)
                }
            }

            if todayItems.isEmpty {
                SolidContentCard(cornerRadius: 20, padding: 18) {
                    HStack(spacing: 12) {
                        Image(systemName: "camera.viewfinder")
                            .font(.title2)
                            .foregroundStyle(UnstuffTheme.coral)
                        Text("Nothing dissolved yet today. Tap Unstuff below to snap your first item.")
                            .font(.footnote)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                ForEach(todayItems) { item in
                    SolidContentCard(cornerRadius: 18, padding: 12) {
                        HStack(spacing: 12) {
                            if let data = item.thumbnailData, let uiImage = UIImage(data: data) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 54, height: 54)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            } else {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(UnstuffTheme.coralSoft)
                                        .frame(width: 54, height: 54)
                                    Image(systemName: item.category.symbolName)
                                        .foregroundStyle(UnstuffTheme.coral)
                                }
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.category.displayName)
                                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                    if item.quantity > 1 {
                                        Text("×\(item.quantity)")
                                            .font(.caption2.weight(.heavy))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(UnstuffTheme.coral.opacity(0.15), in: Capsule())
                                            .foregroundStyle(UnstuffTheme.coral)
                                    }
                                }
                                Text(item.caption.isEmpty ? item.fate.displayName : item.caption)
                                    .font(.caption)
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                    .lineLimit(1)
                            }
                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text(item.fate.displayName)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                if item.lootCents > 0 {
                                    Text("+\(ReceiptSummary.formatCurrency(cents: item.lootCents))")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(UnstuffTheme.sage)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var floatingActionBar: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    HapticsAndAudio.shared.playTap()
                    if isProLockedDay {
                        showPaywall = true
                    } else {
                        showCaptureSheet = true
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: isProLockedDay ? "lock.fill" : "camera.fill")
                            .font(.headline)
                        Text(isProLockedDay ? "Unlock Day \(dayNumber) (Pro)" : "Unstuff Item")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                if remainingToday > 0 && !skippedToday {
                    Button {
                        HapticsAndAudio.shared.playTap()
                        showSkipSheet = true
                    } label: {
                        Image(systemName: "dollarsign.arrow.circlepath")
                            .font(.headline.weight(.bold))
                            .frame(width: 54, height: 54)
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    }
                    .glassEffect(.regular.interactive(), in: Circle())
                    .accessibilityLabel("Pay Clutter Tax to Skip Today")
                }
            }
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
