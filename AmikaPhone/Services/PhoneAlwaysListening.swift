// Always Listening on the iPhone (D-007): the consent flag, the verifier for the Watch's snippets, and the iPhone's
// own engine (listeningDevice = phone or both). On a wake, Amika answers on the Watch when it is reachable, else on
// the iPhone. Audio stays in memory only and is released after the check (Swift copies buffers, so it is not reliably zeroed); nothing is
// written to disk or logged.
// NOT COMPILED YET on Linux; judged by the macOS CI. Battery and background behaviour: not measured.
import AVFoundation
import Foundation
import Observation
import Speech
import UIKit
import UserNotifications
import AmikaCore

/// The iPhone's mic for the wake phrase and, after a wake, for the request. One AVAudioEngine tap, converted to 16 kHz (D-47).
final class PhoneWakeCapture: @unchecked Sendable {
    enum Mode {
        case wake
        case request
    }

    static let sampleRate = AudioFormat.uploadSampleRate  // what it records is posted to /audio (D-47)
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var converter: AVAudioConverter?
    private var collector: WakeSnippetCollector
    private var recorder = UtteranceRecorder(sampleRate: PhoneWakeCapture.sampleRate)
    private var mode = Mode.wake
    private var tapInstalled = false
    private let output = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(PhoneWakeCapture.sampleRate),
                                       channels: 1, interleaved: true)!

    /// Set on the main actor, read on the audio thread: under `lock` (swiftui-pro round 2: was unlocked).
    var onSnippet: (@Sendable (Data) -> Void)? {
        get { lock.withLock { snippetSink } }
        set { lock.withLock { snippetSink = newValue } }
    }
    /// The request after a wake (nil: nobody spoke). Under `lock`, as onSnippet.
    var onRequest: (@Sendable (Data?) -> Void)? {
        get { lock.withLock { requestSink } }
        set { lock.withLock { requestSink = newValue } }
    }
    private var snippetSink: (@Sendable (Data) -> Void)?
    private var requestSink: (@Sendable (Data?) -> Void)?

    init() {
        var config = WakeSnippetCollector.Config()
        config.sampleRate = PhoneWakeCapture.sampleRate
        collector = WakeSnippetCollector(config: config)
    }

    var isRunning: Bool { engine.isRunning }

    /// Her own voice plays from this iPhone until then (seconds since 1970): wake snippets are not collected
    /// (review of voice, B1). A request being recorded after a wake is the user's and is kept. Under `lock`.
    private var deafUntil: TimeInterval = 0

    func setDeaf(until: TimeInterval) {
        lock.withLock {
            deafUntil = until
            if mode == .wake { collector.reset() }
        }
    }

    /// The session must first be activated in the foreground (Apple DTS, F-listening-01).
    func start(_ newMode: Mode) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .mixWithOthers])
        try session.setActive(true)
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw PhoneListeningError.noMicrophone }
        let nextConverter = AVAudioConverter(from: format, to: output)
        lock.withLock {
            // Under the lock (swiftui-pro round 2): a start after a wake swaps it while the old tap may still be running.
            converter = nextConverter
            mode = newMode
            collector.reset()
            recorder.wipe()
            recorder = UtteranceRecorder(sampleRate: PhoneWakeCapture.sampleRate)
        }
        if tapInstalled { input.removeTap(onBus: 0) }
        input.installTap(onBus: 0, bufferSize: 2_048, format: format) { [weak self] buffer, _ in self?.consume(buffer) }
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

    func stop() {
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        engine.stop()
        lock.withLock {
            collector.reset()
            recorder.wipe()
        }
    }

    private func consume(_ buffer: AVAudioPCMBuffer) {
        // Read once per buffer under the lock; the buffer finishes with what it read, even if start() swaps them meanwhile.
        let (current, sendSnippet, sendRequest) = lock.withLock { (converter, snippetSink, requestSink) }
        guard let converter = current else { return }
        // A 0 Hz buffer (a route change mid-tap) sizes nothing, where the division trapped (crash-audit item 10).
        guard let capacity = AudioFrames.capacity(frames: Int(buffer.frameLength), from: buffer.format.sampleRate, to: output.sampleRate),
              let converted = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return }
        let input = PhoneOneShotInput(buffer)
        var error: NSError?
        let status = converter.convert(to: converted, error: &error) { _, inputStatus in input.take(inputStatus) }
        guard status != .error, error == nil, let channel = converted.int16ChannelData?[0], converted.frameLength > 0 else { return }
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(converted.frameLength)))
        var snippets: [[Int16]] = []
        var request: UtteranceRecorder.Outcome = .recording
        let heardAt = Date().timeIntervalSince1970
        lock.withLock {
            switch mode {
            case .wake where heardAt < deafUntil: collector.reset()  // her own line, never a snippet
            case .wake: snippets = collector.feed(samples)
            case .request: request = recorder.feed(samples)
            }
        }
        for var snippet in snippets {
            sendSnippet?(PCM16.data(snippet))
            for i in snippet.indices { snippet[i] = 0 }
        }
        switch request {
        case .recording: break
        case .nothingHeard: sendRequest?(nil)
        case .done(var pcm):
            sendRequest?(PCM16.data(pcm))
            for i in pcm.indices { pcm[i] = 0 }
            lock.withLock { recorder.wipe() }
        }
    }
}

