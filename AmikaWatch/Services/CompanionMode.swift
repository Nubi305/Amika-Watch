// Voice at :00 (D-26, docs/VOICE.md). Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// NOT measured on a real Watch: whether she is heard at :00 wrist-down, the delay, and the battery cost are Lab checks.
import AVFoundation
import Foundation
import HealthKit
import Observation
import WatchKit
import AmikaCore

/// Plays her line for an hour at :00 (Companion Mode, the smart alarm) and remembers which hours were spoken, so the
/// hourly arriving with the app open does not say it twice. Records the Lab's "she spoke at :00" sample.
/// The audio: her clip from the iPhone (HourlyVoiceClips) if there is one, else the system voice reads the line.
@MainActor
final class HourVoice: NSObject {
    static let shared = HourVoice()

    private static let spokenKey = "amika.voice.spokenHours"
    private static let samplesKey = "amika.voice.atHourSamples"
    private static let ledgerKey = "amika.voice.hourLedger"
    private(set) var spokenHours: [Date] = []
    private(set) var samples: [VoiceAtHourSample] = []
    /// Which hours are already accounted for, and since when Companion Mode runs (review B2). Times only.
    private(set) var ledger = VoiceHourLedger()
    private var player: AVAudioPlayer?
    /// The system voice with her mouth on it (Shared/MouthSpeech.swift): Companion Mode and the smart alarm's hour
    /// move her mouth and nod as the clip or the line plays (mouth-everywhere).
    private let speech = MouthSpeech()
    private var pendingSpeech: (hour: Date, route: VoiceRoute)?
    /// True while this class holds the audio session it activated itself (not Always Listening's).
    private var ownsSession = false
    private var playing = false
    /// Set by the view model: the Lab shows the new number at once.
    var onSample: (@MainActor ([VoiceAtHourSample]) -> Void)?
    /// Her line starts (the time it should be over, seconds since 1970) or has ended (nil): Always Listening must
    /// not hear its own speaker as the user (review B1).
    var onOwnVoice: (@MainActor (TimeInterval?) -> Void)?
    /// Whether the voice rules let her speak at an hour (settings, mute and the device's conditions as they are now).
    var speaksProvider: (@MainActor (Date) -> Bool)?
    /// A Talk turn is running: the audio session is the turn's, so the end of her line must not deactivate it.
    var talkActive: (@MainActor () -> Bool)?

    override init() {
        super.init()
        let d = UserDefaults.standard
        spokenHours = (d.array(forKey: Self.spokenKey) as? [Double] ?? []).map(Date.init(timeIntervalSince1970:))
        if let data = d.data(forKey: Self.samplesKey) {
            samples = (try? JSONDecoder().decode([VoiceAtHourSample].self, from: data)) ?? []
        }
        if let data = d.data(forKey: Self.ledgerKey) {
            ledger = (try? JSONDecoder().decode(VoiceHourLedger.self, from: data)) ?? VoiceHourLedger()
        }
        speech.delegate = self
    }

    // MARK: every planned hour is spoken, late or missed (review B2)

    /// Records as missed every hour a Watch route was meant to speak that came and went with nothing (the app was
    /// suspended over :00, was closed, or woke too late). Run whenever the app runs.
    func audit(now: Date = Date()) {
        let result = VoiceLab.unaccounted(ledger: ledger, smartAlarmArmedFor: SmartAlarmChain.shared.chain.armedFor, now: now,
                                          calendar: .current, samples: samples) { hour in
            self.speaksProvider?(hour) ?? true
        }
        for sample in result.missed { record(sample) }
        if result.ledger != ledger {
            ledger = result.ledger
            saveLedger()
        }
    }

    func companionStarted(at now: Date = Date()) {
        ledger.companionSince = now.timeIntervalSince1970
        saveLedger()
    }

    /// Companion Mode ended: the hours up to now are settled first.
    func companionEnded(now: Date = Date()) {
        guard ledger.companionSince != nil else { return }
        audit(now: now)
        ledger.companionSince = nil
        saveLedger()
    }

