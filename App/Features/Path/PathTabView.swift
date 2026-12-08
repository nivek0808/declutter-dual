import SwiftData
import SwiftUI
import UnstuffCore

/// Dedicated 30-day winding progression tab, giving Today a calm single-screen focus
/// while letting users scroll their full history, photo memories, and shell milestones here.
struct PathTabView: View {
    let profile: UserProfile
    let items: [DeclutteredItem]
    let skips: [SkipEvent]
    var referenceDate: Date = Date()
    @Binding var showPaywall: Bool
    let onStartToday: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared

    private var now: Date { referenceDate }
    private var dayNumber: Int { ChallengeRules.dayNumber(startDate: profile.startDate, now: now) }

    private var itemsByDay: [Int: [DeclutteredItem]] {
        Dictionary(grouping: items, by: \.dayNumber)
    }

    private var totalItemsCleared: Int {
        items.reduce(0) { $0 + $1.quantity }
    }

    private var skippedDaySet: Set<Int> {
        Set(skips.map(\.dayNumber))
    }

    private var loggedByDay: [Int: Int] {
        itemsByDay.mapValues { $0.reduce(0) { $0 + $1.quantity } }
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

    private var clearedDaySet: Set<Int> {
        progress.clearedDays
    }

    private var streakCount: Int {
        progress.streakCount
    }

    private var effectiveShell: KipShellStage {
        let earned = KipStateEngine.shellStage(forCompletedDays: clearedDaySet.count)
        if !store.isPro && ChallengeRules.requiresPro(forShell: earned, isPro: false) {
            return .shoebox
        }
        return earned
    }

    private var nextShellInfo: (KipShellStage, Int)? {
        KipStateEngine.nextShellInfo(forCompletedDays: clearedDaySet.count)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 18) {
                            momentumSummaryCard

                            JourneyPathView(
                                currentDay: dayNumber,
                                mode: profile.challengeMode,
                                clearedDays: clearedDaySet,
                                skippedDays: skippedDaySet,
                                itemsByDay: itemsByDay,
                                currentShell: effectiveShell,
                                isPro: store.isPro,
                                onStartToday: onStartToday,
                                onRequestPro: { showPaywall = true }
                            )
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 8)
                        .padding(.bottom, 32)
                    }
                    .onAppear {
                        let targetDay = min(max(1, dayNumber), 30)
                        if targetDay > 3 {
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(160))
                                withAnimation(.easeInOut(duration: 0.45)) {
                                    proxy.scrollTo("day-\(targetDay)", anchor: .center)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("30-Day Path")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var momentumSummaryCard: some View {
        SolidContentCard(cornerRadius: 24, padding: 16) {
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("DAY \(dayNumber) · \(profile.challengeMode.title.uppercased())")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(UnstuffTheme.coral)
                        Text(MissionLibrary.bagEquivalentText(forItems: totalItemsCleared))
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    }
                    Spacer()
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(UnstuffTheme.coral)
                        Text("\(streakCount)d")
                            .font(.system(.subheadline, design: .rounded, weight: .heavy))
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(UnstuffTheme.coral.opacity(0.12), in: Capsule())
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                }

                if profile.challengeMode == .classic30 && progress.bankedAfterToday > 0 {
                    Divider()
                    HStack(spacing: 8) {
                        Image(systemName: "bolt.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(UnstuffTheme.sage)
                        Text("Sprint Bank: +\(progress.bankedAfterToday) bonus \(progress.bankedAfterToday == 1 ? "item" : "items") ready for tougher days")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(UnstuffTheme.sage)
                        Spacer()
                    }
                }

                if let (nextShell, daysLeft) = nextShellInfo {
                    Divider()
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(UnstuffTheme.coral)
                        Text("\(daysLeft) \(daysLeft == 1 ? "more day" : "more days") until Kip unlocks \(nextShell.title)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        Spacer()
                    }
                }
            }
        }
    }
}
