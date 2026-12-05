@preconcurrency import AVFoundation
import Foundation
import Observation
import SwiftUI

enum UnstuffSound: CaseIterable, Sendable {
    case softTap
    case kipChirp
    case dissolveSparkle
    case missionComplete
    case milestoneFanfare
    case shellUpgrade
    case receiptPrint
    case guiltySigh

    var resourceName: String {
        switch self {
        case .softTap: "sfx_ui_tap"
        case .kipChirp: "sfx_kip_pop"
        case .dissolveSparkle: "sfx_dissolve"
        case .missionComplete: "sfx_day_complete"
        case .milestoneFanfare: "sfx_milestone"
        case .shellUpgrade: "sfx_milestone"
        case .receiptPrint: "sfx_receipt"
        case .guiltySigh: "sfx_sigh"
        }
    }
}

/// Studio-warm AVAudioEngine audio engine with:
/// - Seamless cozy acoustic kalimba & felt Rhodes background soundtrack loop
/// - Physically-modeled organic acoustic sound effects routed through warm EQ + room glue
/// - Smart coexistence with Spotify / Apple Music / Podcasts (`.playback` + `.mixWithOthers`)
/// - Independent in-app Background Music and Sound Effects toggles
@MainActor
@Observable
final class SoundEngine {
    static let shared = SoundEngine()

