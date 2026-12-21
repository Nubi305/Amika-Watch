// Always Listening on the Watch (D-007, docs/ALWAYS_LISTENING.md). NOT measured on a real Watch yet.
// The rules live in AmikaCore (ListeningMachine, tested on Linux); this file wires them to the mic, WatchConnectivity,
// the battery and notifications. Audio stays in memory only and is released after the check (Swift copies buffers, so it is not reliably zeroed); nothing is
// written to disk or logged.
import AVFoundation
import Foundation
import Observation
import UserNotifications
import WatchKit
import AmikaCore

/// Mic capture for the wake phrase: AVAudioEngine tap -> 16 kHz Int16 -> WakeSnippetCollector (energy VAD with a
/// 0.5 s pre-roll) -> speech gate (Silero VAD on Core ML, AmikaCore SpeechGate). Only snippets the gate calls speech
/// leave the Watch; if the model cannot run, snippets go as before (it fails open, counted in gateErrors).
/// The tap runs off the main actor; the gate runs on its own serial queue so the tap never waits for it.
final class WakeCapture: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var converter: AVAudioConverter?
    private var collector: WakeSnippetCollector
    private let output: AVAudioFormat
    private let sampleRate: Int
    private var tapInstalled = false
    // Speech gate. `stats` and `generation` under `lock`; `gateModel` and `gateLoadFailed` on `gateQueue` only.
    private let gateQueue = DispatchQueue(label: "amika.listening.speechgate", qos: .utility)
    private let gate = SpeechGate()
    private var gateModel: CoreMLSileroVAD?
    private var gateLoadFailed = false
    private var stats = SpeechGateStats()
    /// Bumped on start and stop: a snippet still in the gate from an earlier run is dropped, not sent.
    private var generation = 0
    /// Her own voice plays from this Watch until then (seconds since 1970, tail included): what the mic hears is
    /// dropped, not collected (review of voice, B1). Under `lock`.
    private var deafUntil: TimeInterval = 0

    /// A snippet that passed the gate, as little-endian PCM16 at `sampleRate`, on the gate queue. Set on the main actor and
    /// read on the gate queue: under `lock` (swiftui-pro round 2: was unlocked).
    var onSnippet: (@Sendable (Data) -> Void)? {
        get { lock.withLock { snippetSink } }
        set { lock.withLock { snippetSink = newValue } }
    }
    private var snippetSink: (@Sendable (Data) -> Void)?

    init(sampleRate: Int = WakeSnippetChunk.sampleRate) {
        var config = WakeSnippetCollector.Config()
        config.sampleRate = sampleRate
        collector = WakeSnippetCollector(config: config)
        self.sampleRate = sampleRate
        output = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(sampleRate), channels: 1, interleaved: true)!
    }

    var isRunning: Bool { engine.isRunning }

    /// Her own voice starts, goes on or has ended: nothing heard before `until` becomes a snippet, and whatever was
    /// being collected or is still in the gate is dropped.
    func setDeaf(until: TimeInterval) {
        lock.withLock {
            deafUntil = until
            collector.reset()
            generation += 1
        }
    }

    /// Must first be called from a user tap in the foreground (watchOS rule, F-listening-01). watch-real (reviewer
    /// round 30): the session's activation and the engine's start run on the session queue, never the main actor;
    /// `done` is told on the main actor, nil or the error. A stop before it ran undoes it (queued after it).
    func start(done: @escaping @MainActor @Sendable (Error?) -> Void) {
        // The wake mic holds the session through its one owner (AudioSessionDriver): play-and-record, kept as it is
        // while a Talk turn, her hour line or a clip comes and goes; let go in stop().
        AudioSessionDriver.shared.acquire(.wakeMic, then: { [weak self] in try self?.startEngine() }, done: done)
    }

    /// On the session queue, with the session active.
    private func startEngine() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AmikaAudioError.noMicrophone }
        let nextConverter = AVAudioConverter(from: format, to: output)
        lock.withLock {
            converter = nextConverter  // under the lock (swiftui-pro round 2): a restart swaps it while the old tap may run
            collector.reset()
            generation += 1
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
            throw error
        }
    }

    /// Stops the mic (on the session queue, after a start queued there) and lets go of the session. Call once per
    /// start that succeeded; a start that failed was let go by the driver.
    func stop() {
        lock.withLock {
            collector.reset()
            generation += 1
        }
        AudioSessionDriver.shared.enqueue { [weak self] in self?.stopEngine() }
        AudioSessionDriver.shared.release(.wakeMic)
    }

    /// On the session queue.
    private func stopEngine() {
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        engine.stop()
    }

    // MARK: speech gate

    var gateStats: SpeechGateStats { lock.withLock { stats } }

    func restoreGateStats(_ saved: SpeechGateStats) { lock.withLock { stats = saved } }

    func resetGateStats() { lock.withLock { stats = SpeechGateStats() } }

    /// On the gate queue. Times each 32 ms chunk (wall clock, and this thread's CPU time) for the Lab.
    private func check(_ snippet: [Int16], generation runId: Int) {
        var snippet = snippet
        defer { for i in snippet.indices { snippet[i] = 0 } }
        if gateModel == nil, !gateLoadFailed {
            do { gateModel = try CoreMLSileroVAD() } catch { gateLoadFailed = true }
        }
        var passed = true
        var failed = gateModel == nil
        var timings: [(wall: Double, cpu: Double)] = []
        if let gateModel {
            do {
                let verdict = try gate.evaluate(snippet, model: gateModel) { _, run in
                    let wall = DispatchTime.now().uptimeNanoseconds
                    let cpu = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
                    let p = try run()
                    timings.append((Double(DispatchTime.now().uptimeNanoseconds - wall) / 1e6,
                                    Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - cpu) / 1e6))
                    return p
                }
                passed = verdict.passed
            } catch {
                failed = true
            }
        }
        let current = lock.withLock {
            stats.record(passed: passed, error: failed)
            for t in timings { stats.recordChunk(wallMs: t.wall, cpuMs: t.cpu) }
            return generation == runId
        }
        if current, passed || failed { onSnippet?(PCM16.data(snippet)) }
    }

    private func consume(_ buffer: AVAudioPCMBuffer) {
        guard let converter = lock.withLock({ converter }) else { return }  // read once per buffer, under the lock
        // A 0 Hz buffer (a route change mid-tap) sizes nothing, where the division trapped (crash-audit item 10).
        guard let capacity = AudioFrames.capacity(frames: Int(buffer.frameLength), from: buffer.format.sampleRate, to: output.sampleRate),
              let converted = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return }
        let input = WakeOneShotInput(buffer)
        var error: NSError?
        let status = converter.convert(to: converted, error: &error) { _, inputStatus in input.take(inputStatus) }
        guard status != .error, error == nil, let channel = converted.int16ChannelData?[0], converted.frameLength > 0 else { return }
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(converted.frameLength)))
        let heardAt = Date().timeIntervalSince1970
        let (snippets, runId): ([[Int16]], Int) = lock.withLock {
            stats.addListening(seconds: Double(samples.count) / Double(sampleRate))
            if heardAt < deafUntil {
                collector.reset()  // her own line: never part of a snippet, nor of the pre-roll of the next one
                return ([], generation)
            }
            return (collector.feed(samples), generation)
        }
        for snippet in snippets {
            gateQueue.async { [weak self] in self?.check(snippet, generation: runId) }
        }
    }
}

