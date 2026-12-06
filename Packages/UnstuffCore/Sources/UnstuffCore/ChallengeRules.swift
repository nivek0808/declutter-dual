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

    /// Evaluates full progress across days `1...currentDay`, including Momentum Sprint surplus banking.
    /// In Momentum Sprint (`classic30`), surplus items cleared on high-energy days bank forward to reduce
    /// future escalation targets — while still requiring at least 1 logged check-in per day so daily
    /// accountability (App Lock & Clutter Tax) remains intact.
    public static func evaluateProgress(
        mode: ChallengeMode,
        currentDay: Int,
        dailyTidyGoal: Int = 5,
        loggedByDay: [Int: Int],
        skippedDays: Set<Int>
    ) -> ChallengeProgressSnapshot {
        let clampedToday = max(1, currentDay)
        let maxTrackedDay = max(
            clampedToday,
            max(loggedByDay.keys.max() ?? 1, skippedDays.max() ?? 1)
        )

        var clearedDays = Set<Int>()
        var bank = 0
        var bankedBeforeToday = 0
        var bankedAfterToday = 0
        var bankAppliedToday = 0
        var effectiveQuotaToday = quota(mode: mode, dayNumber: clampedToday, dailyTidyGoal: dailyTidyGoal)
        let baseQuotaToday = effectiveQuotaToday
        let loggedToday = max(0, loggedByDay[clampedToday] ?? 0)

        for day in 1...maxTrackedDay {
            let dayQuota = quota(mode: mode, dayNumber: day, dailyTidyGoal: dailyTidyGoal)
            let logged = max(0, loggedByDay[day] ?? 0)
            let isSkipped = skippedDays.contains(day)

            if day == clampedToday {
                bankedBeforeToday = bank
                if mode == .classic30 {
                    // Banked items reduce today's target, but never below 1 required daily check-in.
                    effectiveQuotaToday = max(1, dayQuota - bank)
                    bankAppliedToday = max(0, dayQuota - effectiveQuotaToday)
                } else {
                    effectiveQuotaToday = dayQuota
                    bankAppliedToday = 0
                }
            }

            if isSkipped {
                clearedDays.insert(day)
                if mode == .classic30 && logged > 0 {
                    bank += logged
                }
            } else if mode == .classic30 {
                if logged >= dayQuota {
                    clearedDays.insert(day)
                    bank += (logged - dayQuota)
                } else if logged >= 1 {
                    let neededFromBank = dayQuota - logged
                    if bank >= neededFromBank {
                        clearedDays.insert(day)
                        bank -= neededFromBank
                    }
                }
            } else {
                if logged >= dayQuota {
                    clearedDays.insert(day)
                }
            }

            if day == clampedToday {
                bankedAfterToday = bank
            }
        }

        let remainingToday: Int
        if skippedDays.contains(clampedToday) {
            remainingToday = 0
        } else {
            remainingToday = max(0, effectiveQuotaToday - loggedToday)
        }

        let streak = computeStreak(completedOrSkippedDays: clearedDays, todayDayNumber: clampedToday)

        return ChallengeProgressSnapshot(
            clearedDays: clearedDays,
            baseQuotaToday: baseQuotaToday,
            effectiveQuotaToday: effectiveQuotaToday,
            loggedToday: loggedToday,
            remainingToday: remainingToday,
            bankedBeforeToday: bankedBeforeToday,
            bankedAfterToday: bankedAfterToday,
            bankAppliedToday: bankAppliedToday,
            streakCount: streak
        )
    }
}

public struct ChallengeProgressSnapshot: Sendable, Equatable {
    public let clearedDays: Set<Int>
    public let baseQuotaToday: Int
    public let effectiveQuotaToday: Int
    public let loggedToday: Int
    public let remainingToday: Int
    public let bankedBeforeToday: Int
    public let bankedAfterToday: Int
    public let bankAppliedToday: Int
    public let streakCount: Int

    public init(
        clearedDays: Set<Int>,
        baseQuotaToday: Int,
        effectiveQuotaToday: Int,
        loggedToday: Int,
        remainingToday: Int,
        bankedBeforeToday: Int,
        bankedAfterToday: Int,
        bankAppliedToday: Int,
        streakCount: Int
    ) {
        self.clearedDays = clearedDays
        self.baseQuotaToday = baseQuotaToday
        self.effectiveQuotaToday = effectiveQuotaToday
        self.loggedToday = loggedToday
        self.remainingToday = remainingToday
        self.bankedBeforeToday = bankedBeforeToday
        self.bankedAfterToday = bankedAfterToday
        self.bankAppliedToday = bankAppliedToday
        self.streakCount = streakCount
    }
}
