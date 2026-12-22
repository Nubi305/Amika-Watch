// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import AmikaCore

/// watch-real: what a capture path does with its sound, wherever it comes from (the engine's tap, or the file path):
/// 0.2 s chunks, VAD and the meter, and the watchdog. Every callback carries the run it belongs to (reviewer round
/// 30-10): the main actor drops one from a run that is over, so a late buffer of an ended turn never reaches the next.
/// Runs are numbered by the main actor (WatchViewModel), so a stop always names the start it ends.
final class MicPipeline: @unchecked Sendable {
    private let lock = NSLock()
    private var pending = Data()
    /// VAD and the level meter (AmikaCore VoiceActivity: the meter is held still for the first second).
    private var activity = VoiceActivity(startedAt: 0)
    /// AmikaCore MicWatchdog, under `lock`; nil until the engine's start returned (reviewer round 30: its clock never
    /// counts the session's activation or the engine's start), and nil again once the run ended.
    private var watchdog: MicWatchdog?
    private var reportedFirstBuffer = false
    /// The run capturing now; nil between runs. Buffers outside a run are dropped.
    private var run: Int?

    /// Under `lock`: the Lab swaps it on main while the tap thread calls it (crash-audit item 19).
    var onChunk: (@Sendable (Data, Int) -> Void)? {
        get { lock.withLock { chunkHandler } }
        set { lock.withLock { chunkHandler = newValue } }
    }
    private var chunkHandler: (@Sendable (Data, Int) -> Void)?
    var onSilence: (@Sendable (Int) -> Void)?
    var onLevel: (@Sendable (Double, Int) -> Void)?
    /// The first buffer with a real sample came (the mic is live); once per run.
    var onLive: (@Sendable (Int) -> Void)?
    /// The watchdog tripped (no buffer within 1 s of the engine's start, or 1.5 s of zeros before live); once per run.
    var onFault: (@Sendable (MicFault, Int) -> Void)?
    /// Buffers stopped for 1.5 s after the mic was live: the turn ends with what was heard; once per run.
    var onStalled: (@Sendable (Int) -> Void)?
    /// From the engine's start to the first buffer, in ms; once per run.
    var onFirstBuffer: (@Sendable (Int, Int) -> Void)?

    /// A run begins (before its engine starts): buffers count from now.
    func begin(run id: Int) {
        lock.withLock {
            run = id
            pending = Data()
            // voice-turns (review-53 MUST 1): 1.5 s of quiet ends the turn here, as before, unless the iPhone says
            // for this turn that it judges the end by meaning (`turn_judged`, iPhoneJudges): then only the 2 s cap.
            activity = VoiceActivity(startedAt: Date().timeIntervalSince1970)
            watchdog = nil
            reportedFirstBuffer = false
        }
    }

    /// voice-turns: the iPhone judges this run's end by meaning (`turn_judged` for the Talk this run records).
    func iPhoneJudges(run id: Int) {
        lock.withLock {
            guard run == id else { return }
            activity.iPhoneJudges()
        }
    }

    /// review-53 option (c): the iPhone heard this pause's words stop mid-thought (`pause_held`).
    func holdThisPause(run id: Int) {
        lock.withLock {
            guard run == id else { return }
            activity.holdThisPause(at: Date().timeIntervalSince1970)
        }
    }

