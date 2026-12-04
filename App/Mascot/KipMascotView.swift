import SwiftUI
import UnstuffCore

/// Kip 2.0 — Rich, expressive 120Hz ProMotion procedural character rig.
/// Features articulated opening/snapping pincers, 6 scuttling legs, rosy cheeks, expressive eyebrows,
/// curious idle glances, 4 randomized tap-to-play animations, and 5 detailed shells culminating in Liquid Glass.
struct KipMascotView: View {
    let shell: KipShellStage
    let mood: KipMood
    var size: CGFloat = 196
    var lookOffset: CGSize = .zero
    var celebrationPulse: Int = 0
    var interactive: Bool = true
    var onTap: (() -> Void)? = nil

    private enum TapAnimationStyle: Int, CaseIterable {
        case hopSnap
        case peekABoo
        case scuttleDance
        case sparkleTwirl
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scaleX: CGFloat = 1.0
    @State private var scaleY: CGFloat = 1.0
    @State private var jumpOffset: CGFloat = 0
    @State private var wiggleAngle: Double = 0
    @State private var pincerOpen: Double = 0.25
    @State private var peekDuck: CGFloat = 0
    @State private var burstCount: Int = 0
    @State private var burstTime: Date?
    @State private var tapCycle: Int = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 0.5 : (1.0 / 120.0), paused: false)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let breath = reduceMotion ? 0.0 : sin(t * 2.5) * 3.2
            let blinkCycle = t.truncatingRemainder(dividingBy: 4.1)
            let isBlinking = !reduceMotion && (blinkCycle > 3.95 || (blinkCycle > 3.74 && blinkCycle < 3.82)) && mood != .guilty
            let idleGlanceX: CGFloat = (!reduceMotion && lookOffset == .zero && mood != .suspicious)
                ? CGFloat(sin(t * 0.65) * 28.0)
                : 0
            let effectiveLook = CGSize(width: lookOffset.width + idleGlanceX, height: lookOffset.height)
            let scuttlePhase = reduceMotion ? 0 : (mood == .celebrating ? t * 14.0 : t * 4.2)
            let shimmerPhase = t * 0.95
            let flapBounce = reduceMotion ? 0.0 : Double(jumpOffset) * -0.45

