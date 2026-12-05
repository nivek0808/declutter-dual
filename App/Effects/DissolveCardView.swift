import SwiftUI

/// Interactive swipe-up-to-unstuff card wrapper powered by a 120Hz hardware-accelerated
/// SwiftUI Canvas particle dispersion burst (with full Reduce Motion fallback & Kip eye-tracking hook).
struct DissolveCardView<Content: View>: View {
    var externalTriggerPulse: Int = 0
    let onDragChanged: (CGSize) -> Void
    let onDissolveCompleted: () -> Void
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    @State private var dissolveStartTime: Date?
    @State private var isDissolving = false
    @State private var particles: [DissolveParticle] = []

    private let triggerThreshold: CGFloat = -95

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack {
                // Underlying swipeable card (shrinks & dissolves out cleanly as particles erupt)
                content()
                    .frame(width: size.width, height: size.height)
                    .offset(y: isDissolving ? min(dragOffset.height, -46) : dragOffset.height)
                    .rotationEffect(.degrees(Double(dragOffset.width) * 0.03))
                    .scaleEffect(isDissolving ? (reduceMotion ? 0.92 : 0.86) : 1.0)
                    .opacity(isDissolving ? 0.0 : 1.0)
                    .blur(radius: isDissolving && !reduceMotion ? 10 : 0)
                    .animation(.easeOut(duration: reduceMotion ? 0.28 : 0.24), value: isDissolving)

                // 120Hz Luminous Warm-Coral Particle Dispersion Layer
                if let startTime = dissolveStartTime, !reduceMotion {
                    TimelineView(.animation(minimumInterval: 1.0 / 120.0)) { timeline in
                        let elapsed = timeline.date.timeIntervalSince(startTime)
                        let progress = min(1.0, max(0.0, elapsed / 0.58))

                        Canvas { ctx, canvasSize in
                            for p in particles {
                                let localP = min(1.0, max(0.0, (progress - p.delay) / max(0.25, 1.0 - p.delay)))
                                guard localP > 0, localP < 1 else { continue }

                                let easeOut = 1.0 - pow(1.0 - localP, 2.4)
                                let swirl = sin(localP * .pi * 2.2 + p.phase) * p.swirlAmp
                                let x = p.origin.x * canvasSize.width + p.vx * easeOut + swirl
                                let y = p.origin.y * canvasSize.height + p.vy * (localP * localP) - 24 * easeOut

                                let alpha = (1.0 - smoothstep(0.50, 1.0, localP)) * p.maxOpacity
                                let radius = p.radius * (1.0 - localP * 0.55)
                                let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)

                                ctx.fill(Path(ellipseIn: rect), with: .color(p.color.opacity(alpha)))
                            }
                        }
                        .drawingGroup()
                        .allowsHitTesting(false)
                    }
                    .frame(width: size.width, height: size.height)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        guard !isDissolving else { return }
                        let upwardOnly = CGSize(
                            width: value.translation.width * 0.35,
                            height: min(24, value.translation.height)
                        )
                        dragOffset = upwardOnly
                        onDragChanged(upwardOnly)
                    }
                    .onEnded { value in
                        guard !isDissolving else { return }
                        if value.translation.height < triggerThreshold || value.predictedEndTranslation.height < -170 {
                            triggerDissolve()
                        } else {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                dragOffset = .zero
                            }
                            onDragChanged(.zero)
                        }
                    }
            )
        }
        .onChange(of: externalTriggerPulse) { _, newValue in
            if newValue > 0 {
                triggerDissolve()
            }
        }
    }

    func triggerDissolve() {
        guard !isDissolving else { return }
        particles = DissolveParticle.makeBurst(count: 140)
        dissolveStartTime = Date()
        isDissolving = true
        HapticsAndAudio.shared.playDissolveBurst()

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 590))
            onDissolveCompleted()
        }
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        let t = min(1.0, max(0.0, (x - edge0) / (edge1 - edge0)))
        return t * t * (3.0 - 2.0 * t)
    }
}

private struct DissolveParticle: Sendable {
    let origin: CGPoint
    let vx: CGFloat
    let vy: CGFloat
    let swirlAmp: CGFloat
    let phase: Double
    let radius: CGFloat
    let delay: Double
    let maxOpacity: Double
    let color: Color

    static func makeBurst(count: Int) -> [DissolveParticle] {
        let palette: [Color] = [
            UnstuffTheme.coral,
            UnstuffTheme.coralDeep,
            UnstuffTheme.gold,
            UnstuffTheme.kraft,
            Color(red: 1.0, green: 0.72, blue: 0.62)
        ]

        return (0..<count).map { idx in
            let nx = Double.random(in: 0.08...0.92)
            let ny = Double.random(in: 0.12...0.88)
            return DissolveParticle(
                origin: CGPoint(x: nx, y: ny),
                vx: CGFloat.random(in: -75...75),
                vy: CGFloat.random(in: -230 ... -95),
                swirlAmp: CGFloat.random(in: 4...18),
                phase: Double.random(in: 0...(Double.pi * 2)),
                radius: CGFloat.random(in: 2.4...6.8),
                // Upper edge dissolves slightly before the bottom edge for an organic upward sweep
                delay: ny * 0.24,
                maxOpacity: Double.random(in: 0.75...1.0),
                color: palette[idx % palette.count]
            )
        }
    }
}
