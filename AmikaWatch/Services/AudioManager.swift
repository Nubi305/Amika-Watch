// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import AmikaCore

/// Mic in, her voice out, on the Watch (spec 4.6, 22.3, 22.4). PCM stays in memory; nothing is written to disk.
/// The recorder runs its tap on the audio thread, so it lives outside the main actor.
final class MicRecorder: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var converter: AVAudioConverter?
    private var pending = Data()
    /// VAD and the level meter (AmikaCore VoiceActivity: the meter is held still for the first second).
    private var activity = VoiceActivity(startedAt: 0)
    /// D-47: the upload is 16 kHz mono PCM16. The mic runs at the hardware's own rate (the input node's tap must use
    /// its format), and AVAudioConverter does the sample-rate conversion only, as it already did to 24 kHz before;
    /// AlwaysListeningEngine records its wake snippets at 16 kHz the same way.
    private let output = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(AudioFormat.uploadSampleRate),
                                       channels: 1, interleaved: true)!

    /// Called with each full `AudioFormat.uploadChunkBytes` (6,400-byte, 0.2 s) chunk, on the audio thread.
    var onChunk: (@Sendable (Data) -> Void)?
    /// Called once after 1.5 s of silence following speech (spec 4.6 VAD).
    var onSilence: (@Sendable () -> Void)?
    /// The mic level, 0...1, for the meter; on the audio thread.
    var onLevel: (@Sendable (Double) -> Void)?

    func start() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AmikaAudioError.noMicrophone }
        converter = AVAudioConverter(from: format, to: output)
        lock.withLock {
            pending = Data()
            activity = VoiceActivity(startedAt: Date().timeIntervalSince1970)
        }
        input.installTap(onBus: 0, bufferSize: 1_024, format: format) { [weak self] buffer, _ in
            self?.consume(buffer)
        }
        engine.prepare()
        try engine.start()
    }

    /// Stops and returns whatever is left (the final, possibly short, chunk).
    func stop() -> Data {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        return lock.withLock {
            let rest = pending
            pending = Data()
            return rest
        }
    }

    private func consume(_ buffer: AVAudioPCMBuffer) {
        guard let converter else { return }
        let ratio = output.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let converted = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return }
        let input = OneShotInput(buffer)
        var error: NSError?
        let status = converter.convert(to: converted, error: &error) { _, inputStatus in input.take(inputStatus) }
        guard status != .error, error == nil, let samples = converted.int16ChannelData?[0], converted.frameLength > 0 else { return }
        let count = Int(converted.frameLength)
        let bytes = Data(bytes: samples, count: count * 2)
        var peak: Int32 = 0
        for i in 0..<count { peak = max(peak, abs(Int32(samples[i]))) }

        var ready: [Data] = []
        var reading = VoiceActivity.Reading(level: 0, speechEnded: false)
        lock.withLock {
            reading = activity.feed(peak: peak, at: Date().timeIntervalSince1970)
            pending.append(bytes)
            while pending.count >= AudioFormat.uploadChunkBytes {
                ready.append(pending.prefix(AudioFormat.uploadChunkBytes))
                pending.removeFirst(AudioFormat.uploadChunkBytes)
            }
        }
        for chunk in ready { onChunk?(Data(chunk)) }
        onLevel?(reading.level)
        if reading.speechEnded { onSilence?() }
    }
}

/// Hands the converter one buffer, then "no data now". A class, because the converter's input block may not
/// capture and mutate a local variable under Swift 6.
private final class OneShotInput: @unchecked Sendable {
    private var buffer: AVAudioPCMBuffer?

    init(_ buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }

    func take(_ status: UnsafeMutablePointer<AVAudioConverterInputStatus>) -> AVAudioBuffer? {
        guard let buffer else {
            status.pointee = .noDataNow
            return nil
        }
        self.buffer = nil
        status.pointee = .haveData
        return buffer
    }
}

enum AmikaAudioError: Error {
    case noMicrophone
}

