import SwiftData
import SwiftUI
import UIKit
import UnstuffCore

struct ReceiptView: View {
    let profile: UserProfile
    let items: [DeclutteredItem]
    let skips: [SkipEvent]
    @Binding var showPaywall: Bool
    var onStateMutated: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    var store = StoreManager.shared
    @State private var renderedShareImage: UIImage?
    @State private var inspectedItem: DeclutteredItem?

    private var summary: ReceiptSummary {
        ReceiptLedger.summarize(
            items: items.map { ReceiptEntryInput(quantity: $0.quantity, category: $0.category, fate: $0.fate, lootCents: $0.lootCents) },
            skips: skips.map { SkipTaxInput(amountCents: $0.amountCents, dayNumber: $0.dayNumber) }
        )
    }

    private var dayNumber: Int {
        ChallengeRules.dayNumber(startDate: profile.startDate)
    }

    private var progress: ChallengeProgressSnapshot {
        let loggedByDay = Dictionary(grouping: items, by: \.dayNumber)
            .mapValues { $0.reduce(0) { $0 + $1.quantity } }
        return ChallengeRules.evaluateProgress(
            mode: profile.challengeMode,
            currentDay: dayNumber,
            dailyTidyGoal: profile.dailyTidyGoal,
            loggedByDay: loggedByDay,
            skippedDays: Set(skips.map(\.dayNumber))
        )
    }

    private var clearedDaySet: Set<Int> {
        progress.clearedDays
    }

    private var streakCount: Int {
        progress.streakCount
    }

    private var currentShell: KipShellStage {
        KipStateEngine.shellStage(forCompletedDays: clearedDaySet.count)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        // Stark Thermal Clutter Receipt Paper
                        VStack(spacing: 12) {
                            Text("UNSTUFF · CLUTTER RECEIPT")
                                .font(.system(.headline, design: .monospaced, weight: .bold))
                                .tracking(1.5)
                            Text("THE RECEIPT NEVER LIES")
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))

                            dashedRule

                            receiptRow("ITEMS DISSOLVED", "\(summary.totalItemsDissolved)")
                            receiptRow("DAYS CLEARED", "\(clearedDaySet.count)")
                            receiptRow("CURRENT STREAK", "\(streakCount)D")
                            receiptRow("KIP SHELL", currentShell.title.uppercased())

                            dashedRule

                            ForEach(ItemFate.allCases) { fate in
                                let count = summary.fateCounts[fate, default: 0]
                                if count > 0 {
                                    receiptRow(fate.displayName.uppercased(), "\(count)")
                                }
                            }

                            dashedRule

                            receiptRow("LOOT EARNED (SOLD)", ReceiptSummary.formatCurrency(cents: summary.totalLootCents), valueColor: UnstuffTheme.sage)
                            receiptRow("CLUTTER TAX (\(summary.skipCount) SKIPS)", ReceiptSummary.formatCurrency(cents: summary.totalSkipTaxCents), valueColor: summary.totalSkipTaxCents > 0 ? UnstuffTheme.coral : nil)

                            dashedRule

