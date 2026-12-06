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
    /// watch-real: the first buffer with a real sample came (the mic is live); once per start, on the audio thread.
    var onLive: (@Sendable () -> Void)?
    /// watch-real: the watchdog tripped (no buffer within 1 s, or 1.5 s of zeros); once per start, off the main thread.
    var onFault: (@Sendable (MicFault) -> Void)?
    /// AmikaCore MicWatchdog, under `lock`; nil while stopped.
    private var watchdog: MicWatchdog?
    private var tapInstalled = false
    /// Bumped on each start and stop: a late watchdog check of an earlier start does nothing.
    private var run = 0

    /// watch-real: the Talk screen appeared. Builds the input node and prepares the engine ahead of the tap, off
    /// the main thread (on the session queue), so the turn's start only installs the tap and starts. Not measured
    /// on a Watch how much this saves.
    func warm() {
        _ = engine.inputNode
        engine.prepare()
    }

    /// Off the main thread (AudioSessionDriver's queue), after the session is active for Talk.
    func start() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AmikaAudioError.noMicrophone }
        converter = AVAudioConverter(from: format, to: output)
        let startedAt = Date().timeIntervalSince1970
        let thisRun: Int = lock.withLock {
            pending = Data()
            activity = VoiceActivity(startedAt: startedAt)
            watchdog = MicWatchdog(startedAt: startedAt)
            run += 1
            return run
        }
        if tapInstalled { input.removeTap(onBus: 0) }
        input.installTap(onBus: 0, bufferSize: 1_024, format: format) { [weak self] buffer, _ in
            self?.consume(buffer)
        }
        tapInstalled = true
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            tapInstalled = false
            lock.withLock { watchdog = nil }
            throw error
        }
        // No buffer at all: nothing would call the watchdog, so it is asked once the first-buffer deadline is past.
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + MicWatchdog.firstBufferDeadline + 0.05) { [weak self] in
            self?.checkWatchdog(run: thisRun)
        }
    }

    /// Stops and returns whatever is left (the final, possibly short, chunk).
    func stop() -> Data {
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        engine.stop()
        return lock.withLock {
            watchdog = nil
            run += 1
            let rest = pending
            pending = Data()
            return rest
        }
    }

    /// The watchdog's verdict now (the Watch's tick also asks, so a fault is never missed between buffers).
    func checkWatchdog(run expected: Int? = nil) {
        let fault: MicFault? = lock.withLock {
            guard expected == nil || expected == run, var dog = watchdog else { return nil }
            let before = dog.fault
            let verdict = dog.check(at: Date().timeIntervalSince1970)
            watchdog = dog
            if before == nil, case .fault(let fault) = verdict { return fault }
            return nil
        }
        if let fault { onFault?(fault) }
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
        var wentLive = false
        var fault: MicFault?
        let at = Date().timeIntervalSince1970
        lock.withLock {
            reading = activity.feed(peak: peak, at: at)
            pending.append(bytes)
            while pending.count >= AudioFormat.uploadChunkBytes {
                ready.append(pending.prefix(AudioFormat.uploadChunkBytes))
                pending.removeFirst(AudioFormat.uploadChunkBytes)
            }
            // watch-real: the watchdog sees every buffer (its peak; 0 = all zero).
            if var dog = watchdog {
                let hadFault = dog.fault != nil
                wentLive = dog.buffer(peak: peak, at: at)
                if !hadFault, let found = dog.fault { fault = found }
                watchdog = dog
            }
        }
        if wentLive { onLive?() }
        if let fault {
            onFault?(fault)
            return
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

/// watch-real: the one owner of the Watch's audio session. Every part of the Watch that needs the session acquires
/// and releases it here (AmikaCore AudioSessionOwner holds the rules); nothing else sets its category or active
/// state. The session calls run on this type's own serial queue, off the main thread.
final class AudioSessionDriver: @unchecked Sendable {
    static let shared = AudioSessionDriver()

    private let queue = DispatchQueue(label: "amika.audio.session", qos: .userInitiated)
    /// On `queue` only.
    private var owner = AudioSessionOwner()

    /// Sets the session up for `holder` off the main thread, runs `then` there too (Talk starts its engine in it), and
    /// reports to the main actor: nil, or the error that stopped it (the holder is released then).
    func acquire(_ holder: AudioHolder, then work: (@Sendable () throws -> Void)? = nil,
                 done: @escaping @MainActor @Sendable (Error?) -> Void) {
        queue.async {
            var failure = self.applyAcquire(holder)
            if failure == nil, let work {
                do { try work() } catch {
                    failure = error
                    self.perform(self.owner.release(holder))
                }
            }
            let error = failure
            Task { @MainActor in done(error) }
        }
    }

    /// For a caller that must play or listen at once and cannot wait for a callback (the hour line, a clip, the
    /// wake mic, a Lab check): waits for the session queue. Talk never uses this.
    func acquireNow(_ holder: AudioHolder) throws {
        if let error = queue.sync(execute: { applyAcquire(holder) }) { throw error }
    }

    /// `holder` is done. The session is deactivated only when it was the last holder.
    func release(_ holder: AudioHolder) {
        queue.async { self.perform(self.owner.release(holder)) }
    }

    /// The Talk screen appeared: the category Talk needs is set ahead while nothing holds the session, and `warm`
    /// runs (the mic engine prepares). Off the main thread.
    func prepare(_ holder: AudioHolder, warm: (@Sendable () -> Void)? = nil) {
        queue.async {
            self.perform(self.owner.prepare(for: holder))
            warm?()
        }
    }

    /// Runs `work` on the session queue and waits: a mic stop never races the start that runs there (a Stop during
    /// the mic's off-main start waits for it to finish, then stops it).
    func onQueue<T>(_ work: () -> T) -> T {
        queue.sync(execute: work)
    }

    /// An interruption began: the system deactivated the session. The next acquire activates it again.
    func systemDeactivated() {
        queue.async { self.owner.systemDeactivated() }
    }

    /// For the Lab: how often the owner activated and deactivated the session since launch.
    func counts(_ result: @escaping @MainActor @Sendable (_ activations: Int, _ deactivations: Int) -> Void) {
        queue.async {
            let (a, d) = (self.owner.activations, self.owner.deactivations)
            Task { @MainActor in result(a, d) }
        }
    }

    /// On `queue`.
    private func applyAcquire(_ holder: AudioHolder) -> Error? {
        do {
            try perform(owner.acquire(holder), throwing: true)
            return nil
        } catch {
            owner.systemDeactivated()  // the activation did not happen
            perform(owner.release(holder))
            return error
        }
    }

    private func perform(_ actions: [AudioSessionAction]) {
        try? perform(actions, throwing: false)
    }

    /// Spec 22.4: Talk is play-and-record, so she can be heard while the mic is ready; it routes to AirPods when
    /// connected. `.allowBluetoothA2DP` (watchOS 3+): her voice may go to AirPods while the mic stays the Watch's.
    /// Apple documents it as required for A2DP output with playAndRecord; whether watchOS also routes without it: not
    /// documented, not measured. `.defaultToSpeaker` does not exist on watchOS (docs/VOICE.md, AirPods).
    private func perform(_ actions: [AudioSessionAction], throwing: Bool) throws {
        let session = AVAudioSession.sharedInstance()
        for action in actions {
            switch action {
            case .setCategory(.talk):
                try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetoothA2DP])
            case .setCategory(.listen):
                try session.setCategory(.playAndRecord, mode: .default)
            case .setCategory(.playback):
                // .playback with the default policy: the speaker is allowed (spike a2 in docs/VOICE.md).
                try session.setCategory(.playback, mode: .spokenAudio)
            case .activate:
                try session.setActive(true)
            case .deactivate:
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }
}

/// watch-real: the second capture path, `AVAudioRecorder` to a file deleted when the turn ends. Built and OFF
/// (`MicFileFallback.enabled`, AmikaCore): PRIVACY.md promises voice audio is never written to disk, and this path
/// changes that; it waits for the real Watch to prove the tap silent and for the person's yes. Nothing calls it
/// while the switch is off. Not run on a Watch.
final class FileMicRecorder: NSObject, @unchecked Sendable {
    private var recorder: AVAudioRecorder?
    private var url: URL?

    /// Starts recording 16 kHz mono PCM16 to a new file in tmp. Refuses while the switch is off.
    func start() throws {
        guard MicFileFallback.enabled else { throw AmikaAudioError.noMicrophone }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("amika-turn-\(UUID().uuidString).caf")
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: Double(AudioFormat.uploadSampleRate),
                                       AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
                                       AVLinearPCMIsBigEndianKey: false]
        let recorder = try AVAudioRecorder(url: file, settings: settings)
        url = file
        self.recorder = recorder
        guard recorder.record() else {
            discard()
            throw AmikaAudioError.noMicrophone
        }
    }

    /// Stops, returns the recorded PCM (header skipped) and deletes the file at once.
    func stop() -> Data {
        recorder?.stop()
        defer { discard() }
        guard let url, let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil, let floats = buffer.floatChannelData?[0] else { return Data() }
        var pcm = Data(capacity: Int(buffer.frameLength) * 2)
        for i in 0..<Int(buffer.frameLength) {
            let sample = Int16(max(-1, min(1, floats[i])) * 32_767).littleEndian
            withUnsafeBytes(of: sample) { pcm.append(contentsOf: $0) }
        }
        return pcm
    }

    /// The file goes when the turn ends, whatever happened.
    func discard() {
        recorder?.stop()
        recorder = nil
        if let url { try? FileManager.default.removeItem(at: url) }
        url = nil
    }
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
