import SwiftUI
import UnstuffCore

/// Joyful Duolingo-style celebration modal shown when the user completes today's declutter goal
/// or unlocks a brand-new Kip shell evolution!
struct DayCelebrationSheet: View {
    let dayNumber: Int
    let streakCount: Int
    let totalItemsCleared: Int
    let currentShell: KipShellStage
    let upgradedShell: KipShellStage?
    let nextShell: KipShellStage?
    let daysUntilNextShell: Int?
    var challengeMode: ChallengeMode = .microZones
    var bankedSurplus: Int = 0
    var isPro: Bool = true
    var justUnlockedApps: Bool = false
    var onRequestPro: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var celebrationStart = Date()
    @State private var pulse = 1

    private var headline: (title: String, subtitle: String) {
        MissionLibrary.celebrationHeadline(
            dayNumber: dayNumber,
            streakCount: streakCount,
            upgradedShell: upgradedShell
        )
    }

    private var shouldShowProBridge: Bool {
        !isPro && (streakCount == 1 || streakCount == 3 || streakCount >= 5 || upgradedShell != nil)
    }

    private var stoppingCueIcon: String {
        switch challengeMode {
        case .microZones: "checkmark.seal.fill"
        case .dailyFive: "hand.raised.fill"
        case .classic30: "bolt.fill"
        }
    }

    private var stoppingCueText: String {
        if challengeMode == .classic30 && bankedSurplus > 0 {
            return "\(bankedSurplus) bonus \(bankedSurplus == 1 ? "item" : "items") banked for tougher sprint days ahead!"
        }
        return challengeMode.stoppingCue
    }

    var body: some View {
        ZStack {
            UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

            if !reduceMotion {
                ConfettiBurstOverlay(startTime: celebrationStart)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: 16) {
                Spacer(minLength: 4)

                KipMascotView(
                    shell: upgradedShell ?? currentShell,
                    mood: .celebrating,
                    size: 184,
                    celebrationPulse: pulse,
                    onTap: {
                        HapticsAndAudio.shared.playKipBoop()
                        pulse += 1
                    }
                )

                VStack(spacing: 8) {
                    if justUnlockedApps {
                        Label("Apps Unlocked — You Earned Your Screen Time!", systemImage: "lock.open.fill")
                            .font(.system(.caption, design: .rounded, weight: .heavy))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(UnstuffTheme.sage.opacity(0.16), in: Capsule())
                            .foregroundStyle(UnstuffTheme.sage)
                    }

                    Text(headline.title)
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        .multilineTextAlignment(.center)

                    Text(headline.subtitle)
                        .font(.body)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                }

                // Tangible Momentum Summary Card
                SolidContentCard(cornerRadius: 22, padding: 16) {
                    HStack(spacing: 0) {
                        statColumn(value: "\(streakCount)d", label: "Streak", tint: UnstuffTheme.coral)
                        Divider().frame(height: 36)
                        statColumn(value: "\(totalItemsCleared)", label: "Cleared", tint: UnstuffTheme.sage)
                        if let next = nextShell, let daysLeft = daysUntilNextShell {
                            Divider().frame(height: 36)
                            statColumn(value: "\(daysLeft)d", label: "To \(shortName(next))", tint: UnstuffTheme.gold)
                        }
                    }
                }

                Text(MissionLibrary.bagEquivalentText(forItems: totalItemsCleared))
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(UnstuffTheme.sage)

                // Explicit Behavioral Stopping Cue (prevents Day-1 burnout & reinforces habit loop)
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: stoppingCueIcon)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(challengeMode == .classic30 ? UnstuffTheme.coral : UnstuffTheme.sage)
                        .padding(.top, 2)
                    Text(stoppingCueText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(UnstuffTheme.cardSurface(for: colorScheme))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 1)
                        )
                )

                if shouldShowProBridge, let onRequestPro {
                    Button {
                        HapticsAndAudio.shared.playTap()
                        dismiss()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(280))
                            onRequestPro()
                        }
                    } label: {
                        SolidContentCard(cornerRadius: 18, padding: 13) {
                            HStack(spacing: 12) {
                                Image(systemName: "lock.shield.fill")
                                    .font(.title3)
                                    .foregroundStyle(UnstuffTheme.coral)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Keep this momentum tomorrow")
                                        .font(.system(.footnote, design: .rounded, weight: .bold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                    Text("Lock distracting apps & unlock Liquid Glass — 7 days free")
                                        .font(.caption2)
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(UnstuffTheme.coral)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 6)

                Button {
                    HapticsAndAudio.shared.playTap()
                    dismiss()
                } label: {
                    Text("Keep Going!")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            celebrationStart = Date()
            HapticsAndAudio.shared.playMilestoneFanfare(shellUpgraded: upgradedShell != nil)
        }
    }

    private func statColumn(value: String, label: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(.title2, design: .rounded, weight: .heavy))
                .foregroundStyle(tint)
            Text(label)
                .font(.caption2.weight(.bold))
                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
        }
        .frame(maxWidth: .infinity)
    }

    private func shortName(_ shell: KipShellStage) -> String {
        switch shell {
        case .movingBox: "Box"
        case .shoebox: "Shoebox"
        case .wovenBasket: "Basket"
        case .terracottaBowl: "Ceramic"
        case .liquidGlass: "Glass"
        }
    }
}

private struct ConfettiBurstOverlay: View {
    let startTime: Date

    private struct Piece {
        let x: Double
        let speedY: Double
        let drift: Double
        let size: CGFloat
        let color: Color
        let spin: Double
    }

    private let pieces: [Piece] = {
        let colors: [Color] = [UnstuffTheme.coral, UnstuffTheme.gold, UnstuffTheme.sage, .cyan, .pink]
        return (0..<42).map { i in
            Piece(
                x: Double.random(in: 0.05...0.95),
                speedY: Double.random(in: 140...310),
                drift: Double.random(in: -45...45),
                size: CGFloat.random(in: 6...12),
                color: colors[i % colors.count],
                spin: Double.random(in: 2...8)
            )
        }
    }()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(startTime))
            let fade = max(0, 1.0 - max(0, (elapsed - 1.6) / 1.4))

            Canvas { ctx, size in
                guard fade > 0.01 else { return }
                for p in pieces {
                    let x = p.x * size.width + sin(elapsed * 2.5 + p.spin) * p.drift
                    let y = -20 + elapsed * p.speedY
                    guard y < size.height + 30 else { continue }
                    let rect = CGRect(x: x - p.size / 2, y: y - p.size / 2, width: p.size, height: p.size * 0.65)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(p.color.opacity(fade * 0.9)))
                }
            }
        }
    }
}
