// Voice at :00, the smart-alarm chain (EXPERIMENT, D-26, docs/VOICE.md). Written on Linux; compiled by the macOS CI.
// NOT measured: whether a smart-alarm session may play her voice on the speaker is undocumented (spike c1).
import AVFoundation
import Foundation
import Observation
import WatchKit
import AmikaCore

/// One smart-alarm extended runtime session armed for the next hour she speaks (SmartAlarmPlan). It starts a minute
/// before :00; at :00 it taps with notifyUser (required; it shows the system alarm alert when the app is not in front,
/// spike c3), she says the line, and the session ends.
/// A "chain" only as far as Apple allows: a session can be armed only while the app is active in the foreground, one
/// at a time (spike c2, DTS forums/thread/794730), so a running session cannot arm the next one. The next hour is armed
/// each time the app is opened. Between openings, the hours fall back to the other routes.
@MainActor
@Observable
final class SmartAlarmChain: NSObject {
    static let shared = SmartAlarmChain()

    private static let stateKey = "amika.voice.smartAlarm"
    private(set) var chain = SmartAlarmChainState()
    var armedFor: Date? { chain.current(now: Date()).armedFor }

    /// An app has one type of extended runtime session (Apple, "Using extended runtime sessions"). This build's
    /// WKBackgroundModes decides: with `alarm` the smart alarm works; with `mindfulness` (the breathing minute) it
    /// cannot be armed, and the screen says so instead of pretending.
    static let inThisBuild: Bool = (Bundle.main.object(forInfoDictionaryKey: "WKBackgroundModes") as? [String] ?? []).contains("alarm")
    static let notInThisBuild = "Not in this build: the Watch app's one background session type is used by the breathing minute."