/// Her voice: streamed PCM chunks played gaplessly, or the system voice when the Bridge sent no audio.
@MainActor
final class VoicePlayer: NSObject {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(AudioFormat.replySampleRate),
                                       channels: 1, interleaved: false)!
    /// The system voice with her mouth on it (Shared/MouthSpeech.swift).
    private let speech = MouthSpeech()
    private var scheduled = 0
    private var finishedScheduling = false
    /// Bumped by reset(): a reply whose voice lookup ends after a stop is not spoken (speak waits for the lookup).
    private var speakTurn = 0
    var onFinished: (@MainActor () -> Void)?
    var onFailed: (@MainActor () -> Void)?
    var volume: Float = 1 { didSet { node.volume = volume } }

    override init() {
        super.init()
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        speech.delegate = self
    }

    /// Spec 22.4: play-and-record, so she can be heard while the mic is ready. Routes to AirPods when connected.
    /// `.allowBluetoothA2DP` (watchOS 3+): her voice may go to AirPods while the mic stays the Watch's. Apple documents
    /// it as required for A2DP output with playAndRecord; whether watchOS also routes without it: not documented, not
    /// measured. `.defaultToSpeaker` does not exist on watchOS (docs/VOICE.md, AirPods).
    static func activateSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetoothA2DP])
        try session.setActive(true)
    }

    static func deactivateSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func reset() {
        node.stop()
        speech.stopSpeaking(at: .immediate)
        speakTurn += 1
        scheduled = 0
        framesAtPause = 0
        finishedScheduling = false
        VoiceMouth.shared.stop()  // alive (D-27): her mouth closes with her voice
    }

    /// Lip-sync (D-27): the face reads the node's play position; the analysed track runs ahead of it.
    private func startMouth() {
        let mouth = VoiceMouth.shared
        mouth.begin()
        mouth.outputLatency = AVAudioSession.sharedInstance().outputLatency
        mouth.position = { [weak self] in
            guard let self, self.node.isPlaying, let nodeTime = self.node.lastRenderTime,
                  let playerTime = self.node.playerTime(forNodeTime: nodeTime), playerTime.sampleRate > 0 else { return nil }
            return Double(playerTime.sampleTime) / playerTime.sampleRate
        }
    }

    /// Plays 16-bit PCM chunks in order; `isLast` marks the end of her reply.
    func enqueue(_ chunks: [Data], isLast: Bool) {
        do {
            if !engine.isRunning { try engine.start() }
            if scheduled == 0 {
                if node.isPlaying { VoiceMouth.shared.alignToPosition() } else { startMouth() }
            }
            for chunk in chunks {
                guard let buffer = floatBuffer(from: chunk) else { continue }
                VoiceMouth.shared.append(chunk)
                scheduled += 1
                // The completion comes on a player thread: @Sendable, and it hops (docs/ISOLATION.md).
                node.scheduleBuffer(buffer) { @Sendable [weak self] in
                    Task { @MainActor in self?.bufferDone() }
                }
            }
            if isLast {
                finishedScheduling = true
                VoiceMouth.shared.finish()
            }
            if !node.isPlaying { node.play() }
            // The end with nothing left playing (a lost last chunk was skipped): finished now, not never (review B2).
            if isLast, scheduled <= 0 {
                VoiceMouth.shared.ended()
                onFinished?()
            }
        } catch {
            onFailed?()
        }
    }

    /// Spec 4.6 fallback: no audio from the Bridge, so the system voice reads her text. Never silent.
    /// The voice is looked up off main (SystemVoice): the lookup held main for 34 s on CI (lead run 47172303568).
    func speak(_ text: String, speed: VoiceSpeed) {
        let turn = speakTurn
        SystemVoice.withEnglish { [weak self] voice in
            guard let self, self.speakTurn == turn else { return }  // stopped while the voice was looked up
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = voice
            utterance.rate = speed.speechRate
            utterance.volume = self.volume  // Settings > Volume (watch-screens)
            self.speech.speak(utterance)
        }
    }

    func stop() {
        reset()
        onFinished?()
    }

    // Voice at :00 follow-up (spec 16.4-e): AirPods lost mid-reply pause her until the user picks the Watch speaker.
    var isSpeaking: Bool { node.isPlaying || speech.isSpeaking }
    /// The system voice is reading her text (no voice of hers came).
    var readsText: Bool { speech.isSpeaking }
    /// Samples of her voice the node has played since it started (round 10, WatchHeardWords); while a route change
    /// holds her paused (AirPods lost mid-reply), what had played when she paused (fable-review-app round 6: a Stop
    /// then counted 0 and a partly heard turn was forgotten); 0 when nothing played. Read before `stop()`/`reset()`: stopping the node loses it. The node's clock also runs while it waits
    /// for a late chunk, so this may count a little ahead (not measured on a Watch).
    /// Int64 (AVAudioFramePosition): `Int` is 32 bits on the Watch (arm64_32), and a Double past it would trap.
    var playedFrames: Int64 {
        guard node.isPlaying else { return framesAtPause }
        guard let nodeTime = node.lastRenderTime, let playerTime = node.playerTime(forNodeTime: nodeTime),
              playerTime.sampleRate > 0 else { return 0 }
        let frames = Double(playerTime.sampleTime) / playerTime.sampleRate * Double(AudioFormat.replySampleRate)
        guard frames.isFinite, frames > 0 else { return 0 }
        return frames >= Double(Int64.max / 2) ? Int64.max / 2 : Int64(frames)
    }

    /// What had played when a route change paused her (`playedFrames` while paused); reset with the turn.
    private var framesAtPause: Int64 = 0

    func pauseForRoute() {
        if node.isPlaying { framesAtPause = playedFrames; node.pause() }
        if speech.isSpeaking { speech.pauseSpeaking(at: .word) }
    }

    /// Continues where she paused, on whatever output the system now uses (the Watch speaker).
    func resumeAfterRoute() {
        if speech.isPaused { speech.continueSpeaking() }
        guard scheduled > 0 else { return }
        do {
            if !engine.isRunning { try engine.start() }  // a route change can stop the engine
            node.play()
        } catch {
            onFailed?()
        }
    }

    private func bufferDone() {
        scheduled -= 1
        if scheduled <= 0, finishedScheduling {
            VoiceMouth.shared.ended()  // her reply has been heard: she stops talking (mouth-everywhere)
            onFinished?()
        }
    }

    private func floatBuffer(from pcm: Data) -> AVAudioPCMBuffer? {
        let frames = pcm.count / 2
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(frames)
        pcm.withUnsafeBytes { raw in
            let samples = raw.bindMemory(to: Int16.self)
            for i in 0..<frames { channel[i] = Float(Int16(littleEndian: samples[i])) / 32_768 }
        }
        return buffer
    }
}

extension VoicePlayer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.onFinished?() }
    }
}