    private func saveLedger() {
        if let data = try? JSONEncoder().encode(ledger) { UserDefaults.standard.set(data, forKey: Self.ledgerKey) }
    }

    func hasSpoken(_ hour: Date) -> Bool {
        !HourlyRuntime.shouldSpeak(hour: hour, onArrival: true, spokenHours: spokenHours)
    }

    func markSpoken(_ hour: Date) {
        spokenHours = HourlyRuntime.rememberSpoken(hour, in: spokenHours, now: Date())
        UserDefaults.standard.set(spokenHours.map(\.timeIntervalSince1970), forKey: Self.spokenKey)
    }

    /// Says the hour now through the Watch's output (the speaker, or AirPods connected to the Watch: the system
    /// picks). `keepSession`: Always Listening holds a playAndRecord session; her line plays through it unchanged,
    /// so its mic keeps running (docs/ALWAYS_LISTENING.md). Returns false when nothing could play (a lost hour).
    @discardableResult
    func speak(hour: Date, text: String, route: VoiceRoute, speed: VoiceSpeed, keepSession: Bool) -> Bool {
        guard !hasSpoken(hour) else { return true }
        markSpoken(hour)
        // Missed until the audio is known to have started: if the clip never plays or the synthesizer never starts
        // (in the background: not measured), the hour still has its line in the Lab (review B2).
        record(VoiceAtHourSample(hour: hour.timeIntervalSince1970, audioStart: nil, route: route))
        // watch-real: her hour line holds the session through its one owner (AudioSessionDriver). Under the open wake
        // mic (`keepSession`) the owner keeps its play-and-record session unchanged, so the mic keeps running; alone,
        // the session is .playback with the default policy: the speaker is allowed (not .longFormAudio, which needs a
        // Bluetooth route on older watchOS and never plays on the speaker while charging). Spike a2 in docs/VOICE.md.
        _ = keepSession
        let clipURL = HourlyRuntime.clip(for: hour, in: HourlyVoiceClips.shared.clips)
            .map { HourlyVoiceClips.directory.appendingPathComponent($0.fileName) }
        let hasClip = clipURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        guard hasClip || !text.isEmpty else { return false }  // nothing can play: a lost hour
        // watch-real (reviewer round 30): the session is acquired with a callback, never waited for on the main
        // actor; her line plays in it. If it cannot play there, the hour stays missed in the Lab (its sample above).
        lineGeneration += 1
        let generation = lineGeneration
        let play: @MainActor @Sendable () -> Void = { [weak self] in
            guard let self, self.lineGeneration == generation else { return }
            self.playLine(hour: hour, text: text, route: route, speed: speed)
        }
        if ownsSession {
            play()
        } else {
            ownsSession = true
            AudioSessionDriver.shared.acquire(.hourLine, done: { _ in play() })
        }
        return true
    }

    /// Bumped by each line: a session callback for an older line plays nothing.
    private var lineGeneration = 0

