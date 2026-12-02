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
    private(set) var spokenHours: [Date] = []
    private(set) var samples: [VoiceAtHourSample] = []
    private var player: AVAudioPlayer?
    private let speech = AVSpeechSynthesizer()
    private var pendingSpeech: (hour: Date, route: VoiceRoute)?
    /// Wake detection is held while her line plays and for a tail after it (review B1): the line can carry the wake
    /// phrase in an email subject. AlwaysListeningEngine drops snippets while this holds.
    private(set) var selfSpeech = SelfSpeechGate()
    /// This class activated the audio session for the line (not Always Listening's): deactivate it after (review N4).
    private var ownsSession = false
    /// Set by the view model: the Lab shows the new number at once.
    var onSample: (@MainActor ([VoiceAtHourSample]) -> Void)?

    override init() {
        super.init()
        let d = UserDefaults.standard
        spokenHours = (d.array(forKey: Self.spokenKey) as? [Double] ?? []).map(Date.init(timeIntervalSince1970:))
        if let data = d.data(forKey: Self.samplesKey) {
            samples = (try? JSONDecoder().decode([VoiceAtHourSample].self, from: data)) ?? []
        }
        speech.delegate = self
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
        ownsSession = !keepSession
        if !keepSession {
            // .playback with the default policy: the speaker is allowed (not .longFormAudio, which needs a Bluetooth
            // route on older watchOS and never plays on the speaker while charging). Spike a2 in docs/VOICE.md.
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .spokenAudio)
            try? session.setActive(true)
        }
        if let clip = HourlyRuntime.clip(for: hour, in: HourlyVoiceClips.shared.clips),
           let player = try? AVAudioPlayer(contentsOf: HourlyVoiceClips.directory.appendingPathComponent(clip.fileName)) {
            player.delegate = self
            self.player = player
            selfSpeech.began(now: Date().timeIntervalSince1970)
            if player.play() {
                // play() returned: the audio is queued. The output latency after this is not measured.
                record(VoiceAtHourSample(hour: hour.timeIntervalSince1970, audioStart: Date().timeIntervalSince1970, route: route))
                return true
            }
        }
        guard !text.isEmpty else {
            finished()
            record(VoiceAtHourSample(hour: hour.timeIntervalSince1970, audioStart: nil, route: route))
            return false
        }
        // System voice: the sample is taken when the synthesizer says it started (didStart).
        pendingSpeech = (hour, route)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = speed.speechRate
        selfSpeech.began(now: Date().timeIntervalSince1970)
        speech.speak(utterance)
        // The synthesizer may never start in the background (spike a2', not measured): no didStart in 5 s = lost.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard let self, let pending = self.pendingSpeech, pending.hour == hour else { return }
            self.pendingSpeech = nil
            self.speech.stopSpeaking(at: .immediate)
            self.record(VoiceAtHourSample(hour: hour.timeIntervalSince1970, audioStart: nil, route: pending.route))
            self.finished()
        }
        return true
    }

    /// Her line is over (played, stopped or never started): the wake mic's tail starts, the session is let go.
    fileprivate func finished() {
        player = nil
        selfSpeech.ended(now: Date().timeIntervalSince1970)
        if ownsSession {
            ownsSession = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// Another path plays her line (the hourly arriving with the app open): hold wake detection for the longest line.
    func holdWake() { selfSpeech.began(now: Date().timeIntervalSince1970) }

    /// For AlwaysListeningEngine: may a wake snippet that ended now be checked?
    func admitsWakeSnippet(now: Date = Date()) -> Bool { selfSpeech.admits(snippetAt: now.timeIntervalSince1970) }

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
        selfSpeech.began(now: Date().timeIntervalSince1970)  // still hers until Continue or Stop
        player?.pause()
        if speech.isSpeaking { speech.pauseSpeaking(at: .word) }
    }

    func resumeAfterRoute() {
        player?.play()
        if speech.isPaused { speech.continueSpeaking() }
    }

    func stopAfterRoute() {
        player?.stop()
        speech.stopSpeaking(at: .immediate)
        finished()
    }

    /// An hour a Watch route was meant to speak and did not (the session was not running, the app was suspended).
    func recordMissed(hour: Date, route: VoiceRoute) {
        guard !hasSpoken(hour) else { return }
        record(VoiceAtHourSample(hour: hour.timeIntervalSince1970, audioStart: nil, route: route))
    }

    private func record(_ sample: VoiceAtHourSample) {
        samples = VoiceLab.add(sample, to: samples)
        if let data = try? JSONEncoder().encode(samples) { UserDefaults.standard.set(data, forKey: Self.samplesKey) }
        onSample?(samples)
    }

    /// Delete All: the spoken hours and the Lab samples (times only, no content).
    func wipe() {
        player?.stop()
        player = nil
        spokenHours = []
        samples = []
        UserDefaults.standard.removeObject(forKey: Self.spokenKey)
        UserDefaults.standard.removeObject(forKey: Self.samplesKey)
    }
}

