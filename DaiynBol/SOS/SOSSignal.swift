import AVFoundation
import SwiftUI
import UIKit

/// Plays "SOS" in Morse code (· · · — — — · · ·) with the flashlight, a loud tone,
/// the screen and vibration. Starts ONLY when the user presses the button.
/// Nothing is recorded or sent anywhere.
@MainActor
final class SOSSignal: ObservableObject {
    @Published private(set) var isRunning = false
    /// true while a dot or dash is "on" — the screen follows this.
    @Published private(set) var isLit = false
    @Published private(set) var startedAt: Date?

    // What to use. Kept only while the app runs.
    @Published var useLight = true
    @Published var useSound = true
    @Published var useScreen = true
    @Published var useVibration = true

    /// One Morse unit. 0.25 s keeps the screen below 3 flashes a second
    /// (WCAG 2.3.1, safer for people with photosensitive epilepsy).
    private let unit: UInt64 = 250_000_000

    /// (on, length in units) for one "SOS" and the pause after it.
    private static let pattern: [(Bool, UInt64)] = {
        var p: [(Bool, UInt64)] = []
        let letters: [[UInt64]] = [[1, 1, 1], [3, 3, 3], [1, 1, 1]]
        for (li, letter) in letters.enumerated() {
            for (si, len) in letter.enumerated() {
                p.append((true, len))
                if si < letter.count - 1 { p.append((false, 1)) }
            }
            p.append((false, li < letters.count - 1 ? 3 : 7))
        }
        return p
    }()

    private var task: Task<Void, Never>?
    private let tone = Tone()

    static var hasTorch: Bool {
        AVCaptureDevice.default(for: .video)?.hasTorch ?? false
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        startedAt = .now
        UIApplication.shared.isIdleTimerDisabled = true // keep the screen on
        if useSound { tone.prepare() }
        task = Task { [weak self] in
            while let self, !Task.isCancelled {
                for (on, len) in Self.pattern {
                    if Task.isCancelled { break }
                    self.set(on: on)
                    try? await Task.sleep(nanoseconds: len * self.unit)
                }
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        set(on: false)
        tone.stop()
        isRunning = false
        startedAt = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func set(on: Bool) {
        isLit = on && useScreen
        if useLight { Torch.set(on) } else { Torch.set(false) }
        if useSound { tone.set(on) } else { tone.set(false) }
        if on && useVibration { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
    }
}

// MARK: - Flashlight

enum Torch {
    static func set(_ on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            if on {
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }
            device.unlockForConfiguration()
        } catch {
            // Torch busy (e.g. camera in use) — keep going with sound and screen.
        }
    }
}

// MARK: - Tone

/// A high, whistle-like tone (2.8 kHz carries well through rubble and noise).
/// Generated in code, so the app ships no sound files.
private final class Tone {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var ready = false

    func prepare() {
        guard !ready else { return }
        let session = AVAudioSession.sharedInstance()
        // .playback = sounds even when the phone is on silent.
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)

        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        let frames = AVAudioFrameCount(44_100 / 10) // 0.1 s, whole number of waves
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        buffer.frameLength = frames
        let freq = 2800.0
        for i in 0..<Int(frames) {
            buffer.floatChannelData![0][i] = Float(sin(2 * .pi * freq * Double(i) / 44_100)) * 0.9
        }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        do { try engine.start() } catch { return }
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        player.volume = 0
        player.play()
        ready = true
    }

    func set(_ on: Bool) {
        guard ready else { return }
        player.volume = on ? 1 : 0
    }

    func stop() {
        guard ready else { return }
        player.stop()
        engine.stop()
        engine.detach(player)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        ready = false
    }
}
