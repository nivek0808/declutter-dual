import Foundation

public struct ChallengeRules: Sendable {
    public static let classic30TotalItems = 465
    public static let dailyFiveTotalItems = 150
    public static let microZonesTotalMissions = 30
    public static let freeDaysLimit = 7
    public static let maxBatchQuantity = 10

    /// Returns today's item/mission quota for the active challenge mode.
    public static func quota(
        mode: ChallengeMode,
        dayNumber: Int,
        dailyTidyGoal: Int = 5
    ) -> Int {
        let clampedDay = max(1, dayNumber)
        switch mode {
        case .microZones:
            return 1
        case .dailyFive:
            return min(max(dailyTidyGoal, 1), 10)
        case .classic30:
            return min(clampedDay, 30)
        }
    }

    /// Cumulative expected items/missions from Day 1 through `dayNumber` inclusive.
    public static func cumulativeQuota(
        mode: ChallengeMode,
        throughDay dayNumber: Int,
        dailyTidyGoal: Int = 5
    ) -> Int {
        let clamped = max(1, dayNumber)
        switch mode {
        case .microZones:
            return min(clamped, 30)
        case .dailyFive:
            return min(clamped, 30) * min(max(dailyTidyGoal, 1), 10)
        case .classic30:
            let capped = min(clamped, 30)
            return capped * (capped + 1) / 2
        }
    }

    /// Computes 1-indexed challenge day from `startDate` to `now` in the given calendar.
    public static func dayNumber(
        startDate: Date,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let startDay = calendar.startOfDay(for: startDate)
        let currentDay = calendar.startOfDay(for: now)
        let diff = calendar.dateComponents([.day], from: startDay, to: currentDay).day ?? 0
        return max(1, diff + 1)
    }

    /// Returns the local midnight deadline (start of tomorrow) for `now`.
    public static func nextMidnight(
        from now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let start = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: 1, to: start) ?? now.addingTimeInterval(86_400)
    }

    /// Daily decluttering is Free Forever (no Day-8 brick wall).
    public static func requiresProForDay(
        dayNumber: Int,
        isPro: Bool
    ) -> Bool {
        false
    }

    /// Free Forever includes 5-Min Micro-Zones; Daily 5 and Classic 30 require Unstuff Pro.
    public static func requiresPro(
        forMode mode: ChallengeMode,
        isPro: Bool
    ) -> Bool {
        !isPro && mode != .microZones
    }

    /// Free Forever unlocks Moving Box -> Tidy Shoebox; Woven Basket through Liquid Glass require Pro.
    public static func requiresPro(
        forShell shell: KipShellStage,
        isPro: Bool
    ) -> Bool {
        !isPro && shell.rawValue > KipShellStage.shoebox.rawValue
    }

    /// Screen Time App Lock is an Unstuff Pro feature (included in the 7-day free trial).
    public static func requiresProForAppLock(isPro: Bool) -> Bool {
        !isPro
    }

    /// Clamps a batch item quantity into valid bounds (1...10).
    public static func clampedBatchQuantity(_ raw: Int) -> Int {
        min(max(raw, 1), maxBatchQuantity)
    }

    /// Computes consecutive active streak from completed/skipped days ending at `todayDayNumber`.
    public static func computeStreak(
        completedOrSkippedDays: Set<Int>,
        todayDayNumber: Int
    ) -> Int {
        guard todayDayNumber >= 1 else { return 0 }
        var cursor = completedOrSkippedDays.contains(todayDayNumber)
            ? todayDayNumber
            : (todayDayNumber - 1)
        var streak = 0
        while cursor >= 1 && completedOrSkippedDays.contains(cursor) {
            streak += 1
            cursor -= 1
        }
        return streak
    }

    /// Formats a day key (`YYYY-MM-DD`) in local calendar for durable grouping.
    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 2026
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }
}
