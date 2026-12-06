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
        case .microZones: "The 2-Minute Rule"
        case .dailyFive: "The Daily 5"
        case .classic30: "30-Day Minimalism Game"
        }
    }

    public var badgeText: String {
        switch self {
        case .microZones: "TINY HABITS · FREE FOREVER"
        case .dailyFive: "BEATS DECISION FATIGUE · 150 ITEMS"
        case .classic30: "PROGRESSIVE OVERLOAD · 465 ITEMS"
        }
    }

    public var subtitle: String {
        switch self {
        case .microZones: "Backed by BJ Fogg's Tiny Habits: 1 small daily win beats activation energy with zero burnout."
        case .dailyFive: "Caps daily choices at 5 items (or 1 quick bag) so willpower stays fresh — ~10 full bags in 30 days."
        case .classic30: "Day 1 = 1 item … Day 30 = 30 items. Starts effortless and rides momentum into a full home reset."
        }
    }

    public var methodAttribution: String {
        switch self {
        case .microZones: "BJ Fogg Tiny Habits / 2-Minute Rule"
        case .dailyFive: "Decision-Fatigue Bounded Purge"
        case .classic30: "30-Day Minimalism Game (Progressive Overload)"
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
