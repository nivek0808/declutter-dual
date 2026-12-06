import SwiftUI
import UnstuffCore

/// Crisp 9:16 TikTok / Instagram Story share card rendered via SwiftUI ImageRenderer.
struct ReceiptShareCard: View {
    let dayNumber: Int
    let streakCount: Int
    let shell: KipShellStage
    let mood: KipMood
    let summary: ReceiptSummary

    private var staticKipAssetName: String {
        switch mood {
        case .celebrating: return "kip_celebrate"
        case .guilty: return "kip_guilty_melt"
        case .suspicious: return shell == .movingBox ? "kip_box_sideeye" : shellAssetName
        case .eager, .zen: return shellAssetName
        }
    }

    private var shellAssetName: String {
        switch shell {
        case .movingBox: "kip_box_eager"
        case .shoebox: "kip_shell_shoebox"
        case .wovenBasket: "kip_shell_basket"
        case .terracottaBowl: "kip_shell_ceramic"
        case .liquidGlass: "kip_shell_glass"
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.985, green: 0.960, blue: 0.925),
                    Color(red: 0.992, green: 0.910, blue: 0.875)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 18) {
                HStack {
                    Text("UNSTUFF")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(UnstuffTheme.coral)
                    Spacer()
                    Text("DAY \(dayNumber)")
                        .font(.system(size: 15, weight: .heavy, design: .monospaced))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.85), in: Capsule())
                        .foregroundStyle(Color(red: 0.14, green: 0.11, blue: 0.10))
                }

                Image(staticKipAssetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 170, height: 170)

                // Thermal receipt block
                VStack(spacing: 10) {
                    Text("CLUTTER RECEIPT")
                        .font(.system(size: 14, weight: .heavy, design: .monospaced))
                        .tracking(2)
                    Text("--------------------------------")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)

                    receiptLine("ITEMS UNSTUFFED", "\(summary.totalItemsDissolved)")
                    receiptLine("ACTIVE STREAK", "\(streakCount) DAYS")
                    receiptLine("SHELL STAGE", shell.title.uppercased())
                    receiptLine("LOOT EARNED", ReceiptSummary.formatCurrency(cents: summary.totalLootCents))
                    receiptLine("CLUTTER TAX PAID", ReceiptSummary.formatCurrency(cents: summary.totalSkipTaxCents))

                    Text("--------------------------------")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)

                    HStack {
                        Text("NET SCORE")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                        Spacer()
                        Text(ReceiptSummary.formatCurrency(cents: summary.netFinancialDeltaCents))
                            .font(.system(size: 15, weight: .black, design: .monospaced))
                            .foregroundStyle(summary.netFinancialDeltaCents >= 0 ? UnstuffTheme.sage : UnstuffTheme.coral)
                    }
                }
                .padding(20)
                .foregroundStyle(Color(red: 0.14, green: 0.12, blue: 0.11))
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(red: 0.996, green: 0.992, blue: 0.976))
                )
                .shadow(color: .black.opacity(0.08), radius: 14, y: 6)

                Text("Unstuff · 2 Minutes a Day · unstuff.app")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(red: 0.40, green: 0.35, blue: 0.32))
            }
            .padding(28)
        }
        .frame(width: 360, height: 640)
    }

    private func receiptLine(_ left: String, _ right: String) -> some View {
        HStack {
            Text(left)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
            Spacer()
            Text(right)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .lineLimit(1)
        }
    }
}
