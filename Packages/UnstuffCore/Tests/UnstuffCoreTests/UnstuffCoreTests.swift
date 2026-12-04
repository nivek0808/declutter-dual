import Foundation
import XCTest
@testable import UnstuffCore

final class UnstuffCoreTests: XCTestCase {
    func testClassic30QuotasAndTotal() {
        XCTAssertEqual(ChallengeRules.quota(mode: .classic30, dayNumber: 1), 1)
        XCTAssertEqual(ChallengeRules.quota(mode: .classic30, dayNumber: 15), 15)
        XCTAssertEqual(ChallengeRules.quota(mode: .classic30, dayNumber: 30), 30)
        XCTAssertEqual(ChallengeRules.quota(mode: .classic30, dayNumber: 45), 30)
        XCTAssertEqual(ChallengeRules.cumulativeQuota(mode: .classic30, throughDay: 30), 465)
    }

    func testDailyTidyQuotaClamping() {
        XCTAssertEqual(ChallengeRules.quota(mode: .dailyTidy, dayNumber: 12, dailyTidyGoal: 3), 3)
        XCTAssertEqual(ChallengeRules.quota(mode: .dailyTidy, dayNumber: 1, dailyTidyGoal: 0), 1)
        XCTAssertEqual(ChallengeRules.quota(mode: .dailyTidy, dayNumber: 1, dailyTidyGoal: 50), 10)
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

    func testProGatingFreeFirstSevenDays() {
        XCTAssertFalse(ChallengeRules.requiresProForDay(dayNumber: 1, isPro: false))
        XCTAssertFalse(ChallengeRules.requiresProForDay(dayNumber: 7, isPro: false))
        XCTAssertTrue(ChallengeRules.requiresProForDay(dayNumber: 8, isPro: false))
        XCTAssertFalse(ChallengeRules.requiresProForDay(dayNumber: 8, isPro: true))
    }

    func testKipShellEvolutionsAndMoods() {
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 0), .movingBox)
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 5), .shoebox)
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 12), .wovenBasket)
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 20), .terracottaBowl)
        XCTAssertEqual(KipStateEngine.shellStage(forCompletedDays: 29), .liquidGlass)

        let eveningState = KipStateEngine.evaluate(
            daysCompleted: 3,
            completedToday: 1,
            quotaToday: 4,
            hourOfDay: 20,
            skippedToday: false
        )
        XCTAssertEqual(eveningState.mood, .suspicious)
        XCTAssertEqual(eveningState.nextShell, .shoebox)

        let zenState = KipStateEngine.evaluate(
            daysCompleted: 30,
            completedToday: 30,
            quotaToday: 30,
            hourOfDay: 22,
            skippedToday: false
        )
        XCTAssertEqual(zenState.mood, .zen)
        XCTAssertEqual(zenState.shell, .liquidGlass)
        XCTAssertNil(zenState.nextShell)

        let skippedState = KipStateEngine.evaluate(
            daysCompleted: 4,
            completedToday: 0,
            quotaToday: 5,
            hourOfDay: 14,
            skippedToday: true
        )
        XCTAssertEqual(skippedState.mood, .guilty)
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
}
