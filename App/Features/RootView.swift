import SwiftData
import SwiftUI
import UnstuffCore
import WidgetKit

struct RootView: View {
    @Binding var deepLinkAction: UnstuffDeepLink?

    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @Query(sort: \DeclutteredItem.createdAt, order: .reverse) private var items: [DeclutteredItem]
    @Query(sort: \SkipEvent.createdAt, order: .reverse) private var skips: [SkipEvent]

    @State private var selectedTab: AppTab = .today
    @State private var showCaptureSheet = false
    @State private var showSkipSheet = false
    @State private var showPaywall = false

    enum AppTab: Hashable {
        case today
        case path
        case receipt
        case settings
    }

    private var activeProfile: UserProfile? {
        profiles.first
    }

    var body: some View {
        Group {
            if let profile = activeProfile, profile.hasCompletedOnboarding {
                TabView(selection: $selectedTab) {
                    Tab("Today", systemImage: "sparkles", value: AppTab.today) {
                        TodayView(
                            profile: profile,
                            items: items,
                            skips: skips,
                            showCaptureSheet: $showCaptureSheet,
                            showSkipSheet: $showSkipSheet,
                            showPaywall: $showPaywall,
                            onStateMutated: { syncExtensions(profile: profile) }
                        )
                    }

                    Tab("Path", systemImage: "map.fill", value: AppTab.path) {
                        PathTabView(
                            profile: profile,
                            items: items,
                            skips: skips,
                            showPaywall: $showPaywall,
                            onStartToday: {
                                selectedTab = .today
                                showCaptureSheet = true
                            }
                        )
                    }

                    Tab("Receipt", systemImage: "receipt", value: AppTab.receipt) {
                        ReceiptView(
                            profile: profile,
                            items: items,
                            skips: skips,
                            showPaywall: $showPaywall
                        )
                    }

                    Tab("Settings", systemImage: "slider.horizontal.3", value: AppTab.settings) {
                        SettingsView(
                            profile: profile,
                            items: items,
                            skips: skips,
                            showPaywall: $showPaywall,
                            onStateMutated: { syncExtensions(profile: profile) }
                        )
                    }
                }
                .tint(UnstuffTheme.coral)
                .sheet(isPresented: $showPaywall) {
                    PaywallView()
                }
                .onChange(of: deepLinkAction) { _, action in
                    guard let action else { return }
                    switch action {
                    case .capture:
                        selectedTab = .today
                        showCaptureSheet = true
                    case .skipTax:
                        selectedTab = .today
                        showSkipSheet = true
                    case .receipt:
                        selectedTab = .receipt
                    }
                    deepLinkAction = nil
                }
                .onAppear {
                    syncExtensions(profile: profile)
                }
            } else {
                OnboardingFlow(existingProfile: activeProfile) { profile in
                    syncExtensions(profile: profile)
                }
            }
        }
        .onAppear {
            ensureProfileExists()
        }
    }

    private func ensureProfileExists() {
        if profiles.isEmpty {
            let fresh = UserProfile()
            modelContext.insert(fresh)
            try? modelContext.save()
        }
    }

    private func syncExtensions(profile: UserProfile) {
        let now = Date()
        let dayNumber = ChallengeRules.dayNumber(startDate: profile.startDate, now: now)
        let todayKey = ChallengeRules.dayKey(for: now)
        let quota = ChallengeRules.quota(mode: profile.challengeMode, dayNumber: dayNumber, dailyTidyGoal: profile.dailyTidyGoal)

        let completedToday = items
            .filter { $0.dayKey == todayKey }
            .reduce(0) { $0 + $1.quantity }

        let skippedToday = skips.contains { $0.dayKey == todayKey }

        var clearedDays = Set<Int>()
        let itemsByDay = Dictionary(grouping: items, by: \.dayNumber)
        for (day, dayItems) in itemsByDay {
            let count = dayItems.reduce(0) { $0 + $1.quantity }
            let dayQuota = ChallengeRules.quota(mode: profile.challengeMode, dayNumber: day, dailyTidyGoal: profile.dailyTidyGoal)
            if count >= dayQuota {
                clearedDays.insert(day)
            }
        }
        for skip in skips {
            clearedDays.insert(skip.dayNumber)
        }

        let streak = ChallengeRules.computeStreak(completedOrSkippedDays: clearedDays, todayDayNumber: dayNumber)
        let ledger = ReceiptLedger.summarize(
            items: items.map { ReceiptEntryInput(quantity: $0.quantity, category: $0.category, fate: $0.fate, lootCents: $0.lootCents) },
            skips: skips.map { SkipTaxInput(amountCents: $0.amountCents, dayNumber: $0.dayNumber) }
        )

        if completedToday >= quota || skippedToday {
            ScreenTimeBridge.shared.removeShield()
            profile.isAppLockShielded = false
        }

        let snapshot = SharedSnapshot(
            updatedAt: now,
            dayNumber: dayNumber,
            completedToday: completedToday,
            quotaToday: quota,
            totalItemsDissolved: ledger.totalItemsDissolved,
            totalLootCents: ledger.totalLootCents,
            totalSkipTaxCents: ledger.totalSkipTaxCents,
            streakCount: streak,
            daysCompleted: clearedDays.count,
            skippedToday: skippedToday,
            mode: profile.challengeMode,
            style: profile.accountabilityStyle,
            isAppLockShielded: profile.isAppLockShielded,
            preferredSkipTier: profile.preferredSkipTier
        )
        SharedSnapshot.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()

        let hour = Calendar.current.component(.hour, from: now)
        let kip = KipStateEngine.evaluate(
            daysCompleted: clearedDays.count,
            completedToday: completedToday,
            quotaToday: quota,
            hourOfDay: hour,
            skippedToday: skippedToday
        )

        Task {
            await LiveActivityController.shared.sync(with: snapshot, kip: kip)
            await NotificationScheduler.shared.rescheduleDailyNudges(
                enabled: profile.remindersEnabled,
                dayNumber: dayNumber,
                remainingToday: snapshot.remainingToday,
                skipTier: profile.preferredSkipTier
            )
        }
    }
}
