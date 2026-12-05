import Foundation

public enum WeekChapter: Int, Codable, CaseIterable, Sendable, Identifiable {
    case surfacesAndCalm = 1
    case kitchenAndFridge = 2
    case closetAndWear = 3
    case deskTechAndGlass = 4

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .surfacesAndCalm: "Week 1 · Quick Calm & Surfaces"
        case .kitchenAndFridge: "Week 2 · Kitchen & Everyday Zones"
        case .closetAndWear: "Week 3 · Closet & Drawers"
        case .deskTechAndGlass: "Week 4 · Desk, Rooms & Liquid Glass"
        }
    }

    public var subtitle: String {
        switch self {
        case .surfacesAndCalm: "Fast visual wins that instantly clear your head"
        case .kitchenAndFridge: "Easy expires, duplicates & hidden counter clutter"
        case .closetAndWear: "Let go of the 'maybe someday' pile"
        case .deskTechAndGlass: "Cables, living spaces & Kip's final shell upgrade"
        }
    }

    public var dayRange: ClosedRange<Int> {
        switch self {
        case .surfacesAndCalm: 1...7
        case .kitchenAndFridge: 8...14
        case .closetAndWear: 15...21
        case .deskTechAndGlass: 22...30
        }
    }
}

public struct DailyMission: Sendable, Equatable, Identifiable {
    public let dayNumber: Int
    public let chapter: WeekChapter
    public let title: String
    public let actionPrompt: String
    public let estimatedMinutes: Int
    public let suggestedCategory: ItemCategory
    public let symbolName: String

    public var id: Int { dayNumber }

    public init(
        dayNumber: Int,
        chapter: WeekChapter,
        title: String,
        actionPrompt: String,
        estimatedMinutes: Int,
        suggestedCategory: ItemCategory,
        symbolName: String
    ) {
        self.dayNumber = dayNumber
        self.chapter = chapter
        self.title = title
        self.actionPrompt = actionPrompt
        self.estimatedMinutes = estimatedMinutes
        self.suggestedCategory = suggestedCategory
        self.symbolName = symbolName
    }
}

