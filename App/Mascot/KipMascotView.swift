import SwiftUI
import UnstuffCore

/// Duolingo-style illustrated Kip the Box Hermit Crab driven by a 120Hz ProMotion SwiftUI animation rig:
/// - 8 cohesive alpha-matted illustrated sprites (all 5 shell evolutions + eager/side-eye/celebrating/guilty moods)
/// - Elastic bottom-anchored squash-and-stretch breathing & dynamic floor shadow
/// - Interactive swipe-drag anticipation lean & 3D tilt
/// - 4 randomized tap-to-play Duolingo skits (Confetti Leap, Box Peek-a-Boo, Sassy Side-Eye, 3D Spin-Hop)
/// - Mood-reactive ambient particle layers (coral paper confetti, animated teardrops, Liquid Glass prism glints)
struct KipMascotView: View {
    let shell: KipShellStage
    let mood: KipMood
    var size: CGFloat = 204
    var lookOffset: CGSize = .zero
    var celebrationPulse: Int = 0
    var interactive: Bool = true
    var onTap: (() -> Void)? = nil

    private enum TapSkit: Int, CaseIterable {
        case confettiLeap
        case boxPeekABoo
        case sassySideEye
        case sparkleSpinHop
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scaleX: CGFloat = 1.0
    @State private var scaleY: CGFloat = 1.0
    @State private var jumpOffset: CGFloat = 0
    @State private var tiltDegrees: Double = 0
    @State private var spinYDegrees: Double = 0
    @State private var overrideAsset: String?
    @State private var confettiBurstStart: Date?
    @State private var burstSerial: Int = 0
    @State private var tapCycle: Int = 0

    private var activeAssetName: String {
        if let overrideAsset {
            return overrideAsset
        }
        switch mood {
        case .celebrating:
            return "kip_celebrate"
        case .guilty:
            return "kip_guilty_melt"
        case .suspicious:
            return shell == .movingBox ? "kip_box_sideeye" : shellAssetName(for: shell)
        case .eager, .zen:
            return shellAssetName(for: shell)
        }
    }

