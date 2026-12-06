import Foundation
import XCTest
@testable import UnstuffCore

final class UnstuffCoreTests: XCTestCase {
    func testThreeTierQuotasAndTotals() {
        XCTAssertEqual(ChallengeRules.quota(mode: .microZones, dayNumber: 1), 1)
        XCTAssertEqual(ChallengeRules.quota(mode: .microZones, dayNumber: 25), 1)
        XCTAssertEqual(ChallengeRules.cumulativeQuota(mode: .microZones, throughDay: 30), 30)

        XCTAssertEqual(ChallengeRules.quota(mode: .dailyFive, dayNumber: 12), 5)
        XCTAssertEqual(ChallengeRules.cumulativeQuota(mode: .dailyFive, throughDay: 30), 150)

        XCTAssertEqual(ChallengeRules.quota(mode: .classic30, dayNumber: 1), 1)
        XCTAssertEqual(ChallengeRules.quota(mode: .classic30, dayNumber: 30), 30)
        XCTAssertEqual(ChallengeRules.cumulativeQuota(mode: .classic30, throughDay: 30), 465)
    }

    func testLegacyChallengeModeAndAccountabilityMigration() {
        XCTAssertEqual(ChallengeMode.fromStored("dailyTidy"), .dailyFive)
        XCTAssertEqual(ChallengeMode.fromStored("microZones"), .microZones)
        XCTAssertEqual(ChallengeMode.fromStored("classic30"), .classic30)
        XCTAssertEqual(ChallengeMode.fromStored("unknown"), .microZones)

        XCTAssertEqual(AccountabilityStyle.allCases, [.appLock, .clutterTax])
        XCTAssertEqual(AccountabilityStyle.fromStored("gentleStreak"), .clutterTax)
        XCTAssertEqual(AccountabilityStyle.fromStored("appLock"), .appLock)
        XCTAssertEqual(AccountabilityStyle.fromStored("clutterTax"), .clutterTax)
    }

    func testMissionLibraryHas30DistinctPhysicalMissionsAndSwapRotates() {
        XCTAssertEqual(MissionLibrary.allMissions.count, 30)
        XCTAssertEqual(ItemCategory.allCases.count, 8)
        for day in 1...30 {
            let m = MissionLibrary.mission(forDay: day)
            XCTAssertEqual(m.dayNumber, day)
            XCTAssertFalse(m.title.isEmpty)
            XCTAssertFalse(m.actionPrompt.isEmpty)
            XCTAssertFalse(m.title.lowercased().contains("digital"))
            XCTAssertFalse(m.actionPrompt.lowercased().contains("screenshot"))
            XCTAssertGreaterThanOrEqual(m.estimatedMinutes, 2)
        }
        let d1 = MissionLibrary.mission(forDay: 1, swapOffset: 0)
        let d1Swapped = MissionLibrary.mission(forDay: 1, swapOffset: 1)
        XCTAssertNotEqual(d1.dayNumber, d1Swapped.dayNumber)
        XCTAssertEqual(MissionLibrary.chapter(forDay: 1), .surfacesAndCalm)
        XCTAssertEqual(MissionLibrary.chapter(forDay: 30), .deskTechAndGlass)
    }

    func testEncouragementBagEquivalentsAndMilestones() {
        XCTAssertTrue(MissionLibrary.bagEquivalentText(forItems: 18).contains("1 full bag"))
        let shellWin = MissionLibrary.celebrationHeadline(dayNumber: 6, streakCount: 6, upgradedShell: .shoebox)
        XCTAssertEqual(shellWin.title, "New Shell Unlocked!")
        let weekWin = MissionLibrary.celebrationHeadline(dayNumber: 7, streakCount: 7, upgradedShell: nil)
        XCTAssertEqual(weekWin.title, "1 Full Week Complete!")
    }

