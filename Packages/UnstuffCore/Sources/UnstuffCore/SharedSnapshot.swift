import Foundation

public struct SharedSnapshot: Codable, Sendable, Equatable {
    public static let appGroupID = "group.com.kevin.unstuff"
    public static let storageKey = "unstuff.shared.snapshot.v1"

    public let updatedAt: Date
    public let dayNumber: Int
    public let completedToday: Int
    public let quotaToday: Int
    public let totalItemsDissolved: Int
    public let totalLootCents: Int
    public let totalSkipTaxCents: Int
    public let streakCount: Int
    public let daysCompleted: Int
    public let skippedToday: Bool
    public let mode: ChallengeMode
    public let style: AccountabilityStyle
    public let isAppLockShielded: Bool
    public let preferredSkipTier: SkipTier

    public init(
        updatedAt: Date = Date(),
        dayNumber: Int,
        completedToday: Int,
        quotaToday: Int,
        totalItemsDissolved: Int,
        totalLootCents: Int,
        totalSkipTaxCents: Int,
        streakCount: Int,
        daysCompleted: Int,
        skippedToday: Bool,
        mode: ChallengeMode,
        style: AccountabilityStyle,
        isAppLockShielded: Bool,
        preferredSkipTier: SkipTier
    ) {
        self.updatedAt = updatedAt
        self.dayNumber = dayNumber
        self.completedToday = completedToday
        self.quotaToday = quotaToday
        self.totalItemsDissolved = totalItemsDissolved
        self.totalLootCents = totalLootCents
        self.totalSkipTaxCents = totalSkipTaxCents
        self.streakCount = streakCount
        self.daysCompleted = daysCompleted
        self.skippedToday = skippedToday
        self.mode = mode
        self.style = style
        self.isAppLockShielded = isAppLockShielded
        self.preferredSkipTier = preferredSkipTier
    }

    public var remainingToday: Int {
        max(0, quotaToday - completedToday)
    }

    public var progress: Double {
        guard quotaToday > 0 else { return 1.0 }
        return min(1.0, Double(completedToday) / Double(quotaToday))
    }

    public var isQuotaMet: Bool {
        completedToday >= quotaToday || skippedToday
    }

    /// Projects this snapshot forward onto a later calendar day (e.g. midnight widget timeline rollover)
    /// so widgets never display yesterday's "All clear today!" state the next morning.
    public func projected(for date: Date, calendar: Calendar = .current) -> SharedSnapshot {
        let savedStart = calendar.startOfDay(for: updatedAt)
        let targetStart = calendar.startOfDay(for: date)
        let daysElapsed = calendar.dateComponents([.day], from: savedStart, to: targetStart).day ?? 0
        guard daysElapsed > 0 else { return self }

        let nextDayNumber = dayNumber + daysElapsed
        let nextQuota = ChallengeRules.quota(mode: mode, dayNumber: nextDayNumber)
        let nextStreak: Int = (daysElapsed == 1 && isQuotaMet) ? streakCount : 0

        return SharedSnapshot(
            updatedAt: date,
            dayNumber: nextDayNumber,
            completedToday: 0,
            quotaToday: nextQuota,
            totalItemsDissolved: totalItemsDissolved,
            totalLootCents: totalLootCents,
            totalSkipTaxCents: totalSkipTaxCents,
            streakCount: nextStreak,
            daysCompleted: daysCompleted,
            skippedToday: false,
            mode: mode,
            style: style,
            isAppLockShielded: false,
            preferredSkipTier: preferredSkipTier
        )
    }

    public static let placeholder = SharedSnapshot(
        dayNumber: 4,
        completedToday: 2,
        quotaToday: 4,
        totalItemsDissolved: 8,
        totalLootCents: 3500,
        totalSkipTaxCents: 0,
        streakCount: 3,
        daysCompleted: 3,
        skippedToday: false,
        mode: .microZones,
        style: .appLock,
        isAppLockShielded: false,
        preferredSkipTier: .tier2
    )

    public static func save(_ snapshot: SharedSnapshot) {
        let defaults = UserDefaults(suiteName: appGroupID) ?? .standard
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: storageKey)
        }
    }

    public static func load() -> SharedSnapshot {
        let defaults = UserDefaults(suiteName: appGroupID) ?? .standard
        guard
            let data = defaults.data(forKey: storageKey),
            let decoded = try? JSONDecoder().decode(SharedSnapshot.self, from: data)
        else {
            return .placeholder
        }
        return decoded
    }
}
