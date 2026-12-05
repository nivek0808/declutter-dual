import SwiftUI
import UnstuffCore

struct PaywallView: View {
    var isOnboarding: Bool = false
    var onFinished: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared

    @State private var selectedPlan: String = StoreManager.ProductID.proAnnual
    @State private var revealStage = 0

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        KipMascotView(shell: .liquidGlass, mood: .zen, size: 148, interactive: true, onTap: {
                            HapticsAndAudio.shared.playKipBoop()
                        })
                        .padding(.top, 4)
                        .opacity(revealStage >= 1 ? 1 : 0)
                        .scaleEffect(revealStage >= 1 ? 1 : 0.90)

                        VStack(spacing: 6) {
                            Text("Try Unstuff Pro Free for 7 Days")
                                .font(.system(.title2, design: .rounded, weight: .heavy))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                .multilineTextAlignment(.center)

                            Text("Unlock App Lock, unlimited AI Room Scans, all 3 paces, Kip's Liquid Glass shell & 9:16 Story exports.")
                                .font(.subheadline)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 10)
                        }
                        .opacity(revealStage >= 1 ? 1 : 0)
                        .offset(y: revealStage >= 1 ? 0 : 12)

                        // Clear 3-step trial timeline (Opal / Duolingo style)
                        SolidContentCard(cornerRadius: 22, padding: 16) {
                            VStack(alignment: .leading, spacing: 12) {
                                timelineRow(
                                    icon: "checkmark.circle.fill",
                                    color: UnstuffTheme.sage,
                                    title: "Today · Free ($0)",
                                    detail: "Unlock App Lock, unlimited AI Room Scans, all 3 paces & all 5 Kip shells."
                                )
                                timelineRow(
                                    icon: "bell.badge.fill",
                                    color: UnstuffTheme.coral,
                                    title: "Day 5 · Friendly Heads-Up",
                                    detail: "Plenty of time to decide — cancel in 2 taps anytime."
                                )
                                timelineRow(
                                    icon: "sparkles",
                                    color: UnstuffTheme.kraftDark,
                                    title: "Day 7 · Trial Ends",
                                    detail: "\(store.displayPrice(for: StoreManager.ProductID.proAnnual, fallback: "$19.99"))/yr ($1.66/mo) unless canceled."
                                )
                            }
                        }
                        .opacity(revealStage >= 2 ? 1 : 0)
                        .offset(y: revealStage >= 2 ? 0 : 14)

                        // Unified Plan Selector
                        VStack(spacing: 10) {
                            planOption(
                                id: StoreManager.ProductID.proAnnual,
                                title: "Pro Annual",
                                subtitle: "7-day free trial, then \(store.displayPrice(for: StoreManager.ProductID.proAnnual, fallback: "$19.99"))/yr",
                                badge: "BEST VALUE"
                            )
                            planOption(
                                id: StoreManager.ProductID.proMonthly,
                                title: "Pro Monthly",
                                subtitle: "\(store.displayPrice(for: StoreManager.ProductID.proMonthly, fallback: "$1.99"))/month · cancel anytime",
                                badge: nil
                            )
                            planOption(
                                id: StoreManager.ProductID.proLifetime,
                                title: "Launch Lifetime",
                                subtitle: "\(store.displayPrice(for: StoreManager.ProductID.proLifetime, fallback: "$29.99")) once — yours forever",
                                badge: "LAUNCH DEAL"
                            )
                        }
                        .opacity(revealStage >= 3 ? 1 : 0)
                        .offset(y: revealStage >= 3 ? 0 : 14)

                        if let err = store.lastErrorMessage {
                            Text(err)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }

                        VStack(spacing: 10) {
                            Button {
                                Task {
                                    let ok = await store.purchasePro(productID: selectedPlan)
                                    if ok {
                                        HapticsAndAudio.shared.playMilestoneFanfare(shellUpgraded: true)
                                        finishFlow()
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

                            if isOnboarding {
                                Button("Continue with Free Basic") {
                                    HapticsAndAudio.shared.playTap()
                                    finishFlow()
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .padding(.vertical, 4)
                            }
                        }
                        .opacity(revealStage >= 4 ? 1 : 0)
                        .offset(y: revealStage >= 4 ? 0 : 10)

                        HStack(spacing: 16) {
                            Button("Restore Purchases") {
                                Task {
                                    await store.restorePurchases()
                                    if store.isPro {
                                        finishFlow()
                                    }
                                }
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
                        HapticsAndAudio.shared.playTap()
                        finishFlow()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
            .task {
                if store.productsByID.isEmpty {
                    await store.loadProducts()
                }
                revealStage = 0
                for stage in 1...4 {
                    withAnimation(.spring(response: 0.44, dampingFraction: 0.84)) {
                        revealStage = stage
                    }
                    try? await Task.sleep(for: .milliseconds(150))
                }
            }
        }
    }

    private func finishFlow() {
        if let onFinished {
            onFinished()
        } else {
            dismiss()
        }
    }

    private func timelineRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.bold))
                .foregroundStyle(color)
                .frame(width: 24)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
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
            .padding(14)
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
