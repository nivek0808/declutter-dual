import Foundation
#if canImport(ActivityKit)
import ActivityKit

public struct UnstuffActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var dayNumber: Int
        public var completedToday: Int
        public var quotaToday: Int
        public var streakCount: Int
        public var shellStageRaw: Int
        public var moodRaw: String
        public var midnightTarget: Date
        public var isAppLockActive: Bool

        public init(
            dayNumber: Int,
            completedToday: Int,
            quotaToday: Int,
            streakCount: Int,
            shellStageRaw: Int,
            moodRaw: String,
            midnightTarget: Date,
            isAppLockActive: Bool
        ) {
            self.dayNumber = dayNumber
            self.completedToday = completedToday
            self.quotaToday = quotaToday
            self.streakCount = streakCount
            self.shellStageRaw = shellStageRaw
            self.moodRaw = moodRaw
            self.midnightTarget = midnightTarget
            self.isAppLockActive = isAppLockActive
        }

        public var remainingToday: Int {
            max(0, quotaToday - completedToday)
        }

        public var progress: Double {
            guard quotaToday > 0 else { return 1.0 }
            return min(1.0, Double(completedToday) / Double(quotaToday))
        }
    }

    public var challengeName: String

    public init(challengeName: String) {
        self.challengeName = challengeName
    }
}
#endif
