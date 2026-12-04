@preconcurrency import AVFoundation
import Foundation
import Observation

enum UnstuffSound: CaseIterable, Sendable {
    case softTap
    case kipChirp
    case dissolveSparkle
    case missionComplete
    case milestoneFanfare
    case shellUpgrade
    case receiptPrint
    case guiltySigh
}

/// Duolingo-style synthesized AVAudioEngine soundscape.
/// Uses `.playback` + `.mixWithOthers` so playful feedback works cleanly even with the silent switch on
/// without interrupting Spotify/podcasts, controlled by an in-app Sound Effects toggle.
@MainActor
@Observable
final class SoundEngine {
    static let shared = SoundEngine()

    private static let enabledKey = "unstuff.sound.enabled.v1"

    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey)
        }
    }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayerIndex = 0
    private var buffers: [UnstuffSound: AVAudioPCMBuffer] = [:]
    private let sampleRate: Double = 44_100
    private let format: AVAudioFormat

    private init() {
        if UserDefaults.standard.object(forKey: Self.enabledKey) == nil {
            self.isEnabled = true
        } else {
            self.isEnabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        }

        self.format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        configureSession()
        setupEngine()
        synthesizeAllSounds()
    }

    func play(_ sound: UnstuffSound) {
        guard isEnabled, let buffer = buffers[sound], !players.isEmpty else { return }

        if !engine.isRunning {
            configureSession()
            try? engine.start()
        }

        let player = players[nextPlayerIndex]
        nextPlayerIndex = (nextPlayerIndex + 1) % players.count

        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        player.play()
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func setupEngine() {
        for _ in 0..<4 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players.append(node)
        }
        engine.mainMixerNode.outputVolume = 0.82
        try? engine.start()
    }

    // MARK: - Procedural Studio Sound Synthesis (Zero External Asset Bloat)

    private func synthesizeAllSounds() {
        buffers[.softTap] = makeToneSequence(
            duration: 0.09,
            notes: [
                SynthNote(freq: 620, start: 0.0, length: 0.065, gain: 0.22, harmonic2: 0.20, harmonic3: 0.05)
            ]
        )

        // Playful Kip marimba double-chirp + crisp tiny pincer click
        buffers[.kipChirp] = makeToneSequence(
            duration: 0.30,
            notes: [
                SynthNote(freq: 784.0, start: 0.00, length: 0.11, gain: 0.34, harmonic2: 0.28, harmonic3: 0.10, glideTo: 880.0),
                SynthNote(freq: 1046.5, start: 0.085, length: 0.16, gain: 0.38, harmonic2: 0.22, harmonic3: 0.08, glideTo: 1174.7),
                SynthNote(freq: 2100.0, start: 0.19, length: 0.035, gain: 0.14, harmonic2: 0.10, harmonic3: 0.0)
            ]
        )

        // Signature sparkling ascending pentatonic dissolve + airy whoosh + warm release pop
        buffers[.dissolveSparkle] = makeDissolveBuffer()

        // Joyful Duolingo-inspired 4-note acoustic chime arpeggio (C5 -> E5 -> G5 -> C6)
        buffers[.missionComplete] = makeToneSequence(
            duration: 0.72,
            notes: [
                SynthNote(freq: 523.25, start: 0.00, length: 0.20, gain: 0.34, harmonic2: 0.26, harmonic3: 0.08),
                SynthNote(freq: 659.25, start: 0.09, length: 0.22, gain: 0.36, harmonic2: 0.26, harmonic3: 0.08),
                SynthNote(freq: 783.99, start: 0.18, length: 0.24, gain: 0.38, harmonic2: 0.28, harmonic3: 0.10),
                SynthNote(freq: 1046.50, start: 0.27, length: 0.42, gain: 0.42, harmonic2: 0.30, harmonic3: 0.12),
                SynthNote(freq: 1318.51, start: 0.30, length: 0.38, gain: 0.18, harmonic2: 0.15, harmonic3: 0.05)
            ]
        )

        // Triumphant milestone / weekly streak celebration fanfare
        buffers[.milestoneFanfare] = makeToneSequence(
            duration: 1.05,
            notes: [
                SynthNote(freq: 523.25, start: 0.00, length: 0.22, gain: 0.32, harmonic2: 0.25, harmonic3: 0.10),
                SynthNote(freq: 659.25, start: 0.09, length: 0.22, gain: 0.34, harmonic2: 0.25, harmonic3: 0.10),
                SynthNote(freq: 783.99, start: 0.18, length: 0.24, gain: 0.36, harmonic2: 0.25, harmonic3: 0.10),
                SynthNote(freq: 987.77, start: 0.27, length: 0.26, gain: 0.34, harmonic2: 0.22, harmonic3: 0.08),
                SynthNote(freq: 1046.50, start: 0.36, length: 0.62, gain: 0.42, harmonic2: 0.32, harmonic3: 0.14),
                SynthNote(freq: 1318.51, start: 0.38, length: 0.60, gain: 0.24, harmonic2: 0.20, harmonic3: 0.08),
                SynthNote(freq: 1567.98, start: 0.42, length: 0.56, gain: 0.20, harmonic2: 0.16, harmonic3: 0.06)
            ]
        )

        // Magical shimmer chord swell for Shell Evolution upgrades
        buffers[.shellUpgrade] = makeToneSequence(
            duration: 1.15,
            notes: [
                SynthNote(freq: 440.00, start: 0.00, length: 0.85, gain: 0.22, harmonic2: 0.30, harmonic3: 0.12),
                SynthNote(freq: 554.37, start: 0.10, length: 0.85, gain: 0.24, harmonic2: 0.30, harmonic3: 0.12),
                SynthNote(freq: 659.25, start: 0.20, length: 0.85, gain: 0.26, harmonic2: 0.28, harmonic3: 0.12),
                SynthNote(freq: 880.00, start: 0.32, length: 0.78, gain: 0.30, harmonic2: 0.25, harmonic3: 0.10),
                SynthNote(freq: 1318.51, start: 0.46, length: 0.65, gain: 0.22, harmonic2: 0.20, harmonic3: 0.08)
            ]
        )

        // Retro thermal printer mechanical zzzt-chk!
        buffers[.receiptPrint] = makeReceiptBuffer()

        // Gentle playful descending sigh (E4 -> C4)
        buffers[.guiltySigh] = makeToneSequence(
            duration: 0.55,
            notes: [
                SynthNote(freq: 392.0, start: 0.00, length: 0.22, gain: 0.28, harmonic2: 0.20, harmonic3: 0.04, glideTo: 349.2),
                SynthNote(freq: 329.6, start: 0.20, length: 0.32, gain: 0.30, harmonic2: 0.18, harmonic3: 0.04, glideTo: 261.6)
            ]
        )
    }

    private struct SynthNote {
        let freq: Double
        let start: Double
        let length: Double
        let gain: Double
        let harmonic2: Double
        let harmonic3: Double
        var glideTo: Double? = nil
    }

    private func makeToneSequence(duration: Double, notes: [SynthNote]) -> AVAudioPCMBuffer {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let left = buffer.floatChannelData![0]
        let right = buffer.floatChannelData![1]

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            var sample: Double = 0

            for note in notes {
                let local = t - note.start
                guard local >= 0, local < note.length else { continue }
                let norm = local / note.length
                // Smooth 5ms attack + warm acoustic exponential decay
                let attack = min(1.0, local / 0.006)
                let decay = exp(-norm * 4.6) * (1.0 - pow(norm, 5.0))
                let env = attack * decay

                let targetFreq = note.glideTo ?? note.freq
                let currentFreq = note.freq + (targetFreq - note.freq) * norm
                let phase = 2.0 * .pi * currentFreq * local
                let wave = sin(phase)
                    + note.harmonic2 * sin(phase * 2.0)
                    + note.harmonic3 * sin(phase * 3.0)

                sample += wave * env * note.gain
            }

            let clamped = Float(max(-0.92, min(0.92, sample)))
            left[i] = clamped
            right[i] = clamped
        }

        return buffer
    }

    private func makeDissolveBuffer() -> AVAudioPCMBuffer {
        let duration = 0.62
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let left = buffer.floatChannelData![0]
        let right = buffer.floatChannelData![1]

        let sparkleFreqs: [Double] = [523.25, 587.33, 659.25, 783.99, 880.00, 1046.50]
        var noiseSeed: UInt64 = 0x9E3779B97F4A7C15
        var lpState: Double = 0

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            var sL: Double = 0
            var sR: Double = 0

            // Soft airy upward whoosh (filtered deterministic noise)
            noiseSeed = noiseSeed &* 6364136223846793005 &+ 1442695040888963407
            let white = (Double((noiseSeed >> 33) & 0xFFFF) / 32768.0) - 1.0
            let cutoff = min(0.28, 0.03 + (t / duration) * 0.25)
            lpState += cutoff * (white - lpState)
            let whooshEnv = sin(min(1.0, t / 0.46) * .pi) * 0.14
            sL += lpState * whooshEnv
            sR += lpState * whooshEnv

            // Sparkling ascending pentatonic chimes panned gently across stereo field
            for (idx, freq) in sparkleFreqs.enumerated() {
                let start = Double(idx) * 0.058
                let length = 0.24
                let local = t - start
                guard local >= 0, local < length else { continue }
                let norm = local / length
                let env = min(1.0, local / 0.004) * exp(-norm * 5.2)
                let tone = (sin(2.0 * .pi * freq * local) + 0.25 * sin(4.0 * .pi * freq * local)) * env * 0.26
                let pan = 0.35 + (Double(idx) / Double(sparkleFreqs.count - 1)) * 0.30
                sL += tone * (1.0 - pan) * 1.4
                sR += tone * pan * 1.4
            }

            // Crisp warm pop right as particles release
            let popStart = 0.42
            let popLocal = t - popStart
            if popLocal >= 0 && popLocal < 0.12 {
                let norm = popLocal / 0.12
                let popFreq = 920.0 + norm * 320.0
                let popEnv = min(1.0, popLocal / 0.003) * exp(-norm * 7.0)
                let pop = sin(2.0 * .pi * popFreq * popLocal) * popEnv * 0.32
                sL += pop
                sR += pop
            }

            left[i] = Float(max(-0.92, min(0.92, sL)))
            right[i] = Float(max(-0.92, min(0.92, sR)))
        }
        return buffer
    }

    private func makeReceiptBuffer() -> AVAudioPCMBuffer {
        let duration = 0.32
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let left = buffer.floatChannelData![0]
        let right = buffer.floatChannelData![1]

        var seed: UInt64 = 0xCAFEBABE12345678
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            seed = seed &* 2862933555777941757 &+ 3037000493
            let noise = (Double((seed >> 33) & 0xFFFF) / 32768.0) - 1.0

            // 6 rapid thermal ratchet ticks + crisp paper tear pop
            let pulse = sin(2.0 * .pi * 24.0 * t) > 0.35 ? 1.0 : 0.0
            let env = (t < 0.22) ? (pulse * 0.16) : 0.0
            var sample = noise * env

            if t >= 0.24 && t < 0.30 {
                let local = (t - 0.24) / 0.06
                sample += sin(2.0 * .pi * 1250.0 * (t - 0.24)) * exp(-local * 7.5) * 0.22
            }

            let val = Float(max(-0.9, min(0.9, sample)))
            left[i] = val
            right[i] = val
        }
        return buffer
    }
}