/// Hands the converter one buffer, then "no data now" (a class: Swift 6 forbids mutating a captured local).
private final class WakeOneShotInput: @unchecked Sendable {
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

/// The Watch's Always Listening engine. One per app (a shared instance, so the view model and the views read the
/// same state). Snippets go to the iPhone, which checks them with on-device speech recognition (WakeVerifier).
@MainActor
@Observable
final class AlwaysListeningEngine {
    static let shared = AlwaysListeningEngine()

    /// What views see: a copy of `core`, replaced only when what they show changes, so an idle tick re-renders nothing.
    private(set) var machine: ListeningMachine
    /// The live state machine (not observed: the engine mutates it every tick).
    @ObservationIgnored private var core: ListeningMachine
    private(set) var phrase = WakePhraseMatcher.defaultPhrase
    private(set) var verifierReachable = false
    private(set) var enabled = false
    /// True during a quiet-hours wake turn: the Watch drops its reply audio (text + haptic only). Cleared when it ends.
    var mutedVoiceForQuietTurn = false
    /// The iPhone engine's last status (listeningDevice = both).
    private(set) var phoneStatus: ListeningStatus?
    /// The speech gate's Debug line: snippets kept of those the energy VAD cut.
    private(set) var gateSummary = "0 of 0"

    // Wiring, set by WatchViewModel.wireAlwaysListening().
    @ObservationIgnored var settingsProvider: (@MainActor () -> AmikaSettings)?
    @ObservationIgnored var reachability: (@MainActor () -> Bool)?
    @ObservationIgnored var sendMessage: (@MainActor (WCMessage) -> Void)?
    @ObservationIgnored var talkIsIdle: (@MainActor () -> Bool)?
    /// Start a Talk turn (the TalkModes wake hook). `quiet`: quiet hours, text + haptic only.
    @ObservationIgnored var onWake: (@MainActor (_ quiet: Bool) -> Void)?
    @ObservationIgnored var onTurnFinished: (@MainActor () -> Void)?

