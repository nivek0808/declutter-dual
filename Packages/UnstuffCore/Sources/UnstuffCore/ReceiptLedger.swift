import Foundation

public struct ReceiptEntryInput: Sendable, Equatable {
    public let quantity: Int
    public let category: ItemCategory
    public let fate: ItemFate
    public let lootCents: Int

    public init(
        quantity: Int,
        category: ItemCategory,
        fate: ItemFate,
        lootCents: Int
    ) {
        self.quantity = max(1, quantity)
        self.category = category
        self.fate = fate
        self.lootCents = max(0, lootCents)
    }
}

public struct SkipTaxInput: Sendable, Equatable {
    public let amountCents: Int
    public let dayNumber: Int

    public init(amountCents: Int, dayNumber: Int) {
        self.amountCents = max(0, amountCents)
        self.dayNumber = max(1, dayNumber)
    }
}

public struct ReceiptSummary: Sendable, Equatable {
    public let totalItemsDissolved: Int
    public let totalLootCents: Int
    public let totalSkipTaxCents: Int
    public let skipCount: Int
    public let fateCounts: [ItemFate: Int]
    public let categoryCounts: [ItemCategory: Int]

    public var netFinancialDeltaCents: Int {
        totalLootCents - totalSkipTaxCents
    }

    public var topCategory: ItemCategory? {
        categoryCounts.max(by: { $0.value < $1.value })?.key
    }

    public static func formatCurrency(cents: Int) -> String {
        let sign = cents < 0 ? "-" : ""
        let absCents = abs(cents)
        let dollars = absCents / 100
        let rem = absCents % 100
        return String(format: "%@$%d.%02d", sign, dollars, rem)
    }
}

public struct ReceiptLedger: Sendable {
    public static func summarize(
        items: [ReceiptEntryInput],
        skips: [SkipTaxInput]
    ) -> ReceiptSummary {
        var totalItems = 0
        var totalLoot = 0
        var fateCounts: [ItemFate: Int] = [:]
        var categoryCounts: [ItemCategory: Int] = [:]

        for item in items {
            totalItems += item.quantity
            totalLoot += item.lootCents
            fateCounts[item.fate, default: 0] += item.quantity
            categoryCounts[item.category, default: 0] += item.quantity
        }

        let totalSkipTax = skips.reduce(0) { $0 + $1.amountCents }

        return ReceiptSummary(
            totalItemsDissolved: totalItems,
            totalLootCents: totalLoot,
            totalSkipTaxCents: totalSkipTax,
            skipCount: skips.count,
            fateCounts: fateCounts,
            categoryCounts: categoryCounts
        )
    }
}