    /// The engine's start returned: the watchdog's clock starts now. No buffer at all, or a few zero buffers and then
    /// none, would never call the watchdog, so it is asked again past the first-buffer deadline and past the silent
    /// limit (Round 37-2: the second check catches zeros-then-nothing within 1.5 s, not at the next 0.5 s tick).
    func engineStarted(run id: Int) {
        let armed: Bool = lock.withLock {
            guard run == id else { return false }
            watchdog = MicWatchdog(startedAt: Date().timeIntervalSince1970)
            return true
        }
        guard armed else { return }
        for delay in MicWatchdog.checkAfter {
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.check(run: id)
            }
        }
    }

    /// Ends run `id` (nil: whichever is capturing) and returns what is left (the final, possibly short, chunk).
    /// Never waits on the session queue: safe on the main actor.
    func end(run id: Int?) -> Data {
        lock.withLock {
            guard let current = run, id == nil || id == current else { return Data() }
            run = nil
            watchdog = nil
            let rest = pending
            pending = Data()
            return rest
        }
    }

    func isCapturing(run id: Int) -> Bool { lock.withLock { run == id } }

    /// The watchdog's verdict now (the Watch's tick also asks, so a fault is never missed between buffers).
    func check(run expected: Int? = nil) {
        var fault: MicFault?
        var stalled = false
        let id: Int? = lock.withLock {
            guard let current = run, expected == nil || expected == current, var dog = watchdog else { return nil }
            let (hadFault, wasStalled) = (dog.fault != nil, dog.stalled)
            let verdict = dog.check(at: Date().timeIntervalSince1970)
            watchdog = dog
            if !hadFault, case .fault(let found) = verdict { fault = found }
            if !wasStalled, verdict == .stalled { stalled = true }
            return current
        }
        guard let id else { return }
        if let fault { onFault?(fault, id) }
        if stalled { onStalled?(id) }
    }

    /// One buffer of 16 kHz mono PCM16 (`peak`: its largest absolute sample).
    func feed(_ bytes: Data, peak: Int32) {
        var ready: [Data] = []
        var reading = VoiceActivity.Reading(level: 0, speechEnded: false)
        var wentLive = false
        var fault: MicFault?
        var firstBufferMs: Int?
        let at = Date().timeIntervalSince1970
        let id: Int? = lock.withLock {
            guard let current = run else { return nil }
            reading = activity.feed(peak: peak, at: at)
            pending.append(bytes)
            while pending.count >= AudioFormat.uploadChunkBytes {
                ready.append(pending.prefix(AudioFormat.uploadChunkBytes))
                pending.removeFirst(AudioFormat.uploadChunkBytes)
            }
            // The watchdog sees every buffer (its peak; 0 = all zero) once the engine's start returned.
            if var dog = watchdog {
                let hadFault = dog.fault != nil
                wentLive = dog.buffer(peak: peak, at: at)
                if !hadFault, let found = dog.fault { fault = found }
                if !reportedFirstBuffer, let ms = dog.firstBufferMs {
                    reportedFirstBuffer = true
                    firstBufferMs = ms
                }
                watchdog = dog
            }
            return current
        }
        guard let id else { return }
        if let firstBufferMs { onFirstBuffer?(firstBufferMs, id) }
        if wentLive { onLive?(id) }
        if let fault {
            onFault?(fault, id)
            return
        }
        for chunk in ready { onChunk?(Data(chunk), id) }
        onLevel?(reading.level, id)
        if reading.speechEnded { onSilence?(id) }
    }
}

