import SwiftUI
import UnstuffCore

/// Procedural 120Hz ProMotion SwiftUI character rig for Kip the Box Hermit Crab.
/// Supports all 5 shell evolution stages (Overstuffed Box -> Iridescent Liquid Glass),
/// 5 expressive Duolingo-tier emotional states, blinking, breathing, claw snaps, and eye tracking.
struct KipMascotView: View {
    let shell: KipShellStage
    let mood: KipMood
    var size: CGFloat = 188
    var lookOffset: CGSize = .zero
    var celebrationPulse: Int = 0
    var interactive: Bool = true
    var onTap: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounceScale: CGFloat = 1.0
    @State private var clawSnapAngle: Double = 0
    @State private var jumpOffset: CGFloat = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 0.5 : (1.0 / 120.0), paused: false)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let breath = reduceMotion ? 0.0 : sin(t * 2.4) * 3.0
            let blinkCycle = t.truncatingRemainder(dividingBy: 4.3)
            let isBlinking = !reduceMotion && blinkCycle > 4.14 && mood != .guilty
            let shimmerPhase = t * 0.85

            ZStack {
                // Soft ambient floor shadow
                Ellipse()
                    .fill(Color.black.opacity(0.10))
                    .frame(width: size * 0.66, height: size * 0.11)
                    .offset(y: size * 0.39)
                    .scaleEffect(max(0.65, 1.0 - (-jumpOffset / 120.0)))

                // Celebratory rising coral dust particles
                if mood == .celebrating && !reduceMotion {
                    CelebrationParticlesLayer(time: t, size: size)
                }

                // Main character + shell rig
                Canvas { context, canvasSize in
                    let w = canvasSize.width
                    let h = canvasSize.height
                    let cx = w * 0.5
                    let cy = h * 0.54

                    if mood == .guilty {
                        drawDarkGuiltyBox(
                            in: &context,
                            cx: cx,
                            cy: cy,
                            s: size,
                            breath: breath,
                            look: lookOffset
                        )
                    } else {
                        drawShellBack(
                            in: &context,
                            shell: shell,
                            cx: cx,
                            cy: cy + breath * 0.6,
                            s: size,
                            shimmer: shimmerPhase
                        )
                        drawKipBody(
                            in: &context,
                            cx: cx,
                            cy: cy + breath,
                            s: size,
                            mood: mood,
                            isBlinking: isBlinking,
                            look: lookOffset,
                            clawSnap: clawSnapAngle
                        )
                        drawShellFrontOverlay(
                            in: &context,
                            shell: shell,
                            cx: cx,
                            cy: cy + breath * 0.6,
                            s: size,
                            shimmer: shimmerPhase
                        )
                    }
                }
                .frame(width: size, height: size)
                .scaleEffect(x: bounceScale, y: 2.0 - bounceScale)
                .offset(y: jumpOffset)
            }
            .frame(width: size, height: size)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard interactive else { return }
            triggerJump(big: false)
            onTap?()
        }
        .onChange(of: celebrationPulse) { _, _ in
            triggerJump(big: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kip the Box Hermit Crab in \(shell.title), feeling \(mood.rawValue)")
    }

    private func triggerJump(big: Bool) {
        if reduceMotion { return }
        withAnimation(.interpolatingSpring(stiffness: 340, damping: 14)) {
            bounceScale = big ? 0.88 : 0.93
            jumpOffset = big ? -22 : -10
            clawSnapAngle = big ? 26 : 16
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
            withAnimation(.interpolatingSpring(stiffness: 260, damping: 13)) {
                bounceScale = 1.0
                jumpOffset = 0
                clawSnapAngle = 0
            }
        }
    }

    // MARK: - Shell Back Layer

    private func drawShellBack(
        in ctx: inout GraphicsContext,
        shell: KipShellStage,
        cx: CGFloat,
        cy: CGFloat,
        s: CGFloat,
        shimmer: Double
    ) {
        switch shell {
        case .movingBox:
            // Back interior of cardboard moving box + stray sock & tangled cable
            let boxW = s * 0.64
            let boxH = s * 0.40
            let boxRect = CGRect(x: cx - boxW / 2, y: cy - boxH * 0.25, width: boxW, height: boxH)
            ctx.fill(Path(roundedRect: boxRect, cornerRadius: s * 0.03), with: .color(Color(red: 0.45, green: 0.30, blue: 0.18)))

            // Back cardboard flap
            var backFlap = Path()
            backFlap.move(to: CGPoint(x: boxRect.minX + s * 0.04, y: boxRect.minY))
            backFlap.addLine(to: CGPoint(x: boxRect.minX + s * 0.11, y: boxRect.minY - s * 0.13))
            backFlap.addLine(to: CGPoint(x: boxRect.maxX - s * 0.08, y: boxRect.minY - s * 0.15))
            backFlap.addLine(to: CGPoint(x: boxRect.maxX - s * 0.02, y: boxRect.minY))
            backFlap.closeSubpath()
            ctx.fill(backFlap, with: .color(Color(red: 0.86, green: 0.72, blue: 0.56)))

            // Stray grey sock hanging out left
            var sock = Path()
            sock.move(to: CGPoint(x: boxRect.minX + s * 0.08, y: boxRect.minY + s * 0.03))
            sock.addQuadCurve(
                to: CGPoint(x: boxRect.minX - s * 0.09, y: boxRect.minY + s * 0.24),
                control: CGPoint(x: boxRect.minX - s * 0.05, y: boxRect.minY + s * 0.05)
            )
            sock.addQuadCurve(
                to: CGPoint(x: boxRect.minX + s * 0.03, y: boxRect.minY + s * 0.27),
                control: CGPoint(x: boxRect.minX - s * 0.05, y: boxRect.minY + s * 0.30)
            )
            sock.addLine(to: CGPoint(x: boxRect.minX + s * 0.14, y: boxRect.minY + s * 0.08))
            sock.closeSubpath()
            ctx.fill(sock, with: .color(Color(red: 0.58, green: 0.60, blue: 0.63)))

            // Tangled black USB cable hanging right
            var cable = Path()
            cable.move(to: CGPoint(x: boxRect.maxX - s * 0.12, y: boxRect.minY + s * 0.01))
            cable.addCurve(
                to: CGPoint(x: boxRect.maxX + s * 0.04, y: boxRect.minY + s * 0.06),
                control1: CGPoint(x: boxRect.maxX - s * 0.02, y: boxRect.minY - s * 0.10),
                control2: CGPoint(x: boxRect.maxX + s * 0.09, y: boxRect.minY - s * 0.04)
            )
            cable.addCurve(
                to: CGPoint(x: boxRect.maxX + s * 0.01, y: boxRect.minY + s * 0.27),
                control1: CGPoint(x: boxRect.maxX - s * 0.04, y: boxRect.minY + s * 0.14),
                control2: CGPoint(x: boxRect.maxX + s * 0.08, y: boxRect.minY + s * 0.18)
            )
            ctx.stroke(cable, with: .color(Color(red: 0.18, green: 0.18, blue: 0.20)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))

        case .shoebox:
            let boxW = s * 0.58
            let boxH = s * 0.36
            let rect = CGRect(x: cx - boxW / 2, y: cy - boxH * 0.20, width: boxW, height: boxH)
            ctx.fill(Path(roundedRect: rect, cornerRadius: s * 0.04), with: .color(Color(red: 0.53, green: 0.38, blue: 0.25)))

        case .wovenBasket:
            let shellRect = CGRect(x: cx - s * 0.36, y: cy - s * 0.26, width: s * 0.64, height: s * 0.48)
            let gradient = Gradient(colors: [
                Color(red: 0.90, green: 0.74, blue: 0.49),
                Color(red: 0.76, green: 0.56, blue: 0.33)
            ])
            ctx.fill(
                Path(ellipseIn: shellRect),
                with: .linearGradient(gradient, startPoint: CGPoint(x: shellRect.minX, y: shellRect.minY), endPoint: CGPoint(x: shellRect.maxX, y: shellRect.maxY))
            )
            // Subtle woven diagonal lines
            for i in stride(from: -3, through: 3, by: 1) {
                var line = Path()
                let dx = CGFloat(i) * s * 0.075
                line.move(to: CGPoint(x: shellRect.midX + dx - s * 0.10, y: shellRect.minY + s * 0.06))
                line.addLine(to: CGPoint(x: shellRect.midX + dx + s * 0.10, y: shellRect.maxY - s * 0.06))
                ctx.stroke(line, with: .color(Color(red: 0.55, green: 0.38, blue: 0.20).opacity(0.28)), lineWidth: s * 0.012)
            }

        case .terracottaBowl:
            let shellRect = CGRect(x: cx - s * 0.36, y: cy - s * 0.28, width: s * 0.64, height: s * 0.50)
            let gradient = Gradient(colors: [
                Color(red: 0.87, green: 0.52, blue: 0.38),
                Color(red: 0.70, green: 0.36, blue: 0.25)
            ])
            ctx.fill(
                Path(ellipseIn: shellRect),
                with: .linearGradient(gradient, startPoint: CGPoint(x: shellRect.minX, y: shellRect.minY), endPoint: CGPoint(x: shellRect.maxX, y: shellRect.maxY))
            )
            // Ceramic highlight arc
            var gloss = Path()
            gloss.addArc(center: CGPoint(x: shellRect.midX - s * 0.04, y: shellRect.midY), radius: s * 0.21, startAngle: .degrees(205), endAngle: .degrees(265), clockwise: false)
            ctx.stroke(gloss, with: .color(Color.white.opacity(0.35)), style: StrokeStyle(lineWidth: s * 0.025, lineCap: .round))

        case .liquidGlass:
            // Iridescent translucent spiral glass shell
            let shellRect = CGRect(x: cx - s * 0.37, y: cy - s * 0.31, width: s * 0.66, height: s * 0.54)
            let shift = CGFloat(sin(shimmer) * 0.12)
            let glassGrad = Gradient(colors: [
                Color(red: 0.88, green: 0.96, blue: 1.0).opacity(0.92),
                Color(red: 0.94, green: 0.84 + shift, blue: 0.99).opacity(0.82),
                Color(red: 0.78, green: 0.94, blue: 0.96).opacity(0.88),
                Color(red: 1.0, green: 0.90, blue: 0.86).opacity(0.85)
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
            ctx.stroke(shellPath, with: .color(Color.white.opacity(0.85)), lineWidth: s * 0.018)

            // Secondary spiral curl on left of shell
            let curlRect = CGRect(x: shellRect.minX - s * 0.04, y: shellRect.midY - s * 0.12, width: s * 0.20, height: s * 0.24)
            ctx.fill(Path(ellipseIn: curlRect), with: .color(Color(red: 0.86, green: 0.93, blue: 1.0).opacity(0.78)))
            ctx.stroke(Path(ellipseIn: curlRect), with: .color(Color.white.opacity(0.75)), lineWidth: s * 0.012)

            // Specular Liquid Glass crescent highlight
            var specular = Path()
            specular.addArc(
                center: CGPoint(x: shellRect.midX - s * 0.02, y: shellRect.midY - s * 0.01),
                radius: s * 0.23,
                startAngle: .degrees(200),
                endAngle: .degrees(278),
                clockwise: false
            )
            ctx.stroke(specular, with: .color(Color.white.opacity(0.82)), style: StrokeStyle(lineWidth: s * 0.032, lineCap: .round))
        }
    }

    // MARK: - Kip Body, Claws, Legs & Expressive Eyes

    private func drawKipBody(
        in ctx: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        s: CGFloat,
        mood: KipMood,
        isBlinking: Bool,
        look: CGSize,
        clawSnap: Double
    ) {
        let coralGrad = Gradient(colors: [
            Color(red: 0.98, green: 0.45, blue: 0.34),
            Color(red: 0.91, green: 0.33, blue: 0.23)
        ])

        let bodyOffsetX: CGFloat = (shell == .movingBox || shell == .shoebox) ? 0 : s * 0.09
        let bodyOffsetY: CGFloat = (shell == .movingBox || shell == .shoebox) ? -s * 0.08 : s * 0.02
        let bx = cx + bodyOffsetX
        let by = cy + bodyOffsetY

        // Little crab legs (visible for basket, terracotta, glass, and celebrating)
        if shell != .movingBox && shell != .shoebox {
            for idx in 0..<3 {
                var leg = Path()
                let lx = bx - s * 0.14 + CGFloat(idx) * s * 0.065
                leg.move(to: CGPoint(x: lx, y: by + s * 0.10))
                leg.addQuadCurve(
                    to: CGPoint(x: lx - s * 0.04, y: by + s * 0.24),
                    control: CGPoint(x: lx - s * 0.06, y: by + s * 0.17)
                )
                ctx.stroke(leg, with: .color(UnstuffTheme.coralDeep), style: StrokeStyle(lineWidth: s * 0.032, lineCap: .round))
            }
        }

        // Main plump coral body
        let bodyRect = CGRect(x: bx - s * 0.19, y: by - s * 0.12, width: s * 0.38, height: s * 0.30)
        ctx.fill(
            Path(ellipseIn: bodyRect),
            with: .linearGradient(coralGrad, startPoint: CGPoint(x: bodyRect.midX, y: bodyRect.minY), endPoint: CGPoint(x: bodyRect.midX, y: bodyRect.maxY))
        )

        // Left & right claws
        let clawLift: CGFloat = mood == .celebrating ? -s * 0.12 : 0
        let leftClawCenter = CGPoint(x: bx - s * 0.21, y: by + s * 0.05 + clawLift)
        let rightClawCenter = CGPoint(x: bx + s * 0.21, y: by + s * 0.05 + clawLift)
        drawClaw(in: &ctx, center: leftClawCenter, radius: s * 0.078, flipX: false, snapAngle: clawSnap)
        drawClaw(in: &ctx, center: rightClawCenter, radius: s * 0.078, flipX: true, snapAngle: clawSnap)

        // Eyestalks
        let eyeY = by - s * 0.14
        let leftEyeX = bx - s * 0.082
        let rightEyeX = bx + s * 0.082

        for ex in [leftEyeX, rightEyeX] {
            var stalk = Path()
            stalk.move(to: CGPoint(x: ex, y: by - s * 0.05))
            stalk.addLine(to: CGPoint(x: ex, y: eyeY + s * 0.02))
            ctx.stroke(stalk, with: .color(UnstuffTheme.coral), style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round))
        }

        // Expressive eyes
        let eyeRadius = s * 0.072
        let clampedLookX = max(-1, min(1, look.width / 120)) * eyeRadius * 0.36
        let clampedLookY = max(-1, min(1, look.height / 120)) * eyeRadius * 0.32
        let moodLookX: CGFloat = mood == .suspicious ? eyeRadius * 0.32 : clampedLookX
        let moodLookY: CGFloat = clampedLookY

        for (index, ex) in [leftEyeX, rightEyeX].enumerated() {
            let eyeCenter = CGPoint(x: ex, y: eyeY)
            // Outer coral socket rim
            let rimRect = CGRect(x: eyeCenter.x - eyeRadius * 1.18, y: eyeCenter.y - eyeRadius * 1.18, width: eyeRadius * 2.36, height: eyeRadius * 2.36)
            ctx.fill(Path(ellipseIn: rimRect), with: .color(UnstuffTheme.coral))

            if isBlinking {
                var blink = Path()
                blink.move(to: CGPoint(x: eyeCenter.x - eyeRadius * 0.7, y: eyeCenter.y))
                blink.addQuadCurve(
                    to: CGPoint(x: eyeCenter.x + eyeRadius * 0.7, y: eyeCenter.y),
                    control: CGPoint(x: eyeCenter.x, y: eyeCenter.y + eyeRadius * 0.35)
                )
                ctx.stroke(blink, with: .color(Color(red: 0.14, green: 0.11, blue: 0.10)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))
            } else {
                // White sclera
                let whiteRect = CGRect(x: eyeCenter.x - eyeRadius, y: eyeCenter.y - eyeRadius, width: eyeRadius * 2, height: eyeRadius * 2)
                ctx.fill(Path(ellipseIn: whiteRect), with: .color(.white))

                // Glossy dark pupil
                let pupilR = eyeRadius * (mood == .celebrating ? 0.64 : 0.56)
                let pupilRect = CGRect(
                    x: eyeCenter.x + moodLookX - pupilR,
                    y: eyeCenter.y + moodLookY - pupilR,
                    width: pupilR * 2,
                    height: pupilR * 2
                )
                ctx.fill(Path(ellipseIn: pupilRect), with: .color(Color(red: 0.13, green: 0.11, blue: 0.11)))

                // Specular eye catchlight
                let catchR = pupilR * 0.34
                let catchRect = CGRect(
                    x: pupilRect.midX - pupilR * 0.35 - catchR / 2,
                    y: pupilRect.midY - pupilR * 0.35 - catchR / 2,
                    width: catchR * 2,
                    height: catchR * 2
                )
                ctx.fill(Path(ellipseIn: catchRect), with: .color(.white))

                // Mood eyelids
                if mood == .zen || mood == .suspicious {
                    let lidDrop = mood == .suspicious ? eyeRadius * 0.92 : eyeRadius * 0.72
                    let lidRect = CGRect(
                        x: eyeCenter.x - eyeRadius * 1.05,
                        y: eyeCenter.y - eyeRadius * 1.05,
                        width: eyeRadius * 2.1,
                        height: lidDrop
                    )
                    ctx.fill(Path(roundedRect: lidRect, cornerRadius: eyeRadius * 0.3), with: .color(UnstuffTheme.coral))
                    var lidLine = Path()
                    let yLine = lidRect.maxY
                    let tilt: CGFloat = mood == .suspicious ? (index == 0 ? 3 : -3) : 0
                    lidLine.move(to: CGPoint(x: lidRect.minX + 1, y: yLine - tilt))
                    lidLine.addLine(to: CGPoint(x: lidRect.maxX - 1, y: yLine + tilt))
                    ctx.stroke(lidLine, with: .color(Color(red: 0.25, green: 0.12, blue: 0.10)), lineWidth: s * 0.014)
                }
            }
        }

        // Cute mouth matching mood
        var mouth = Path()
        let my = by + s * 0.02
        switch mood {
        case .zen, .eager:
            mouth.move(to: CGPoint(x: bx - s * 0.045, y: my))
            mouth.addQuadCurve(
                to: CGPoint(x: bx + s * 0.045, y: my),
                control: CGPoint(x: bx, y: my + s * 0.05)
            )
            ctx.stroke(mouth, with: .color(Color(red: 0.20, green: 0.11, blue: 0.09)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))
        case .celebrating:
            let smileRect = CGRect(x: bx - s * 0.05, y: my - s * 0.015, width: s * 0.10, height: s * 0.075)
            ctx.fill(Path(ellipseIn: smileRect), with: .color(Color(red: 0.22, green: 0.10, blue: 0.09)))
        case .suspicious:
            mouth.move(to: CGPoint(x: bx - s * 0.036, y: my + s * 0.018))
            mouth.addLine(to: CGPoint(x: bx + s * 0.036, y: my + s * 0.008))
            ctx.stroke(mouth, with: .color(Color(red: 0.20, green: 0.11, blue: 0.09)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))
        case .guilty:
            break
        }
    }

    private func drawClaw(
        in ctx: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        flipX: Bool,
        snapAngle: Double
    ) {
        var copy = ctx
        copy.translateBy(x: center.x, y: center.y)
        let direction: CGFloat = flipX ? -1 : 1
        copy.rotate(by: .degrees(Double(direction) * snapAngle))

        let clawRect = CGRect(x: -radius, y: -radius * 0.85, width: radius * 2, height: radius * 1.7)
        copy.fill(Path(ellipseIn: clawRect), with: .color(UnstuffTheme.coral))
        copy.stroke(Path(ellipseIn: clawRect), with: .color(UnstuffTheme.coralDeep.opacity(0.45)), lineWidth: 1.2)
    }

    // MARK: - Shell Front Overlay (Cardboard Flaps over Kip's belly)

    private func drawShellFrontOverlay(
        in ctx: inout GraphicsContext,
        shell: KipShellStage,
        cx: CGFloat,
        cy: CGFloat,
        s: CGFloat,
        shimmer: Double
    ) {
        guard shell == .movingBox || shell == .shoebox else { return }

        let boxW = shell == .movingBox ? s * 0.64 : s * 0.58
        let boxH = shell == .movingBox ? s * 0.34 : s * 0.30
        let boxRect = CGRect(x: cx - boxW / 2, y: cy + s * 0.01, width: boxW, height: boxH)

        let kraftGrad = Gradient(colors: [
            UnstuffTheme.kraft,
            UnstuffTheme.kraftDark
        ])
        ctx.fill(
            Path(roundedRect: boxRect, cornerRadius: s * 0.025),
            with: .linearGradient(kraftGrad, startPoint: CGPoint(x: boxRect.midX, y: boxRect.minY), endPoint: CGPoint(x: boxRect.midX, y: boxRect.maxY))
        )

        // Front tilted cardboard flap
        var frontFlap = Path()
        frontFlap.move(to: CGPoint(x: boxRect.minX, y: boxRect.minY))
        frontFlap.addLine(to: CGPoint(x: boxRect.maxX, y: boxRect.minY))
        frontFlap.addLine(to: CGPoint(x: boxRect.maxX - s * 0.06, y: boxRect.minY + s * 0.11))
        frontFlap.addLine(to: CGPoint(x: boxRect.minX + s * 0.06, y: boxRect.minY + s * 0.11))
        frontFlap.closeSubpath()
        ctx.fill(frontFlap, with: .color(Color(red: 0.87, green: 0.70, blue: 0.52)))

        // Packing tape strip on movingBox
        if shell == .movingBox {
            let tapeRect = CGRect(x: cx - s * 0.04, y: boxRect.maxY - s * 0.12, width: s * 0.08, height: s * 0.12)
            ctx.fill(Path(roundedRect: tapeRect, cornerRadius: 2), with: .color(Color(red: 0.93, green: 0.84, blue: 0.70).opacity(0.85)))
        }
    }

    // MARK: - Dramatic Guilty / Skipped Dark Box State

    private func drawDarkGuiltyBox(
        in ctx: inout GraphicsContext,
        cx: CGFloat,
        cy: CGFloat,
        s: CGFloat,
        breath: CGFloat,
        look: CGSize
    ) {
        let boxW = s * 0.58
        let boxH = s * 0.54
        let rect = CGRect(x: cx - boxW / 2, y: cy - boxH * 0.54, width: boxW, height: boxH)

        // Dark charcoal open box
        ctx.fill(Path(roundedRect: rect, cornerRadius: s * 0.03), with: .color(Color(red: 0.14, green: 0.15, blue: 0.18)))
        ctx.stroke(Path(roundedRect: rect, cornerRadius: s * 0.03), with: .color(Color(red: 0.30, green: 0.32, blue: 0.37)), lineWidth: s * 0.02)

        // Kip hiding low inside with giant dramatic teary eyes
        let by = rect.maxY - s * 0.11 + breath * 0.5
        let bodyRect = CGRect(x: cx - s * 0.17, y: by - s * 0.09, width: s * 0.34, height: s * 0.19)
        ctx.fill(Path(ellipseIn: bodyRect), with: .color(UnstuffTheme.coralDeep))

        let eyeR = s * 0.085
        for ex in [cx - s * 0.095, cx + s * 0.095] {
            let ey = by - s * 0.09
            let whiteRect = CGRect(x: ex - eyeR, y: ey - eyeR, width: eyeR * 2, height: eyeR * 2)
            ctx.fill(Path(ellipseIn: whiteRect), with: .color(.white))

            let pupilR = eyeR * 0.72
            let pupilRect = CGRect(x: ex - pupilR, y: ey - pupilR, width: pupilR * 2, height: pupilR * 2)
            ctx.fill(Path(ellipseIn: pupilRect), with: .color(Color(red: 0.10, green: 0.10, blue: 0.12)))

            // Double glossy puppy-eye catchlights
            let c1 = CGRect(x: ex - eyeR * 0.42, y: ey - eyeR * 0.45, width: eyeR * 0.42, height: eyeR * 0.42)
            let c2 = CGRect(x: ex + eyeR * 0.14, y: ey + eyeR * 0.12, width: eyeR * 0.22, height: eyeR * 0.22)
            ctx.fill(Path(ellipseIn: c1), with: .color(.white))
            ctx.fill(Path(ellipseIn: c2), with: .color(.white.opacity(0.85)))
        }

        // Tiny worried frown
        var frown = Path()
        frown.move(to: CGPoint(x: cx - s * 0.04, y: by + s * 0.03))
        frown.addQuadCurve(to: CGPoint(x: cx + s * 0.04, y: by + s * 0.03), control: CGPoint(x: cx, y: by - s * 0.01))
        ctx.stroke(frown, with: .color(Color(red: 0.12, green: 0.07, blue: 0.07)), style: StrokeStyle(lineWidth: s * 0.018, lineCap: .round))
    }
}

private struct CelebrationParticlesLayer: View {
    let time: TimeInterval
    let size: CGFloat

    var body: some View {
        Canvas { ctx, canvasSize in
            let cx = canvasSize.width * 0.5
            let cy = canvasSize.height * 0.32
            for i in 0..<10 {
                let phase = (time * 1.4 + Double(i) * 0.23).truncatingRemainder(dividingBy: 1.0)
                let angle = Double(i) * 0.628 + sin(time + Double(i)) * 0.25
                let spread = CGFloat(phase) * size * 0.36
                let x = cx + cos(angle) * spread * 0.9
                let y = cy - CGFloat(phase) * size * 0.34
                let r = max(1.5, (1.0 - CGFloat(phase)) * size * 0.034)
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                let color = i.isMultiple(of: 2) ? UnstuffTheme.coral : UnstuffTheme.gold
                ctx.fill(Path(ellipseIn: rect), with: .color(color.opacity(1.0 - phase)))
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }
}