    private func shellAssetName(for shell: KipShellStage) -> String {
        switch shell {
        case .movingBox: "kip_box_eager"
        case .shoebox: "kip_shell_shoebox"
        case .wovenBasket: "kip_shell_basket"
        case .terracottaBowl: "kip_shell_ceramic"
        case .liquidGlass: "kip_shell_glass"
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 0.5 : (1.0 / 120.0), paused: false)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate

            // 1. Organic elastic breathing (bottom-anchored so box stays grounded!)
            let breathWave = reduceMotion ? 0.0 : sin(t * 2.55)
            let breathSX = 1.0 + breathWave * 0.022
            let breathSY = 1.0 - breathWave * 0.025

            // 2. Mood-driven subtle idle body acting
            let idleBob: CGFloat = {
                guard !reduceMotion else { return 0 }
                switch mood {
                case .celebrating: return CGFloat(sin(t * 7.2) * -6.5)
                case .zen: return CGFloat(sin(t * 1.9) * -3.5)
                case .suspicious: return 0
                case .guilty: return 0
                case .eager: return CGFloat(sin(t * 3.1) * -2.0)
                }
            }()

            let idleTilt: Double = {
                guard !reduceMotion else { return 0 }
                switch mood {
                case .eager: return sin(t * 1.7) * 2.0
                case .suspicious: return sin(t * 3.6) > 0.72 ? -3.2 : 0.8
                case .celebrating: return sin(t * 6.5) * 4.2
                case .zen: return sin(t * 1.2) * 1.6
                case .guilty: return 0
                }
            }()

            let guiltyShiverX: CGFloat = (!reduceMotion && mood == .guilty)
                ? CGFloat(sin(t * 26.0)) * 1.1
                : 0

            // 3. Interactive anticipation lean when user drags a card upward!
            let dragPull = min(1.0, max(0.0, Double(-lookOffset.height) / 130.0))
            let dragStretchY = 1.0 + dragPull * 0.08
            let dragSquashX = 1.0 - dragPull * 0.05
            let dragTilt = Double(max(-1, min(1, lookOffset.width / 120.0))) * 7.5
            let dragLift = CGFloat(dragPull * -10.0)

            let totalJumpY = jumpOffset + idleBob + dragLift
            let shadowScale = max(0.55, 1.0 - (-totalJumpY / 115.0))

            ZStack {
                // Liquid Glass / Celebration ambient prism halo
                if shell == .liquidGlass || mood == .celebrating || overrideAsset == "kip_celebrate" {
                    Circle()
                        .fill(
                            AngularGradient(
                                colors: [
                                    UnstuffTheme.coral.opacity(0.20),
                                    Color.cyan.opacity(0.22),
                                    Color.purple.opacity(0.16),
                                    UnstuffTheme.gold.opacity(0.20),
                                    UnstuffTheme.coral.opacity(0.20)
                                ],
                                center: .center,
                                angle: .degrees(reduceMotion ? 0 : t * 28.0)
                            )
                        )
                        .blur(radius: size * 0.11)
                        .frame(width: size * 0.88, height: size * 0.88)
                        .allowsHitTesting(false)
                }

                // Dynamic grounded floor shadow
                Ellipse()
                    .fill(Color.black.opacity(0.12))
                    .frame(width: size * 0.66, height: size * 0.10)
                    .offset(y: size * 0.43)
                    .scaleEffect(shadowScale)
                    .allowsHitTesting(false)

                // Back-layer celebratory confetti & Liquid Glass star glints
                if !reduceMotion {
                    KipAmbientFXLayer(
                        time: t,
                        mood: overrideAsset == "kip_celebrate" ? .celebrating : mood,
                        shell: shell,
                        burstStart: confettiBurstStart,
                        size: size
                    )
                }

                // Studio-illustrated Duolingo Kip sprite!
                Image(activeAssetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .scaleEffect(
                        x: scaleX * breathSX * dragSquashX,
                        y: scaleY * breathSY * dragStretchY,
                        anchor: .bottom
                    )
                    .rotationEffect(.degrees(tiltDegrees + idleTilt + dragTilt), anchor: .bottom)
                    .rotation3DEffect(.degrees(spinYDegrees), axis: (x: 0, y: 1, z: 0))
                    .offset(x: guiltyShiverX, y: totalJumpY)
                    .animation(.spring(response: 0.28, dampingFraction: 0.72), value: activeAssetName)
            }
            .frame(width: size, height: size)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard interactive else { return }
            let skit = TapSkit.allCases[tapCycle % TapSkit.allCases.count]
            tapCycle += 1
            performSkit(skit)
            onTap?()
        }
        .onChange(of: celebrationPulse) { _, _ in
            performSkit(.confettiLeap, big: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kip the Box Hermit Crab in \(shell.title), feeling \(mood.rawValue). Tap to play.")
    }

    // MARK: - 4 Randomized Duolingo-Grade Interactive Skits

    private func performSkit(_ skit: TapSkit, big: Bool = false) {
        burstSerial += 1
        let mySerial = burstSerial
        confettiBurstStart = Date()

        if reduceMotion { return }

        switch skit {
        case .confettiLeap:
            // Anticipation squash -> mid-air pose swap to kip_celebrate -> soft landing squash!
            withAnimation(.easeIn(duration: 0.08)) {
                scaleX = 1.12
                scaleY = 0.86
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(80))
                overrideAsset = "kip_celebrate"
                withAnimation(.interpolatingSpring(stiffness: 340, damping: 14)) {
                    scaleX = 0.92
                    scaleY = 1.12
                    jumpOffset = big ? -32 : -22
                    tiltDegrees = big ? -6 : 5
                }
                try? await Task.sleep(for: .milliseconds(340))
                withAnimation(.interpolatingSpring(stiffness: 300, damping: 16)) {
                    jumpOffset = 0
                    tiltDegrees = 0
                    scaleX = 1.08
                    scaleY = 0.92
                }
                try? await Task.sleep(for: .milliseconds(150))
                if burstSerial == mySerial {
                    overrideAsset = nil
                }
                withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                    scaleX = 1.0
                    scaleY = 1.0
                }
            }

        case .boxPeekABoo:
            // Duck deep down into the shell, pause, then pop back up with comic overshoot!
            withAnimation(.spring(response: 0.18, dampingFraction: 0.75)) {
                scaleY = 0.72
                scaleX = 1.18
                jumpOffset = 8
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(190))
                withAnimation(.interpolatingSpring(stiffness: 380, damping: 12)) {
                    scaleY = 1.14
                    scaleX = 0.90
                    jumpOffset = -12
                }
                try? await Task.sleep(for: .milliseconds(190))
                withAnimation(.spring(response: 0.30, dampingFraction: 0.75)) {
                    scaleX = 1.0
                    scaleY = 1.0
                    jumpOffset = 0
                }
            }

        case .sassySideEye:
            // Flash dramatic Duolingo side-eye with rapid sassy head-tilt wiggle!
            if shell == .movingBox {
                overrideAsset = "kip_box_sideeye"
            }
            withAnimation(.spring(response: 0.14, dampingFraction: 0.55)) {
                tiltDegrees = -10
                jumpOffset = -5
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(130))
                withAnimation(.spring(response: 0.14, dampingFraction: 0.55)) {
                    tiltDegrees = 10
                }
                try? await Task.sleep(for: .milliseconds(140))
                withAnimation(.spring(response: 0.25, dampingFraction: 0.72)) {
                    tiltDegrees = 0
                    jumpOffset = 0
                }
                try? await Task.sleep(for: .milliseconds(450))
                if burstSerial == mySerial {
                    overrideAsset = nil
                }
            }