            ZStack {
                // Soft warm ambient glow behind Kip when zen or Liquid Glass
                if shell == .liquidGlass || mood == .celebrating {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    (shell == .liquidGlass ? Color.cyan : UnstuffTheme.coral).opacity(0.22),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: size * 0.06,
                                endRadius: size * 0.48
                            )
                        )
                        .frame(width: size * 0.95, height: size * 0.95)
                }

                // Ground shadow responsive to jumps
                Ellipse()
                    .fill(Color.black.opacity(0.11))
                    .frame(width: size * 0.68, height: size * 0.11)
                    .offset(y: size * 0.40)
                    .scaleEffect(max(0.60, 1.0 - (-jumpOffset / 110.0)))

                // Floating celebratory sparkles & tiny hearts
                if (mood == .celebrating || burstTime != nil) && !reduceMotion {
                    KipSparkleHeartsLayer(time: t, burstStart: burstTime, size: size, celebrating: mood == .celebrating)
                }

                Canvas { ctx, canvasSize in
                    let w = canvasSize.width
                    let h = canvasSize.height
                    let cx = w * 0.5
                    let cy = h * 0.55

                    if mood == .guilty {
                        drawGuiltyDarkBox(
                            in: &ctx,
                            cx: cx,
                            cy: cy,
                            s: size,
                            breath: breath,
                            t: t,
                            reduceMotion: reduceMotion
                        )
                    } else {
                        drawShellBack(
                            in: &ctx,
                            shell: shell,
                            cx: cx,
                            cy: cy + breath * 0.55,
                            s: size,
                            shimmer: shimmerPhase,
                            flapBounce: flapBounce
                        )

                        drawKipCrab(
                            in: &ctx,
                            cx: cx,
                            cy: cy + breath + peekDuck,
                            s: size,
                            mood: mood,
                            isBlinking: isBlinking,
                            look: effectiveLook,
                            pincerOpen: pincerOpen,
                            scuttlePhase: scuttlePhase
                        )

                        drawShellFront(
                            in: &ctx,
                            shell: shell,
                            cx: cx,
                            cy: cy + breath * 0.55,
                            s: size,
                            shimmer: shimmerPhase,
                            flapBounce: flapBounce
                        )
                    }
                }
                .frame(width: size, height: size)
                .scaleEffect(x: scaleX, y: scaleY)
                .rotationEffect(.degrees(wiggleAngle))
                .offset(y: jumpOffset)
            }
            .frame(width: size, height: size)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard interactive else { return }
            let style = TapAnimationStyle.allCases[tapCycle % TapAnimationStyle.allCases.count]
            tapCycle += 1
            performPlayReaction(style)
            onTap?()
        }
        .onChange(of: celebrationPulse) { _, _ in
            performPlayReaction(.hopSnap, big: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kip the Box Hermit Crab in \(shell.title), feeling \(mood.rawValue). Tap to play.")
    }

    // MARK: - 4 Playful Interactive Animations

    private func performPlayReaction(_ style: TapAnimationStyle, big: Bool = false) {
        burstTime = Date()
        burstCount += 1

        if reduceMotion { return }

        switch style {
        case .hopSnap:
            withAnimation(.interpolatingSpring(stiffness: 360, damping: 14)) {
                scaleX = big ? 0.87 : 0.91
                scaleY = big ? 1.15 : 1.10
                jumpOffset = big ? -26 : -15
                pincerOpen = 1.0
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(150))
                withAnimation(.interpolatingSpring(stiffness: 420, damping: 12)) {
                    pincerOpen = 0.05 // crisp snip-snap shut!
                    scaleX = 1.06
                    scaleY = 0.94
                    jumpOffset = 0
                }
                try? await Task.sleep(for: .milliseconds(140))
                withAnimation(.interpolatingSpring(stiffness: 260, damping: 15)) {
                    scaleX = 1.0
                    scaleY = 1.0
                    pincerOpen = 0.28
                }
            }

        case .peekABoo:
            withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) {
                peekDuck = size * 0.11
                scaleY = 0.90
                scaleX = 1.08
                pincerOpen = 0.05
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(210))
                withAnimation(.interpolatingSpring(stiffness: 340, damping: 12)) {
                    peekDuck = -size * 0.04
                    scaleY = 1.10
                    scaleX = 0.94
                    pincerOpen = 0.95
                }
                try? await Task.sleep(for: .milliseconds(180))
                withAnimation(.spring(response: 0.30, dampingFraction: 0.75)) {
                    peekDuck = 0
                    scaleX = 1.0
                    scaleY = 1.0
                    pincerOpen = 0.28
                }
            }

        case .scuttleDance:
            withAnimation(.spring(response: 0.16, dampingFraction: 0.6)) {
                wiggleAngle = -9
                pincerOpen = 0.85
                jumpOffset = -7
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(120))
                withAnimation(.spring(response: 0.16, dampingFraction: 0.6)) {
                    wiggleAngle = 9
                    pincerOpen = 0.12
                }
                try? await Task.sleep(for: .milliseconds(120))
                withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) {
                    wiggleAngle = 0
                    jumpOffset = 0
                    pincerOpen = 0.28
                }
            }

        case .sparkleTwirl:
            withAnimation(.interpolatingSpring(stiffness: 300, damping: 13)) {
                jumpOffset = -18
                wiggleAngle = 12
                scaleX = 1.06
                scaleY = 1.06
                pincerOpen = 1.0
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(220))
                withAnimation(.interpolatingSpring(stiffness: 240, damping: 14)) {
                    jumpOffset = 0
                    wiggleAngle = 0
                    scaleX = 1.0
                    scaleY = 1.0
                    pincerOpen = 0.28
                }
            }
        }

        Task { @MainActor in
            let currentBurst = burstCount
            try? await Task.sleep(for: .milliseconds(900))
            if burstCount == currentBurst {
                burstTime = nil
            }
        }
    }

    // MARK: - Rich 3D-Shaded Shells (Back Layer)

    private func drawShellBack(
        in ctx: inout GraphicsContext,
        shell: KipShellStage,
        cx: CGFloat,
        cy: CGFloat,
        s: CGFloat,
        shimmer: Double,
        flapBounce: Double
    ) {
        switch shell {
        case .movingBox:
            let boxW = s * 0.64
            let boxH = s * 0.39
            let rect = CGRect(x: cx - boxW / 2, y: cy - boxH * 0.22, width: boxW, height: boxH)

            // Dark interior cavity
            ctx.fill(Path(roundedRect: rect, cornerRadius: s * 0.03), with: .color(Color(red: 0.39, green: 0.26, blue: 0.15)))

            // Back cardboard flap (bounces gently on jumps!)
            var backFlap = Path()
            let lift = CGFloat(flapBounce) * 0.55
            backFlap.move(to: CGPoint(x: rect.minX + s * 0.03, y: rect.minY))
            backFlap.addLine(to: CGPoint(x: rect.minX + s * 0.10, y: rect.minY - s * 0.14 - lift))
            backFlap.addLine(to: CGPoint(x: rect.maxX - s * 0.07, y: rect.minY - s * 0.16 - lift))
            backFlap.addLine(to: CGPoint(x: rect.maxX - s * 0.02, y: rect.minY))
            backFlap.closeSubpath()
            ctx.fill(backFlap, with: .color(Color(red: 0.88, green: 0.74, blue: 0.57)))

            // Yellow sticky note tucked inside back right
            let noteRect = CGRect(x: rect.maxX - s * 0.21, y: rect.minY - s * 0.10, width: s * 0.11, height: s * 0.11)
            ctx.fill(Path(roundedRect: noteRect, cornerRadius: 3), with: .color(Color(red: 0.99, green: 0.87, blue: 0.42)))

            // Striped stray sock draping over left edge
            var sock = Path()
            sock.move(to: CGPoint(x: rect.minX + s * 0.09, y: rect.minY + s * 0.02))
            sock.addQuadCurve(
                to: CGPoint(x: rect.minX - s * 0.09, y: rect.minY + s * 0.23),
                control: CGPoint(x: rect.minX - s * 0.06, y: rect.minY + s * 0.05)
            )
            sock.addQuadCurve(
                to: CGPoint(x: rect.minX + s * 0.02, y: rect.minY + s * 0.27),
                control: CGPoint(x: rect.minX - s * 0.05, y: rect.minY + s * 0.30)
            )
            sock.addLine(to: CGPoint(x: rect.minX + s * 0.14, y: rect.minY + s * 0.08))
            sock.closeSubpath()
            ctx.fill(sock, with: .color(Color(red: 0.62, green: 0.65, blue: 0.69)))
            // Cute coral stripe on sock cuff
            var sockStripe = Path()
            sockStripe.move(to: CGPoint(x: rect.minX - s * 0.03, y: rect.minY + s * 0.16))
            sockStripe.addLine(to: CGPoint(x: rect.minX + s * 0.06, y: rect.minY + s * 0.18))
            ctx.stroke(sockStripe, with: .color(UnstuffTheme.coral.opacity(0.85)), style: StrokeStyle(lineWidth: s * 0.022, lineCap: .round))

            // Coiled USB-C cable + plug dangling right
            var cable = Path()
            cable.move(to: CGPoint(x: rect.maxX - s * 0.10, y: rect.minY + s * 0.01))
            cable.addCurve(
                to: CGPoint(x: rect.maxX + s * 0.05, y: rect.minY + s * 0.08),
                control1: CGPoint(x: rect.maxX - s * 0.01, y: rect.minY - s * 0.11),
                control2: CGPoint(x: rect.maxX + s * 0.10, y: rect.minY - s * 0.03)
            )
            cable.addCurve(
                to: CGPoint(x: rect.maxX + s * 0.01, y: rect.minY + s * 0.26),
                control1: CGPoint(x: rect.maxX - s * 0.03, y: rect.minY + s * 0.15),
                control2: CGPoint(x: rect.maxX + s * 0.08, y: rect.minY + s * 0.19)
            )
            ctx.stroke(cable, with: .color(Color(red: 0.19, green: 0.20, blue: 0.23)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))
            // Tiny USB connector head
            let plug = CGRect(x: rect.maxX - s * 0.006, y: rect.minY + s * 0.25, width: s * 0.032, height: s * 0.044)
            ctx.fill(Path(roundedRect: plug, cornerRadius: 2), with: .color(Color(red: 0.24, green: 0.25, blue: 0.28)))

        case .shoebox:
            let boxW = s * 0.58
            let boxH = s * 0.36
            let rect = CGRect(x: cx - boxW / 2, y: cy - boxH * 0.20, width: boxW, height: boxH)
            ctx.fill(Path(roundedRect: rect, cornerRadius: s * 0.045), with: .color(Color(red: 0.48, green: 0.34, blue: 0.22)))

        case .wovenBasket:
            let shellRect = CGRect(x: cx - s * 0.36, y: cy - s * 0.27, width: s * 0.64, height: s * 0.50)
            let gradient = Gradient(colors: [
                Color(red: 0.93, green: 0.78, blue: 0.53),
                Color(red: 0.76, green: 0.56, blue: 0.33)
            ])
            let shellPath = Path(ellipseIn: shellRect)
            ctx.fill(
                shellPath,
                with: .linearGradient(gradient, startPoint: CGPoint(x: shellRect.minX, y: shellRect.minY), endPoint: CGPoint(x: shellRect.maxX, y: shellRect.maxY))
            )
            // Crisscross rattan texture
            for i in stride(from: -3, through: 3, by: 1) {
                let dx = CGFloat(i) * s * 0.072
                var l1 = Path()
                l1.move(to: CGPoint(x: shellRect.midX + dx - s * 0.09, y: shellRect.minY + s * 0.07))
                l1.addLine(to: CGPoint(x: shellRect.midX + dx + s * 0.09, y: shellRect.maxY - s * 0.07))
                ctx.stroke(l1, with: .color(Color(red: 0.52, green: 0.35, blue: 0.18).opacity(0.26)), lineWidth: s * 0.012)

                var l2 = Path()
                l2.move(to: CGPoint(x: shellRect.midX + dx + s * 0.09, y: shellRect.minY + s * 0.07))
                l2.addLine(to: CGPoint(x: shellRect.midX + dx - s * 0.09, y: shellRect.maxY - s * 0.07))
                ctx.stroke(l2, with: .color(Color.white.opacity(0.18)), lineWidth: s * 0.008)
            }
            // Cute green botanical sprout on top of basket
            var leaf = Path()
            leaf.move(to: CGPoint(x: shellRect.midX - s * 0.06, y: shellRect.minY + s * 0.02))
            leaf.addQuadCurve(
                to: CGPoint(x: shellRect.midX - s * 0.14, y: shellRect.minY - s * 0.08),
                control: CGPoint(x: shellRect.midX - s * 0.16, y: shellRect.minY - s * 0.01)
            )
            leaf.addQuadCurve(
                to: CGPoint(x: shellRect.midX - s * 0.06, y: shellRect.minY + s * 0.02),
                control: CGPoint(x: shellRect.midX - s * 0.04, y: shellRect.minY - s * 0.07)
            )
            ctx.fill(leaf, with: .color(UnstuffTheme.sage))

        case .terracottaBowl:
            let shellRect = CGRect(x: cx - s * 0.36, y: cy - s * 0.29, width: s * 0.64, height: s * 0.52)
            let gradient = Gradient(colors: [
                Color(red: 0.90, green: 0.55, blue: 0.40),
                Color(red: 0.69, green: 0.35, blue: 0.24)
            ])
            let shellPath = Path(ellipseIn: shellRect)
            ctx.fill(
                shellPath,
                with: .linearGradient(gradient, startPoint: CGPoint(x: shellRect.minX, y: shellRect.minY), endPoint: CGPoint(x: shellRect.maxX, y: shellRect.maxY))
            )
            // Glazed cream ceramic lip arc
            var glaze = Path()
            glaze.addArc(center: CGPoint(x: shellRect.midX - s * 0.03, y: shellRect.midY), radius: s * 0.23, startAngle: .degrees(195), endAngle: .degrees(275), clockwise: false)
            ctx.stroke(glaze, with: .color(Color(red: 0.99, green: 0.96, blue: 0.91).opacity(0.65)), style: StrokeStyle(lineWidth: s * 0.030, lineCap: .round))

        case .liquidGlass:
            let shellRect = CGRect(x: cx - s * 0.38, y: cy - s * 0.32, width: s * 0.68, height: s * 0.56)
            let shift = CGFloat(sin(shimmer) * 0.14)
            let glassGrad = Gradient(colors: [
                Color(red: 0.86, green: 0.96, blue: 1.0).opacity(0.95),
                Color(red: 0.95, green: 0.82 + shift, blue: 1.0).opacity(0.84),
                Color(red: 0.76, green: 0.95, blue: 0.96).opacity(0.90),
                Color(red: 1.0, green: 0.89, blue: 0.85).opacity(0.88)
            ])
            let shellPath = Path(ellipseIn: shellRect)
            ctx.fill(
                shellPath,
                with: .linearGradient(
                    glassGrad,
                    startPoint: CGPoint(x: shellRect.minX, y: shellRect.minY),
                    endPoint: CGPoint(x: shellRect.maxX, y: shellRect.maxY)
                )
            )
            ctx.stroke(shellPath, with: .color(Color.white.opacity(0.92)), lineWidth: s * 0.020)

            // Nautilus spiral curl + inner glass ribs
            let curlRect = CGRect(x: shellRect.minX - s * 0.045, y: shellRect.midY - s * 0.12, width: s * 0.21, height: s * 0.25)
            ctx.fill(Path(ellipseIn: curlRect), with: .color(Color(red: 0.88, green: 0.94, blue: 1.0).opacity(0.82)))
            ctx.stroke(Path(ellipseIn: curlRect), with: .color(Color.white.opacity(0.85)), lineWidth: s * 0.014)

            // Specular Liquid Glass crescent highlight
            var specular = Path()
            specular.addArc(
                center: CGPoint(x: shellRect.midX - s * 0.02, y: shellRect.midY - s * 0.01),
                radius: s * 0.24,
                startAngle: .degrees(198),
                endAngle: .degrees(282),
                clockwise: false
            )
            ctx.stroke(specular, with: .color(Color.white.opacity(0.88)), style: StrokeStyle(lineWidth: s * 0.034, lineCap: .round))

            // Orbiting starlight glints on Liquid Glass shell
            let glintX = shellRect.minX + s * 0.16 + CGFloat(cos(shimmer * 1.4)) * s * 0.05
            let glintY = shellRect.minY + s * 0.10 + CGFloat(sin(shimmer * 1.4)) * s * 0.03
            drawStarGlint(in: &ctx, center: CGPoint(x: glintX, y: glintY), radius: s * 0.042, color: .white.opacity(0.95))
        }
    }

    // MARK: - Kip 2.0 Crab Body, Scuttling Legs, Snapping Pincers & Facial Acting

    private func drawKipCrab(
        in ctx: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        s: CGFloat,
        mood: KipMood,
        isBlinking: Bool,
        look: CGSize,
        pincerOpen: Double,
        scuttlePhase: Double
    ) {
        let isBoxShell = (shell == .movingBox || shell == .shoebox)
        let bx = cx + (isBoxShell ? 0 : s * 0.09)
        let by = cy + (isBoxShell ? -s * 0.08 : s * 0.03)

        // 6 Articulated Scuttling Legs (visible when out of cardboard box or celebrating!)
        if !isBoxShell || mood == .celebrating {
            for idx in 0..<3 {
                let wave = CGFloat(sin(scuttlePhase + Double(idx) * 1.15)) * s * 0.024
                let lx = bx - s * 0.14 + CGFloat(idx) * s * 0.068
                var leftLeg = Path()
                leftLeg.move(to: CGPoint(x: lx, y: by + s * 0.10))
                leftLeg.addQuadCurve(
                    to: CGPoint(x: lx - s * 0.045, y: by + s * 0.24 + wave),
                    control: CGPoint(x: lx - s * 0.075, y: by + s * 0.17)
                )
                ctx.stroke(leftLeg, with: .color(UnstuffTheme.coralDeep), style: StrokeStyle(lineWidth: s * 0.032, lineCap: .round))

                let rx = bx + s * 0.05 + CGFloat(idx) * s * 0.055
                var rightLeg = Path()
                rightLeg.move(to: CGPoint(x: rx, y: by + s * 0.10))
                rightLeg.addQuadCurve(
                    to: CGPoint(x: rx + s * 0.045, y: by + s * 0.23 - wave),
                    control: CGPoint(x: rx + s * 0.075, y: by + s * 0.16)
                )
                ctx.stroke(rightLeg, with: .color(UnstuffTheme.coralDeep.opacity(0.9)), style: StrokeStyle(lineWidth: s * 0.030, lineCap: .round))
            }
        }

        // Plump warm-coral body with soft specular top highlight
        let bodyRect = CGRect(x: bx - s * 0.195, y: by - s * 0.12, width: s * 0.39, height: s * 0.30)
        let coralGrad = Gradient(colors: [
            Color(red: 0.99, green: 0.49, blue: 0.37),
            Color(red: 0.93, green: 0.36, blue: 0.25),
            Color(red: 0.83, green: 0.27, blue: 0.18)
        ])
        ctx.fill(
            Path(ellipseIn: bodyRect),
            with: .linearGradient(coralGrad, startPoint: CGPoint(x: bodyRect.midX, y: bodyRect.minY), endPoint: CGPoint(x: bodyRect.midX, y: bodyRect.maxY))
        )

        // Subtle warm belly highlight
        let bellyRect = CGRect(x: bx - s * 0.11, y: by - s * 0.03, width: s * 0.22, height: s * 0.14)
        ctx.fill(Path(ellipseIn: bellyRect), with: .color(Color(red: 1.0, green: 0.72, blue: 0.62).opacity(0.32)))

        // Articulated C-Shaped Snapping Pincer Claws
        let clawLift: CGFloat = mood == .celebrating ? -s * 0.11 : 0
        drawArticulatedPincer(
            in: &ctx,
            origin: CGPoint(x: bx - s * 0.17, y: by + s * 0.05 + clawLift),
            s: s,
            isRight: false,
            openAmount: mood == .celebrating ? 0.92 : pincerOpen
        )
        drawArticulatedPincer(
            in: &ctx,
            origin: CGPoint(x: bx + s * 0.17, y: by + s * 0.05 + clawLift),
            s: s,
            isRight: true,
            openAmount: mood == .celebrating ? 0.92 : pincerOpen
        )

        // Rosy blush cheeks!
        let cheekW = s * 0.068
        let cheekH = s * 0.038
        for dx in [-s * 0.115, s * 0.115] {
            let cheek = CGRect(x: bx + dx - cheekW / 2, y: by + s * 0.005 - cheekH / 2, width: cheekW, height: cheekH)
            ctx.fill(Path(ellipseIn: cheek), with: .color(Color(red: 1.0, green: 0.30, blue: 0.32).opacity(0.38)))
        }

        // Eyestalks
        let eyeY = by - s * 0.145
        let leftEyeX = bx - s * 0.086
        let rightEyeX = bx + s * 0.086

        for ex in [leftEyeX, rightEyeX] {
            var stalk = Path()
            stalk.move(to: CGPoint(x: ex, y: by - s * 0.05))
            stalk.addLine(to: CGPoint(x: ex, y: eyeY + s * 0.02))
            ctx.stroke(stalk, with: .color(UnstuffTheme.coral), style: StrokeStyle(lineWidth: s * 0.056, lineCap: .round))
        }

        // Giant Expressive Eyes + Independent Animated Eyebrows
        let eyeR = s * 0.075
        let clampedX = max(-1, min(1, look.width / 115)) * eyeR * 0.38
        let clampedY = max(-1, min(1, look.height / 115)) * eyeR * 0.32
        let lookX: CGFloat = mood == .suspicious ? eyeR * 0.36 : clampedX
        let lookY: CGFloat = clampedY

        for (index, ex) in [leftEyeX, rightEyeX].enumerated() {
            let center = CGPoint(x: ex, y: eyeY)
            let rim = CGRect(x: center.x - eyeR * 1.18, y: center.y - eyeR * 1.18, width: eyeR * 2.36, height: eyeR * 2.36)
            ctx.fill(Path(ellipseIn: rim), with: .color(UnstuffTheme.coral))

            if isBlinking {
                var blink = Path()
                blink.move(to: CGPoint(x: center.x - eyeR * 0.72, y: center.y))
                blink.addQuadCurve(
                    to: CGPoint(x: center.x + eyeR * 0.72, y: center.y),
                    control: CGPoint(x: center.x, y: center.y + eyeR * 0.38)
                )
                ctx.stroke(blink, with: .color(Color(red: 0.14, green: 0.10, blue: 0.09)), style: StrokeStyle(lineWidth: s * 0.020, lineCap: .round))
            } else {
                let sclera = CGRect(x: center.x - eyeR, y: center.y - eyeR, width: eyeR * 2, height: eyeR * 2)
                ctx.fill(Path(ellipseIn: sclera), with: .color(.white))

                // Dilated glossy dark pupil
                let pupilR = eyeR * (mood == .celebrating ? 0.66 : 0.58)
                let pupil = CGRect(x: center.x + lookX - pupilR, y: center.y + lookY - pupilR, width: pupilR * 2, height: pupilR * 2)
                ctx.fill(Path(ellipseIn: pupil), with: .color(Color(red: 0.11, green: 0.09, blue: 0.09)))

                // Dual Pixar-style specular catchlights
                let c1 = pupilR * 0.36
                ctx.fill(
                    Path(ellipseIn: CGRect(x: pupil.midX - pupilR * 0.36 - c1 / 2, y: pupil.midY - pupilR * 0.36 - c1 / 2, width: c1, height: c1)),
                    with: .color(.white)
                )
                let c2 = pupilR * 0.18
                ctx.fill(
                    Path(ellipseIn: CGRect(x: pupil.midX + pupilR * 0.25 - c2 / 2, y: pupil.midY + pupilR * 0.26 - c2 / 2, width: c2, height: c2)),
                    with: .color(.white.opacity(0.85))
                )

                // Mood eyelids
                if mood == .zen || mood == .suspicious {
                    let lidH = mood == .suspicious ? eyeR * 0.94 : eyeR * 0.68
                    let lidRect = CGRect(x: center.x - eyeR * 1.05, y: center.y - eyeR * 1.05, width: eyeR * 2.1, height: lidH)
                    ctx.fill(Path(roundedRect: lidRect, cornerRadius: eyeR * 0.3), with: .color(UnstuffTheme.coral))
                    var lidStroke = Path()
                    let tilt: CGFloat = mood == .suspicious ? (index == 0 ? 3.5 : -3.5) : 0
                    lidStroke.move(to: CGPoint(x: lidRect.minX + 1, y: lidRect.maxY - tilt))
                    lidStroke.addLine(to: CGPoint(x: lidRect.maxX - 1, y: lidRect.maxY + tilt))
                    ctx.stroke(lidStroke, with: .color(Color(red: 0.25, green: 0.12, blue: 0.10)), lineWidth: s * 0.015)
                }
            }

            // Expressive floating eyebrows above eyes
            var brow = Path()
            let browY = center.y - eyeR * 1.46
            let dir: CGFloat = index == 0 ? 1 : -1
            switch mood {
            case .celebrating, .eager:
                brow.move(to: CGPoint(x: center.x - eyeR * 0.55, y: browY + 2))
                brow.addQuadCurve(to: CGPoint(x: center.x + eyeR * 0.55, y: browY + 2), control: CGPoint(x: center.x, y: browY - 5))
            case .suspicious:
                brow.move(to: CGPoint(x: center.x - eyeR * 0.58, y: browY - dir * 3))
                brow.addLine(to: CGPoint(x: center.x + eyeR * 0.58, y: browY + dir * 3.5))
            case .zen:
                brow.move(to: CGPoint(x: center.x - eyeR * 0.48, y: browY + 1))
                brow.addQuadCurve(to: CGPoint(x: center.x + eyeR * 0.48, y: browY + 1), control: CGPoint(x: center.x, y: browY - 2))
            case .guilty:
                break
            }
            ctx.stroke(brow, with: .color(Color(red: 0.24, green: 0.11, blue: 0.09).opacity(0.82)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))
        }

        // Expressive animated mouth
        let my = by + s * 0.018
        switch mood {
        case .zen, .eager:
            var smile = Path()
            smile.move(to: CGPoint(x: bx - s * 0.048, y: my))
            smile.addQuadCurve(to: CGPoint(x: bx + s * 0.048, y: my), control: CGPoint(x: bx, y: my + s * 0.056))
            ctx.stroke(smile, with: .color(Color(red: 0.20, green: 0.10, blue: 0.08)), style: StrokeStyle(lineWidth: s * 0.019, lineCap: .round))
        case .celebrating:
            let openMouth = CGRect(x: bx - s * 0.056, y: my - s * 0.012, width: s * 0.112, height: s * 0.082)
            ctx.fill(Path(ellipseIn: openMouth), with: .color(Color(red: 0.26, green: 0.09, blue: 0.09)))
            // Cute pink tongue inside open laugh!
            let tongue = CGRect(x: bx - s * 0.032, y: openMouth.midY, width: s * 0.064, height: s * 0.036)
            ctx.fill(Path(ellipseIn: tongue), with: .color(Color(red: 0.98, green: 0.54, blue: 0.58)))
        case .suspicious:
            var smirk = Path()
            smirk.move(to: CGPoint(x: bx - s * 0.042, y: my + s * 0.022))
            smirk.addQuadCurve(to: CGPoint(x: bx + s * 0.046, y: my + s * 0.004), control: CGPoint(x: bx + s * 0.012, y: my + s * 0.028))
            ctx.stroke(smirk, with: .color(Color(red: 0.20, green: 0.10, blue: 0.08)), style: StrokeStyle(lineWidth: s * 0.019, lineCap: .round))
        case .guilty:
            break
        }
    }

    private func drawArticulatedPincer(
        in ctx: inout GraphicsContext,
        origin: CGPoint,
        s: CGFloat,
        isRight: Bool,
        openAmount: Double
    ) {
        let dir: CGFloat = isRight ? 1 : -1
        let armEnd = CGPoint(x: origin.x + dir * s * 0.08, y: origin.y - s * 0.02)

        // Arm segment
        var arm = Path()
        arm.move(to: origin)
        arm.addLine(to: armEnd)
        ctx.stroke(arm, with: .color(UnstuffTheme.coralDeep), style: StrokeStyle(lineWidth: s * 0.042, lineCap: .round))

        let spreadDeg = 10.0 + openAmount * 28.0

        // Upper pincer jaw
        var upperCtx = ctx
        upperCtx.translateBy(x: armEnd.x, y: armEnd.y)
        upperCtx.rotate(by: .degrees(Double(dir) * -spreadDeg))
        var upper = Path()
        upper.move(to: .zero)
        upper.addQuadCurve(
            to: CGPoint(x: dir * s * 0.105, y: -s * 0.055),
            control: CGPoint(x: dir * s * 0.06, y: -s * 0.095)
        )
        upper.addQuadCurve(
            to: .zero,
            control: CGPoint(x: dir * s * 0.05, y: -s * 0.015)
        )
        upperCtx.fill(upper, with: .color(UnstuffTheme.coral))
        upperCtx.stroke(upper, with: .color(UnstuffTheme.coralDeep.opacity(0.45)), lineWidth: 1.0)

        // Lower pincer jaw
        var lowerCtx = ctx
        lowerCtx.translateBy(x: armEnd.x, y: armEnd.y)
        lowerCtx.rotate(by: .degrees(Double(dir) * spreadDeg * 0.75))
        var lower = Path()
        lower.move(to: .zero)
        lower.addQuadCurve(
            to: CGPoint(x: dir * s * 0.092, y: s * 0.042),
            control: CGPoint(x: dir * s * 0.052, y: s * 0.072)
        )
        lower.addQuadCurve(
            to: .zero,
            control: CGPoint(x: dir * s * 0.042, y: s * 0.008)
        )
        lowerCtx.fill(lower, with: .color(UnstuffTheme.coralDeep))
    }

    // MARK: - Shell Front Overlay (Cardboard Flaps + Fragile Shipping Label)

    private func drawShellFront(
        in ctx: inout GraphicsContext,
        shell: KipShellStage,
        cx: CGFloat,
        cy: CGFloat,
        s: CGFloat,
        shimmer: Double,
        flapBounce: Double
    ) {
        guard shell == .movingBox || shell == .shoebox else { return }

        let boxW = shell == .movingBox ? s * 0.64 : s * 0.58
        let boxH = shell == .movingBox ? s * 0.34 : s * 0.30
        let rect = CGRect(x: cx - boxW / 2, y: cy + s * 0.01, width: boxW, height: boxH)

        let kraftGrad = Gradient(colors: [
            UnstuffTheme.kraft,
            UnstuffTheme.kraftDark
        ])
        ctx.fill(
            Path(roundedRect: rect, cornerRadius: s * 0.025),
            with: .linearGradient(kraftGrad, startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX, y: rect.maxY))
        )

        // Subtle shadow line under front flap
        var crease = Path()
        crease.move(to: CGPoint(x: rect.minX + s * 0.03, y: rect.minY + s * 0.115))
        crease.addLine(to: CGPoint(x: rect.maxX - s * 0.03, y: rect.minY + s * 0.115))
        ctx.stroke(crease, with: .color(Color.black.opacity(0.10)), lineWidth: s * 0.014)

        // Front flap (tilts slightly during jumps!)
        let flapDrop = s * 0.11 + CGFloat(flapBounce) * 0.35
        var frontFlap = Path()
        frontFlap.move(to: CGPoint(x: rect.minX, y: rect.minY))
        frontFlap.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        frontFlap.addLine(to: CGPoint(x: rect.maxX - s * 0.055, y: rect.minY + flapDrop))
        frontFlap.addLine(to: CGPoint(x: rect.minX + s * 0.055, y: rect.minY + flapDrop))
        frontFlap.closeSubpath()
        ctx.fill(frontFlap, with: .color(Color(red: 0.88, green: 0.72, blue: 0.54)))

        if shell == .movingBox {
            // Center packing tape strip
            let tape = CGRect(x: cx - s * 0.038, y: rect.maxY - s * 0.13, width: s * 0.076, height: s * 0.13)
            ctx.fill(Path(roundedRect: tape, cornerRadius: 2), with: .color(Color(red: 0.94, green: 0.86, blue: 0.73).opacity(0.88)))

            // Tiny tilted white shipping sticker on bottom-left corner
            let labelRect = CGRect(x: rect.minX + s * 0.06, y: rect.maxY - s * 0.11, width: s * 0.12, height: s * 0.07)
            ctx.fill(Path(roundedRect: labelRect, cornerRadius: 3), with: .color(Color.white.opacity(0.88)))
            // Tiny coral barcode lines on sticker
            for i in 0..<3 {
                let line = CGRect(x: labelRect.minX + s * 0.015, y: labelRect.minY + s * 0.014 + CGFloat(i) * s * 0.016, width: s * (i == 2 ? 0.05 : 0.085), height: s * 0.008)
                ctx.fill(Path(line), with: .color(UnstuffTheme.coral.opacity(0.65)))
            }
        } else {
            // Clean white sneaker-box size tag
            let tag = CGRect(x: rect.maxX - s * 0.16, y: rect.maxY - s * 0.10, width: s * 0.11, height: s * 0.06)
            ctx.fill(Path(roundedRect: tag, cornerRadius: 3), with: .color(Color.white.opacity(0.9)))
        }
    }

    // MARK: - Dramatic Guilty / Skipped Dark Box

    private func drawGuiltyDarkBox(
        in ctx: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        s: CGFloat,
        breath: CGFloat,
        t: TimeInterval,
        reduceMotion: Bool
    ) {
        let shiver: CGFloat = reduceMotion ? 0 : CGFloat(sin(t * 22.0)) * 0.8
        let boxW = s * 0.58
        let boxH = s * 0.54
        let rect = CGRect(x: cx - boxW / 2, y: cy - boxH * 0.54, width: boxW, height: boxH)

        ctx.fill(Path(roundedRect: rect, cornerRadius: s * 0.03), with: .color(Color(red: 0.14, green: 0.15, blue: 0.18)))
        ctx.stroke(Path(roundedRect: rect, cornerRadius: s * 0.03), with: .color(Color(red: 0.30, green: 0.32, blue: 0.37)), lineWidth: s * 0.02)

        let by = rect.maxY - s * 0.11 + breath * 0.45
        let bodyRect = CGRect(x: cx + shiver - s * 0.17, y: by - s * 0.09, width: s * 0.34, height: s * 0.19)
        ctx.fill(Path(ellipseIn: bodyRect), with: .color(UnstuffTheme.coralDeep))

        let eyeR = s * 0.086
        for (idx, ex) in [cx + shiver - s * 0.095, cx + shiver + s * 0.095].enumerated() {
            let ey = by - s * 0.09
            ctx.fill(Path(ellipseIn: CGRect(x: ex - eyeR, y: ey - eyeR, width: eyeR * 2, height: eyeR * 2)), with: .color(.white))
            let pupilR = eyeR * 0.72
            ctx.fill(Path(ellipseIn: CGRect(x: ex - pupilR, y: ey - pupilR, width: pupilR * 2, height: pupilR * 2)), with: .color(Color(red: 0.10, green: 0.10, blue: 0.12)))
            ctx.fill(Path(ellipseIn: CGRect(x: ex - eyeR * 0.42, y: ey - eyeR * 0.45, width: eyeR * 0.42, height: eyeR * 0.42)), with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: ex + eyeR * 0.14, y: ey + eyeR * 0.12, width: eyeR * 0.22, height: eyeR * 0.22)), with: .color(.white.opacity(0.85)))

            // Worried tilted eyebrows
            var brow = Path()
            let dir: CGFloat = idx == 0 ? 1 : -1
            brow.move(to: CGPoint(x: ex - eyeR * 0.65, y: ey - eyeR * 1.1 + dir * 4))
            brow.addLine(to: CGPoint(x: ex + eyeR * 0.65, y: ey - eyeR * 1.1 - dir * 4))
            ctx.stroke(brow, with: .color(UnstuffTheme.coral.opacity(0.9)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))
        }

        var frown = Path()
        frown.move(to: CGPoint(x: cx + shiver - s * 0.042, y: by + s * 0.032))
        frown.addQuadCurve(to: CGPoint(x: cx + shiver + s * 0.042, y: by + s * 0.032), control: CGPoint(x: cx + shiver, y: by - s * 0.012))
        ctx.stroke(frown, with: .color(Color(red: 0.12, green: 0.07, blue: 0.07)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))
    }

    private func drawStarGlint(in ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        var star = Path()
        star.move(to: CGPoint(x: center.x, y: center.y - radius))
        star.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: center)
        star.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: center)
        star.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: center)
        star.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: center)
        ctx.fill(star, with: .color(color))
    }
}

