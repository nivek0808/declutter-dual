import SwiftUI
import UnstuffCore

/// Clutter Tax Skip Pass sheet.
/// Includes a mandatory free 60-second deliberate cooldown escape hatch so users are never trapped
/// by a paywall (App Store Guideline 3.1.1 compliance) while preserving high psychological friction.
struct SkipTaxSheet: View {
    let dayNumber: Int
    let remainingItems: Int
    let preferredTier: SkipTier
    let onPaidSkip: (SkipTier, Int) -> Void
    let onFreeEscape: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared

    @State private var selectedTier: SkipTier
    @State private var isHoldingEscape = false
    @State private var escapeProgress: Double = 0
    @State private var escapeTask: Task<Void, Never>?

    init(
        dayNumber: Int,
        remainingItems: Int,
        preferredTier: SkipTier,
        onPaidSkip: @escaping (SkipTier, Int) -> Void,
        onFreeEscape: @escaping () -> Void
    ) {
        self.dayNumber = dayNumber
        self.remainingItems = remainingItems
        self.preferredTier = preferredTier
        self.onPaidSkip = onPaidSkip
        self.onFreeEscape = onFreeEscape
        _selectedTier = State(initialValue: preferredTier)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        KipMascotView(shell: .movingBox, mood: .guilty, size: 152, interactive: false)
                            .padding(.top, 4)

                        VStack(spacing: 8) {
                            Text("Skip Day \(dayNumber)?")
                                .font(.system(.title2, design: .rounded, weight: .bold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))

                            Text("You still have \(remainingItems) \(remainingItems == 1 ? "item" : "items") left. Pay your Clutter Tax to keep your streak alive — it gets stamped permanently on your Clutter Receipt.")
                                .font(.subheadline)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                .multilineTextAlignment(.center)
                        }

                        // Tier picker
                        HStack(spacing: 10) {
                            ForEach(SkipTier.allCases) { tier in
                                let active = selectedTier == tier
                                Button {
                                    HapticsAndAudio.shared.playTap()
                                    selectedTier = tier
                                } label: {
                                    VStack(spacing: 4) {
                                        Text(store.displayPrice(for: tier.productID, fallback: tier.shortPrice))
                                            .font(.system(.headline, design: .rounded, weight: .bold))
                                        Text(tier == .tier1 ? "Light" : (tier == .tier2 ? "Standard" : "High"))
                                            .font(.caption2.weight(.semibold))
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .foregroundStyle(active ? .white : UnstuffTheme.ink(for: colorScheme))
                                    .background(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(active ? UnstuffTheme.coral : UnstuffTheme.cardSurface(for: colorScheme))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(active ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if let err = store.lastErrorMessage {
                            Text(err)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }

                        Button {
                            Task {
                                if let paidCents = await store.purchaseSkipPass(tier: selectedTier) {
                                    HapticsAndAudio.shared.playSuccessChime()
                                    onPaidSkip(selectedTier, paidCents)
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if store.isPurchasing {
                                    ProgressView().tint(.white)
                                }
                                Text("Pay \(store.displayPrice(for: selectedTier.productID, fallback: selectedTier.shortPrice)) Clutter Tax & Save Streak")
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