    private let capture = WakeCapture()
    @ObservationIgnored private var uiTestMode = false
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var snippetId = ""
    /// talk-flow's wake_id: the WakeResult id of the last verdict that may start a turn (the Watch's snippet id for
    /// `.verified`, the iPhone's result id for `.remoteWake`). Read by the turn the wake starts.
    @ObservationIgnored private(set) var lastWakeVerdictId: String?
    @ObservationIgnored private var pendingSnippet = Data()
    @ObservationIgnored private var idleSince: Date?
    @ObservationIgnored private var talkWasIdle = true
    /// The wake's Talk turn has really started (the talk machine left idle); until then it is not "finished".
    @ObservationIgnored private var turnSeenBusy = false
    @ObservationIgnored private var lastStatusKey = ""
    @ObservationIgnored private var savedCounters = ListeningCounters()
    @ObservationIgnored private var notificationsAsked = false
    @ObservationIgnored private var savedGateStats = SpeechGateStats()
    @ObservationIgnored private var gateSavedAt = Date.distantPast

    private init() {
        let saved = UserDefaults.standard.data(forKey: Keys.counters)
            .flatMap { try? JSONDecoder().decode(ListeningCounters.self, from: $0) } ?? ListeningCounters()
        core = ListeningMachine(counters: saved)
        machine = core
        savedCounters = saved
        if let gate = UserDefaults.standard.data(forKey: Keys.gateStats)
            .flatMap({ try? JSONDecoder().decode(SpeechGateStats.self, from: $0) }) {
            capture.restoreGateStats(gate)
            savedGateStats = gate
        }
        updateGateSummary(capture.gateStats)
    }

    // MARK: - speech gate (the Lab reads these)

    /// Listening time, snippets with and without the gate, time per chunk: kept across launches until reset.
    var gateStats: SpeechGateStats { capture.gateStats }

    func resetGateStats() {
        capture.resetGateStats()
        saveGateStats(force: true)
    }

    private func updateGateSummary(_ stats: SpeechGateStats) {
        let next = "\(stats.snippetsPassed) of \(stats.snippetsHeard)" + (stats.gateErrors > 0 ? " (\(stats.gateErrors) unchecked)" : "")
        if gateSummary != next { gateSummary = next }  // equal writes still re-render
    }

    /// At most once a minute (the listening time changes every tick), or at once on reset.
    private func saveGateStats(force: Bool = false) {
        let stats = capture.gateStats
        updateGateSummary(stats)
        guard stats != savedGateStats, force || Date().timeIntervalSince(gateSavedAt) >= 60 else { return }
        savedGateStats = stats
        gateSavedAt = Date()
        if let data = try? JSONEncoder().encode(stats) { UserDefaults.standard.set(data, forKey: Keys.gateStats) }
    }

    // MARK: - what the screens show

    var state: ListeningState { machine.state }
    var counters: ListeningCounters { machine.counters }
    /// True while the mic is open for the wake phrase: the indicator and the pet's listening-for-wake look.
    var isListening: Bool { machine.state.isCapturing }
    var statusText: String { machine.state.statusText(phrase: phrase, verifierReachable: verifierReachable) }

    var canStart: Bool {
        switch machine.state {
        case .armed: true
        case .paused(let reason): reason != .lowBattery && reason != .lowPowerMode
        default: false
        }
    }

    var canReportFalseWake: Bool { machine.counters.wakes > machine.counters.falseWakesReported }

    // MARK: - control

