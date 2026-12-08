import Foundation
import SwiftData
import UnstuffCore

@Model
final class UserProfile {
    var id: UUID
    var hasCompletedOnboarding: Bool
    var startDate: Date
    var challengeModeRaw: String
    var accountabilityStyleRaw: String
    var dailyTidyGoal: Int
    var preferredSkipTierRaw: String
    var morningLockHour: Int
    var morningLockMinute: Int
    var remindersEnabled: Bool
    var isAppLockShielded: Bool
    var lastFreeEscapeDayKey: String?
    var missionSwapOffset: Int = 0
    var triggerAnchorRaw: String = DailyTriggerAnchor.afterCoffee.rawValue
    var liveActivityEnabled: Bool = true

    init(
        id: UUID = UUID(),
        hasCompletedOnboarding: Bool = false,
        startDate: Date = Date(),
        challengeMode: ChallengeMode = .microZones,
        accountabilityStyle: AccountabilityStyle = .appLock,
        dailyTidyGoal: Int = 5,
        preferredSkipTier: SkipTier = .tier2,
        morningLockHour: Int = 8,
        morningLockMinute: Int = 0,
        remindersEnabled: Bool = false,
        isAppLockShielded: Bool = false,
        lastFreeEscapeDayKey: String? = nil,
        missionSwapOffset: Int = 0,
        triggerAnchor: DailyTriggerAnchor = .afterCoffee,
        liveActivityEnabled: Bool = true
    ) {
        self.id = id
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.startDate = startDate
        self.challengeModeRaw = challengeMode.rawValue
        self.accountabilityStyleRaw = accountabilityStyle.rawValue
        self.dailyTidyGoal = dailyTidyGoal
        self.preferredSkipTierRaw = preferredSkipTier.rawValue
        self.morningLockHour = morningLockHour
        self.morningLockMinute = morningLockMinute
        self.remindersEnabled = remindersEnabled
        self.isAppLockShielded = isAppLockShielded
        self.lastFreeEscapeDayKey = lastFreeEscapeDayKey
        self.missionSwapOffset = missionSwapOffset
        self.triggerAnchorRaw = triggerAnchor.rawValue
        self.liveActivityEnabled = liveActivityEnabled
    }

    var challengeMode: ChallengeMode {
        get { ChallengeMode.fromStored(challengeModeRaw) }
        set { challengeModeRaw = newValue.rawValue }
    }

    var accountabilityStyle: AccountabilityStyle {
        get { AccountabilityStyle.fromStored(accountabilityStyleRaw) }
        set { accountabilityStyleRaw = newValue.rawValue }
    }

    var preferredSkipTier: SkipTier {
        get { SkipTier(rawValue: preferredSkipTierRaw) ?? .tier2 }
        set { preferredSkipTierRaw = newValue.rawValue }
    }

    var triggerAnchor: DailyTriggerAnchor {
        get { DailyTriggerAnchor.fromStored(triggerAnchorRaw) }
        set { triggerAnchorRaw = newValue.rawValue }
    }
}

@Model
final class DeclutteredItem {
    var id: UUID
    var createdAt: Date
    var dayNumber: Int
    var dayKey: String
    var quantity: Int
    var categoryRaw: String
    var fateRaw: String
    var lootCents: Int
    var caption: String
    var isDigital: Bool
    @Attribute(.externalStorage) var thumbnailData: Data?

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        dayNumber: Int,
        dayKey: String,
        quantity: Int = 1,
        category: ItemCategory,
        fate: ItemFate,
        lootCents: Int = 0,
        caption: String = "",
        isDigital: Bool = false,
        thumbnailData: Data? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.dayNumber = dayNumber
        self.dayKey = dayKey
        self.quantity = ChallengeRules.clampedBatchQuantity(quantity)
        self.categoryRaw = category.rawValue
        self.fateRaw = fate.rawValue
        self.lootCents = max(0, lootCents)
        self.caption = caption
        self.isDigital = isDigital
        self.thumbnailData = thumbnailData
    }

    var category: ItemCategory {
        get { ItemCategory(rawValue: categoryRaw) ?? .decor }
        set { categoryRaw = newValue.rawValue }
    }

    var fate: ItemFate {
        get { ItemFate(rawValue: fateRaw) ?? .donated }
        set { fateRaw = newValue.rawValue }
    }
}

@Model
final class SkipEvent {
    var id: UUID
    var createdAt: Date
    var dayNumber: Int
    var dayKey: String
    var tierRaw: String
    var amountCents: Int
    var reason: String

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        dayNumber: Int,
        dayKey: String,
        tier: SkipTier,
        amountCents: Int,
        reason: String = "Clutter Tax Paid"
    ) {
        self.id = id
        self.createdAt = createdAt
        self.dayNumber = dayNumber
        self.dayKey = dayKey
        self.tierRaw = tier.rawValue
        self.amountCents = amountCents
        self.reason = reason
    }

    var tier: SkipTier {
        get { SkipTier(rawValue: tierRaw) ?? .tier2 }
        set { tierRaw = newValue.rawValue }
    }
}
