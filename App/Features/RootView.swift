import SwiftData
import SwiftUI
import UnstuffCore
import WidgetKit

struct RootView: View {
    @Binding var deepLinkAction: UnstuffDeepLink?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var profiles: [UserProfile]
    @Query(sort: \DeclutteredItem.createdAt, order: .reverse) private var items: [DeclutteredItem]
    @Query(sort: \SkipEvent.createdAt, order: .reverse) private var skips: [SkipEvent]

    @State private var selectedTab: AppTab = .today
    @State private var showCaptureSheet = false
    @State private var showSkipSheet = false
    @State private var showPaywall = false
    @State private var currentReferenceDate = Date()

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
                            referenceDate: currentReferenceDate,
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
                            referenceDate: currentReferenceDate,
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
                            showPaywall: $showPaywall,
                            onStateMutated: { syncExtensions(profile: profile) }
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
                    currentReferenceDate = Date()
                    syncExtensions(profile: profile)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        currentReferenceDate = Date()
                        syncExtensions(profile: profile)
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                    currentReferenceDate = Date()
                    syncExtensions(profile: profile)
                }
                .onChange(of: items.count) { _, _ in
                    syncExtensions(profile: profile)
                }
                .onChange(of: skips.count) { _, _ in
                    syncExtensions(profile: profile)
                }
            } else {
                OnboardingFlow(existingProfile: activeProfile) { profile in
                    currentReferenceDate = Date()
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

        // Fetch fresh records directly from SwiftData so we never read a stale @Query snapshot
        // right after insert/delete/skip mutations.
        let freshItems = (try? modelContext.fetch(FetchDescriptor<DeclutteredItem>())) ?? items
        let freshSkips = (try? modelContext.fetch(FetchDescriptor<SkipEvent>())) ?? skips

        let skippedToday = freshSkips.contains { $0.dayKey == todayKey }
        let loggedByDay = Dictionary(grouping: freshItems, by: \.dayNumber)
            .mapValues { $0.reduce(0) { $0 + $1.quantity } }
        let skippedDaySet = Set(freshSkips.map(\.dayNumber))

        let progress = ChallengeRules.evaluateProgress(
            mode: profile.challengeMode,
            currentDay: dayNumber,
            dailyTidyGoal: profile.dailyTidyGoal,
            loggedByDay: loggedByDay,
            skippedDays: skippedDaySet
        )

        let completedToday = freshItems
            .filter { $0.dayKey == todayKey }
            .reduce(0) { $0 + $1.quantity }
        let effectiveQuota = progress.effectiveQuotaToday
        let clearedDays = progress.clearedDays
        let streak = progress.streakCount

        let ledger = ReceiptLedger.summarize(
            items: freshItems.map { ReceiptEntryInput(quantity: $0.quantity, category: $0.category, fate: $0.fate, lootCents: $0.lootCents) },
            skips: freshSkips.map { SkipTaxInput(amountCents: $0.amountCents, dayNumber: $0.dayNumber) }
        )

        if progress.remainingToday == 0 || skippedToday {
            ScreenTimeBridge.shared.removeShield()
            profile.isAppLockShielded = false
        }

        let snapshot = SharedSnapshot(
            updatedAt: now,
            dayNumber: dayNumber,
            completedToday: completedToday,
            quotaToday: effectiveQuota,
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
            quotaToday: effectiveQuota,
            hourOfDay: hour,
            skippedToday: skippedToday
        )

        let liveActivityEnabled = profile.liveActivityEnabled
        let remindersEnabled = profile.remindersEnabled
        let skipTier = profile.preferredSkipTier
        let triggerAnchor = profile.triggerAnchor

        Task {
            await LiveActivityController.shared.sync(with: snapshot, kip: kip, enabled: liveActivityEnabled)
            await NotificationScheduler.shared.rescheduleDailyNudges(
                enabled: remindersEnabled,
                dayNumber: dayNumber,
                remainingToday: progress.remainingToday,
                skipTier: skipTier,
                triggerAnchor: triggerAnchor
            )
        }
    }
}
