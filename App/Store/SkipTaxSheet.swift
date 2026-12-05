import SwiftUI
import UnstuffCore

/// Clutter Tax Skip Pass sheet — Streak-Locked Commitment Edition.
/// The user's Clutter Tax tier is locked for their entire streak so stakes stay meaningful.
/// Includes a mandatory free 60-second deliberate cooldown escape hatch so users are never trapped
/// by a paywall (App Store Guideline 3.1.1 compliance) while preserving high psychological friction.
struct SkipTaxSheet: View {
    let dayNumber: Int
    let remainingItems: Int
    let lockedTier: SkipTier
    let onPaidSkip: (SkipTier, Int) -> Void
    let onFreeEscape: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared

    @State private var isHoldingEscape = false
    @State private var escapeProgress: Double = 0
    @State private var escapeTask: Task<Void, Never>?

    private var lockedPriceDisplay: String {
        store.displayPrice(for: lockedTier.productID, fallback: lockedTier.shortPrice)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        KipMascotView(shell: .movingBox, mood: .guilty, size: 158, interactive: false)
                            .padding(.top, 4)

                        VStack(spacing: 8) {
                            Text("Skip Day \(dayNumber)?")
                                .font(.system(.title2, design: .rounded, weight: .heavy))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))

                            Text("You still have \(remainingItems) \(remainingItems == 1 ? "spot" : "items") left today. Pay your locked Clutter Tax to keep your streak alive — it gets stamped permanently on your receipt.")
                                .font(.subheadline)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .multilineTextAlignment(.center)
                        }

                        // Locked Streak Stake Badge (no mid-skip price dropping!)
                        SolidContentCard(cornerRadius: 20, padding: 16) {
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(UnstuffTheme.coral.opacity(0.14))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: "lock.fill")
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(UnstuffTheme.coral)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("LOCKED FOR THIS STREAK")
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .foregroundStyle(UnstuffTheme.coral)
                                    Text("Your Clutter Tax Stake")
                                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                    Text("Adjustable only when starting a fresh streak.")
                                        .font(.caption)
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                }

                                Spacer()

                                Text(lockedPriceDisplay)
                                    .font(.system(.title2, design: .rounded, weight: .heavy))
                                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            }
                        }

                        if let err = store.lastErrorMessage {
                            Text(err)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }

                        Button {
                            Task {
                                if let paidCents = await store.purchaseSkipPass(tier: lockedTier) {
                                    HapticsAndAudio.shared.playSuccessChime()
                                    onPaidSkip(lockedTier, paidCents)
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if store.isPurchasing {
                                    ProgressView().tint(.white)
                                }
                                Text("Pay \(lockedPriceDisplay) Clutter Tax & Save Streak")
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .foregroundStyle(.white)
                        }
                        .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                        .disabled(store.isPurchasing)

                        // Free Escape Hatch (App Store compliant deliberate friction)
                        SolidContentCard(cornerRadius: 20, padding: 16) {
                            VStack(spacing: 10) {
                                Text("Or step away for free (resets streak)")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(UnstuffTheme.cardBorder(for: colorScheme).opacity(0.45))
                                        .frame(height: 44)
                                    GeometryReader { geo in
                                        Capsule()
                                            .fill(UnstuffTheme.mutedInk(for: colorScheme).opacity(0.35))
                                            .frame(width: geo.size.width * escapeProgress, height: 44)
                                    }
                                    .frame(height: 44)

                                    Text(isHoldingEscape ? "Keep holding... \(Int((1.0 - escapeProgress) * 60))s" : "Hold 60 seconds to unlock for free")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        .frame(maxWidth: .infinity)
                                }
                                .contentShape(Capsule())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { _ in
                                            if !isHoldingEscape {
                                                startEscapeHold()
                                            }
                                        }
                                        .onEnded { _ in
                                            cancelEscapeHold()
                                        }
                                )
                            }
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Clutter Tax")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Go Declutter Instead") {
                        dismiss()
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
            .onAppear {
                HapticsAndAudio.shared.playGuiltySigh()
            }
        }
        .onDisappear {
            escapeTask?.cancel()
        }
    }

    private func startEscapeHold() {
        isHoldingEscape = true
        escapeTask?.cancel()
        escapeTask = Task { @MainActor in
            let totalSteps = 600 // 60 seconds @ 100ms
            for step in 1...totalSteps {
                if Task.isCancelled { return }
                try? await Task.sleep(for: .milliseconds(100))
                escapeProgress = Double(step) / Double(totalSteps)
            }
            HapticsAndAudio.shared.playTap()
            onFreeEscape()
            dismiss()
        }
    }

    private func cancelEscapeHold() {
        isHoldingEscape = false
        escapeTask?.cancel()
        withAnimation(.easeOut(duration: 0.25)) {
            escapeProgress = 0
        }
    }
}
