import Foundation
import UnstuffCore
#if canImport(ActivityKit)
import ActivityKit
#endif

@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()
    private init() {}

    func sync(with snapshot: SharedSnapshot, kip: KipPresentation, enabled: Bool = true) async {
        #if canImport(ActivityKit)
        let existing = Activity<UnstuffActivityAttributes>.activities

        // Immediately end all active Live Activities when disabled or once today's quota is complete.
        if !enabled || snapshot.isQuotaMet {
            for activity in existing {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let state = UnstuffActivityAttributes.ContentState(
            dayNumber: snapshot.dayNumber,
            completedToday: snapshot.completedToday,
            quotaToday: snapshot.quotaToday,
            streakCount: snapshot.streakCount,
            shellStageRaw: kip.shell.rawValue,
            moodRaw: kip.mood.rawValue,
            midnightTarget: ChallengeRules.nextMidnight(),
            isAppLockActive: snapshot.isAppLockShielded
        )

        if let current = existing.first {
            // End any stray duplicate Live Activities so only one card ever exists
            for duplicate in existing.dropFirst() {
                await duplicate.end(nil, dismissalPolicy: .immediate)
            }
            await current.update(ActivityContent(state: state, staleDate: ChallengeRules.nextMidnight()))
        } else {
            let attributes = UnstuffActivityAttributes(challengeName: snapshot.mode.title)
            _ = try? Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: ChallengeRules.nextMidnight()),
                pushType: nil
            )
        }
        #endif
    }

    func endAll() async {
        #if canImport(ActivityKit)
        for activity in Activity<UnstuffActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        #endif
    }
}