/// Mic in, her voice out, on the Watch (spec 4.6, 22.3, 22.4). PCM stays in memory; nothing is written to disk.
/// The engine's tap runs on the audio thread; start and teardown run on the session queue (AudioSessionDriver).
final class MicRecorder: @unchecked Sendable {
    let pipeline = MicPipeline()
    private let engine = AVAudioEngine()
    /// On the session queue (and read by the tap after a start set it).
    private var converter: AVAudioConverter?
    private var tapInstalled = false
    /// On the session queue: the run the engine was started for.
    private var engineRun: Int?
    /// D-47: the upload is 16 kHz mono PCM16. The mic runs at the hardware's own rate (the input node's tap must use
    /// its format), and AVAudioConverter does the sample-rate conversion only, as it already did to 24 kHz before;
    /// AlwaysListeningEngine records its wake snippets at 16 kHz the same way.
    private let output = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(AudioFormat.uploadSampleRate),
                                       channels: 1, interleaved: true)!

    /// watch-real: the Talk screen appeared. Builds the input node and prepares the engine ahead of the tap, on the
    /// session queue, so the turn's start only installs the tap and starts. Not measured on a Watch how much this saves.
    func warm() {
        _ = engine.inputNode
        engine.prepare()
    }

    /// On the session queue, after the session is active for Talk. `run`: the main actor's number for this start.
    func start(run: Int) throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AmikaAudioError.noMicrophone }
        converter = AVAudioConverter(from: format, to: output)
        pipeline.begin(run: run)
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
            _ = pipeline.end(run: run)
            throw error
        }
        engineRun = run
        pipeline.engineStarted(run: run)
    }

    /// Ends run `run`'s capture now and returns what is left; never waits (safe on the main actor). The tap and
    /// the engine stop later, in `teardown`, on the session queue.
    func endCapture(run: Int?) -> Data {
        pipeline.end(run: run)
    }

    /// On the session queue: removes the tap and stops the engine, unless a newer run has started since (its start
    /// was queued after this, so a teardown queued for an older run finds the newer one and leaves it).
    func teardown(run: Int?) {
        guard run == nil || engineRun == run || engineRun == nil else { return }
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        engine.stop()
        engineRun = nil
    }

    /// On the session queue, after an interruption's end: the engine stopped under the interruption; if its run is
    /// still capturing it starts again, with a fresh watchdog clock.
    func restartAfterInterruption() {
        guard let run = engineRun, pipeline.isCapturing(run: run), !engine.isRunning else { return }
        do {
            engine.prepare()
            try engine.start()
            pipeline.engineStarted(run: run)
        } catch {
            pipeline.check(run: run)  // no buffers come: the watchdog's next check ends the turn
        }
    }

    func checkWatchdog() { pipeline.check() }

    private func consume(_ buffer: AVAudioPCMBuffer) {
        guard let converter else { return }
        // A 0 Hz buffer (a route change mid-tap) sizes nothing, where the division trapped (crash-audit item 10).
        guard let capacity = AudioFrames.capacity(frames: Int(buffer.frameLength), from: buffer.format.sampleRate, to: output.sampleRate),
              let converted = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return }
        let input = OneShotInput(buffer)
        var error: NSError?
        let status = converter.convert(to: converted, error: &error) { _, inputStatus in input.take(inputStatus) }
        guard status != .error, error == nil, let samples = converted.int16ChannelData?[0], converted.frameLength > 0 else { return }
        let count = Int(converted.frameLength)
        let bytes = Data(bytes: samples, count: count * 2)
        var peak: Int32 = 0
        for i in 0..<count { peak = max(peak, abs(Int32(samples[i]))) }
        pipeline.feed(bytes, peak: peak)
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
/// state. The session calls run on this type's own serial queue; nothing on the main actor ever waits for it
/// (reviewer round 30: every caller gets a callback).
final class AudioSessionDriver: @unchecked Sendable {
    static let shared = AudioSessionDriver()

    private let queue = DispatchQueue(label: "amika.audio.session", qos: .userInitiated)
    /// On `queue` only.
    private var owner = AudioSessionOwner()
    /// On `queue` only: what restarts a recording holder's engine after an interruption's end or a media reset.
    private var restarts: [AudioHolder: @Sendable () -> Void] = [:]
    /// On `queue` only: the first activation's time, once (the Lab's "First activation: N ms").
    private var firstActivationMs: Int?
    /// On `queue` only: told the first activation's time once, on the main actor (the Lab).
    private var onFirstActivation: (@MainActor @Sendable (Int) -> Void)?

