import Foundation

public enum ChallengeMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case microZones
    case dailyFive
    case classic30

    public var id: String { rawValue }

    /// Handles seamless migration from older stored values (e.g. "dailyTidy").
    public static func fromStored(_ raw: String) -> ChallengeMode {
        if raw == "dailyTidy" { return .dailyFive }
        return ChallengeMode(rawValue: raw) ?? .microZones
    }

    public var title: String {
        switch self {
        case .microZones: "The 2-Minute Reset"
        case .dailyFive: "The Daily 5"
        case .classic30: "Momentum Sprint"
        }
    }

    public var badgeText: String {
        switch self {
        case .microZones: "HABIT STACKING · FREE FOREVER"
        case .dailyFive: "BOUNDED CHOICE · 5 ITEMS/DAY"
        case .classic30: "GOAL-GRADIENT · BANK BONUS ITEMS"
        }
    }

    public var subtitle: String {
        switch self {
        case .microZones: "Clear one tiny spot for 2 minutes after an existing daily routine. Cuts starting friction to almost zero."
        case .dailyFive: "Remove 5 items a day — no timer, no room-by-room stress. Hit 5 and Kip tells you to stop before burnout."
        case .classic30: "1 item Day 1, 2 on Day 2, scaling to Day 30. Extra items on high-energy days bank forward!"
        }
    }

    public var methodAttribution: String {
        switch self {
        case .microZones: "Habit Stacking & Friction Reduction (BJ Fogg / James Clear)"
        case .dailyFive: "Bounded Choice & Stopping Cues (Barry Schwartz)"
        case .classic30: "Goal-Gradient Effect (Escalating Sprint)"
        }
    }

    /// Explicit stopping cue shown upon finishing today's goal to prevent Day-1 burnout.
    public var stoppingCue: String {
        switch self {
        case .microZones: "2 minutes done — put the phone down and enjoy the calmer space."
        case .dailyFive: "You hit 5 — stop here for today. Ending while it still feels easy is how habits stick."
        case .classic30: "Today's sprint target cleared! Any extra items you log today bank forward for tougher days."
        }
    }

    public var symbolName: String {
        switch self {
        case .microZones: "sparkles"
        case .dailyFive: "square.stack.3d.up.fill"
        case .classic30: "flame.fill"
        }
    }
}

/// Implementation Intention ("if-then" routine anchor) based on Peter Gollwitzer's habit research.
public enum DailyTriggerAnchor: String, Codable, CaseIterable, Sendable, Identifiable {
    case afterCoffee
    case afterLunch
    case afterWork
    case beforeBed

    public var id: String { rawValue }

    public static func fromStored(_ raw: String) -> DailyTriggerAnchor {
        DailyTriggerAnchor(rawValue: raw) ?? .afterCoffee
    }

    public var title: String {
        switch self {
        case .afterCoffee: "After morning coffee"
        case .afterLunch: "Right after lunch"
        case .afterWork: "Right after work"
        case .beforeBed: "Before brushing teeth"
        }
    }

    public var shortLabel: String {
        switch self {
        case .afterCoffee: "After Coffee"
        case .afterLunch: "After Lunch"
        case .afterWork: "After Work"
        case .beforeBed: "Before Bed"
        }
    }

    public var timeLabel: String {
        switch self {
        case .afterCoffee: "8:30 AM"
        case .afterLunch: "1:00 PM"
        case .afterWork: "5:30 PM"
        case .beforeBed: "9:00 PM"
        }
    }

    public var defaultHour: Int {
        switch self {
        case .afterCoffee: 8
        case .afterLunch: 13
        case .afterWork: 17
        case .beforeBed: 21
        }
    }

    public var defaultMinute: Int {
        switch self {
        case .afterCoffee: 30
        case .afterLunch: 0
        case .afterWork: 30
        case .beforeBed: 0
        }
    }

    public var symbolName: String {
        switch self {
        case .afterCoffee: "cup.and.saucer.fill"
        case .afterLunch: "fork.knife"
        case .afterWork: "briefcase.fill"
        case .beforeBed: "moon.stars.fill"
        }
    }

    public var notificationTitle: String {
        switch self {
        case .afterCoffee: "Coffee finished? 2-minute reset"
        case .afterLunch: "Post-lunch 2-minute reset"
        case .afterWork: "Workday done? Unwind in 2 minutes"
        case .beforeBed: "Quick 2-minute reset before bed"
        }
    }

    public var notificationBody: String {
        switch self {
        case .afterCoffee: "Your daily cue is here — clear one tiny spot while momentum is fresh."
        case .afterLunch: "Before jumping back into the afternoon, clear one small spot for Kip."
        case .afterWork: "Clear one tiny surface as your transition into a calmer evening."
        case .beforeBed: "Tidy one tiny spot before brushing your teeth and wake up lighter."
        }
    }
}

public enum AccountabilityStyle: String, Codable, CaseIterable, Sendable, Identifiable {
    case appLock
    case clutterTax

    public var id: String { rawValue }