    /// In the session callback: the clip, else the system voice.
    private func playLine(hour: Date, text: String, route: VoiceRoute, speed: VoiceSpeed) {
        let now = Date().timeIntervalSince1970
        let clipURL = HourlyRuntime.clip(for: hour, in: HourlyVoiceClips.shared.clips)
            .map { HourlyVoiceClips.directory.appendingPathComponent($0.fileName) }
        if let clip = HourlyRuntime.clip(for: hour, in: HourlyVoiceClips.shared.clips), let clipURL,
           let player = try? AVAudioPlayer(contentsOf: clipURL) {
            player.delegate = self
            self.player = player
            VoiceMouth.shared.follow(file: clipURL, player: player)
            // Before the first sample leaves the speaker: the open wake mic stops hearing (review B1).
            playing = true
            onOwnVoice?(now + player.duration)
            if player.play() {
                // play() returned: the audio is queued. The output latency after this is not measured.
                record(VoiceAtHourSample(hour: hour.timeIntervalSince1970, audioStart: Date().timeIntervalSince1970, route: route,
                                         voice: HourlyVoiceLabel(clipVoice: clip.voice)))
                return
            }
            VoiceMouth.shared.stop(owner: ObjectIdentifier(player))
            self.player = nil
        }
        guard !text.isEmpty else {
            finished()
            return
        }
        // System voice: the sample is taken when the synthesizer says it started (didStart). Its length is not known
        // ahead: the wake mic is deaf until didFinish, for at most AlwaysListeningPolicy.ownVoiceMax.
        pendingSpeech = (hour, route)
        playing = true
        onOwnVoice?(now + AlwaysListeningPolicy().ownVoiceMax)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = SystemVoice.englishIfReady  // never looked up on main (SystemVoice)
        utterance.rate = speed.speechRate
        speech.speak(utterance)
        // The synthesizer may never start in the background (spike a2', not measured): no didStart within 5 s and
        // the hour stays missed (its provisional sample), the synthesizer is stopped and the session given back.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.startWatchdog))
            guard let self, let pending = self.pendingSpeech, pending.hour == hour else { return }
            self.pendingSpeech = nil
            self.speech.stopSpeaking(at: .immediate)
            self.finished()
        }
    }

    private static let startWatchdog: TimeInterval = 5

    /// Her line is over (played out, stopped, or never started): the wake mic hears again after its tail, and the
    /// audio session this class activated is given back, so the user's own audio can resume (review N4). Not under
    /// a Talk turn that started during her line: the session is the turn's now, and the turn lets it go.
    private func finished() {
        if playing {
            playing = false
            onOwnVoice?(nil)
        }
        if ownsSession {
            ownsSession = false
            // watch-real: deactivated by the owner only if no Talk turn, wake mic or clip still holds it.
            AudioSessionDriver.shared.release(.hourLine)
        }
    }

    /// Haptics Only (spec 18.9): the pattern for this hour, once, when the app runs at :00. Returns true if it played.
    @discardableResult
    func playHapticsOnly(hour: Date, settings: AmikaSettings, mute: HourlyMute?, conditions: DeviceConditions,
                         needsReply: Int) -> Bool {
        let pattern = HourHaptics.pattern(at: hour, calendar: .current, settings: settings, mute: mute,
                                          conditions: conditions, needsReply: needsReply)
        guard !pattern.isEmpty, !hasSpoken(hour) else { return false }
        markSpoken(hour)
        Task { @MainActor in
            for (index, kind) in pattern.enumerated() {
                if index > 0 { try? await Task.sleep(for: .seconds(HourHaptics.spacing)) }
                Haptics.play(kind)
            }
        }
        return true
    }

    // AirPods lost mid-line (spec 16.4-e, SpeechRouteGuard).
    var isSpeaking: Bool { (player?.isPlaying ?? false) || speech.isSpeaking }

    func pauseForRoute() {
        player?.pause()
        if speech.isSpeaking { speech.pauseSpeaking(at: .word) }
    }

    /// "Continue" after the ask (up to 30 s later): the deaf window of the first start has run out by then, so the
    /// wake mic is told again before a sample plays.
    func resumeAfterRoute() {
        let now = Date().timeIntervalSince1970
        if let player, !player.isPlaying {
            playing = true
            onOwnVoice?(now + max(0, player.duration - player.currentTime))
            player.play()
        }
        if speech.isPaused {
            playing = true
            onOwnVoice?(now + AlwaysListeningPolicy().ownVoiceMax)
            speech.continueSpeaking()
        }
    }

    func stopAfterRoute() {
        if let player { VoiceMouth.shared.stop(owner: ObjectIdentifier(player)) }
        player?.stop()
        player = nil
        if speech.isSpeaking || speech.isPaused { speech.stopSpeaking(at: .immediate) }
        finished()
    }

    /// An hour a Watch route was meant to speak and did not, for a reason known right then (a Talk turn was running,
    /// the smart alarm's session ended early). Hours nobody was awake for are found by `audit`. Never replaces an
    /// hour whose audio did start.
    func recordMissed(hour: Date, route: VoiceRoute) {
        let at = hour.timeIntervalSince1970
        guard !samples.contains(where: { abs($0.hour - at) < 1 && $0.audioStart != nil }) else { return }
        record(VoiceAtHourSample(hour: at, audioStart: nil, route: route))
    }

    /// An hour spoken by another path of this app (the hourly arriving with the app open, HourlyScheduler): it has
    /// its line in the Lab too (review N8).
    func recordSpoken(hour: Date, route: VoiceRoute, audioStart: Date = Date(), voice: HourlyVoiceLabel? = nil) {
        record(VoiceAtHourSample(hour: hour.timeIntervalSince1970, audioStart: audioStart.timeIntervalSince1970, route: route,
                                 voice: voice))
    }

    private func record(_ sample: VoiceAtHourSample) {
        samples = VoiceLab.add(sample, to: samples)
        if let data = try? JSONEncoder().encode(samples) { UserDefaults.standard.set(data, forKey: Self.samplesKey) }
        onSample?(samples)
    }

    /// Delete All: the spoken hours, the Lab samples and the ledger (times only, no content); her line stops.
    func wipe() {
        pendingSpeech = nil
        stopAfterRoute()
        spokenHours = []
        samples = []
        ledger = VoiceHourLedger()
        for key in [Self.spokenKey, Self.samplesKey, Self.ledgerKey] { UserDefaults.standard.removeObject(forKey: key) }
        onSample?(samples)
    }
}

