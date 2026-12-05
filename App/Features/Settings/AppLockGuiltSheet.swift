import SwiftUI
import UnstuffCore

/// Duolingo-style playful guilt-trip sheet whenever a user tries to turn off App Lock
/// or unlock shielded apps without finishing today's 2-minute spot.
/// Always honors the user's choice immediately if they confirm (zero trapping).
struct AppLockGuiltSheet: View {
    let shell: KipShellStage
    let lockedCount: Int
    let isSwitchingToTax: Bool
    let onKeepOn: () -> Void
    let onConfirmDisable: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var appeared = false

    private var headline: String {
        isSwitchingToTax
            ? "Trading App Lock for the Clutter Tax?"
            : "Leaving me in the moving box?"
    }

    private var kipSpeech: String {
        if lockedCount > 0 {
            return "Wait... \(lockedCount) distracting \(lockedCount == 1 ? "app is" : "apps are") locked for a reason! TikTok can wait 2 minutes. Don't let the clutter win!"
        }
        return "I thought we were a team... Turning off App Lock makes it way easier to doomscroll instead of clearing one tiny spot."
    }

    var body: some View {
        ZStack {
            UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

            VStack(spacing: 20) {
                Capsule()
                    .fill(UnstuffTheme.cardBorder(for: colorScheme))
                    .frame(width: 42, height: 5)
                    .padding(.top, 10)

                Spacer(minLength: 4)

                KipMascotView(
                    shell: shell,
                    mood: .guilty,
                    size: 190,
                    interactive: false
                )
                .scaleEffect(appeared ? 1.0 : 0.85)
                .opacity(appeared ? 1.0 : 0.0)

                KipSpeechBubble(text: kipSpeech)

                VStack(spacing: 8) {
                    Text(headline)
                        .font(.system(.title2, design: .rounded, weight: .heavy))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        .multilineTextAlignment(.center)

                    Text("2 minutes of tidying now beats 40 minutes of guilt-scrolling later.")
                        .font(.subheadline)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }

                VStack(spacing: 12) {
                    Button {
                        HapticsAndAudio.shared.playKipBoop()
                        onKeepOn()
                        dismiss()
                    } label: {
                        Text("Keep App Lock On (Good Choice)")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .foregroundStyle(.white)
                    }
                    .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                    Button {
                        HapticsAndAudio.shared.playGuiltySigh()
                        onConfirmDisable()
                        dismiss()
                    } label: {
                        Text(isSwitchingToTax
                             ? "Unlock apps & switch to Clutter Tax anyway"
                             : "Yes, unlock my apps & break Kip's heart")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                            .padding(.vertical, 8)
                    }
                }
                .padding(.top, 4)

                Spacer(minLength: 8)
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            HapticsAndAudio.shared.playGuiltySigh()
            withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                appeared = true
            }
        }
    }
}