private struct KipSparkleHeartsLayer: View {
    let time: TimeInterval
    let burstStart: Date?
    let size: CGFloat
    let celebrating: Bool

    var body: some View {
        Canvas { ctx, canvasSize in
            let cx = canvasSize.width * 0.5
            let cy = canvasSize.height * 0.30
            let count = celebrating ? 12 : 8

            for i in 0..<count {
                let rawPhase: Double
                if let start = burstStart, !celebrating {
                    rawPhase = min(1.0, max(0.0, (Date(timeIntervalSinceReferenceDate: time).timeIntervalSince(start)) / 0.85))
                } else {
                    rawPhase = (time * 1.35 + Double(i) * 0.19).truncatingRemainder(dividingBy: 1.0)
                }
                guard rawPhase > 0, rawPhase < 1 else { continue }

                let angle = Double(i) * (2.0 * .pi / Double(count)) + sin(time + Double(i)) * 0.22
                let spread = CGFloat(rawPhase) * size * 0.42
                let x = cx + cos(angle) * spread * 0.95
                let y = cy - CGFloat(rawPhase) * size * 0.36
                let r = max(1.8, (1.0 - CGFloat(rawPhase)) * size * 0.036)
                let color: Color = (i % 3 == 0) ? UnstuffTheme.coral : ((i % 3 == 1) ? UnstuffTheme.gold : UnstuffTheme.sage)
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(color.opacity(1.0 - rawPhase)))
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