    /// Handles seamless migration from older stored values (e.g. "gentleStreak").
    public static func fromStored(_ raw: String) -> AccountabilityStyle {
        if raw == "gentleStreak" { return .clutterTax }
        return AccountabilityStyle(rawValue: raw) ?? .appLock
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? ""
        self = Self.fromStored(raw)
    }

    public var title: String {
        switch self {
        case .appLock: "Lock Distracting Apps"
        case .clutterTax: "Pay the Clutter Tax"
        }
    }

    public var shortTitle: String {
        switch self {
        case .appLock: "Lock Apps"
        case .clutterTax: "Clutter Tax"
        }
    }

    public var subtitle: String {
        switch self {
        case .appLock: "Block TikTok & Instagram each morning until you tidy today's spot."
        case .clutterTax: "Apps stay open. Skip a day? Pay a small self-tax. Stay on track and pay $0 extra."
        }
    }

    public var symbolName: String {
        switch self {
        case .appLock: "lock.shield.fill"
        case .clutterTax: "receipt.fill"
        }
    }
}

public enum SkipTier: String, Codable, CaseIterable, Sendable, Identifiable {
    case tier1
    case tier2
    case tier3

    public var id: String { rawValue }

    public var productID: String {
        switch self {
        case .tier1: "com.kevin.unstuff.skip.tier1"
        case .tier2: "com.kevin.unstuff.skip.tier2"
        case .tier3: "com.kevin.unstuff.skip.tier3"
        }
    }

    public var fallbackCents: Int {
        switch self {
        case .tier1: 199
        case .tier2: 499
        case .tier3: 999
        }
    }

    public var label: String {
        switch self {
        case .tier1: "Light ($1.99)"
        case .tier2: "Standard ($4.99)"
        case .tier3: "High Stakes ($9.99)"
        }
    }

    public var shortPrice: String {
        switch self {
        case .tier1: "$1.99"
        case .tier2: "$4.99"
        case .tier3: "$9.99"
        }
    }
}

public enum ItemCategory: String, Codable, CaseIterable, Sendable, Identifiable {
    case clothes
    case kitchen
    case papers
    case books
    case tech
    case toys
    case decor
    case bathroom

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? ""
        self = ItemCategory(rawValue: raw) ?? .decor
    }

    public var displayName: String {
        switch self {
        case .clothes: "Clothes"
        case .kitchen: "Kitchen"
        case .papers: "Papers"
        case .books: "Books"
        case .tech: "Tech"
        case .toys: "Toys"
        case .decor: "Décor"
        case .bathroom: "Bathroom"
        }
    }

    public var symbolName: String {
        switch self {
        case .clothes: "tshirt.fill"
        case .kitchen: "fork.knife"
        case .papers: "doc.text.fill"
        case .books: "book.closed.fill"
        case .tech: "cable.connector"
        case .toys: "teddybear.fill"
        case .decor: "lamp.table.fill"
        case .bathroom: "drop.fill"
        }
    }
}

public enum ItemFate: String, Codable, CaseIterable, Sendable, Identifiable {
    case donated
    case sold
    case recycled
    case trashed
    case gifted

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .donated: "Donated"
        case .sold: "Sold"
        case .recycled: "Recycled"
        case .trashed: "Trashed"
        case .gifted: "Gifted"
        }
    }

    public var symbolName: String {
        switch self {
        case .donated: "heart.fill"
        case .sold: "dollarsign.circle.fill"
        case .recycled: "arrow.3.trianglepath"
        case .trashed: "trash.fill"
        case .gifted: "gift.fill"
        }
    }
}

public enum KipShellStage: Int, Codable, CaseIterable, Sendable, Identifiable, Comparable {
    case movingBox = 1
    case shoebox = 2
    case wovenBasket = 3
    case terracottaBowl = 4
    case liquidGlass = 5

    public var id: Int { rawValue }

    public static func < (lhs: KipShellStage, rhs: KipShellStage) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var title: String {
        switch self {
        case .movingBox: "Overstuffed Moving Box"
        case .shoebox: "Tidy Shoebox"
        case .wovenBasket: "Woven Coastal Basket"
        case .terracottaBowl: "Minimalist Ceramic Bowl"
        case .liquidGlass: "Iridescent Liquid Glass"
        }
    }

    public var unlockDay: Int {
        switch self {
        case .movingBox: 1
        case .shoebox: 6
        case .wovenBasket: 13
        case .terracottaBowl: 21
        case .liquidGlass: 30
        }
    }

    public var tagline: String {
        switch self {
        case .movingBox: "Taped shut with mystery cables & a single sock."
        case .shoebox: "Already breathing easier. Less cardboard chaos."
        case .wovenBasket: "Cozy, light, and intentional."
        case .terracottaBowl: "Sculptural calm. Almost zero clutter left."
        case .liquidGlass: "Pure lightness. The ultimate shell."
        }
    }
}

public enum KipMood: String, Codable, CaseIterable, Sendable {
    case zen
    case eager
    case celebrating
    case suspicious
    case guilty
}