extension HourVoice: AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedClip = ObjectIdentifier(player)
        Task { @MainActor in
            VoiceMouth.shared.ended(owner: finishedClip)
            self.player = nil
            self.finished()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let now = Date().timeIntervalSince1970
        Task { @MainActor in
            guard let pending = self.pendingSpeech else { return }
            self.pendingSpeech = nil
            self.record(VoiceAtHourSample(hour: pending.hour.timeIntervalSince1970, audioStart: now, route: pending.route,
                                          voice: .system))
        }
    }
}

/// Companion Mode: an indoor Mind & Body workout session keeps the Watch app running wrist-down, so at :00 she speaks
/// through the Watch speaker by herself (spike a1/a4: "Your app continues to run throughout the entire workout
/// session", and may play short audio in the background). Costs, said plainly in Settings: the session moves the
/// Activity rings (spike a6) and samples heart rate at high frequency (battery: not measured; Lab check).
/// No workout is saved to Health: there is no HKLiveWorkoutBuilder and finishWorkout is never called.
/// Started only by a tap (watchOS starts the session from the app in front); a guard (battery floor, Low Power Mode,
/// bedtime = quiet hours, charging, the switch) ends it and it never restarts by itself.
@MainActor
@Observable
final class CompanionMode: NSObject {
    static let shared = CompanionMode()

    private(set) var state: CompanionModeState = .off
    /// What she will do at the next hour (Debug line).
    private(set) var nextRoute: VoiceRouteDecision?

    @ObservationIgnored var settingsProvider: (@MainActor () -> AmikaSettings)?
    /// The line for an hour (the hourly plan's body, or the clip's text).
    @ObservationIgnored var lineProvider: (@MainActor (Date) -> String)?
    @ObservationIgnored var muteProvider: (@MainActor () -> HourlyMute?)?
    @ObservationIgnored var alwaysListeningActive: (@MainActor () -> Bool)?
    @ObservationIgnored var isTalking: (@MainActor () -> Bool)?
    @ObservationIgnored private var uiTestMode = false
    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var loop: Task<Void, Never>?
    /// Amika was closed while Companion Mode ran: said on the screen until the next Start or guard.
    @ObservationIgnored private var interrupted = false

