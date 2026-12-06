import SwiftData
import SwiftUI
import UnstuffCore

/// Dedicated 30-day winding progression tab, giving Today a calm single-screen focus
/// while letting users scroll their full history, photo memories, and shell milestones here.
struct PathTabView: View {
    let profile: UserProfile
    let items: [DeclutteredItem]
    let skips: [SkipEvent]
    @Binding var showPaywall: Bool
    let onStartToday: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared

    private var now: Date { Date() }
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
