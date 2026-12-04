import AudioToolbox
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
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    func playKipBoop() {
        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.impactOccurred(intensity: 0.85)
    }

    func playSuccessChime() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        AudioServicesPlaySystemSound(1407)
    }

    /// Signature tactile rising sparkle -> crisp pop feedback paired with the Metal dissolve shader.
    func playDissolveBurst() {
        AudioServicesPlaySystemSound(1306)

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

            // Rising granular particle shimmer
            for i in 0..<6 {
                let time = Double(i) * 0.065
                let intensity = Float(0.32 + Double(i) * 0.11)
                let sharpness = Float(0.35 + Double(i) * 0.10)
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

            // Final airy pop at particle release
            events.append(
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.95),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85)
                    ],
                    relativeTime: 0.44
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
