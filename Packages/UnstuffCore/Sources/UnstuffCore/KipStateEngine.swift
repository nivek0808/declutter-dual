import Foundation

public struct KipPresentation: Sendable, Equatable {
    public let shell: KipShellStage
    public let mood: KipMood
    public let quip: String
    public let nextShell: KipShellStage?
    public let daysUntilNextShell: Int?

    public init(
        shell: KipShellStage,
        mood: KipMood,
        quip: String,
        nextShell: KipShellStage?,
        daysUntilNextShell: Int?
    ) {
        self.shell = shell
        self.mood = mood
        self.quip = quip
        self.nextShell = nextShell
        self.daysUntilNextShell = daysUntilNextShell
    }
}

public struct KipStateEngine: Sendable {
    public static func shellStage(forCompletedDays daysCompleted: Int) -> KipShellStage {
        switch daysCompleted {
        case ..<5: .movingBox
        case 5..<12: .shoebox
        case 12..<20: .wovenBasket
        case 20..<29: .terracottaBowl
        default: .liquidGlass
        }
    }

    public static func nextShellInfo(forCompletedDays daysCompleted: Int) -> (KipShellStage, Int)? {
        let current = shellStage(forCompletedDays: daysCompleted)
        guard let next = KipShellStage(rawValue: current.rawValue + 1) else {
            return nil
        }
        let targetDaysCompleted = max(1, next.unlockDay - 1)
        let remaining = max(1, targetDaysCompleted - daysCompleted)
        return (next, remaining)
    }

    public static func evaluate(
        daysCompleted: Int,
        completedToday: Int,
        quotaToday: Int,
        hourOfDay: Int,
        skippedToday: Bool,
        justDissolved: Bool = false,
        streakBrokenYesterday: Bool = false
    ) -> KipPresentation {
        let shell = shellStage(forCompletedDays: daysCompleted)
        let nextInfo = nextShellInfo(forCompletedDays: daysCompleted)
        let remaining = max(0, quotaToday - completedToday)

        let mood: KipMood
        if justDissolved {
            mood = .celebrating
        } else if skippedToday || streakBrokenYesterday {
            mood = .guilty
        } else if remaining == 0 {
            mood = .zen
        } else if hourOfDay >= 19 {
            mood = .suspicious
        } else {
            mood = .eager
        }

        let quip = defaultQuip(
            mood: mood,
            remaining: remaining,
            quotaToday: quotaToday,
            shell: shell,
            skippedToday: skippedToday
        )

        return KipPresentation(
            shell: shell,
            mood: mood,
            quip: quip,
            nextShell: nextInfo?.0,
            daysUntilNextShell: nextInfo?.1
        )
    }

    public static func defaultQuip(
        mood: KipMood,
        remaining: Int,
        quotaToday: Int,
        shell: KipShellStage,
        skippedToday: Bool
    ) -> String {
        switch mood {
        case .celebrating:
            if remaining == 0 {
                return "Boom! Today's quota is toast. Feeling lighter already."
            }
            return "Poof! Gone forever. Just \(remaining) more to go."
        case .zen:
            if shell == .liquidGlass {
                return "Pure glass energy. Zero clutter, maximum peace."
            }
            return "All \(quotaToday) items unstuffed. Rest easy today."
        case .eager:
            if remaining == quotaToday {
                return "Fresh day! Grab \(remaining) \(remaining == 1 ? "thing" : "things") you won't miss."
            }
            return "Nice momentum — \(remaining) left before midnight."
        case .suspicious:
            return "It's getting late... \(remaining) \(remaining == 1 ? "item" : "items") left. Don't make me side-eye you."
        case .guilty:
            if skippedToday {
                return "Clutter Tax logged on the receipt. Tomorrow we bounce back."
            }
            return "Ouch, yesterday slipped away. Ready to unstuff fresh?"
        }
    }

    public static func tapQuip(for mood: KipMood, seed: Int) -> String {
        let pool: [String] = switch mood {
        case .zen:
            [
                "My shell feels 10 pounds lighter.",
                "Look at all this room for activities.",
                "Minimalist icon behavior right here."
            ]
        case .eager:
            [
                "Check the junk drawer. You know the one.",
                "That tangled micro-USB cable counts, by the way.",
                "One expired sauce bottle in the fridge is an instant win."
            ]
        case .celebrating:
            [
                "Snip snap! Clutter evicted!",
                "We don't even miss it already.",
                "Chef's kiss. Pure dopamine."
            ]
        case .suspicious:
            [
                "Step away from the doomscroll. Grab 1 thing.",
                "Midnight approaches. The receipt never lies.",
                "One expired condiment in the fridge. Easy win."
            ]
        case .guilty:
            [
                "I'm hiding in the box until we drop one item.",
                "No shame — just one small item breaks the spell.",
                "The Clutter Receipt remembers, but I forgive fast."
            ]
        }
        return pool[abs(seed) % pool.count]
    }
}
