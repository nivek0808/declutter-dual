import CoreHaptics
import Foundation
import UIKit

@MainActor
final class HapticsAndAudio {
    static let shared = HapticsAndAudio()

    private var engine: CHHapticEngine?

    private init() {
        prepareEngine()
    }

    private func prepareEngine() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let newEngine = try CHHapticEngine()
            newEngine.resetHandler = { [weak self] in
                Task { @MainActor in
                    try? self?.engine?.start()
                }
            }
            try newEngine.start()
            self.engine = newEngine
        } catch {
            self.engine = nil
        }
    }

    func playTap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        SoundEngine.shared.play(.softTap)
    }

    func playKipBoop() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.9)
        SoundEngine.shared.play(.kipChirp)
    }

    func playSuccessChime() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        SoundEngine.shared.play(.missionComplete)
    }

    func playMilestoneFanfare(shellUpgraded: Bool) {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        SoundEngine.shared.play(shellUpgraded ? .shellUpgrade : .milestoneFanfare)
    }

    func playReceiptPrint() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.6)
        SoundEngine.shared.play(.receiptPrint)
    }

    func playGuiltySigh() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        SoundEngine.shared.play(.guiltySigh)
    }

    /// Signature tactile rising sparkle -> crisp pop feedback paired with the 120Hz particle dissolve.
    func playDissolveBurst() {
        SoundEngine.shared.play(.dissolveSparkle)

        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            return
        }

        if engine == nil {
            prepareEngine()
        }

        do {
            try engine?.start()
            var events: [CHHapticEvent] = []

            for i in 0..<6 {
                let time = Double(i) * 0.062
                let intensity = Float(0.34 + Double(i) * 0.11)
                let sharpness = Float(0.38 + Double(i) * 0.10)
                let event = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
                    ],
                    relativeTime: time
                )
                events.append(event)
            }

            events.append(
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.96),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85)
                    ],
                    relativeTime: 0.42
                )
            )

            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine?.makePlayer(with: pattern)
            try player?.start(atTime: CHHapticTimeImmediate)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}
