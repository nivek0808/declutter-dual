import SwiftUI

/// Interactive swipe-up-to-unstuff card wrapper powered by DissolveShader.metal
/// with full Reduce Motion accessibility fallback and Kip eye-tracking hook.
struct DissolveCardView<Content: View>: View {
    let onDragChanged: (CGSize) -> Void
    let onDissolveCompleted: () -> Void
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGSize = .zero
    @State private var dissolveProgress: Double = 0
    @State private var isDissolving = false

    private let triggerThreshold: CGFloat = -95

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            content()
                .frame(width: size.width, height: size.height)
                .offset(y: isDissolving ? min(dragOffset.height, -40) : dragOffset.height)
                .rotationEffect(.degrees(Double(dragOffset.width) * 0.03))
                .scaleEffect(isDissolving && reduceMotion ? 0.92 : 1.0)
                .opacity(isDissolving && reduceMotion ? (1.0 - dissolveProgress) : 1.0)
                .modifier(
                    MetalDissolveModifier(
                        enabled: !reduceMotion && dissolveProgress > 0,
                        size: size,
                        progress: dissolveProgress
                    )
                )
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
    }

    func triggerDissolve() {
        guard !isDissolving else { return }
        isDissolving = true
        HapticsAndAudio.shared.playDissolveBurst()

        withAnimation(.easeIn(duration: reduceMotion ? 0.28 : 0.56)) {
            dissolveProgress = 1.0
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 580))
            onDissolveCompleted()
        }
    }
}

private struct MetalDissolveModifier: ViewModifier {
    let enabled: Bool
    let size: CGSize
    let progress: Double

    func body(content: Content) -> some View {
        if enabled {
            content.layerEffect(
                ShaderLibrary.dissolveEffect(
                    .float2(Float(size.width), Float(size.height)),
                    .float(Float(progress))
                ),
                maxSampleOffset: CGSize(width: 90, height: 150)
            )
        } else {
            content
        }
    }
}