public struct MissionLibrary: Sendable {
    public static let allMissions: [DailyMission] = [
        // Week 1 — Surfaces & Instant Calm
        DailyMission(dayNumber: 1, chapter: .surfacesAndCalm, title: "Nightstand Reset", actionPrompt: "Clear 1 nightstand surface of wrappers, old mugs, or stray clutter.", estimatedMinutes: 2, suggestedCategory: .decor, symbolName: "bed.double.fill"),
        DailyMission(dayNumber: 2, chapter: .surfacesAndCalm, title: "Entryway Drop Zone", actionPrompt: "Grab 2–3 random things piling up near your front door.", estimatedMinutes: 3, suggestedCategory: .decor, symbolName: "door.left.hand.open"),
        DailyMission(dayNumber: 3, chapter: .surfacesAndCalm, title: "Trash & Surface Sweep", actionPrompt: "Grab 3 obvious wrappers, empty bottles, or stray trash items from your room.", estimatedMinutes: 2, suggestedCategory: .decor, symbolName: "trash.fill"),
        DailyMission(dayNumber: 4, chapter: .surfacesAndCalm, title: "Bathroom Counter Clear", actionPrompt: "Toss 2 empty, dried-out, or expired bottles near your sink.", estimatedMinutes: 3, suggestedCategory: .bathroom, symbolName: "drop.fill"),
        DailyMission(dayNumber: 5, chapter: .surfacesAndCalm, title: "Wallet & Bag Cleanout", actionPrompt: "Dump old paper receipts and mystery cards from your everyday bag.", estimatedMinutes: 2, suggestedCategory: .papers, symbolName: "bag.fill"),
        DailyMission(dayNumber: 6, chapter: .surfacesAndCalm, title: "Coffee Table Calm", actionPrompt: "Clear stray remotes, coasters, magazines, or clutter off your main table.", estimatedMinutes: 3, suggestedCategory: .decor, symbolName: "table.furniture.fill"),
        DailyMission(dayNumber: 7, chapter: .surfacesAndCalm, title: "Car or Backpack Sweep", actionPrompt: "Pull one handful of trash or forgotten stuff out of your car or backpack.", estimatedMinutes: 3, suggestedCategory: .decor, symbolName: "car.fill"),

        // Week 2 — Kitchen & Everyday Zones
        DailyMission(dayNumber: 8, chapter: .kitchenAndFridge, title: "Fridge Door Check", actionPrompt: "Toss 3 expired condiments, mystery jars, or old takeout sauces.", estimatedMinutes: 3, suggestedCategory: .kitchen, symbolName: "refrigerator.fill"),
        DailyMission(dayNumber: 9, chapter: .kitchenAndFridge, title: "Tupperware Lid Match", actionPrompt: "Recycle any orphaned lids or warped food containers without a match.", estimatedMinutes: 4, suggestedCategory: .kitchen, symbolName: "takeoutbag.and.cup.and.straw.fill"),
        DailyMission(dayNumber: 10, chapter: .kitchenAndFridge, title: "Mug & Tumbler Edit", actionPrompt: "Pick 2 mugs or freebie water bottles you never reach for.", estimatedMinutes: 2, suggestedCategory: .kitchen, symbolName: "cup.and.saucer.fill"),
        DailyMission(dayNumber: 11, chapter: .kitchenAndFridge, title: "Junk Drawer Corner", actionPrompt: "Open the junk drawer and remove 5 dead pens, dry markers, or mystery clips.", estimatedMinutes: 4, suggestedCategory: .papers, symbolName: "tray.full.fill"),
        DailyMission(dayNumber: 12, chapter: .kitchenAndFridge, title: "Under-Sink Quick Check", actionPrompt: "Clear out 2 half-used cleaners or crusty sponges under the kitchen sink.", estimatedMinutes: 3, suggestedCategory: .kitchen, symbolName: "bubbles.and.sparkles.fill"),
        DailyMission(dayNumber: 13, chapter: .kitchenAndFridge, title: "Pantry Shelf Rescue", actionPrompt: "Pull 3 stale snacks or expired spices from one pantry shelf.", estimatedMinutes: 4, suggestedCategory: .kitchen, symbolName: "carrot.fill"),
        DailyMission(dayNumber: 14, chapter: .kitchenAndFridge, title: "Mail & Flyer Stack", actionPrompt: "Recycle that pile of unopened flyers, menus, and old envelopes.", estimatedMinutes: 3, suggestedCategory: .papers, symbolName: "envelope.open.fill"),

        // Week 3 — Closet & Everyday Wear
        DailyMission(dayNumber: 15, chapter: .closetAndWear, title: "3 Never-Worn Tops", actionPrompt: "Pull 3 shirts or sweaters you always skip past in your closet.", estimatedMinutes: 4, suggestedCategory: .clothes, symbolName: "tshirt.fill"),
        DailyMission(dayNumber: 16, chapter: .closetAndWear, title: "Lonely Sock Roundup", actionPrompt: "Retire stretched-out socks or single socks waiting for a twin since 2023.", estimatedMinutes: 3, suggestedCategory: .clothes, symbolName: "figure.walk"),
        DailyMission(dayNumber: 17, chapter: .closetAndWear, title: "Tote Bag Overflow", actionPrompt: "Keep your 3 favorite reusable totes and donate the extra mountain.", estimatedMinutes: 3, suggestedCategory: .clothes, symbolName: "handbag.fill"),
        DailyMission(dayNumber: 18, chapter: .closetAndWear, title: "Shoe Rack Edit", actionPrompt: "Let go of 1–2 pairs of uncomfortable or worn-out shoes.", estimatedMinutes: 3, suggestedCategory: .clothes, symbolName: "shoeprints.fill"),
        DailyMission(dayNumber: 19, chapter: .closetAndWear, title: "Shower & Medicine Shelf", actionPrompt: "Toss expired meds, hotel minis, or samples you'll never use.", estimatedMinutes: 4, suggestedCategory: .bathroom, symbolName: "cross.case.fill"),
        DailyMission(dayNumber: 20, chapter: .closetAndWear, title: "Loungewear Drawer", actionPrompt: "Let go of 2 faded or scratchy pajamas/tees taking up prime drawer space.", estimatedMinutes: 3, suggestedCategory: .clothes, symbolName: "cabinet.fill"),
        DailyMission(dayNumber: 21, chapter: .closetAndWear, title: "Coat & Jacket Check", actionPrompt: "Check coat hooks and pockets — donate 1 jacket, scarf, or hat you never wear.", estimatedMinutes: 3, suggestedCategory: .clothes, symbolName: "cloud.snow.fill"),

        // Week 4 — Desk, Rooms & Liquid Glass
        DailyMission(dayNumber: 22, chapter: .deskTechAndGlass, title: "Mystery Cable Tangle", actionPrompt: "Recycle 2–3 unknown chargers, old earbuds, or micro-USB cords.", estimatedMinutes: 3, suggestedCategory: .tech, symbolName: "cable.connector"),
        DailyMission(dayNumber: 23, chapter: .deskTechAndGlass, title: "Coat Pockets & Everyday Bag", actionPrompt: "Empty crumpled tissues, old receipts, and forgotten junk from pockets & bags.", estimatedMinutes: 2, suggestedCategory: .papers, symbolName: "bag.fill"),
        DailyMission(dayNumber: 24, chapter: .deskTechAndGlass, title: "Desk Surface Reset", actionPrompt: "Clear old sticky notes, dead batteries, and stray cords from your desk.", estimatedMinutes: 4, suggestedCategory: .tech, symbolName: "desktopcomputer"),
        DailyMission(dayNumber: 25, chapter: .deskTechAndGlass, title: "Bookshelf Breath", actionPrompt: "Pick 2 books or magazines you've finished (or know you won't read) to pass on.", estimatedMinutes: 3, suggestedCategory: .books, symbolName: "book.closed.fill"),
        DailyMission(dayNumber: 26, chapter: .deskTechAndGlass, title: "Utensil & Gadget Drawer", actionPrompt: "Pull 2 duplicate spatulas, bent whisks, or kitchen tools you never touch.", estimatedMinutes: 3, suggestedCategory: .kitchen, symbolName: "fork.knife"),
        DailyMission(dayNumber: 27, chapter: .deskTechAndGlass, title: "Old Manuals & Boxes", actionPrompt: "Recycle empty gadget boxes and paper manuals you can find online anytime.", estimatedMinutes: 3, suggestedCategory: .papers, symbolName: "shippingbox.fill"),
        DailyMission(dayNumber: 28, chapter: .deskTechAndGlass, title: "Living Room Corners", actionPrompt: "Spot 3 decorative knick-knacks, blankets, or pillows that crowd the room.", estimatedMinutes: 4, suggestedCategory: .decor, symbolName: "sofa.fill"),
        DailyMission(dayNumber: 29, chapter: .deskTechAndGlass, title: "Closet Floor Sweep", actionPrompt: "Clear 1 forgotten bag, box, or stack sitting on a closet floor.", estimatedMinutes: 5, suggestedCategory: .decor, symbolName: "archivebox.fill"),
        DailyMission(dayNumber: 30, chapter: .deskTechAndGlass, title: "The Liquid Glass Finale", actionPrompt: "Do one proud 3-minute sweep of your favorite room — earn Kip's Glass Shell!", estimatedMinutes: 3, suggestedCategory: .decor, symbolName: "sparkles")
    ]