        case .sparkleSpinHop:
            // Playful 360-degree 3D mid-air spin hop!
            withAnimation(.interpolatingSpring(stiffness: 280, damping: 15)) {
                jumpOffset = -20
                spinYDegrees += 360
                scaleX = 1.04
                scaleY = 1.06
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(260))
                withAnimation(.interpolatingSpring(stiffness: 260, damping: 15)) {
                    jumpOffset = 0
                    scaleX = 1.0
                    scaleY = 1.0
                }
            }
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(950))
            if burstSerial == mySerial {
                confettiBurstStart = nil
            }
        }
    }
}

// MARK: - Mood-Reactive Confetti, Teardrop & Liquid Glass Starlight FX Layer

private struct KipAmbientFXLayer: View {
    let time: TimeInterval
    let mood: KipMood
    let shell: KipShellStage
    let burstStart: Date?
    let size: CGFloat

    var body: some View {
        Canvas { ctx, canvasSize in
            let cx = canvasSize.width * 0.5
            let cy = canvasSize.height * 0.26

            // 1. Duolingo-style coral paper confetti ribbons on celebration or tap burst
            if mood == .celebrating || burstStart != nil {
                let count = mood == .celebrating ? 14 : 10
                for i in 0..<count {
                    let phase: Double
                    if let start = burstStart, mood != .celebrating {
                        phase = min(1.0, max(0.0, Date(timeIntervalSinceReferenceDate: time).timeIntervalSince(start) / 0.90))
                    } else {
                        phase = (time * 1.15 + Double(i) * 0.17).truncatingRemainder(dividingBy: 1.0)
                    }
                    guard phase > 0, phase < 1 else { continue }

                    let angle = -Double.pi / 2 + (Double(i) / Double(count - 1) - 0.5) * 2.1
                    let dist = CGFloat(phase) * size * 0.46
                    let x = cx + cos(angle) * dist * 1.05 + CGFloat(sin(time * 4 + Double(i))) * 6
                    let y = cy + sin(angle) * dist * 0.85 - CGFloat(phase) * 14
                    let alpha = 1.0 - pow(phase, 1.8)

                    var ribbonCtx = ctx
                    ribbonCtx.translateBy(x: x, y: y)
                    ribbonCtx.rotate(by: .degrees(phase * 180 + Double(i) * 37))
                    let rw = size * 0.042
                    let rh = size * 0.022
                    let color: Color = (i % 3 == 0) ? UnstuffTheme.coral : ((i % 3 == 1) ? UnstuffTheme.gold : UnstuffTheme.sage)
                    ribbonCtx.fill(
                        Path(roundedRect: CGRect(x: -rw / 2, y: -rh / 2, width: rw, height: rh), cornerRadius: 2),
                        with: .color(color.opacity(alpha))
                    )
                }
            }

            // 2. Animated glossy blue teardrop fall when Kip is melting in guilty mode
            if mood == .guilty {
                for side in [-1.0, 1.0] {
                    let p = (time * 0.85 + (side > 0 ? 0.45 : 0.0)).truncatingRemainder(dividingBy: 1.0)
                    let x = cx + CGFloat(side) * size * 0.16
                    let y = canvasSize.height * 0.50 + CGFloat(p) * size * 0.24
                    let r = size * 0.020 * (1.0 - CGFloat(p) * 0.35)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: x - r, y: y - r * 1.25, width: r * 2, height: r * 2.5)),
                        with: .color(Color(red: 0.36, green: 0.78, blue: 0.98).opacity(1.0 - p))
                    )
                }
            }

            // 3. Twinkling 4-point star glints orbiting the Day 30 Liquid Glass Shell
            if shell == .liquidGlass && mood != .guilty && mood != .celebrating {
                let positions: [(CGFloat, CGFloat, Double)] = [
                    (0.84, 0.26, 0.0),
                    (0.18, 0.32, 1.8),
                    (0.78, 0.70, 3.2)
                ]
                for (nx, ny, offset) in positions {
                    let pulse = 0.45 + 0.55 * sin(time * 2.8 + offset)
                    let r = size * 0.045 * CGFloat(pulse)
                    let center = CGPoint(x: canvasSize.width * nx, y: canvasSize.height * ny)
                    var star = Path()
                    star.move(to: CGPoint(x: center.x, y: center.y - r))
                    star.addQuadCurve(to: CGPoint(x: center.x + r, y: center.y), control: center)
                    star.addQuadCurve(to: CGPoint(x: center.x, y: center.y + r), control: center)
                    star.addQuadCurve(to: CGPoint(x: center.x - r, y: center.y), control: center)
                    star.addQuadCurve(to: CGPoint(x: center.x, y: center.y - r), control: center)
                    ctx.fill(star, with: .color(.white.opacity(0.92 * pulse)))
                }
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }
}

/// Spring-bouncing comic speech bubble anchored cleanly to Kip.
struct KipSpeechBubble: View {
    let text: String
    var pointerOnTop: Bool = true
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            if pointerOnTop {
                BubblePointerTriangle()
                    .fill(UnstuffTheme.canvas(for: colorScheme))
                    .frame(width: 16, height: 8)
            }
            Text(text)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(UnstuffTheme.canvas(for: colorScheme))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 1)
                )
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.72), value: text)
    }
}

private struct BubblePointerTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