    func testDayNumberMidnightRollover() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let start = cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 23, minute: 30))!
        let sameDay = cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 23, minute: 59))!
        let nextDay = cal.date(from: DateComponents(year: 2027, month: 1, day: 2, hour: 0, minute: 1))!

        XCTAssertEqual(ChallengeRules.dayNumber(startDate: start, now: sameDay, calendar: cal), 1)
        XCTAssertEqual(ChallengeRules.dayNumber(startDate: start, now: nextDay, calendar: cal), 2)
    }

    func testStreakComputationWithTodayPending() {
        let completed: Set<Int> = [1, 2, 3]
        XCTAssertEqual(ChallengeRules.computeStreak(completedOrSkippedDays: completed, todayDayNumber: 4), 3)
        XCTAssertEqual(ChallengeRules.computeStreak(completedOrSkippedDays: [1, 2, 3, 4], todayDayNumber: 4), 4)
        XCTAssertEqual(ChallengeRules.computeStreak(completedOrSkippedDays: [1, 2], todayDayNumber: 5), 0)
    }

    func testFreeForeverAndProCapabilities() {
        XCTAssertFalse(ChallengeRules.requiresProForDay(dayNumber: 1, isPro: false))
        XCTAssertFalse(ChallengeRules.requiresProForDay(dayNumber: 8, isPro: false))
        XCTAssertFalse(ChallengeRules.requiresProForDay(dayNumber: 30, isPro: false))

        XCTAssertFalse(ChallengeRules.requiresPro(forMode: .microZones, isPro: false))
        XCTAssertTrue(ChallengeRules.requiresPro(forMode: .dailyFive, isPro: false))
        XCTAssertTrue(ChallengeRules.requiresPro(forMode: .classic30, isPro: false))
        XCTAssertFalse(ChallengeRules.requiresPro(forMode: .classic30, isPro: true))

        XCTAssertFalse(ChallengeRules.requiresPro(forShell: .movingBox, isPro: false))
        XCTAssertFalse(ChallengeRules.requiresPro(forShell: .shoebox, isPro: false))
        XCTAssertTrue(ChallengeRules.requiresPro(forShell: .wovenBasket, isPro: false))
        XCTAssertTrue(ChallengeRules.requiresPro(forShell: .liquidGlass, isPro: false))
        XCTAssertFalse(ChallengeRules.requiresPro(forShell: .liquidGlass, isPro: true))

        XCTAssertTrue(ChallengeRules.requiresProForAppLock(isPro: false))
        XCTAssertFalse(ChallengeRules.requiresProForAppLock(isPro: true))
    }

    func testKipShellEvolutionsAndMoods() {
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 0), .movingBox)
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 5), .shoebox)
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 12), .wovenBasket)
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 20), .terracottaBowl)
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 29), .liquidGlass)

        let eveningState = KipStateEngine.evaluate(
            daysCompleted: 3,
            completedToday: 0,
            quotaToday: 1,
            hourOfDay: 20,
            skippedToday: false
        )
        XCTAssertEqual(eveningState.mood, .suspicious)
        XCTAssertEqual(eveningState.nextShell, .shoebox)

        let zenState = KipStateEngine.evaluate(
            daysCompleted: 30,
            completedToday: 1,
            quotaToday: 1,
            hourOfDay: 22,
            skippedToday: false
        )
        XCTAssertEqual(zenState.mood, .zen)
        XCTAssertEqual(zenState.shell, .liquidGlass)
        XCTAssertNil(zenState.nextShell)
    }

    func testReceiptLedgerSummarization() {
        let summary = ReceiptLedger.summarize(
            items: [
                ReceiptEntryInput(quantity: 3, category: .clothes, fate: .donated, lootCents: 0),
                ReceiptEntryInput(quantity: 1, category: .tech, fate: .sold, lootCents: 4500),
                ReceiptEntryInput(quantity: 2, category: .clothes, fate: .trashed, lootCents: 0)
            ],
            skips: [
                SkipTaxInput(amountCents: 499, dayNumber: 5)
            ]
        )
        XCTAssertEqual(summary.totalItemsDissolved, 6)
        XCTAssertEqual(summary.totalLootCents, 4500)
        XCTAssertEqual(summary.totalSkipTaxCents, 499)
        XCTAssertEqual(summary.netFinancialDeltaCents, 4001)
        XCTAssertEqual(summary.topCategory, .clothes)
        XCTAssertEqual(ReceiptSummary.formatCurrency(cents: summary.netFinancialDeltaCents), "$40.01")
    }

    func testSharedSnapshotMidnightRolloverProjection() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let day1Evening = cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 21, minute: 0))!
        let day2Morning = cal.date(from: DateComponents(year: 2027, month: 1, day: 2, hour: 8, minute: 0))!
        let day4Morning = cal.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 8, minute: 0))!

        let completedDay1 = SharedSnapshot(
            updatedAt: day1Evening,
            dayNumber: 1,
            completedToday: 1,
            quotaToday: 1,
            totalItemsDissolved: 1,
            totalLootCents: 0,
            totalSkipTaxCents: 0,
            streakCount: 1,
            daysCompleted: 1,
            skippedToday: false,
            mode: .microZones,
            style: .clutterTax,
            isAppLockShielded: false,
            preferredSkipTier: .tier2
        )

        // Same day stays unchanged
        XCTAssertEqual(completedDay1.projected(for: day1Evening, calendar: cal).completedToday, 1)

        // Next morning rolls to Day 2 with fresh quota and streak intact
        let nextDay = completedDay1.projected(for: day2Morning, calendar: cal)
        XCTAssertEqual(nextDay.dayNumber, 2)
        XCTAssertEqual(nextDay.completedToday, 0)
        XCTAssertFalse(nextDay.isQuotaMet)
        XCTAssertEqual(nextDay.streakCount, 1)

        // Missing multiple days resets projected streak cleanly
        let skippedMultiple = completedDay1.projected(for: day4Morning, calendar: cal)
        XCTAssertEqual(skippedMultiple.dayNumber, 4)
        XCTAssertEqual(skippedMultiple.streakCount, 0)
    }

    func testDailyTriggerAnchorDefaultsAndMigration() {
        XCTAssertEqual(DailyTriggerAnchor.allCases.count, 4)
        XCTAssertEqual(DailyTriggerAnchor.fromStored("afterCoffee"), .afterCoffee)
        XCTAssertEqual(DailyTriggerAnchor.fromStored("afterWork"), .afterWork)
        XCTAssertEqual(DailyTriggerAnchor.fromStored("beforeBed"), .beforeBed)
        XCTAssertEqual(DailyTriggerAnchor.fromStored("invalid"), .afterCoffee)

        for anchor in DailyTriggerAnchor.allCases {
            XCTAssertFalse(anchor.title.isEmpty)
            XCTAssertFalse(anchor.notificationTitle.isEmpty)
            XCTAssertFalse(anchor.notificationBody.isEmpty)
            XCTAssertGreaterThanOrEqual(anchor.defaultHour, 0)
            XCTAssertLessThan(anchor.defaultHour, 24)
        }

        for mode in ChallengeMode.allCases {
            XCTAssertFalse(mode.stoppingCue.isEmpty)
        }
    }

    func testMomentumSprintBankCarriesForwardAndRequiresDailyCheckIn() {
        // Day 1 (quota 1): user clears 6 items -> +5 banked
        // Day 2 (quota 2): user clears 1 item -> uses 1 from bank -> Day 2 cleared, +4 left
        // Day 3 (quota 3): 0 logged so far -> effective target drops to 1 (daily check-in required!), 2 applied from bank
        let day3Pending = ChallengeRules.evaluateProgress(
            mode: .classic30,
            currentDay: 3,
            loggedByDay: [1: 6, 2: 1],
            skippedDays: []
        )
        XCTAssertEqual(day3Pending.clearedDays, [1, 2])
        XCTAssertEqual(day3Pending.streakCount, 2)
        XCTAssertEqual(day3Pending.baseQuotaToday, 3)
        XCTAssertEqual(day3Pending.effectiveQuotaToday, 1)
        XCTAssertEqual(day3Pending.bankAppliedToday, 2)
        XCTAssertEqual(day3Pending.remainingToday, 1)
        XCTAssertEqual(day3Pending.bankedBeforeToday, 4)
        XCTAssertEqual(day3Pending.bankedAfterToday, 4)

        // Once user logs 1 item on Day 3, Day 3 clears and consumes 2 from bank -> +2 left
        let day3Done = ChallengeRules.evaluateProgress(
            mode: .classic30,
            currentDay: 3,
            loggedByDay: [1: 6, 2: 1, 3: 1],
            skippedDays: []
        )
        XCTAssertEqual(day3Done.clearedDays, [1, 2, 3])
        XCTAssertEqual(day3Done.streakCount, 3)
        XCTAssertEqual(day3Done.remainingToday, 0)
        XCTAssertEqual(day3Done.bankedAfterToday, 2)

        // Partial bank on Day 10 (quota 10, bank 4) -> requires 6 today
        let day10Partial = ChallengeRules.evaluateProgress(
            mode: .classic30,
            currentDay: 10,
            loggedByDay: [1: 5, 10: 2],
            skippedDays: []
        )
        XCTAssertEqual(day10Partial.baseQuotaToday, 10)
        XCTAssertEqual(day10Partial.bankedBeforeToday, 4)
        XCTAssertEqual(day10Partial.effectiveQuotaToday, 6)
        XCTAssertEqual(day10Partial.remainingToday, 4)
        XCTAssertFalse(day10Partial.clearedDays.contains(10))

        // Non-Sprint modes never bank surplus items
        let dailyFive = ChallengeRules.evaluateProgress(
            mode: .dailyFive,
            currentDay: 2,
            loggedByDay: [1: 10, 2: 1],
            skippedDays: []
        )
        XCTAssertEqual(dailyFive.bankedBeforeToday, 0)
        XCTAssertEqual(dailyFive.effectiveQuotaToday, 5)
        XCTAssertEqual(dailyFive.remainingToday, 4)
    }
}