    private init() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { [weak self] note in
            // 34-8: only .began and .ended count; a notice of another or unknown type is neither (not measured on a Watch).
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            let began = type == .began
            self?.queue.async { self?.interruption(began: began) }
        }
        center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil) { [weak self] _ in
            self?.queue.async { self?.mediaServicesReset() }
        }
    }

    /// Sets the session up for `holder` on the session queue, runs `then` there too (Talk starts its engine in it),
    /// and reports to the main actor: nil, or the error that stopped it (the hold is let go then).
    func acquire(_ holder: AudioHolder, then work: (@Sendable () throws -> Void)? = nil,
                 done: (@MainActor @Sendable (Error?) -> Void)? = nil) {
        queue.async {
            var failure = self.applyAcquire(holder)
            if failure == nil, let work {
                do { try work() } catch {
                    failure = error
                    self.perform(self.owner.release(holder))
                }
            }
            let error = failure
            if let done { Task { @MainActor in done(error) } }
        }
    }

    /// One hold of `holder` is done. The session is deactivated only when no hold is left.
    func release(_ holder: AudioHolder) {
        queue.async { self.perform(self.owner.release(holder)) }
    }

    /// Runs `work` on the session queue after everything queued before it (a mic stop runs after the start queued
    /// there). The caller never waits.
    func enqueue(_ work: @escaping @Sendable () -> Void) {
        queue.async(execute: work)
    }

    /// The Lab's "First activation: N ms": `report` is told once, on the main actor (at once if it was measured).
    func reportFirstActivation(_ report: @escaping @MainActor @Sendable (Int) -> Void) {
        queue.async {
            self.onFirstActivation = report
            if let ms = self.firstActivationMs { Task { @MainActor in report(ms) } }
        }
    }

    /// What restarts `holder`'s engine when the session comes back with it still holding (on the session queue).
    func onRestart(_ holder: AudioHolder, _ restart: (@Sendable () -> Void)?) {
        queue.async { self.restarts[holder] = restart }
    }

    /// The Talk screen appeared: the one-time warm cycle (the first activation paid ahead; other audio is
    /// interrupted once), then the category Talk needs is set ahead while nothing holds the session, and `warm`
    /// runs (the mic engine prepares). Off the main thread.
    func prepare(_ holder: AudioHolder, warm: (@Sendable () -> Void)? = nil) {
        queue.async {
            self.perform(self.owner.warmUp(for: holder))
            self.perform(self.owner.prepare(for: holder))
            warm?()
        }
    }

    /// For the Lab: how often the owner activated and deactivated the session since launch.
    func counts(_ result: @escaping @MainActor @Sendable (_ activations: Int, _ deactivations: Int) -> Void) {
        queue.async {
            let (a, d) = (self.owner.activations, self.owner.deactivations)
            Task { @MainActor in result(a, d) }
        }
    }

    /// On `queue`. An interruption began: the system deactivated the session (holders stay). It ended: the owner
    /// activates again for the holders still in, and each recording holder's engine restarts (lead's point 1).
    private func interruption(began: Bool) {
        if began {
            owner.systemDeactivated()
        } else {
            perform(owner.interruptionEnded())
            restartRecorders()
        }
    }

    /// On `queue`. The media services were reset: the category is set again and the holders' engines restart.
    private func mediaServicesReset() {
        perform(owner.mediaServicesReset())
        restartRecorders()
    }

    private func restartRecorders() {
        guard owner.active else { return }
        for holder in owner.recordersToRestart { restarts[holder]?() }
    }

    /// On `queue`.
    private func applyAcquire(_ holder: AudioHolder) -> Error? {
        do {
            try perform(owner.acquire(holder), throwing: true)
            return nil
        } catch {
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
    /// reviewer round 30: the activation's result is checked; a refused activation leaves the owner inactive.
    private func perform(_ actions: [AudioSessionAction], throwing: Bool) throws {
        do {
            try apply(actions)
        } catch {
            // A refused category or activation: the session is not active (the owner had counted it on).
            if actions.contains(.activate) { owner.activationFailed() }
            if throwing { throw error }
        }
    }

    private func apply(_ actions: [AudioSessionAction]) throws {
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
                let began = DispatchTime.now().uptimeNanoseconds
                try session.setActive(true)
                if firstActivationMs == nil {
                    let ms = Int((DispatchTime.now().uptimeNanoseconds - began) / 1_000_000)
                    firstActivationMs = ms
                    let report = onFirstActivation
                    Task { @MainActor in report?(ms) }
                }
            case .deactivate:
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }
}

/// watch-real: the second capture path, `AVAudioRecorder` to a WAV file read as it grows and deleted when the turn
/// ends. Complete and OFF (`MicFileFallback.enabled`, AmikaCore): PRIVACY.md promises voice audio is never written
/// to disk, and this path changes that; it waits for the real Watch to prove the tap silent and for the person's yes.
/// Nothing starts it while the switch is off. Its sound goes through the same MicPipeline as the tap's (chunks, VAD,
/// watchdog), read every 0.1 s by AmikaCore WavStreamReader. The last read before the stop may miss up to 0.1 s of
/// sound (not measured). Not run on a Watch.
final class FileMicRecorder: NSObject, @unchecked Sendable {
    let pipeline = MicPipeline()
    /// All state below is on `queue`.
    private let queue = DispatchQueue(label: "amika.audio.file-mic", qos: .userInitiated)
    private var recorder: AVAudioRecorder?
    private var url: URL?
    private var handle: FileHandle?
    private var reader = WavStreamReader()
    private var timer: DispatchSourceTimer?
    private var run: Int?

    /// On the session queue (never the main actor; its own queue is only ever waited on from there). Starts
    /// recording 16 kHz mono PCM16 to a new WAV file in tmp. Refuses while the switch is off.
    func start(run id: Int) throws {
        guard MicFileFallback.enabled else { throw AmikaAudioError.noMicrophone }
        try queue.sync {
            discardOnQueue()
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("amika-turn-\(UUID().uuidString).wav")
            let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: Double(AudioFormat.uploadSampleRate),
                                           AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
                                           AVLinearPCMIsBigEndianKey: false]
            let recorder = try AVAudioRecorder(url: file, settings: settings)
            url = file
            self.recorder = recorder
            pipeline.begin(run: id)
            guard recorder.record() else {
                discardOnQueue()
                _ = pipeline.end(run: id)
                throw AmikaAudioError.noMicrophone
            }
            run = id
            reader = WavStreamReader()
            handle = try? FileHandle(forReadingFrom: file)
            pipeline.engineStarted(run: id)
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now() + 0.1, repeating: 0.1)
            timer.setEventHandler { [weak self] in self?.readNew() }
            timer.resume()
            self.timer = timer
        }
    }

    /// On `queue`: what the file gained since the last read, through the reader to the pipeline.
    private func readNew() {
        guard let handle, let run else { return }
        guard let bytes = try? handle.readToEnd(), !bytes.isEmpty else { return }
        do {
            let pcm = try reader.feed(bytes)
            if !pcm.isEmpty { pipeline.feed(pcm, peak: WavStreamReader.peak(pcm)) }
        } catch {
            pipeline.check(run: run)  // a file the reader refuses gives no buffers: the watchdog ends the turn
            discardOnQueue()
        }
    }

    /// Ends run `id`'s capture and returns what is left; never waits. The file goes in `teardown`.
    func endCapture(run id: Int?) -> Data {
        pipeline.end(run: id)
    }

    /// Stops the recorder and deletes the file, whatever happened (unless a newer run has started).
    func teardown(run id: Int?) {
        queue.async {
            guard id == nil || self.run == id || self.run == nil else { return }
            self.discardOnQueue()
        }
    }

    func checkWatchdog() { pipeline.check() }

    private func discardOnQueue() {
        timer?.cancel()
        timer = nil
        try? handle?.close()
        handle = nil
        recorder?.stop()
        recorder = nil
        if let url { try? FileManager.default.removeItem(at: url) }
        url = nil
        run = nil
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
    /// watch-real, reviewer round 30: the engine starts on the session queue, never the main actor. Chunks that come
    /// while it starts wait here, in order; a resume waits for it too.
    private lazy var handle = EngineHandle(engine)
    private var starting = false
    private var waiting: [(chunks: [Data], isLast: Bool)] = []
    private var resumeWhenStarted = false
    private var scheduled = 0
    private var finishedScheduling = false
    /// Bumped by reset(): a reply whose voice lookup ends after a stop is not spoken (speak waits for the lookup).
    private var speakTurn = 0
    /// Crash-hunt (VoiceBound, as the iPhone's PhoneStreamVoice): a sentence the system voice drops without calling back
    /// must not leave her Speaking until a Stop.
    /// Made in init (a default may not both make a main-actor object and await on the main actor inside: Compile 51038705817, lint_isolation.py).
    private let watch: VoiceWatch
    private var reading: (text: String, rate: Float)?
    var onFinished: (@MainActor () -> Void)?
    var onFailed: (@MainActor () -> Void)?
    /// watch-real, reviewer round 30-7: told on every reset (a hold for a playback outside a turn lets go).
    var onReset: (@MainActor () -> Void)?
    var volume: Float = 1 { didSet { node.volume = volume } }

    override init() {
        watch = VoiceWatch { seconds, fire in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(max(0, seconds)))
                fire()
            }
        }
        super.init()
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        speech.delegate = self
    }

    func reset() {
        watch.ended()
        reading = nil
        node.stop()
        speech.stopSpeaking(at: .immediate)
        speakTurn += 1
        waiting = []
        resumeWhenStarted = false
        scheduled = 0
        framesAtPause = 0
        finishedScheduling = false
        VoiceMouth.shared.stop()  // alive (D-27): her mouth closes with her voice
        onReset?()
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
        // Not running yet (or its start is on the way): wait, in order, for the start on the session queue.
        guard !starting, engine.isRunning else {
            waiting.append((chunks, isLast))
            startEngine()
            return
        }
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
        // The engine can stop between the check above and here (a route change): play() on it raises (crash-audit 11).
        if !node.isPlaying, engine.isRunning { node.play() }
        // The end with nothing left playing (a lost last chunk was skipped): finished now, not never (review B2).
        if isLast, scheduled <= 0 {
            VoiceMouth.shared.ended()
            onFinished?()
        }
    }

    /// Spec 4.6 fallback: no audio from the Bridge, so the system voice reads her text. Never silent.
    /// The voice is looked up off main (SystemVoice): the lookup held main for 34 s on CI (lead run 47172303568).
    func speak(_ text: String, speed: VoiceSpeed) {
        let turn = speakTurn
        reading = (text, speed.speechRate)
        watchReading()  // the lookup is inside the bound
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

    /// Arms the bound for what the system voice reads now; past it her voice is over and the turn goes on. One the
    /// system holds paused (a call, Siri) is not stuck: it is given its time again.
    private func watchReading() {
        guard let reading else { return }
        watch.start(VoiceBound.read(reading.text, rate: reading.rate)) { [weak self] in
            guard let self else { return }
            if self.speech.isPaused { self.watchReading() } else { self.stop() }
        }
    }

    fileprivate func readingEnded() {
        watch.ended()
        reading = nil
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
        if speech.isSpeaking {
            watch.ended()  // a paused sentence is not stuck; resume arms it again
            speech.pauseSpeaking(at: .word)
        }
    }

    /// Continues where she paused, on whatever output the system now uses (the Watch speaker).
    func resumeAfterRoute() {
        if speech.isPaused {
            watchReading()
            speech.continueSpeaking()
        }
        guard scheduled > 0 else { return }
        guard engine.isRunning else {  // a route change can stop the engine
            resumeWhenStarted = true
            startEngine()
            return
        }
        node.play()
    }

    /// Starts the engine on the session queue (after the hold that activated the session), then plays what waited.
    private func startEngine() {
        guard !starting else { return }
        starting = true
        let handle = handle
        AudioSessionDriver.shared.enqueue {
            let started = handle.start()
            Task { @MainActor [weak self] in self?.engineStarted(started) }
        }
    }

    private func engineStarted(_ started: Bool) {
        starting = false
        let pending = waiting
        waiting = []
        let resume = resumeWhenStarted
        resumeWhenStarted = false
        guard started, engine.isRunning else {
            if !pending.isEmpty || resume { onFailed?() }
            return
        }
        for item in pending { enqueue(item.chunks, isLast: item.isLast) }
        if resume, scheduled > 0 { node.play() }
    }

    private func bufferDone() {
        scheduled -= 1
        if scheduled <= 0, finishedScheduling {
            VoiceMouth.shared.ended()  // her reply has been heard: she stops talking (mouth-everywhere)
            onFinished?()
        }
    }

    private func floatBuffer(from pcm: Data) -> AVAudioPCMBuffer? {
        let frames = PCM16.frames(in: pcm)
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(frames)
        // read unaligned: a Data slice can start at an odd address (binding it as Int16 was undefined behaviour)
        PCM16.copyFloats(from: pcm, into: channel, frames: frames)
        return buffer
    }
}

/// The player's engine, handed to the session queue to start there (AVAudioEngine's start is thread-safe; the
/// main actor only reads `isRunning`).
private final class EngineHandle: @unchecked Sendable {
    private let engine: AVAudioEngine

    init(_ engine: AVAudioEngine) {
        self.engine = engine
    }

    func start() -> Bool {
        if engine.isRunning { return true }
        do {
            try engine.start()
            return true
        } catch {
            return false
        }
    }
}

extension VoicePlayer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.readingEnded() }
    }
}