    @ObservationIgnored var settingsProvider: (@MainActor () -> AmikaSettings)?
    @ObservationIgnored var lineProvider: (@MainActor (Date) -> String)?
    @ObservationIgnored var muteProvider: (@MainActor () -> HourlyMute?)?
    @ObservationIgnored var alwaysListeningActive: (@MainActor () -> Bool)?
    @ObservationIgnored var isTalking: (@MainActor () -> Bool)?
    @ObservationIgnored private var uiTestMode = false
    @ObservationIgnored private var session: WKExtendedRuntimeSession?
    @ObservationIgnored private var hourTask: Task<Void, Never>?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.stateKey) {
            chain = (try? JSONDecoder().decode(SmartAlarmChainState.self, from: data)) ?? SmartAlarmChainState()
        }
        // An armed hour that passed while the app was closed stays here until `settle` has recorded it as missed.
    }

    func configure(uiTestMode: Bool) {
        self.uiTestMode = uiTestMode
        // Not armed here: this runs inside App.init (WatchViewModel), where WKApplication must not be touched. The
        // app's scenePhase .active handler arms it.
    }

    private var settings: AmikaSettings { settingsProvider?() ?? AmikaSettings() }

    /// Arms the next hour when the switch is on, nothing is armed, and the app is active (the only time watchOS allows
    /// it). Switch off: the armed session is cancelled.
    func armIfPossible() {
        let s = settings
        guard s.smartAlarmChain else {
            cancel()
            return
        }
        guard !uiTestMode, Self.inThisBuild else { return }
        settle()
        guard chain.armedFor == nil, session == nil else { return }
        guard WKApplication.shared().applicationState == .active else { return }
        // The conditions as they are now (VoiceOver, Water Lock): an hour that would not speak is not armed (N13).
        guard let hour = SmartAlarmPlan.nextHour(after: Date(), calendar: .current, settings: s, mute: muteProvider?(),
                                                 conditions: DeviceState.conditions()) else { return }
        guard disarmReason(for: hour) == nil else { return }  // charging, or Companion Mode speaks it
        let session = WKExtendedRuntimeSession()
        session.delegate = self
        session.start(at: SmartAlarmPlan.startDate(for: hour))
        self.session = session
        chain.armedFor = hour
        save()
    }

    func cancel() {
        hourTask?.cancel()
        hourTask = nil
        let old = session
        session = nil  // first: the invalidation that follows is ours, not a failure
        old?.invalidate()
        if chain.armedFor != nil {
            chain.armedFor = nil
            save()
        }
    }

    /// Why the armed hour must not sound, with the settings, mute and device as they are now (review B3).
    private func disarmReason(for hour: Date) -> String? {
        let battery = WKInterfaceDevice.current().batteryState
        let charging = !uiTestMode && (battery == .charging || battery == .full)
        return SmartAlarmPlan.disarmReason(armedFor: hour, calendar: .current, settings: settings, mute: muteProvider?(),
                                           conditions: DeviceState.conditions(), speaker: charging ? .phone : .watch,
                                           companionRunning: CompanionMode.shared.isRunning)
    }

    /// Mute Today, Snooze, quiet hours, voice off, VoiceOver, the charger, Companion Mode started: if the armed hour no
    /// longer speaks, the session is cancelled before it can show the alarm. Called on each of those changes, when
    /// the app comes to the front, when the session starts and again at :00. True when it disarmed.
    @discardableResult
    func recheck() -> Bool {
        settle()
        guard let hour = chain.armedFor, hour.timeIntervalSinceNow > -SmartAlarmPlan.lead else { return false }
        guard disarmReason(for: hour) != nil else { return false }
        cancel()
        return true
    }

    /// An armed hour that is over: recorded as missed if she did not speak it (the app was closed at :59 and the
    /// system could not hand the session back, N1), then forgotten, so the next hour can be armed (N2).
    private func settle(now: Date = Date()) {
        guard let hour = chain.armedFor, now.timeIntervalSince(hour) > 120, hourTask == nil else { return }
        HourVoice.shared.audit(now: now)
        let old = session
        session = nil  // a session that never started must not block arming the next hour
        old?.invalidate()
        chain.armedFor = nil
        save()
    }

    /// watchOS relaunched the app for the scheduled session (WKApplicationDelegate.handle): without a delegate set
    /// right there, "the system ends the session" (Apple). An unexpected session is ended.
    func adopt(_ scheduled: WKExtendedRuntimeSession) {
        guard chain.armedFor != nil, session == nil || session === scheduled else {
            scheduled.invalidate()
            return
        }
        scheduled.delegate = self
        session = scheduled
        if scheduled.state == .running { started() }
    }

    /// Delete All: the armed session is cancelled and the chain's counts go (times and counts only).
    func wipe() {
        cancel()
        chain = SmartAlarmChainState()
        UserDefaults.standard.removeObject(forKey: Self.stateKey)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(chain) { UserDefaults.standard.set(data, forKey: Self.stateKey) }
    }

    fileprivate func started() {
        guard let hour = chain.armedFor else {
            session?.invalidate()
            return
        }
        // A minute before :00: the hour may have been silenced since it was armed. Ended before any alarm shows.
        guard !recheck() else { return }
        hourTask?.cancel()
        hourTask = Task { @MainActor [weak self] in
            let wait = hour.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard let self, !Task.isCancelled else { return }
            self.speak(hour: hour)
        }
    }

    private func speak(hour: Date) {
        hourTask = nil
        // Asked again at :00, before the tap: a silent hour is silent on this route too (review B3). The session ends
        // without its alarm; watchOS may then tell the user the session played no alarm (not measured).
        guard !recheck() else { return }
        // Required in a smart-alarm session: the tap (and the system alarm alert when the app is not in front).
        session?.notifyUser(hapticType: .notification)
        let decision = CompanionMode.shared.route(for: hour)
        if isTalking?() == true {
            // Never over a Talk turn (review N3): the tap was given, the line is not said.
            HourVoice.shared.recordMissed(hour: hour, route: .smartAlarm)
            HourVoice.shared.markSpoken(hour)
        } else if decision.route == .smartAlarm {
            if HourVoice.shared.speak(hour: hour, text: lineProvider?(hour) ?? "", route: .smartAlarm, speed: settings.voiceSpeed,
                                      keepSession: alwaysListeningActive?() ?? false) {
                chain.spoken += 1
            }
        }
        chain.armedFor = nil
        save()
        // Let the line play, then end; the session's own limit is 30 minutes.
        let finishing = session
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard let self, self.session === finishing else { return }
            self.session = nil  // ours: not a failure
            finishing?.invalidate()
            self.armIfPossible()
        }
    }

    /// A session ended that this class did not end itself (cancel and the end after her line clear `session` first).
    /// Before the hour was spoken that is an arm failure, whatever the reason (suppressed by the system, another
    /// session in progress, resigned frontmost, expired, an error): counted, and the hour forgotten so the next one
    /// can be armed (review N2).
    fileprivate func ended(_ ended: ObjectIdentifier, failure: String) {
        guard let current = session, ObjectIdentifier(current) == ended else { return }  // ours: already settled
        hourTask?.cancel()
        hourTask = nil
        session = nil
        if let hour = chain.armedFor {
            chain.armFailures += 1
            chain.lastError = failure
            if hour < Date() { HourVoice.shared.recordMissed(hour: hour, route: .smartAlarm) }
            chain.armedFor = nil
        }
        save()
        armIfPossible()  // succeeds only if the app is in front right now
    }
}

extension SmartAlarmChain: WKExtendedRuntimeSessionDelegate {
    nonisolated func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        Task { @MainActor in SmartAlarmChain.shared.started() }
    }

    nonisolated func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    nonisolated func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession,
                                            didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
        // Only the domain and code cross to the main actor (codes, never content).
        let failure = error.map { "\(($0 as NSError).domain) \(($0 as NSError).code)" } ?? "session ended early (reason \(reason.rawValue))"
        let ended = ObjectIdentifier(extendedRuntimeSession)  // the session itself does not cross actors
        Task { @MainActor in SmartAlarmChain.shared.ended(ended, failure: failure) }
    }
}