private final class PhoneOneShotInput: @unchecked Sendable {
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

enum PhoneListeningError: Error {
    case noMicrophone
}

/// Her voice on the iPhone when she answers there; `say` returns when she has finished.
@MainActor
final class PhoneVoice: NSObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    private var player: AVAudioPlayer?
    /// The system voice with her mouth on it (Shared/MouthSpeech.swift).
    private let speech = MouthSpeech()
    private var done: CheckedContinuation<Void, Never>?

    override init() {
        super.init()
        speech.delegate = self
    }

    /// Which playback is current, so a finished / cancelled callback that lands late cannot end the next one.
    private var generation = PlaybackGeneration()
    /// The playback each player or utterance belongs to. Callbacks arrive off the main actor with the object only:
    /// they read its number at once, while the object is alive (after the hop its address could be another's).
    private nonisolated let numbers = PlaybackNumbers()

    func say(text: String, audio: Data?, speed: VoiceSpeed) async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            done?.resume()  // never leave an earlier caller waiting
            done = c
            let number = generation.begin()
            numbers.reset()
            if let audio, !audio.isEmpty, let p = try? AVAudioPlayer(data: WAV.wrap(pcm: audio)) {
                player = p
                p.delegate = self
                numbers.set(number, for: p)
                VoiceMouth.shared.follow(pcm: audio, player: p)
                // The 3D look's mouth (Live3DSpeech); if play() fails, the system voice below starts its own line.
                Live3DSpeech.shared.audioStarted(text: text, seconds: p.duration)
                AliveVoice.shared.starts(text, pcm: audio, owner: self)
                if p.play() { return }
                VoiceMouth.shared.stop(owner: ObjectIdentifier(p))
            }
            guard !text.isEmpty else { finish(number); return }
            // The voice is looked up off main (SystemVoice). A stop() meanwhile ends this playback (`done` is set),
            // so the line is not read once the voice comes.
            SystemVoice.withEnglish { [weak self] voice in
                guard let self, self.generation.current == number else { return }
                let utterance = AVSpeechUtterance(string: text)
                utterance.voice = voice
                utterance.rate = speed.speechRate
                self.numbers.set(number, for: utterance)
                self.speech.speak(utterance)
                Live3DSpeech.shared.systemVoiceStarted(text: text, rate: utterance.rate)
                AliveVoice.shared.starts(text, rate: utterance.rate, owner: self)
            }
        }
    }

    /// Playback `number` is over. Ignored unless it is the current one (a late callback of a stopped playback).
    private func finish(_ number: Int?) {
        guard let number, generation.ends(number) else { return }
        Live3DSpeech.shared.stopped()
        // Only her mouth from this playback (another path may already be speaking): the clip's player, else the voice.
        VoiceMouth.shared.stop(owner: player.map { ObjectIdentifier($0) } ?? ObjectIdentifier(speech))
        AliveVoice.shared.ended(owner: self)
        player = nil
        numbers.reset()
        done?.resume()
        done = nil
    }

    /// Stop on the Watch: she falls silent here at once; `say` returns.
    func stop() {
        guard player != nil || speech.isSpeaking || speech.isPaused || done != nil else { return }  // nothing playing
        let number = generation.current
        AliveVoice.shared.stopped(owner: self)  // her body too, before finish() calls it an ending
        player?.stop()
        if speech.isSpeaking || speech.isPaused { speech.stopSpeaking(at: .immediate) }
        finish(number)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let number = numbers.number(for: player)
        Task { @MainActor in self.finish(number) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let number = numbers.number(for: utterance)
        Task { @MainActor in self.finish(number) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let number = numbers.number(for: utterance)
        Task { @MainActor in self.finish(number) }
    }
}

/// Always Listening on the iPhone: one shared instance read by PhoneModel and the views.
@MainActor
@Observable
final class PhoneListening {
    static let shared = PhoneListening()

    /// The one-time consent screen was accepted. Turning the switch on first shows it.
    var consentGiven = UserDefaults.standard.bool(forKey: Keys.consent) {
        didSet { UserDefaults.standard.set(consentGiven, forKey: Keys.consent) }
    }
    /// What views see: a copy of `core`, replaced only when what they show changes, so an idle tick re-renders nothing.
    private(set) var machine: ListeningMachine
    /// The live state machine (not observed: the engine mutates it every tick).
    @ObservationIgnored private var core: ListeningMachine
    private(set) var watchStatus: ListeningStatus?
    private(set) var phrase = WakePhraseMatcher.defaultPhrase
    private(set) var phoneEnabled = false
    private(set) var permissionNote: String?
    /// Snippets from the Watch this iPhone checked, and how many matched.
    private(set) var watchSnippetsChecked = 0
    private(set) var watchWakes = 0
    private(set) var answeringOnPhone = false

    // Wiring, set by PhoneModel.wireAlwaysListening().
    @ObservationIgnored var settingsProvider: (@MainActor () -> AmikaSettings)?
    @ObservationIgnored var watchReachable: (@MainActor () -> Bool)?
    @ObservationIgnored var sendToWatch: (@MainActor (WCMessage) -> Void)?
    /// Sends the request after a wake to the Bridge and returns her reply (PhoneModel).
    @ObservationIgnored var answer: (@MainActor (Data) async -> TalkResponse?)?

    let verifier: WakeVerifier
    private let capture = PhoneWakeCapture()
    private let voice = PhoneVoice()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var triggeredOnWatchAt: Date?
    @ObservationIgnored private var lastStatusKey = ""

    private init() {
        let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
        // SpeechAnalyzer first, SFSpeechRecognizer when it can't run; counts both while the Lab compares them.
        let transcriber: WakeTranscriber = uiTest ? FixedTranscriber(texts: ["hey amika"])
            : WakeComparison.shared.transcriber(phrase: { PhoneListening.shared.phrase })
        verifier = WakeVerifier(transcriber: transcriber)
        let saved = UserDefaults.standard.data(forKey: Keys.counters)
            .flatMap { try? JSONDecoder().decode(ListeningCounters.self, from: $0) } ?? ListeningCounters()
        core = ListeningMachine(counters: saved)
        machine = core
    }

    var state: ListeningState { machine.state }
    var isListening: Bool { machine.state.isCapturing }
    var statusText: String { machine.state.statusText(phrase: phrase) }

    var canStart: Bool {
        switch machine.state {
        case .armed: true
        case .paused(let reason): reason != .lowBattery && reason != .lowPowerMode
        default: false
        }
    }

    /// The Home status line, or nil when Always Listening is off.
    func homeLine(settings: AmikaSettings) -> String? {
        guard settings.alwaysListening else { return nil }
        var parts: [String] = []
        if settings.listeningDevice.usesWatch { parts.append(watchStatus?.line ?? "Watch: tap Start listening on the Watch") }
        if settings.listeningDevice.usesPhone { parts.append("iPhone: " + statusText) }
        return parts.joined(separator: "\n")
    }

    // MARK: - consent and permissions

    /// The consent screen's "Turn On": the mic and on-device speech recognition must both be allowed.
    func grantConsent() async -> Bool {
        let mic = await AVAudioApplication.requestRecordPermission()
        let speech = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { @Sendable status in c.resume(returning: status == .authorized) }
        }
        guard mic, speech else {
            permissionNote = !mic ? "Microphone not allowed - enable it in iPhone Settings"
                : "Speech Recognition not allowed - enable it in iPhone Settings"
            return false
        }
        // No recognizer at all counts as "can't recognize on-device" too (review N10).
        // SpeechAnalyzer (always on-device) counts too; its English model is requested now if it isn't installed.
        let onDeviceSFSpeech = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))?.supportsOnDeviceRecognition == true
        if AnalyzerSpeech.isAvailable { AnalyzerSpeech.requestInstall() }
        guard onDeviceSFSpeech || AnalyzerSpeech.isAvailable else {
            permissionNote = "This iPhone can't recognize speech on-device, so Amika won't listen (audio never goes online)."
            return false
        }
        permissionNote = nil
        consentGiven = true
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        return true
    }

    // MARK: - from the Watch

    func received(_ message: ListeningMessage) {
        switch message {
        case .wakeSnippet(let chunk):
            guard consentGiven, settingsProvider?().alwaysListening == true else { return }
            // This iPhone is playing her clip for this hour: what the Watch's mic heard may be her own line, so it
            // is not checked (D-56). The Watch hears "no match" once the snippet is whole.
            if !OwnVoiceWindow.admitsWatchSnippet(now: Date().timeIntervalSince1970, clips: HourlyClipRenderer.shared.clips,
                                                  phonePlaysClip: phonePlaysClip) {
                if chunk.chunkIndex >= chunk.totalChunks - 1 {
                    sendToWatch?(.listening(.wakeResult(WakeResult(id: chunk.id, matched: false, timestamp: Date().timeIntervalSince1970))))
                }
                return
            }
            let phrase = self.phrase
            Task {
                guard let result = await verifier.receive(chunk, phrase: phrase) else { return }
                watchSnippetsChecked += 1
                if result.matched { watchWakes += 1 }
                sendToWatch?(.listening(.wakeResult(result)))
            }
        case .listeningStatus(let status) where status.device == "watch":
            watchStatus = status
        default:
            break
        }
    }

    // MARK: - the iPhone's own engine

    func start() {
        guard timer == nil else { return }
        UIDevice.current.isBatteryMonitoringEnabled = true
        capture.onSnippet = { data in Task { @MainActor in PhoneListening.shared.snippetReady(data) } }
        capture.onRequest = { data in Task { @MainActor in await PhoneListening.shared.requestRecorded(data) } }
        observers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil,
                                                                queue: nil) { @Sendable note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began else { return }
            Task { @MainActor in PhoneListening.shared.run(.interruptionBegan) }
        })
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            Task { @MainActor in PhoneListening.shared.tick() }
        }
        timer?.tolerance = 0.05  // 10% (swiftui-pro round 2): the system may batch this wake with others
        tick()
    }

    /// "Start listening" on the iPhone: the audio session must be activated in the foreground.
    func tapStart() {
        run(.startTapped)
    }

    func tapStop() {
        run(.stopTapped)
    }

    func reportFalseWake() {
        core.reportFalseWake()
        publish()
        saveCounters()
    }

    private func tick() {
        let settings = settingsProvider?() ?? AmikaSettings()
        let nextPhrase = WakePhraseMatcher.sanitizedPhrase(settings.wakePhrase)
        if phrase != nextPhrase { phrase = nextPhrase }  // equal writes still re-render
        let nextPhoneEnabled = settings.alwaysListening && settings.listeningDevice.usesPhone
        if phoneEnabled != nextPhoneEnabled { phoneEnabled = nextPhoneEnabled }  // equal writes still re-render
        core.policy = AlwaysListeningPolicy(settings: settings)
        core.quietHours = settings.quietHours.contains(Date(), calendar: .current)
        run(.configure(enabled: phoneEnabled, consented: consentGiven))
        let level = UIDevice.current.batteryLevel
        run(.conditions(batteryPercent: level < 0 ? nil : Int((level * 100).rounded()),
                        lowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled))
        // The hourly notification plays her clip as its sound at :00 (the system plays it, not this app): the wake
        // mic is deaf for its length. The line can hold an email subject, which can be the wake phrase. Only while
        // this iPhone is the hourly's speaker with "Her voice on the iPhone" on: otherwise no clip plays here.
        if phonePlaysClip,
           let end = OwnVoiceWindow.hourlyClipEnd(now: Date().timeIntervalSince1970, clips: HourlyClipRenderer.shared.clips) {
            ownVoice(until: end, source: .hourlyClip)
        }
        run(.tick)
        // A turn handed to the Watch: listen again once the Watch is done with it (or after 30 s).
        if case .triggered = core.state, !answeringOnPhone, let at = triggeredOnWatchAt {
            let watchBusy = watchStatus?.state == "triggered"
            if (!watchBusy && Date().timeIntervalSince(at) > 3) || Date().timeIntervalSince(at) > 30 {
                triggeredOnWatchAt = nil
                run(.turnFinished)
            }
        }
        reportStatusIfChanged()
        saveCounters()
    }

    /// The hourly notification on this iPhone plays her clip (OwnVoiceWindow.phonePlaysClip).
    private var phonePlaysClip: Bool {
        OwnVoiceWindow.phonePlaysClip(speaker: PhoneTalkVoice.hourlySpeaker(),
                                      phoneVoice: (settingsProvider?() ?? AmikaSettings()).phoneVoice)
    }

    /// Her own voice plays from this iPhone until `until` (nil: it just ended): nothing heard meanwhile, nor for a
    /// tail after, starts a turn (ListeningMachine `.ownVoice`).
    func ownVoice(until: TimeInterval?, source: OwnVoiceSource) {
        _ = core.handle(until.map { .ownVoice(until: $0, source: source) } ?? .ownVoiceEnded(source: source),
                        now: Date().timeIntervalSince1970)
        capture.setDeaf(until: core.deafUntil)
    }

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
            do {
                try capture.start(.wake)
                run(.captureStarted)
            } catch {
                capture.stop()
                run(.captureFailed(micDenied: AVAudioApplication.shared.recordPermission == .denied))
            }
        case .stopCapture:
            capture.stop()
        case .sendSnippet:
            break  // the iPhone checks its own snippets in snippetReady
        case .startTurn(let quiet):
            startTurn(quiet: quiet)
        case .notifyResume(let reason):
            let content = UNMutableNotificationContent()
            content.title = "Amika stopped listening"
            content.body = reason == .lowBattery || reason == .lowPowerMode ? reason.text : "Open Amika and tap Start listening"
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "amika-listening-paused", content: content,
                                                                         trigger: nil)) { @Sendable _ in }
        }
    }

    private func snippetReady(_ data: Data) {
        var pcm = data
        let actions = core.handle(.snippetReady(verifierReachable: true), now: Date().timeIntervalSince1970)
        guard actions.contains(.sendSnippet) else {
            pcm.resetBytes(in: 0..<pcm.count)
            return
        }
        let phrase = self.phrase
        Task {
            let (matched, _) = await verifier.check(pcm, sampleRate: PhoneWakeCapture.sampleRate, phrase: phrase)
            pcm.resetBytes(in: 0..<pcm.count)
            run(.verified(matched: matched))
        }
    }

    /// Answer on the Watch if it is reachable, else here.
    private func startTurn(quiet: Bool) {
        if watchReachable?() == true {
            triggeredOnWatchAt = Date()
            sendToWatch?(.listening(.wakeResult(WakeResult(id: UUID().uuidString, matched: true, origin: "phone",
                                                           timestamp: Date().timeIntervalSince1970))))
            return
        }
        answeringOnPhone = true
        quietTurn = quiet
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        do {
            try capture.start(.request)
        } catch {
            capture.stop()
            answeringOnPhone = false
            run(.turnFinished)
        }
    }

    @ObservationIgnored private var quietTurn = false

    private func requestRecorded(_ data: Data?) async {
        guard answeringOnPhone else { return }
        capture.stop()
        if var pcm = data, let answer {
            let reply = await answer(pcm)
            pcm.resetBytes(in: 0..<pcm.count)
            if let reply {
                if quietTurn || settingsProvider?().voice == false {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)  // quiet hours: text + haptic only
                } else {
                    await voice.say(text: reply.text, audio: reply.audio, speed: settingsProvider?().voiceSpeed ?? .normal)
                }
            }
        }
        answeringOnPhone = false
        run(.turnFinished)
    }

    private func reportStatusIfChanged() {
        let key = core.state.statusKey + "\(core.counters.wakes)"
        guard key != lastStatusKey, phoneEnabled || lastStatusKey != "" else { return }
        lastStatusKey = key
        sendToWatch?(.listening(.listeningStatus(ListeningStatus(id: UUID().uuidString, device: "phone", state: core.state,
                                                                 counters: core.counters, timestamp: Date().timeIntervalSince1970))))
    }

    @ObservationIgnored private var savedCounters = ListeningCounters()

    private func saveCounters() {
        guard core.counters != savedCounters else { return }
        savedCounters = core.counters
        if let data = try? JSONEncoder().encode(core.counters) { UserDefaults.standard.set(data, forKey: Keys.counters) }
    }

    private enum Keys {
        static let consent = "amika.listening.consent"
        static let counters = "amika.listening.counters"
    }
}

extension PhoneListening {
    /// Views see a new copy only when the state, counters or last skip changed.
    fileprivate func publish() {
        if machine.state != core.state || machine.counters != core.counters || machine.lastSkip != core.lastSkip {
            machine = core
        }
    }
}
