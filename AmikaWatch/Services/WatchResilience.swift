// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import Foundation
import Observation
import SwiftUI
import WatchKit
import AmikaCore

/// Resilience on the Watch (docs/SPEC_STATUS.md 2.9): where the iPhone is and why the Bridge is out, in the spec's
/// words (AmikaCore WatchLinkText); what happens to requests that could not be sent (AmikaCore RetryQueue, held by
/// WatchConnectivityManager); and the crash marker (AmikaCore CrashMarker). All decisions and texts are AmikaCore's.
@MainActor
@Observable
final class WatchResilience {
    static let shared = WatchResilience()
    #if targetEnvironment(simulator)
    nonisolated static let simulator = true
    #else
    nonisolated static let simulator = false
    #endif

    /// The iPhone's last link report (phone_link).
    private(set) var phone: PhoneLinkReport?
    /// How this Watch is online by itself (NWPathMonitor).
    private(set) var ownPath: WatchOwnPath = .unknown
    /// "Amika crashed last time - Send report?" is waiting for an answer.
    var crashOffer = false
    /// ways-in take 6: where the iPhone is, from the session's real state, "not reachable" only past the grace.
    private(set) var linkStatus: IPhoneLink = .waiting

    @ObservationIgnored private weak var model: WatchViewModel?
    @ObservationIgnored private var lastLinkBanner: String?
    @ObservationIgnored private var talkNote = TalkRetryNote()
    @ObservationIgnored private var wasReachable = false
    /// watch-link: when the iPhone last said how the Bridge is; older than LinkFreshness.maxAge it is not shown as current.
    @ObservationIgnored private var freshness = LinkFreshness()
    @ObservationIgnored private var ageTimer: Timer?
    @ObservationIgnored private var marker = CrashMarker(running: UserDefaults.standard.bool(forKey: CrashMarker.runningKey),
                                                         offer: UserDefaults.standard.bool(forKey: CrashMarker.offerKey))
    @ObservationIgnored private var launched = false
    @ObservationIgnored private var grace = LinkGrace()
    @ObservationIgnored private var recheck: Task<Void, Never>?
    private let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    /// From WatchViewModel.init: the link callbacks, the network monitor, Low Power changes.
    func attach(_ model: WatchViewModel) {
        self.model = model
        launchedOnce()
        let connectivity = WatchConnectivityManager.shared
        connectivity.onResilience = { [weak self] wire in
            switch wire {
            case .phoneLink(let report):
                self?.freshness.heard(at: Date().timeIntervalSince1970)
                guard let self, report.supersedes(self.phone) else { return }  // a late, older report changes nothing
                self.phone = report
                self.linkChanged()  // self is unwrapped above (Xcode 26.3: no optional chaining on it)
            case .digestCurrent(let current):
                self?.model?.digestConfirmed(digestId: current.digestId)
            case .crashReport:
                break  // Watch -> iPhone only
            }
        }
        connectivity.onRetrySent = { [weak self] message in
            switch message {
            case .lookRequest(let ask): self?.model?.lookRetried(id: ask.id)
            case .replyRequest(let ask): self?.model?.replyLink(.resent(id: ask.id))  // watch-link step 8
            default: break
            }
        }
        connectivity.onRequeued = { [weak self] message in  // watch-link step 8: still pending, not "Not sent"
            if case .replyRequest(let ask) = message { self?.model?.replyLink(.requeued(id: ask.id)) }
        }
        connectivity.onGaveUp = { [weak self] message, expired in self?.gaveUp(message, expired: expired) }
        guard !uiTest else {
            seedForUITest()
            return
        }
        NetworkMonitor.shared.onChange = { [weak self] path in
            // TN3135: outside the simulator the monitor stays unsatisfied for this app, so that reads "can't tell".
            self?.ownPath = WatchOwnPath.of(path, readable: WatchNetworkRule.pathReadable(simulator: Self.simulator))
            self?.linkChanged()
        }
        NetworkMonitor.shared.start()
        // watch-link: a status heard long ago ages out even when nothing else happens.
        ageTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { @Sendable [weak self] _ in
            Task { @MainActor in self?.linkChanged() }
        }
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { @Sendable [weak self] _ in
            Task { @MainActor in self?.linkChanged() }
        }
    }

    // MARK: - the link banner

    /// The iPhone's bridge_status came (WatchViewModel): the status is current again.
    func statusHeard() {
        freshness.heard(at: Date().timeIntervalSince1970)
    }

    /// Something about the link changed (reachability, bridge_status, phone_link, the network, Low Power).
    func linkChanged() {
        if uiTest {
            seedForUITest()  // the view model's own "iPhone not connected" must not replace the seeded line
            return
        }
        guard let model else { return }
        let reachable = WatchConnectivityManager.shared.isReachable
        linkStatus = grace.observe(WatchConnectivityManager.shared.reading, now: Date().timeIntervalSince1970)
        recheckAfterGrace()
        var inputs = WatchLinkInputs()
        inputs.activationFailed = WatchConnectivityManager.shared.activationFailed
        // Within the grace nothing is said to be wrong: the banner waits until the link has stayed down.
        inputs.iPhoneReachable = reachable || linkStatus == .waiting
        inputs.ownPath = ownPath
        inputs.bridgeConnected = model.bridgeConnected
        inputs.openAmikaConnected = model.openAmikaConnected
        inputs.phone = phone
        inputs.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        inputs.statusStaleAge = freshness.staleAge(now: Date().timeIntervalSince1970)
        inputs.lastDigestAge = model.digestUpdatedAt.map { TimeText.ago($0, now: Date()) }.flatMap { $0 == "now" ? nil : $0 }
        let text = WatchLinkText.banner(inputs)
        model.setLinkBanner(text, replacing: lastLinkBanner)
        lastLinkBanner = text
        // The iPhone came back: a Talk turn that failed without it is not replayed (no audio is kept); say so once.
        if reachable, !wasReachable, text == nil || text == PhoneLinkText.lowPower,
           let note = talkNote.iPhoneCameBack(at: Date().timeIntervalSince1970) {
            model.setLinkBanner(note, replacing: nil)
            lastLinkBanner = note
            Haptics.play(.notification, enabled: model.settings.haptics)
        }
        wasReachable = reachable
    }

