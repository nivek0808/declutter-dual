import Foundation

public enum ChallengeMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case classic30
    case dailyTidy

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .classic30: "Classic 30"
        case .dailyTidy: "Daily Tidy"
        }
    }

    public var subtitle: String {
        switch self {
        case .classic30: "Day 1 = 1 item … Day 30 = 30 items (465 total)"
        case .dailyTidy: "Steady daily quota (1–5 items/day)"
        }
    }
}

public enum AccountabilityStyle: String, Codable, CaseIterable, Sendable, Identifiable {
    case clutterTax
    case appLock

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .clutterTax: "Clutter Tax"
        case .appLock: "App Lock"
        }
    }

    public var subtitle: String {
        switch self {
        case .clutterTax: "Skip today? Pay your Clutter Tax or break your streak."
        case .appLock: "Lock distracting apps every morning until you declutter — or pay to skip."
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
    case digital

    public var id: String { rawValue }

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
        case .digital: "Digital"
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
        case .digital: "iphone.gen3"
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