    var isRunning: Bool { state.isRunning }
    /// True while Companion Mode's own workout session runs. Other features (heart's Moments, spec 4.4's workout rule)
    /// must treat this as "no workout": it is a keep-awake session, never exercise, and never saved to Health.
    var isActive: Bool { state.isRunning }

    func configure(uiTestMode: Bool) {
        self.uiTestMode = uiTestMode
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
        // A launch with Companion Mode still on the books: the app was closed (or crashed) while it ran, and this
        // process has no session. The hours since are settled as missed and the screen says so; whether the system
        // kept the old workout session alive is not measured (no recovery is attempted).
        if !uiTestMode, HourVoice.shared.ledger.companionSince != nil {
            HourVoice.shared.companionEnded()
            interrupted = true
        } else {
            HourVoice.shared.audit()
        }
        refresh()
    }

    /// The Watch on its charger is off the wrist (the only public sign, docs/HOURLY.md 1d): the iPhone speaks then.
    private var speaker: HourlySpeaker {
        guard !uiTestMode else { return .watch }
        let battery = WKInterfaceDevice.current().batteryState
        return battery == .charging || battery == .full ? .phone : .watch
    }

    private var settings: AmikaSettings { settingsProvider?() ?? AmikaSettings() }

    private func currentStop(now: Date = Date()) -> CompanionStop? {
        let device = WKInterfaceDevice.current()
        let level = device.batteryLevel
        let charging = device.batteryState == .charging || device.batteryState == .full
        return CompanionGuard.stop(now: now, calendar: .current, settings: settings,
                                   batteryPercent: uiTestMode || level < 0 ? nil : Int((level * 100).rounded()),
                                   charging: uiTestMode ? false : charging,
                                   lowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }

    /// Re-reads the guards (settings changed, app came to the front). Ends a running session if one now applies.
    func refresh() {
        let stop = currentStop()
        var next = CompanionGuard.next(state, stop: stop, now: Date())
        if interrupted, next == .ready { next = .stopped(.interrupted) }  // Start is still offered (canStart)
        if state.isRunning, !next.isRunning { end(stop ?? .switchOff) } else if state != next { state = next }
        updateNextRoute()
    }

    /// The Start button is offered: nothing stops Companion Mode now and it is not running.
    var canStart: Bool {
        switch state {
        case .ready, .stopped(.interrupted): true
        default: false
        }
    }

    /// The Start button (watchOS: from the app in the foreground).
    func start() async {
        interrupted = false
        if let stop = currentStop() {
            state = CompanionGuard.next(state, stop: stop, now: Date())
            return
        }
        if uiTestMode {
            state = .running(since: Date().timeIntervalSince1970)
            updateNextRoute()
            return
        }
        guard HKHealthStore.isHealthDataAvailable() else {
            state = .stopped(.unsupported)
            return
        }
        do {
            // Sharing the workout type is what starting a workout session needs; nothing is ever saved.
            try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [])
            let configuration = HKWorkoutConfiguration()
            configuration.activityType = .mindAndBody
            configuration.locationType = .indoor
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            session.delegate = self
            self.session = session
            session.startActivity(with: Date())
            state = .running(since: Date().timeIntervalSince1970)
            HourVoice.shared.companionStarted()
            SmartAlarmChain.shared.recheck()  // Companion Mode speaks the armed hour now: no alarm on top
            runLoop()
        } catch {
            state = .stopped(.healthDenied)
        }
        updateNextRoute()
    }

    /// Wrist part 3 (opt-in): the first time the app comes to the front after quiet hours, start as if Start were
    /// tapped (AmikaCore CompanionAutoStart: once a morning, never against a guard). Called when the app is active.
    func autoStartIfDue(now: Date = Date()) {
        guard !uiTestMode else { return }
        let last = UserDefaults.standard.object(forKey: CompanionAutoStart.lastKey) as? Date
        guard CompanionAutoStart.shouldStart(now: now, calendar: .current, settings: settings, canStart: canStart,
                                             lastAutoStart: last) else { return }
        UserDefaults.standard.set(now, forKey: CompanionAutoStart.lastKey)  // once, even if the start then fails
        Task { await start() }
    }