    public static func mission(forDay dayNumber: Int, swapOffset: Int = 0) -> DailyMission {
        let count = allMissions.count
        let baseIndex = max(0, (dayNumber - 1)) % count
        let shifted = (baseIndex + max(0, swapOffset)) % count
        return allMissions[shifted]
    }

    public static func chapter(forDay dayNumber: Int) -> WeekChapter {
        let clamped = min(max(1, dayNumber), 30)
        return WeekChapter.allCases.first { $0.dayRange.contains(clamped) } ?? .deskTechAndGlass
    }

    public static func bagEquivalentText(forItems count: Int) -> String {
        switch count {
        case ...0:
            return "Ready to start"
        case 1...4:
            return "\(count) \(count == 1 ? "win" : "wins") logged"
        case 5...14:
            return "\(count) cleared · ~½ bag"
        case 15...29:
            return "\(count) cleared · ~1 full bag"
        default:
            let bags = max(2, count / 15)
            return "\(count) cleared · ~\(bags) bags!"
        }
    }

    public static func celebrationHeadline(
        dayNumber: Int,
        streakCount: Int,
        upgradedShell: KipShellStage?
    ) -> (title: String, subtitle: String) {
        if let shell = upgradedShell {
            return (
                "New Shell Unlocked!",
                "Kip moved into the \(shell.title)! Your daily consistency is visibly paying off."
            )
        }
        switch streakCount {
        case 1:
            return ("Day \(dayNumber) Done!", "Tiny wins build real momentum. Kip's box already feels lighter.")
        case 3:
            return ("3-Day Streak!", "Three days in a row — you're officially building a lasting calm-home habit.")
        case 7:
            return ("1 Full Week Complete!", "Seven days of letting go. Look back at your path and feel proud!")
        case 14:
            return ("2 Weeks Strong!", "Halfway to Kip's Liquid Glass shell. Your space is breathing easier.")
        case 21:
            return ("21-Day Habit Locked In!", "Three full weeks of decluttering — pure momentum.")
        case 30...:
            return ("30-Day Legend!", "You did it! Kip is shining in his Iridescent Liquid Glass shell.")
        default:
            return ("Day \(dayNumber) Complete!", "\(streakCount) days in a row! Every small clear-out adds up.")
        }
    }
}
