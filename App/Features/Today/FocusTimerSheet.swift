import SwiftUI
import UnstuffCore

/// Calm, zero-distraction 2-Minute Focus Timer for "The 2-Minute Reset" (and any quick declutter sprint).
/// Helps users beat starting friction with Kip cheering beside a crisp circular countdown ring.
struct FocusTimerSheet: View {
    let shell: KipShellStage
    let activeIdeaTitle: String?
    let onSnapProof: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var totalSeconds: Int = 120
    @State private var remainingSeconds: Int = 120
    @State private var isRunning: Bool = true
    @State private var didFinish: Bool = false
    @State private var celebrationPulse: Int = 0

    private var progress: Double {
        guard totalSeconds > 0 else { return 1.0 }
        return min(1.0, max(0.0, Double(totalSeconds - remainingSeconds) / Double(totalSeconds)))
    }

    private var formattedTime: String {
        let mins = remainingSeconds / 60
        let secs = remainingSeconds % 60
        return String(format: "%d:%02d", mins, secs)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                VStack(spacing: 20) {
                    KipMascotView(
                        shell: shell,
                        mood: didFinish ? .celebrating : .eager,
                        size: 144,
                        celebrationPulse: celebrationPulse,
                        onTap: {
                            HapticsAndAudio.shared.playKipBoop()
                        }
                    )
                    .padding(.top, 4)

                    KipSpeechBubble(
                        text: didFinish
                            ? "2 minutes up! Snap your quick proof photo and enjoy the calm."
                            : (activeIdeaTitle.map { "Just 2 minutes on “\($0)” — stop when the chime rings!" }
                               ?? "Just 2 minutes — grab obvious clutter and stop when the chime rings!")
                    )

                    // Circular Countdown Ring
                    ZStack {
                        Circle()
                            .stroke(UnstuffTheme.cardBorder(for: colorScheme), lineWidth: 12)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(
                                didFinish ? UnstuffTheme.sage : UnstuffTheme.coral,
                                style: StrokeStyle(lineWidth: 12, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.25), value: progress)

                        VStack(spacing: 4) {
                            Text(didFinish ? "Done!" : formattedTime)
                                .font(.system(size: 44, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(didFinish ? UnstuffTheme.sage : UnstuffTheme.ink(for: colorScheme))
                                .contentTransition(.numericText())

                            Text(didFinish ? "2-MINUTE RESET COMPLETE" : (isRunning ? "TIDYING IN PROGRESS" : "PAUSED"))
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .tracking(0.8)
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        }
                    }
                    .frame(width: 186, height: 186)

                    if !didFinish {
                        HStack(spacing: 12) {
                            Button {
                                HapticsAndAudio.shared.playTap()
                                isRunning.toggle()
                            } label: {
                                Label(isRunning ? "Pause" : "Resume", systemImage: isRunning ? "pause.fill" : "play.fill")
                                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            }
                            .glassEffect(.regular.interactive(), in: Capsule())

                            Button {
                                HapticsAndAudio.shared.playTap()
                                totalSeconds += 60
                                remainingSeconds += 60
                            } label: {
                                Label("+1 Min", systemImage: "plus")
                                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 12)
                                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                            }
                            .glassEffect(.regular.interactive(), in: Capsule())
                        }
                    }

                    Spacer(minLength: 4)

                    Button {
                        HapticsAndAudio.shared.playTap()
                        dismiss()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(240))
                            onSnapProof()
                        }
                    } label: {
                        Label(
                            didFinish ? "Snap Proof Photo" : "I'm Done Early — Snap Proof",
                            systemImage: "camera.fill"
                        )
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(.white)
                    }
                    .glassEffect(.regular.tint(didFinish ? UnstuffTheme.sage : UnstuffTheme.coral).interactive(), in: Capsule())
                    .padding(.bottom, 10)
                }
                .padding(.horizontal, 24)
            }
            .navigationTitle("2-Minute Reset")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        HapticsAndAudio.shared.playTap()
                        dismiss()
                    }
                }
            }
            .task(id: isRunning) {
                guard isRunning && !didFinish else { return }
                while !Task.isCancelled && isRunning && remainingSeconds > 0 {
                    try? await Task.sleep(for: .seconds(1))
                    guard !Task.isCancelled && isRunning else { break }
                    if remainingSeconds > 0 {
                        remainingSeconds -= 1
                    }
                    if remainingSeconds == 0 {
                        didFinish = true
                        isRunning = false
                        celebrationPulse += 1
                        HapticsAndAudio.shared.playSuccessChime()
                    }
                }
            }
        }
    }
}
