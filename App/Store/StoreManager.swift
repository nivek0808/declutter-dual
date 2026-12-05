import Foundation
import Observation
import StoreKit
import UnstuffCore

@MainActor
@Observable
final class StoreManager {
    static let shared = StoreManager()

    enum ProductID {
        static let proAnnual = "com.kevin.unstuff.pro.annual"
        static let proMonthly = "com.kevin.unstuff.pro.monthly"
        static let proLifetime = "com.kevin.unstuff.pro.lifetime"

        static let allPro: [String] = [proAnnual, proMonthly, proLifetime]
        static let allSkips: [String] = SkipTier.allCases.map(\.productID)
        static let all: [String] = allPro + allSkips
    }

    var productsByID: [String: Product] = [:]
    var isPro: Bool = false
    var isPurchasing: Bool = false
    var lastErrorMessage: String?

    private var updatesTask: Task<Void, Never>?

    private init() {
        updatesTask = listenForTransactions()
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    func loadProducts() async {
        do {
            let loaded = try await Product.products(for: ProductID.all)
            var map: [String: Product] = [:]
            for product in loaded {
                map[product.id] = product
            }
            productsByID = map
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func refreshEntitlements() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.revocationDate == nil,
               ProductID.allPro.contains(transaction.productID) {
                unlocked = true
            }
        }
        isPro = unlocked
    }

    func purchasePro(productID: String) async -> Bool {
        if productsByID[productID] == nil {
            await loadProducts()
        }
        guard let product = productsByID[productID] else {
            lastErrorMessage = "Unable to load App Store pricing right now. Please check your connection and try again."
            return false
        }
        isPurchasing = true
        lastErrorMessage = nil
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlements()
                    return true
                }
                lastErrorMessage = "Could not verify purchase receipt."
                return false
            case .userCancelled:
                return false
            case .pending:
                lastErrorMessage = "Purchase is pending approval."
                return false
            @unknown default:
                return false
            }
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    /// Purchases a consumable Clutter Tax Skip Pass. Returns amount paid in cents if completed.
    func purchaseSkipPass(tier: SkipTier) async -> Int? {
        if productsByID[tier.productID] == nil {
            await loadProducts()
        }
        guard let product = productsByID[tier.productID] else {
            #if DEBUG
            // Allow smooth simulator testing when StoreKit config isn't attached
            return tier.fallbackCents
            #else
            lastErrorMessage = "Unable to connect to the App Store right now."
            return nil
            #endif
        }

        isPurchasing = true
        lastErrorMessage = nil
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    let cents = NSDecimalNumber(decimal: product.price * 100).intValue
                    return max(1, cents)
                }
                lastErrorMessage = "Could not verify Clutter Tax transaction."
                return nil
            case .userCancelled, .pending:
                return nil
            @unknown default:
                return nil
            }
        } catch {
            lastErrorMessage = error.localizedDescription
            return nil
        }
    }

    func restorePurchases() async {
        do {
            try await AppStore.sync()
            await refreshEntitlements()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func displayPrice(for productID: String, fallback: String) -> String {
        productsByID[productID]?.displayPrice ?? fallback
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }
}