    func stopTapped() {
        end(nil)
        state = CompanionGuard.next(.ready, stop: currentStop(), now: Date())
    }

    private func end(_ reason: CompanionStop?) {
        loop?.cancel()
        loop = nil
        session?.end()  // no builder, no finishWorkout: nothing is saved to Health
        session = nil
        HourVoice.shared.companionEnded()
        if let reason { state = reason == .switchOff ? .off : .stopped(reason) }
        updateNextRoute()
    }

    /// Wakes each minute and at each :00 (CompanionGuard.nextCheck): checks the guards, speaks the hour.
    private func runLoop() {
        loop?.cancel()
        loop = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let now = Date()
                let wake = CompanionGuard.nextCheck(after: now, calendar: .current)
                try? await Task.sleep(for: .seconds(max(0.2, wake.timeIntervalSince(now))))
                guard let self, !Task.isCancelled else { return }
                self.tick()
            }
        }
    }

    private func tick(now: Date = Date()) {
        // First the hours that passed while the app slept: each gets its line in the Lab (review B2).
        HourVoice.shared.audit(now: now)
        if let stop = currentStop(now: now) {
            end(stop)
            return
        }
        updateNextRoute()
        guard let hour = CompanionGuard.hourToSpeak(now: now, calendar: .current), !HourVoice.shared.hasSpoken(hour) else { return }
        let decision = route(for: hour)
        if decision.route == .silent {
            HourVoice.shared.playHapticsOnly(hour: hour, settings: settings, mute: muteProvider?(), conditions: DeviceState.conditions(),
                                             needsReply: HourlyScheduler.shared.inputs?().digest?.alertingCount ?? 0)  // D-59
            return
        }
        guard decision.route == .companion else { return }
        guard isTalking?() != true else {
            HourVoice.shared.recordMissed(hour: hour, route: .companion)  // never over a Talk turn
            HourVoice.shared.markSpoken(hour)
            return
        }
        HourVoice.shared.speak(hour: hour, text: lineProvider?(hour) ?? "", route: .companion, speed: settings.voiceSpeed,
                               keepSession: alwaysListeningActive?() ?? false)
    }

    func route(for hour: Date) -> VoiceRouteDecision {
        // Companion Mode's own session is not the user's workout (VoiceRoute: workoutActive stays false for it).
        HourlyRuntime.voiceRoute(at: hour, calendar: .current, settings: settings, mute: muteProvider?(),
                                 conditions: DeviceState.conditions(),
                                 state: VoiceRouteState(speaker: speaker, companionRunning: state.isRunning,
                                                        smartAlarmArmedFor: SmartAlarmChain.shared.armedFor,
                                                        hasClip: HourlyRuntime.clip(for: hour, in: HourlyVoiceClips.shared.clips) != nil))
    }

    private func updateNextRoute() {
        guard let hour = HourlySchedule.hoursAhead(after: Date(), count: 1, calendar: .current).first else { return }
        let decision = route(for: hour)
        if decision != nextRoute { nextRoute = decision }
    }

    fileprivate func sessionEnded(by error: Bool) {
        guard state.isRunning else { return }
        loop?.cancel()
        loop = nil
        session = nil
        HourVoice.shared.companionEnded()
        // The system ended it (another workout started: one session at a time, spike a4).
        state = .stopped(error ? .unsupported : .userWorkout)
        updateNextRoute()
    }
}

extension CompanionMode: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .ended || toState == .stopped else { return }
        Task { @MainActor in CompanionMode.shared.sessionEnded(by: false) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in CompanionMode.shared.sessionEnded(by: true) }
    }
}

// MARK: - wiring, appended to the view model by the voice piece

extension WatchViewModel {
    var companionMode: CompanionMode { .shared }
    var smartAlarmChain: SmartAlarmChain { .shared }