                            HStack {
                                Text("NET BALANCE")
                                    .font(.system(.subheadline, design: .monospaced, weight: .black))
                                Spacer()
                                Text(ReceiptSummary.formatCurrency(cents: summary.netFinancialDeltaCents))
                                    .font(.system(.title3, design: .monospaced, weight: .black))
                                    .foregroundStyle(summary.netFinancialDeltaCents >= 0 ? UnstuffTheme.sage : UnstuffTheme.coral)
                            }
                        }
                        .padding(22)
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(UnstuffTheme.receiptPaper(for: colorScheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(UnstuffTheme.cardBorder(for: colorScheme), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                        )

                        // Share to TikTok / IG Story (Pro feature)
                        if store.isPro, let img = renderedShareImage {
                            ShareLink(
                                item: Image(uiImage: img),
                                preview: SharePreview("My Unstuff Clutter Receipt", image: Image(uiImage: img))
                            ) {
                                Label("Share 9:16 Receipt to Story / TikTok", systemImage: "square.and.arrow.up")
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .foregroundStyle(.white)
                            }
                            .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                        } else if !store.isPro {
                            Button {
                                HapticsAndAudio.shared.playTap()
                                showPaywall = true
                            } label: {
                                Label("Unlock 9:16 Story Receipt Export (Pro)", systemImage: "sparkles")
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .foregroundStyle(.white)
                            }
                            .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                        }

                        // Skip Tax Audit Log (if any skips paid)
                        if !skips.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("CLUTTER TAX LOG")
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                ForEach(skips) { skip in
                                    SolidContentCard(cornerRadius: 16, padding: 14) {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text("Day \(skip.dayNumber) · \(skip.reason)")
                                                    .font(.system(.subheadline, design: .monospaced, weight: .bold))
                                                Text(skip.createdAt, style: .date)
                                                    .font(.caption)
                                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                            }
                                            Spacer()
                                            Text("-\(ReceiptSummary.formatCurrency(cents: skip.amountCents))")
                                                .font(.system(.subheadline, design: .monospaced, weight: .bold))
                                                .foregroundStyle(UnstuffTheme.coral)
                                        }
                                    }
                                }
                            }
                        }

                        // Recent dissolved archive (tap any entry to view photo, edit caption, or delete)
                        if !items.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("RECENTLY UNSTUFFED")
                                        .font(.caption.weight(.heavy))
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                    Spacer()
                                    Text("Tap to edit")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                }

                                ForEach(items.prefix(30)) { item in
                                    Button {
                                        HapticsAndAudio.shared.playTap()
                                        inspectedItem = item
                                    } label: {
                                        SolidContentCard(cornerRadius: 16, padding: 12) {
                                            HStack(spacing: 12) {
                                                if let data = item.thumbnailData, let thumb = UIImage(data: data) {
                                                    Image(uiImage: thumb)
                                                        .resizable()
                                                        .scaledToFill()
                                                        .frame(width: 44, height: 44)
                                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                                } else {
                                                    ZStack {
                                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                            .fill(UnstuffTheme.coral.opacity(0.12))
                                                            .frame(width: 44, height: 44)
                                                        Image(systemName: item.category.symbolName)
                                                            .foregroundStyle(UnstuffTheme.coral)
                                                    }
                                                }
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(item.caption.isEmpty ? "\(item.category.displayName) ×\(item.quantity)" : item.caption)
                                                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                                        .lineLimit(1)
                                                    Text("Day \(item.dayNumber) · \(item.category.displayName) ×\(item.quantity) · \(item.fate.displayName)")
                                                        .font(.caption)
                                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                                        .lineLimit(1)
                                                }
                                                Spacer()
                                                Image(systemName: "chevron.right")
                                                    .font(.caption2.weight(.bold))
                                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme).opacity(0.6))
                                            }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Clutter Receipt")
            .onAppear {
                renderShareCard()
            }
            .onChange(of: items.count) { _, _ in
                renderShareCard()
            }
            .onChange(of: skips.count) { _, _ in
                renderShareCard()
            }
            .sheet(item: $inspectedItem) { item in
                LoggedItemEditSheet(
                    item: item,
                    onSave: { newCaption in
                        item.caption = newCaption.trimmingCharacters(in: .whitespacesAndNewlines)
                        try? modelContext.save()
                        renderShareCard()
                        onStateMutated()
                    },
                    onDelete: {
                        modelContext.delete(item)
                        try? modelContext.save()
                        renderShareCard()
                        onStateMutated()
                    }
                )
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var dashedRule: some View {
        Rectangle()
            .fill(Color.clear)
            .frame(height: 1)
            .overlay(
                Rectangle()
                    .stroke(UnstuffTheme.cardBorder(for: colorScheme), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            )
    }

    private func receiptRow(_ left: String, _ right: String, valueColor: Color? = nil) -> some View {
        HStack {
            Text(left)
                .font(.system(.footnote, design: .monospaced))
            Spacer()
            Text(right)
                .font(.system(.footnote, design: .monospaced, weight: .bold))
                .foregroundStyle(valueColor ?? UnstuffTheme.ink(for: colorScheme))
        }
    }

    private func renderShareCard() {
        let card = ReceiptShareCard(
            dayNumber: dayNumber,
            streakCount: streakCount,
            shell: currentShell,
            mood: skips.contains(where: { $0.dayKey == ChallengeRules.dayKey(for: Date()) }) ? .guilty : .zen,
            summary: summary
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3.0
        renderedShareImage = renderer.uiImage
    }
}

private struct LoggedItemEditSheet: View {
    let item: DeclutteredItem
    let onSave: (String) -> Void
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var captionText: String = ""
    @State private var showDeleteConfirm = false
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if let data = item.thumbnailData, let img = UIImage(data: data) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity)
                                .frame(height: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }

                        SolidContentCard(cornerRadius: 20, padding: 16) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("WHAT YOU CLEARED")
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                TextField("Describe what you cleared", text: $captionText)
                                    .font(.system(.body, design: .rounded, weight: .semibold))
                                    .focused($isFocused)
                                    .submitLabel(.done)
                                    .onSubmit { isFocused = false }
                                    .padding(12)
                                    .background(UnstuffTheme.canvas(for: colorScheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                                HStack(spacing: 8) {
                                    Label("Day \(item.dayNumber)", systemImage: "calendar")
                                    Text("·")
                                    Label(item.category.displayName, systemImage: item.category.symbolName)
                                    Text("·")
                                    Text("×\(item.quantity) \(item.fate.displayName)")
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                            }
                        }

                        Button {
                            HapticsAndAudio.shared.playTap()
                            onSave(captionText)
                            dismiss()
                        } label: {
                            Text("Save Changes")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .foregroundStyle(.white)
                        }
                        .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                        Button(role: .destructive) {
                            HapticsAndAudio.shared.playTap()
                            showDeleteConfirm = true
                        } label: {
                            Label("Delete Entry", systemImage: "trash")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.red)
                                .padding(.vertical, 8)
                        }
                    }
                    .padding(20)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("Logged Win")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                captionText = item.caption
            }
            .alert("Delete this logged win?", isPresented: $showDeleteConfirm) {
                Button("Delete", role: .destructive) {
                    onDelete()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the entry from your Clutter Receipt and recalculates today's progress.")
            }
        }
    }
}
