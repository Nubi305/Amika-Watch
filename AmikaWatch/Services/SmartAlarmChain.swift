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

    @ObservationIgnored var settingsProvider: (@MainActor () -> AmikaSettings)?
    @ObservationIgnored var lineProvider: (@MainActor (Date) -> String)?
    @ObservationIgnored var muteProvider: (@MainActor () -> HourlyMute?)?
    @ObservationIgnored var alwaysListeningActive: (@MainActor () -> Bool)?
    @ObservationIgnored private var uiTestMode = false
    @ObservationIgnored private var session: WKExtendedRuntimeSession?
    @ObservationIgnored private var hourTask: Task<Void, Never>?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.stateKey) {
            chain = (try? JSONDecoder().decode(SmartAlarmChainState.self, from: data)) ?? SmartAlarmChainState()
        }
        chain = chain.current(now: Date())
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
        guard !uiTestMode else { return }
        chain = chain.current(now: Date())
        guard chain.armedFor == nil, session == nil else { return }
        guard WKApplication.shared().applicationState == .active else { return }
        guard let hour = SmartAlarmPlan.nextHour(after: Date(), calendar: .current, settings: s, mute: muteProvider?()) else { return }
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
        session?.invalidate()
        session = nil
        if chain.armedFor != nil {
            chain.armedFor = nil
            save()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(chain) { UserDefaults.standard.set(data, forKey: Self.stateKey) }
    }

    fileprivate func started() {
        guard let hour = chain.armedFor else {
            session?.invalidate()
            return
        }
        hourTask = Task { @MainActor [weak self] in
            let wait = hour.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard let self, !Task.isCancelled else { return }
            self.speak(hour: hour)
        }
    }

    private func speak(hour: Date) {
        // Required in a smart-alarm session: the tap (and the system alarm alert when the app is not in front).
        session?.notifyUser(hapticType: .notification)
        let decision = CompanionMode.shared.route(for: hour)
        if decision.route == .smartAlarm {
            if HourVoice.shared.speak(hour: hour, text: lineProvider?(hour) ?? "", route: .smartAlarm, speed: settings.voiceSpeed,
                                      keepSession: alwaysListeningActive?() ?? false) {
                chain.spoken += 1
            }
        }
        chain.armedFor = nil
        save()
        // Let the line play, then end; the session's own limit is 30 minutes.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(20))
            self?.session?.invalidate()
        }
    }

    fileprivate func ended(failure: String?) {
        hourTask?.cancel()
        hourTask = nil
        session = nil
        if let failure {
            chain.armFailures += 1
            chain.lastError = failure
        }
        if let hour = chain.armedFor, hour < Date() {
            HourVoice.shared.recordMissed(hour: hour, route: .smartAlarm)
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
        let failure: String? = reason == .error
            ? error.map { "\(($0 as NSError).domain) \(($0 as NSError).code)" } ?? "WKExtendedRuntimeSession \(reason.rawValue)"
            : nil
        Task { @MainActor in SmartAlarmChain.shared.ended(failure: failure) }
    }
}