extension HourVoice: AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.finished() }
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
            self.record(VoiceAtHourSample(hour: pending.hour.timeIntervalSince1970, audioStart: now, route: pending.route))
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
    /// Hours after this have not been judged yet for the Lab (review B2): set at Start, moved on by every tick.
    @ObservationIgnored private var lastChecked: Date?

    var isRunning: Bool { state.isRunning }
    /// True while Companion Mode's own workout session runs. Other features (heart's Moments, spec 4.4's workout rule)
    /// must treat this as "no workout": it is a keep-awake session, never exercise, and never saved to Health.
    var isActive: Bool { state.isRunning }

    func configure(uiTestMode: Bool) {
        self.uiTestMode = uiTestMode
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
        refresh()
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
        let next = CompanionGuard.next(state, stop: stop, now: Date())
        if state.isRunning, !next.isRunning { end(stop ?? .switchOff) } else { state = next }
        updateNextRoute()
    }

    /// The Start button (watchOS: from the app in the foreground).
    func start() async {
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
            lastChecked = Date()
            runLoop()
        } catch {
            state = .stopped(.healthDenied)
        }
        updateNextRoute()
    }

    func stopTapped() {
        end(nil)
        state = CompanionGuard.next(.ready, stop: currentStop(), now: Date())
    }

    private func end(_ reason: CompanionStop?) {
        accountForMissedHours(now: Date())
        lastChecked = nil
        loop?.cancel()
        loop = nil
        session?.end()  // no builder, no finishWorkout: nothing is saved to Health
        session = nil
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

    /// Every hour Companion Mode was meant to speak counts in "She spoke at :00" (review B2): an hour slept through
    /// (the app suspended over :00) or woken past its 2-minute window is recorded as lost when the app next runs.
    private func accountForMissedHours(now: Date) {
        guard let last = lastChecked, state.isRunning else { return }
        let hours = VoiceLab.unaccountedHours(after: last, now: now, calendar: .current, window: CompanionGuard.speakWindow,
                                              spoken: HourVoice.shared.spokenHours, samples: HourVoice.shared.samples)
        for hour in hours where route(for: hour).route == .companion {
            HourVoice.shared.recordMissed(hour: hour, route: .companion)
            HourVoice.shared.markSpoken(hour)
        }
        lastChecked = max(last, now.addingTimeInterval(-CompanionGuard.speakWindow))
    }

    private func tick(now: Date = Date()) {
        accountForMissedHours(now: now)
        if let stop = currentStop(now: now) {
            end(stop)
            return
        }
        updateNextRoute()
        guard let hour = CompanionGuard.hourToSpeak(now: now, calendar: .current), !HourVoice.shared.hasSpoken(hour) else { return }
        let decision = route(for: hour)
        if decision.route == .silent {
            HourVoice.shared.playHapticsOnly(hour: hour, settings: settings, mute: muteProvider?(), conditions: DeviceState.conditions(),
                                             needsReply: HourlyScheduler.shared.inputs?().digest?.needsReplyCount ?? 0)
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

    /// `armedFor`: the smart alarm's armed hour (by default the chain's own); the chain passes the hour it is about to
    /// arm to ask whether it would go there.
    func route(for hour: Date, armedFor: Date? = nil) -> VoiceRouteDecision {
        // Companion Mode's own session is not the user's workout (VoiceRoute: workoutActive stays false for it).
        // On the charger the iPhone is the speaker (HourlyRuntime.speaker, spec 13.8); review B3.
        let device = WKInterfaceDevice.current()
        let charging = !uiTestMode && (device.batteryState == .charging || device.batteryState == .full)
        return HourlyRuntime.voiceRoute(at: hour, calendar: .current, settings: settings, mute: muteProvider?(),
                                 conditions: DeviceState.conditions(),
                                 state: VoiceRouteState(speaker: charging ? .phone : .watch, companionRunning: state.isRunning,
                                                        smartAlarmArmedFor: armedFor ?? SmartAlarmChain.shared.armedFor,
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
        // Heart (merged): Companion Mode's session is not the user's exercise (AmikaCore ExerciseSignal).
        HealthKitManager.shared.companionActive = { CompanionMode.shared.isActive }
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
        chain.configure(uiTestMode: uiTest)
        let lab = self.lab
        HourVoice.shared.onSample = { samples in lab.voiceSamplesChanged(samples) }
        lab.voiceSamplesChanged(HourVoice.shared.samples)
    }

    /// Settings arrived or the app came to the front: re-check the guards, re-arm the smart alarm (foreground only).
    func voiceRoutesRefresh() {
        CompanionMode.shared.refresh()
        SmartAlarmChain.shared.revalidate()  // review B3: settings, mute or the charger may have changed the armed hour
        SmartAlarmChain.shared.armIfPossible()
    }
}