    /// While waiting, looks again when the grace ends (a reading then turns it to not reachable, with its banner).
    private func recheckAfterGrace() {
        recheck?.cancel()
        guard linkStatus == .waiting, let at = grace.recheckAt else { return }
        let wait = max(0, at - Date().timeIntervalSince1970) + 0.05
        recheck = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            self?.linkChanged()
        }
    }

    /// A Talk turn failed because the iPhone could not be reached.
    func talkFailed() {
        talkNote.talkFailed(at: Date().timeIntervalSince1970)
    }

    private func gaveUp(_ message: WCMessage, expired: Bool) {
        guard let model else { return }
        switch message {
        case .lookRequest(let ask):
            model.lookGaveUp(id: ask.id, text: expired ? WatchLinkText.lookExpired : "Need your phone nearby for Amika to see.")
        case .replyRequest, .sendToPhone:
            // The user is waiting on these: say it. (A digest or approvals refresh that failed just stays as it was.)
            // watch-link step 3: one that may have reached the iPhone is "not sure", never "not sent".
            let outcome = WatchConnectivityManager.shared.outcomeOfGiveUp(message)
            // watch-link step 8: the thread screen says the same as the banner ("not sure" keeps its Retry, same id).
            if case .replyRequest(let ask) = message { model.replyLink(.gaveUp(id: ask.id, outcome)) }
            let text = WatchLinkText.gaveUp(outcome)
            model.setLinkBanner(text, replacing: nil)
            lastLinkBanner = text
            Haptics.play(.failure, enabled: model.settings.haptics)
        default:
            break
        }
    }

    // MARK: - crash marker (spec 21.1)

    private func launchedOnce() {
        guard !launched else { return }
        launched = true
        marker.launched()
        // crash-shield: the question is the shield's now (AppCrashShield: a report with breadcrumbs, sent to the
        // iPhone by the person's tap); the old marker only keeps its keys in step for an older build that reads them.
        marker.answered()
        saveMarker()
        crashOffer = AppCrashShield.shared.offer != nil
    }

    /// From the app's scenePhase: in front, or left the front the normal way.
    func sceneChanged(_ phase: ScenePhase) {
        let shield = AppCrashShield.shared  // crash-shield: breadcrumbs written, the running marker follows the front
        switch phase {
        case .active:
            shield.breadcrumbs.foreground()
            shield.cameToFront()
            WatchCrashShield.cameToFront()  // Safe Mode's one still of her, now that a crash in it would count
            AliveArtLibrary.shared.recheck()  // art that could not be read before (the first unlock)
            if !ArtPackFiles.kept.isKnown { Task { await ArtPackReceiver.learnKept() } }  // and its stamp
        case .background:
            shield.breadcrumbs.background()
            shield.ledger.leftFront()
        default: break
        }
        guard !uiTest else { return }
        switch phase {
        case .active:
            marker.cameToFront()
            model?.sendKeptTurn()  // watch-alone: a turn typed with the iPhone away, once it is back
        case .background:
            marker.leftFront()
            WatchLoneStore.shared.leftFront()  // watch-alone: the crisis screen's model is let go
        default: return  // inactive: still the frontmost app (wrist down, a system sheet)
        }
        saveMarker()
    }

    /// [Send to iPhone] (crash-shield step 7): the report (no personal content) to this person's iPhone, where it is
    /// listed in Settings > About > Crashes and Hangs and leaves only by their tap on Send report.
    func sendCrashReport() {
        if let report = AppCrashShield.shared.offer { WatchConnectivityManager.shared.transferShieldReport(report) }
        dismissCrash()
    }

    /// [Not now]: the report stays on the Watch until Delete All (and is not asked about again).
    func dismissCrash() {
        AppCrashShield.shared.answeredOffer()
        crashOffer = false
    }

    private func saveMarker() {
        UserDefaults.standard.set(marker.running, forKey: CrashMarker.runningKey)
        UserDefaults.standard.set(marker.offer, forKey: CrashMarker.offerKey)
    }

    // MARK: - UI tests

    /// -AmikaUITest never touches the network or the stored marker; these arguments show the states instead.
    private func seedForUITest() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-AmikaUITestIPhoneFar") {
            var inputs = WatchLinkInputs()
            inputs.iPhoneReachable = false
            inputs.ownPath = .ownCellular
            let text = WatchLinkText.banner(inputs)
            model?.setLinkBanner(text, replacing: nil)
            lastLinkBanner = text
            linkStatus = .notReachable  // the seeded far iPhone, as a reading past the grace would say
        }
    }
}

/// crash-shield: "Amika closed unexpectedly. Send a report?" [Send to iPhone] [Not now] (step 7).
private struct WatchCrashPrompt: ViewModifier {
    @Bindable var resilience = WatchResilience.shared

    func body(content: Content) -> some View {
        content.alert(ShieldReportText.cardTitle, isPresented: $resilience.crashOffer) {
            Button(ShieldReportText.watchSendButton) { resilience.sendCrashReport() }
            Button(ShieldReportText.notNowButton, role: .cancel) { resilience.dismissCrash() }
        } message: {
            Text(ShieldReportText.watchNote)
        }
    }
}

extension View {
    func crashPrompt() -> some View { modifier(WatchCrashPrompt()) }
}