    func start(uiTestMode: Bool) {
        guard timer == nil else { return }
        self.uiTestMode = uiTestMode
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
        capture.onSnippet = { [weak self] data in
            Task { @MainActor in self?.snippetReady(data) }
        }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil,
                                            queue: nil) { @Sendable note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let options = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let began = raw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began
            let shouldResume = AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume)
            // watch-real: the session's side is the driver's (it activates again for the holders still in).
            Task { @MainActor in
                if began { AlwaysListeningEngine.shared.interrupted() } else { AlwaysListeningEngine.shared.interruptionEnded(shouldResume) }
            }
        })
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil) { @Sendable _ in
            Task { @MainActor in AlwaysListeningEngine.shared.configurationChanged() }
        })
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            Task { @MainActor in AlwaysListeningEngine.shared.tick() }
        }
        timer?.tolerance = 0.05  // 10% (swiftui-pro round 2): the system may batch this wake with others
        tick()
    }

    /// The "Start listening" button. watchOS lets recording start only from the foreground, so only from here.
    func tapStart() {
        askForNotificationsOnce()
        if uiTestMode {
            run(.startTapped)
            return
        }
        Task {
            let allowed = await AVAudioApplication.requestRecordPermission()
            guard allowed else {
                run(.captureFailed(micDenied: true))
                return
            }
            run(.startTapped)
        }
    }

    func tapStop() {
        run(.stopTapped)
    }

    func reportFalseWake() {
        core.reportFalseWake()
        publish()
        saveCounters()
    }

    func received(_ message: ListeningMessage) {
        switch message {
        case .wakeResult(let result) where result.origin == "phone":
            // A Talk turn by hand is running: the iPhone's wake must not toggle it off (review N5).
            if result.matched, talkIsIdle?() ?? true {
                lastWakeVerdictId = result.id  // talk-flow: the turn this starts names it (wake_id)
                run(.remoteWake)
            }
        case .wakeResult(let result) where result.id == snippetId:
            if WakeResult.verifierUnavailableErrors.contains(result.error) {
                run(.verifierUnavailable)  // the iPhone cannot check: say so instead of "Listening" (review N7)
            } else {
                lastWakeVerdictId = result.id  // talk-flow: the snippet id the wake turn names (wake_id)
                run(.verified(matched: result.matched))
            }
        case .listeningStatus(let status) where status.device == "phone":
            phoneStatus = status
        default:
            break
        }
    }

    // MARK: - engine

    private func tick() {
        let settings = settingsProvider?() ?? AmikaSettings()
        let nextPhrase = WakePhraseMatcher.sanitizedPhrase(settings.wakePhrase)
        if phrase != nextPhrase { phrase = nextPhrase }  // equal writes still re-render
        let nextReachable = uiTestMode || (reachability?() ?? false)
        if verifierReachable != nextReachable { verifierReachable = nextReachable }  // equal writes still re-render
        let nextEnabled = settings.alwaysListening && settings.listeningDevice.usesWatch
        if enabled != nextEnabled { enabled = nextEnabled }  // equal writes still re-render
        core.policy = AlwaysListeningPolicy(settings: settings)
        core.quietHours = settings.quietHours.contains(Date(), calendar: .current)
        core.answersRemoteWakes = settings.alwaysListening  // Listen on = iPhone still answers here (review B2)
        run(.configure(enabled: enabled, consented: true))  // the iPhone sends the switch only after consent

        let level = WKInterfaceDevice.current().batteryLevel
        let percent: Int? = level < 0 ? nil : Int((level * 100).rounded())
        run(.conditions(batteryPercent: uiTestMode ? nil : percent, lowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled))
        run(.tick)

        // The Talk turn owns the mic: a turn started by hand pauses listening; listening resumes when it ends.
        let idle = talkIsIdle?() ?? true
        if !idle, talkWasIdle {
            turnSeenBusy = true
            run(.talkStartedElsewhere)
        }
        talkWasIdle = idle
        if case .triggered(let at) = core.state {
            if !idle { turnSeenBusy = true }
            // A turn that never started (mic refused, iPhone gone) must not leave listening stuck: give it 8 s.
            let neverStarted = !turnSeenBusy && Date().timeIntervalSince1970 - at > 8
            if idle, turnSeenBusy || neverStarted {
                idleSince = idleSince ?? Date()
                if let since = idleSince, Date().timeIntervalSince(since) >= 0.8 {
                    idleSince = nil
                    turnSeenBusy = false
                    onTurnFinished?()
                    run(.turnFinished)
                }
            } else {
                idleSince = nil
            }
        }
        reportStatusIfChanged()
        saveCounters()
        saveGateStats()
    }

    /// watch-real: the wake capture's starts, numbered on the main actor; and whether one is running (its hold is in).
    private var captureRuns = 0
    private var capturing = false

    private func run(_ event: ListeningEvent) {
        let actions = core.handle(event, now: Date().timeIntervalSince1970)
        publish()
        for action in actions {
            perform(action)
        }
    }

    private func perform(_ action: ListeningAction) {
        switch action {
        case .startCapture:
            if uiTestMode {
                run(.captureStarted)
                return
            }
            captureRuns += 1
            let thisRun = captureRuns
            capturing = false
            capture.start { [weak self] error in
                // reviewer round 30-10: an answer for a start that a stop (or a newer start) overtook does nothing;
                // that stop already let go (or lets go now, for a start that succeeded after it).
                guard let self else { return }
                guard self.captureRuns == thisRun else {
                    if error == nil { self.capture.stop() }
                    return
                }
                if error == nil {
                    self.capturing = true
                    self.run(.captureStarted)
                } else {
                    self.run(.captureFailed(micDenied: false))
                }
            }
        case .stopCapture:
            captureRuns += 1
            if capturing { capture.stop() }
            capturing = false
            wipeSnippet()
        case .sendSnippet:
            snippetId = UUID().uuidString
            let now = Date().timeIntervalSince1970
            for chunk in WakeSnippetChunk.split(id: snippetId, pcm: pendingSnippet, timestamp: now) {
                sendMessage?(.listening(.wakeSnippet(chunk)))
            }
            wipeSnippet()
        case .startTurn(let quiet):
            talkWasIdle = false  // this turn is ours, not one started by hand
            turnSeenBusy = false
            onWake?(quiet)
        case .notifyResume(let reason):
            postResumeNotification(reason)
        }
    }

    /// Her own voice plays from this Watch until `until` (nil: it just ended). The hourly line can hold anyone's
    /// words (an email subject can be the wake phrase), so while it plays and for a tail after, nothing the mic
    /// hears, no check result and no wake heard by the iPhone starts a turn (ListeningMachine `.ownVoice`).
    func ownVoice(until: TimeInterval?, source: OwnVoiceSource) {
        run(until.map { .ownVoice(until: $0, source: source) } ?? .ownVoiceEnded(source: source))
        capture.setDeaf(until: core.deafUntil)
        wipeSnippet()
    }

    private func snippetReady(_ data: Data) {
        pendingSnippet = data
        run(.snippetReady(verifierReachable: verifierReachable))
        wipeSnippet()  // sent or skipped: it does not stay in memory
    }

    private func wipeSnippet() {
        pendingSnippet.resetBytes(in: 0..<pendingSnippet.count)
        pendingSnippet = Data()
    }

    private func interrupted() {
        run(.interruptionBegan)
    }

    /// watch-real, lead's point 1: the interruption is over and the system says the app may resume: a wake mic the
    /// interruption paused starts again by the same path as the person's tap. Whether watchOS lets the mic start
    /// while the app is in the background here: not measured (a refusal pauses it with "Tap to resume", as before).
    private func interruptionEnded(_ shouldResume: Bool) {
        guard shouldResume, core.state == .paused(.interrupted), !uiTestMode else { return }
        run(.startTapped)
    }

    /// The engine stops itself when the audio route or session changes under it. Never pretend: pause.
    private func configurationChanged() {
        guard core.state.isCapturing, !uiTestMode, !capture.isRunning else { return }
        run(.interruptionBegan)
    }

    private func reportStatusIfChanged() {
        let key = core.state.statusKey + "\(core.counters.wakes)"  // not per snippet: less radio traffic (review N11)
        guard key != lastStatusKey else { return }
        lastStatusKey = key
        let status = ListeningStatus(id: UUID().uuidString, device: "watch", state: core.state, counters: core.counters,
                                     timestamp: Date().timeIntervalSince1970)
        sendMessage?(.listening(.listeningStatus(status)))
    }

    private func saveCounters() {
        guard core.counters != savedCounters else { return }
        savedCounters = core.counters
        if let data = try? JSONEncoder().encode(core.counters) { UserDefaults.standard.set(data, forKey: Keys.counters) }
    }

    // MARK: - "Tap to resume listening"

    private func askForNotificationsOnce() {
        guard !notificationsAsked, !uiTestMode else { return }
        notificationsAsked = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { @Sendable _, _ in }
    }

    private func postResumeNotification(_ reason: ListeningPauseReason) {
        guard !uiTestMode else { return }
        let content = UNMutableNotificationContent()
        content.title = "Amika stopped listening"
        content.body = reason == .lowBattery || reason == .lowPowerMode
            ? reason.text : "Tap to resume listening"
        content.threadIdentifier = "amika-listening"
        let request = UNNotificationRequest(identifier: "amika-listening-paused", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { @Sendable _ in }
    }

    private enum Keys {
        static let counters = "amika.listening.counters"
        static let gateStats = "amika.listening.speechGate"
    }
}

extension AlwaysListeningEngine {
    /// Views see a new copy only when the state, counters or last skip changed.
    fileprivate func publish() {
        if machine.state != core.state || machine.counters != core.counters || machine.lastSkip != core.lastSkip {
            machine = core
        }
    }
}
