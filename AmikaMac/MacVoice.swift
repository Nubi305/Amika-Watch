// The microphone and the speaker. Recording only happens between a press and a release of the hotkey or the Talk
// button; the samples stay in memory, go to the Bridge on this Mac, and are dropped.
import AVFoundation
import AmikaCore

/// Collects the microphone's samples while the user holds the key. Not on the main actor: the audio thread calls in.
final class MacRecorder: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var samples: [Float] = []
    private var sampleRate: Double = 48_000
    private var running = false

    struct Take: Sendable {
        var pcm: Data
        var seconds: Double
        var peak: Double
    }

    static func permission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
        default: return false
        }
    }

    func start() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // No input device: installing a tap with a 0 Hz format raises an Objective-C exception.
        guard format.sampleRate > 0, format.channelCount > 0 else { throw MacRecorderError.noInput }
        lock.withLock {
            samples = []
            sampleRate = format.sampleRate > 0 ? format.sampleRate : 48_000
            running = true
        }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 2_048, format: format) { [weak self] buffer, _ in self?.consume(buffer) }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            lock.withLock { running = false }
            throw error
        }
    }

    private func consume(_ buffer: AVAudioPCMBuffer) {
        guard let channel = buffer.floatChannelData?[0] else { return }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return }
        let chunk = Array(UnsafeBufferPointer(start: channel, count: count))
        lock.withLock {
            // A key held for minutes is cut at the limit; what was said until then is still sent.
            if running, Double(samples.count) / sampleRate < MacTalk.maximumSeconds { samples.append(contentsOf: chunk) }
        }
    }

    /// Stops and returns what was said as the Bridge's 16-bit mono PCM. Nothing is kept afterwards.
    func stop() -> Take {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        let (taken, rate): ([Float], Double) = lock.withLock {
            let copy = samples
            samples = []
            running = false
            return (copy, sampleRate)
        }
        let peak = Double(taken.reduce(Float(0)) { max($0, abs($1)) })
        let resampled = MacTalk.resample(taken, from: rate)
        return Take(pcm: MacTalk.pcm16(resampled), seconds: Double(taken.count) / rate, peak: peak)
    }
}

/// Plays her voice from memory and reports how loud it is right now, so her mouth can follow.
@MainActor
final class MacPlayer {
    private var player: AVAudioPlayer?
    private var watcher: Task<Void, Never>?

    var isPlaying: Bool { player?.isPlaying ?? false }
    /// How far into the sentence playing now, in seconds; nil when none is playing (the Stop's played_ms).
    var position: TimeInterval? {
        guard let player, player.isPlaying else { return nil }
        return player.currentTime
    }

    /// Plays 16-bit PCM (`sampleRate` Hz, mono) or a WAV file's bytes. `level` gets 0...1 about 30 times a second;
    /// the call returns when she has finished or was stopped.
    func play(pcm: Data? = nil, wav: Data? = nil, sampleRate: Int = AudioFormat.sampleRate, level: @escaping @MainActor (Double) -> Void) async {
        stop()
        guard let data = wav ?? pcm.map({ WAV.wrap(pcm: $0, sampleRate: sampleRate) }),
              let player = try? AVAudioPlayer(data: data) else { return }
        self.player = player
        player.isMeteringEnabled = true
        // Her mouth (Shared/AliveAvatar.swift VoiceMouth): the reply's samples are analysed before they play, and the
        // face reads the shape at the player's own position. An hourly WAV is not analysed: she flaps gently.
        let voice = VoiceMouth.shared
        voice.begin()
        if wav == nil, let pcm, sampleRate == AudioFormat.sampleRate {
            voice.append(pcm)
            voice.finish()
            voice.position = { [weak player] in player.flatMap { $0.isPlaying ? $0.currentTime : nil } }
        }
        guard player.play() else {
            self.player = nil
            voice.stop()
            return
        }
        voice.playing()
        let task = Task { @MainActor [weak self] in
            var mouth = 0.0
            while let current = self?.player, current === player, current.isPlaying, !Task.isCancelled {
                current.updateMeters()
                mouth = MacTalk.smoothedMouth(previous: mouth, target: MacTalk.mouthOpen(decibels: Double(current.averagePower(forChannel: 0))))
                level(mouth)
                try? await Task.sleep(for: .milliseconds(33))
            }
            level(0)
        }
        watcher = task
        await task.value
        if self.player === player {
            self.player = nil
            VoiceMouth.shared.stop()
        }
    }

    /// Talking over her stops her at once.
    func stop() {
        player?.stop()
        player = nil
        VoiceMouth.shared.stop()
        watcher?.cancel()
        watcher = nil
    }
}

enum MacRecorderError: Error {
    case noInput
}