    /// Connects Companion Mode, the smart-alarm chain and the Lab to the settings and the hourly plan.
    func wireVoiceRoutes() {
        SpeechRouteGuard.shared.talkVoice = { [weak self] in self?.talkVoice }
        SpeechRouteGuard.shared.talkListening = { [weak self] in
            if case .listening = self?.talk.state { return true }
            return false
        }
        SpeechRouteGuard.shared.endListening = { [weak self] in self?.talkInput(.stop) }
        SpeechRouteGuard.shared.start()
        let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
        let provider: @MainActor () -> AmikaSettings = { [weak self] in
            var s = self?.settings ?? AmikaSettings()
            // UI tests: the screen's controls exist, whatever the CI runner's clock says about quiet hours.
            if uiTest { s.companionMode = true; s.smartAlarmChain = true; s.quietHours.enabled = false }
            return s
        }
        let line: @MainActor (Date) -> String = { hour in
            let plan = HourlyScheduler.shared.lastPlan
            guard let note = plan.first(where: { abs($0.fireDate.timeIntervalSince(hour)) < 1 }) else { return "" }
            return HourlyRuntime.body(for: note, clips: HourlyVoiceClips.shared.clips)
        }
        HourVoice.shared.speaksProvider = { hour in
            // The device as it is now (VoiceOver, Water Lock, Low Power), like tick(): an hour she was never to
            // speak in is not counted as missed.
            HourlyRuntime.speaksAt(hour, calendar: .current, settings: provider(), mute: HourlyScheduler.shared.mute,
                                   conditions: uiTest ? DeviceConditions() : DeviceState.conditions())
        }
        HourVoice.shared.talkActive = { [weak self] in self.map { $0.talk.state != .idle } ?? false }
        // Her line into an open wake mic: Always Listening is deaf while it plays and for a tail after (review B1).
        HourVoice.shared.onOwnVoice = { until in AlwaysListeningEngine.shared.ownVoice(until: until, source: .hourLine) }
        // Heart's Moments: Companion Mode's keep-awake session is never exercise (ExerciseSignal).
        HealthKitManager.shared.companionActive = { CompanionMode.shared.isActive }
        let companion = CompanionMode.shared
        companion.settingsProvider = provider
        companion.lineProvider = line
        companion.muteProvider = { HourlyScheduler.shared.mute }
        companion.alwaysListeningActive = { AlwaysListeningEngine.shared.isListening }
        companion.isTalking = { [weak self] in self.map { $0.talk.state != .idle } ?? false }
        companion.configure(uiTestMode: uiTest)
        let chain = SmartAlarmChain.shared
        chain.settingsProvider = provider
        chain.lineProvider = line
        chain.muteProvider = { HourlyScheduler.shared.mute }
        chain.alwaysListeningActive = { AlwaysListeningEngine.shared.isListening }
        chain.isTalking = { [weak self] in self.map { $0.talk.state != .idle } ?? false }
        chain.configure(uiTestMode: uiTest)
        let lab = self.lab
        HourVoice.shared.onSample = { samples in lab.voiceSamplesChanged(samples) }
        lab.voiceSamplesChanged(HourVoice.shared.samples)
    }

    /// Settings arrived or the app came to the front: re-check the guards, re-arm the smart alarm (foreground only).
    func voiceRoutesRefresh() {
        HourVoice.shared.audit()  // "when the app next runs": the hours it slept through
        CompanionMode.shared.refresh()
        CompanionMode.shared.autoStartIfDue()  // wrist part 3: the opt-in morning start
        SmartAlarmChain.shared.recheck()  // an armed hour that no longer speaks is disarmed (review B3)
        SmartAlarmChain.shared.armIfPossible()
    }

    /// Delete All: her line stops, Companion Mode ends, the armed alarm is cancelled, and their records go.
    func wipeVoiceRoutes() {
        CompanionMode.shared.stopTapped()
        UserDefaults.standard.removeObject(forKey: CompanionAutoStart.lastKey)
        SmartAlarmChain.shared.wipe()
        HourVoice.shared.wipe()
    }
}