    private static let sfxEnabledKey = "unstuff.sound.enabled.v1"
    private static let musicEnabledKey = "unstuff.music.enabled.v1"
    private static let musicResourceName = "unstuff_bg_cozy"

    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.sfxEnabledKey)
        }
    }

    var musicEnabled: Bool {
        didSet {
            UserDefaults.standard.set(musicEnabled, forKey: Self.musicEnabledKey)
            if musicEnabled {
                startBackgroundMusicIfAllowed()
            } else {
                fadeOutAndStopMusic()
            }
        }
    }

    private let engine = AVAudioEngine()
    private let sfxMixer = AVAudioMixerNode()
    private let warmthEQ = AVAudioUnitEQ(numberOfBands: 1)
    private let roomReverb = AVAudioUnitReverb()
    private let musicPlayer = AVAudioPlayerNode()

    private var sfxPlayers: [AVAudioPlayerNode] = []
    private var nextPlayerIndex = 0
    private var buffers: [UnstuffSound: AVAudioPCMBuffer] = [:]
    private var musicBuffer: AVAudioPCMBuffer?

    private let sampleRate: Double = 44_100
    private let format: AVAudioFormat
    private let targetMusicVolume: Float = 0.28

    private var isAppActive = true
    private var musicFadeTask: Task<Void, Never>?
    private var isMusicScheduled = false

    private init() {
        if UserDefaults.standard.object(forKey: Self.sfxEnabledKey) == nil {
            self.isEnabled = true
        } else {
            self.isEnabled = UserDefaults.standard.bool(forKey: Self.sfxEnabledKey)
        }

        if UserDefaults.standard.object(forKey: Self.musicEnabledKey) == nil {
            self.musicEnabled = true
        } else {
            self.musicEnabled = UserDefaults.standard.bool(forKey: Self.musicEnabledKey)
        }

        self.format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        configureSession()
        setupEngine()
        loadAllAudioAssets()
        observeAudioInterruptions()
        startBackgroundMusicIfAllowed()
    }

    // MARK: - Public Controls

    func play(_ sound: UnstuffSound) {
        guard isEnabled, let buffer = buffers[sound], !sfxPlayers.isEmpty else { return }

        ensureEngineRunning()

        let player = sfxPlayers[nextPlayerIndex]
        nextPlayerIndex = (nextPlayerIndex + 1) % sfxPlayers.count

        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        player.play()
    }

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            isAppActive = true
            configureSession()
            ensureEngineRunning()
            startBackgroundMusicIfAllowed()
        case .inactive, .background:
            isAppActive = false
            fadeOutAndStopMusic(pauseEngineAfter: true)
        @unknown default:
            break
        }
    }

    func startBackgroundMusicIfAllowed() {
        guard isAppActive, musicEnabled, let buffer = musicBuffer else { return }
        // Politely yield background music if user is listening to Spotify, Apple Music, or Podcasts
        guard !AVAudioSession.sharedInstance().isOtherAudioPlaying else {
            fadeOutAndStopMusic()
            return
        }

        ensureEngineRunning()

        if !musicPlayer.isPlaying {
            musicPlayer.stop()
            musicPlayer.volume = 0.0
            musicPlayer.scheduleBuffer(buffer, at: nil, options: [.loops], completionHandler: nil)
            isMusicScheduled = true
            musicPlayer.play()
        }

        fadeMusic(to: targetMusicVolume, durationMs: 650, stopAtEnd: false, pauseEngineAtEnd: false)
    }

    func fadeOutAndStopMusic(pauseEngineAfter: Bool = false) {
        guard musicPlayer.isPlaying || isMusicScheduled else {
            if pauseEngineAfter && engine.isRunning {
                engine.pause()
            }
            return
        }
        fadeMusic(to: 0.0, durationMs: 320, stopAtEnd: true, pauseEngineAtEnd: pauseEngineAfter)
    }

    // MARK: - Engine Setup

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func ensureEngineRunning() {
        if !engine.isRunning {
            configureSession()
            try? engine.start()
        }
    }

    private func setupEngine() {
        // Gentle warm high-shelf EQ so all SFX feel soft, velvety, and modern
        let band = warmthEQ.bands[0]
        band.filterType = .highShelf
        band.frequency = 5_200
        band.gain = -2.5
        band.bypass = false

        // Subtle shared room glue
        roomReverb.loadFactoryPreset(.smallRoom)
        roomReverb.wetDryMix = 10

        engine.attach(sfxMixer)
        engine.attach(warmthEQ)
        engine.attach(roomReverb)
        engine.attach(musicPlayer)

        for _ in 0..<4 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: sfxMixer, format: format)
            sfxPlayers.append(node)
        }

        engine.connect(sfxMixer, to: warmthEQ, format: format)
        engine.connect(warmthEQ, to: roomReverb, format: format)
        engine.connect(roomReverb, to: engine.mainMixerNode, format: format)
        engine.connect(musicPlayer, to: engine.mainMixerNode, format: format)

        sfxMixer.outputVolume = 0.88
        musicPlayer.volume = 0.0
        engine.mainMixerNode.outputVolume = 0.90

        try? engine.start()
    }

    private func fadeMusic(
        to target: Float,
        durationMs: Int,
        stopAtEnd: Bool,
        pauseEngineAtEnd: Bool
    ) {
        musicFadeTask?.cancel()
        let startVol = musicPlayer.volume
        let steps = 16
        let stepNs = UInt64(max(12, durationMs / steps)) * 1_000_000

        musicFadeTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for step in 1...steps {
                if Task.isCancelled { return }
                let progress = Float(step) / Float(steps)
                self.musicPlayer.volume = startVol + (target - startVol) * progress
                try? await Task.sleep(nanoseconds: stepNs)
            }
            if Task.isCancelled { return }
            self.musicPlayer.volume = target
            if stopAtEnd {
                self.musicPlayer.stop()
                self.isMusicScheduled = false
            }
            if pauseEngineAtEnd && !self.isAppActive && self.engine.isRunning {
                self.engine.pause()
            }
        }
    }

    private func observeAudioInterruptions() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            guard
                let info = notification.userInfo,
                let rawType = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                let type = AVAudioSession.InterruptionType(rawValue: rawType)
            else { return }

            Task { @MainActor [weak self] in
                guard let self else { return }
                switch type {
                case .began:
                    self.fadeOutAndStopMusic()
                case .ended:
                    if self.isAppActive {
                        self.configureSession()
                        self.ensureEngineRunning()
                        self.startBackgroundMusicIfAllowed()
                    }
                @unknown default:
                    break
                }
            }
        }
    }

    // MARK: - Studio Asset Loading

    private func loadAllAudioAssets() {
        musicBuffer = loadBundledBuffer(named: Self.musicResourceName)
        for sound in UnstuffSound.allCases {
            if let loaded = loadBundledBuffer(named: sound.resourceName) {
                buffers[sound] = loaded
            }
        }
    }

    private func loadBundledBuffer(named name: String) -> AVAudioPCMBuffer? {
        let url = Bundle.main.url(forResource: name, withExtension: "wav")
            ?? Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Audio")
            ?? Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Resources/Audio")

        guard let url, let audioFile = try? AVAudioFile(forReading: url) else {
            return nil
        }

        let sourceFrameCount = AVAudioFrameCount(audioFile.length)
        guard sourceFrameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: audioFile.processingFormat, frameCapacity: sourceFrameCount)
        else {
            return nil
        }

        do {
            try audioFile.read(into: buffer)
            return buffer
        } catch {
            return nil
        }
    }
}
