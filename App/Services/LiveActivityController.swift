import Foundation
import UnstuffCore
#if canImport(ActivityKit)
import ActivityKit
#endif

@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()
    private init() {}

    func sync(with snapshot: SharedSnapshot, kip: KipPresentation) async {
        #if canImport(ActivityKit)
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

        let existing = Activity<UnstuffActivityAttributes>.activities

        // End active Live Activity once today's quota is complete (after showing brief celebration state)
        if snapshot.isQuotaMet {
            for activity in existing {
                await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .after(.now.addingTimeInterval(20)))
            }
            return
        }

        if let current = existing.first {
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
