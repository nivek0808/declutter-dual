import SwiftUI
import UnstuffCore

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared

    @State private var selectedPlan: String = StoreManager.ProductID.proAnnual

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        KipMascotView(shell: .liquidGlass, mood: .zen, size: 156, interactive: true)
                            .padding(.top, 8)

                        VStack(spacing: 8) {
                            Text("Unlock Kip's Glass Shell")
                                .font(.system(.title, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                .multilineTextAlignment(.center)

                            Text("Go past Day 7, unlock all 5 shell evolutions, full Clutter Receipt insights, and unlimited seasons.")
                                .font(.subheadline)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                        }

                        // Benefits card (solid content surface)
                        SolidContentCard {
                            VStack(alignment: .leading, spacing: 12) {
                                benefitRow(icon: "sparkles", text: "All 30 days & unlimited reset seasons")
                                benefitRow(icon: "crown.fill", text: "Unlock all 5 Kip shells including Liquid Glass")
                                benefitRow(icon: "receipt", text: "Full Clutter Receipt, Loot tracker & 9:16 Story exports")
                                benefitRow(icon: "lock.shield.fill", text: "App Lock schedules & custom Skip Tax tiers")
                            }
                        }

                        // Plan selector
                        VStack(spacing: 12) {
                            planOption(
                                id: StoreManager.ProductID.proAnnual,
                                title: "Pro Annual",
                                subtitle: "7-day free trial, then \(store.displayPrice(for: StoreManager.ProductID.proAnnual, fallback: "$29.99"))/yr",
                                badge: "BEST VALUE"
                            )
                            planOption(
                                id: StoreManager.ProductID.proLifetime,
                                title: "Launch Lifetime",
                                subtitle: "\(store.displayPrice(for: StoreManager.ProductID.proLifetime, fallback: "$29.99")) once — forever",
                                badge: "LAUNCH DEAL"
                            )
                            planOption(
                                id: StoreManager.ProductID.proMonthly,
                                title: "Pro Monthly",
                                subtitle: "\(store.displayPrice(for: StoreManager.ProductID.proMonthly, fallback: "$4.99"))/month",
                                badge: nil
                            )
                        }

                        if let err = store.lastErrorMessage {
                            Text(err)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }

                        Button {
                            Task {
                                let ok = await store.purchasePro(productID: selectedPlan)
                                if ok {
                                    HapticsAndAudio.shared.playSuccessChime()
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if store.isPurchasing {
                                    ProgressView().tint(.white)
                                }
                                Text(selectedPlan == StoreManager.ProductID.proAnnual ? "Start 7-Day Free Trial" : "Unlock Unstuff Pro")
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .foregroundStyle(.white)
                        }
                        .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                        .disabled(store.isPurchasing)

                        HStack(spacing: 18) {
                            Button("Restore Purchases") {
                                Task { await store.restorePurchases() }
                            }
                            Text("·")
                            Link("Terms", destination: URL(string: "https://nivek0808.github.io/declutter-dual/terms.html")!)
                            Text("·")
                            Link("Privacy", destination: URL(string: "https://nivek0808.github.io/declutter-dual/privacy.html")!)
                        }
                        .font(.caption)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .padding(.bottom, 16)
                    }
                    .padding(.horizontal, 20)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
        }
    }

    private func benefitRow(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(UnstuffTheme.coral)
                .frame(width: 24)
            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
            Spacer()
        }
    }

    private func planOption(id: String, title: String, subtitle: String, badge: String?) -> some View {
        let isSelected = selectedPlan == id
        return Button {
            HapticsAndAudio.shared.playTap()
            selectedPlan = id
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        if let badge {
                            Text(badge)
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(UnstuffTheme.coral.opacity(0.15), in: Capsule())
                                .foregroundStyle(UnstuffTheme.coral)
                        }
                    }
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme).opacity(0.4))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(UnstuffTheme.cardSurface(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
