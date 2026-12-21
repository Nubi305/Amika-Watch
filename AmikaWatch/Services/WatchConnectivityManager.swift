// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import Foundation
import WatchConnectivity
import AmikaCore

/// The Watch's only line to the outside (spec 2.2, 22.1): WatchConnectivity to the iPhone.
@MainActor
final class WatchConnectivityManager: NSObject {
    static let shared = WatchConnectivityManager()

    var onMessage: (@MainActor (WCMessage) -> Void)?
    var onReachability: (@MainActor (Bool) -> Void)?
    var onActivationFailed: (@MainActor (String) -> Void)?
    /// Amika Lab messages (lab_*), handed over before WCMessage decoding (docs/LAB.md).
    var onLab: (@MainActor (LabWire) -> Void)?

    private(set) var isReachable = false
    private(set) var isActivated = false
    /// Activation ended with an error or in another state (spec 22.5 "WCSession not activated").
    private(set) var activationFailed = false
    /// ways-in take 6: the session as it is now, for the link's grace (AmikaCore LinkGrace).
    var reading: WatchLinkReading {
        WatchLinkReading(activated: isActivated, activationFailed: activationFailed, reachable: isReachable)
    }
    /// Digest / reply / look requests made while the iPhone was away (spec 17.6: max 5, oldest dropped), kept in
    /// UserDefaults so they survive the app being killed (AmikaCore RetryQueue: never audio, a Look for 2 minutes).
    private var queue = RetryQueue(plist: UserDefaults.standard.array(forKey: RetryQueue.storageKey) as? [[String: Any]] ?? [])
    // Resilience (SPEC_STATUS 2.9; wired by WatchResilience).
    /// phone_link (AmikaCore ResilienceWire), handed over before WCMessage decoding.
    var onResilience: (@MainActor (ResilienceWire) -> Void)?
    /// A queued request goes out again now that the iPhone is back.
    var onRetrySent: (@MainActor (WCMessage) -> Void)?
    /// A request failed on its one retry (spec 22.5), or got too old while waiting.
    var onGaveUp: (@MainActor (WCMessage, _ expired: Bool) -> Void)?

    /// Spec 22.1: activate on launch, before any UI.
    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Immediate send (Talk, Look). Always with an error handler (spec 22.5 rule).
    func send(_ message: WCMessage, onError: @escaping @Sendable (Error) -> Void) {
        let session = WCSession.default
        let wire = message.dictionary()
        let type = wire["type"] as? String ?? "?"
        // Spec 22.1: activation and reachability are checked before every send (AmikaCore WatchSendGuard).
        switch WatchSendGuard.decision(activated: session.activationState == .activated, reachable: session.isReachable) {
        case .send:
            break
        case .fail(let failure):
            AmikaLog.link.notice("not sent (\(failure.rawValue, privacy: .public)): \(type, privacy: .public)")
            let code: WCError.Code = failure == .wcSessionNotActivated ? .sessionNotActivated : .notReachable
            onError(WCError(code))
            return
        }
        // Spec 22.5: every errorHandler logs (the type and WCError code only), then tells the caller.
        session.sendMessage(wire, replyHandler: nil, errorHandler: AmikaLog.sendFailed(type, then: onError))
    }

    /// Sends now if the iPhone is reachable, else queues it. Returns false when queued. A send that fails is queued
    /// for its one retry when the iPhone is back (spec 22.5).
    @discardableResult
    func sendOrQueue(_ message: WCMessage) -> Bool {
        let now = Date().timeIntervalSince1970
        if isReachable {
            send(message) { [weak self] _ in
                Task { @MainActor in self?.sendFailed(QueuedRequest(message: message, queuedAt: now, attempts: 1)) }
            }
            return true
        }
        queue.enqueue(message, now: now)
        saveQueue()
        return false
    }

    /// Delete All (review N8): drops what waits for the iPhone (the offline queue and transfers not yet sent).
    func wipeOutgoing() {
        queue.removeAll()
        saveQueue()
        WCSession.default.outstandingUserInfoTransfers.forEach { $0.cancel() }
    }

    /// Retry on "iPhone not connected" (watch-screens): activates the session if it never did, reads reachability
    /// again and tells the model. True when the iPhone is reachable now.
    @discardableResult
    func recheck() -> Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        if session.activationState != .activated {
            session.delegate = self
            session.activate()  // the answer comes through activationDidCompleteWith
        }
        reachabilityChanged(session.activationState == .activated && session.isReachable)
        return isReachable
    }

    private func flushQueue() {
        guard !queue.isEmpty else { return }
        let due = queue.takeDue(now: Date().timeIntervalSince1970)
        saveQueue()
        AmikaLog.link.info("iPhone is back: \(due.send.count, privacy: .public) queued sent, \(due.expired.count, privacy: .public) too old")
        for item in due.expired { onGaveUp?(item.message, true) }
        for item in due.send {
            onRetrySent?(item.message)
            send(item.message) { [weak self] _ in Task { @MainActor in self?.sendFailed(item) } }
        }
    }

    private func sendFailed(_ item: QueuedRequest) {
        let kept = queue.sendFailed(item, now: Date().timeIntervalSince1970)
        saveQueue()
        if !kept { onGaveUp?(item.message, false) }
    }

    private func saveQueue() {
        if queue.isEmpty {
            UserDefaults.standard.removeObject(forKey: RetryQueue.storageKey)
        } else {
            UserDefaults.standard.set(queue.plist(), forKey: RetryQueue.storageKey)
        }
    }

    /// crash-shield step 7: reports the person tapped "Send to iPhone" for, waiting for the session to activate.
    private var shieldReportsWaiting: [[String: Any]] = []

    /// crash-shield step 7: a report the person chose to send, to the iPhone (queued by WatchConnectivity until the
    /// iPhone app runs; kept here until the session is activated). It leaves the iPhone only by their tap there.
    func transferShieldReport(_ report: ShieldReport) {
        let wire = report.wire()
        guard !wire.isEmpty else { return }
        guard WCSession.default.activationState == .activated else { return shieldReportsWaiting.append(wire) }
        WCSession.default.transferUserInfo(wire)
    }

    /// The Watch's crash report (spec 21.1): queued, delivered when the iPhone app next runs.
    func transferResilience(_ wire: ResilienceWire) {
        guard WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(wire.dictionary())
    }

    // MARK: - Amika Lab (docs/LAB.md)

    /// sendMessage for a Lab message; false when the iPhone is not reachable.
    func sendLab(_ wire: LabWire) -> Bool {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return false }
        if case .ping = wire {
            // Both handlers run on WCSession's queue: @Sendable, and they hop (docs/ISOLATION.md).
            // A ping asks for a reply: the iPhone answers inside the same exchange (its pong), so the round trip
            // does not depend on the iPhone seeing the Watch as reachable for a message of its own.
            session.sendMessage(wire.dictionary(), replyHandler: Self.labPingReply(self),
                                errorHandler: AmikaLog.sendFailed("lab ping", then: Self.labPingError(self)))
        } else {
            session.sendMessage(wire.dictionary(), replyHandler: nil, errorHandler: AmikaLog.sendFailed("lab"))
        }
        return true
    }

    // WCSession calls these on a background queue: built outside the main actor so Swift 6 puts no main-actor check
    // in them (review v15-resilience B1); each hops to the main actor for the manager's state.
    nonisolated private static func labPingReply(_ manager: WatchConnectivityManager) -> @Sendable ([String: Any]) -> Void {
        { [weak manager] reply in
            labTrace("reply type=\(reply["type"] as? String ?? "?") seq=\(reply["seq"] as? Int ?? -1)")
            guard let pong = LabWire(dictionary: reply) else { return }
            Task { @MainActor in manager?.onLab?(pong) }
        }
    }

    nonisolated private static func labPingError(_ manager: WatchConnectivityManager) -> @Sendable (Error) -> Void {
        { [weak manager] error in
            let code = (error as NSError).code
            labTrace("ping error=\(code)")
            Task { @MainActor in manager?.lastLabErrorCode = code }
        }
    }

    /// The last WCError code a Lab ping got (counts only; for the CI self-test line).
    private(set) var lastLabErrorCode: Int?

    /// transferUserInfo for a Lab result: queued, delivered when the iPhone app runs.
    func transferLab(_ wire: LabWire) {
        guard WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(wire.dictionary())
    }

    fileprivate func received(_ message: WCMessage) {
        onMessage?(message)
    }

    fileprivate func reachabilityChanged(_ reachable: Bool) {
        isReachable = reachable
        onReachability?(reachable)
        if reachable { flushQueue() }
    }

    fileprivate func activationCompleted(activated: Bool, reachable: Bool, error: String?) {
        isActivated = activated
        activationFailed = !activated || error != nil
        if activated, !shieldReportsWaiting.isEmpty {  // crash-shield: the reports tapped before activation
            for wire in shieldReportsWaiting { WCSession.default.transferUserInfo(wire) }
            shieldReportsWaiting = []
        }
        if activated { ArtPackReceiver.hello() }  // which art suits this screen, and what is kept (docs/ALIVE.md)
        // Easy setup: the last stage the iPhone left in the context, also when it came while this app was not running.
        if activated, case .status(let stage, _)? = SetupWire.status(inContext: WCSession.default.receivedApplicationContext) {
            WatchSetupLine.shared.received(stage)
        }
        if let error { onActivationFailed?(error) }
        reachabilityChanged(reachable)
    }
}

extension WatchConnectivityManager: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let activated = activationState == .activated
        let reachable = session.isReachable
        labTrace("activated state=\(activationState.rawValue) companion_app=\(session.isCompanionAppInstalled) "
                 + "reachable=\(reachable) error=\((error as NSError?)?.code.description ?? "none")")
        let text = error?.localizedDescription
        if activated, error == nil {
            AmikaLog.link.info("activated companion_app=\(session.isCompanionAppInstalled, privacy: .public) reachable=\(reachable, privacy: .public)")
        } else {
            AmikaLog.link.error("activation failed: state \(activationState.rawValue, privacy: .public) code \((error as NSError?)?.code ?? 0, privacy: .public)")
        }
        Task { @MainActor in self.activationCompleted(activated: activated, reachable: reachable, error: text) }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in self.reachabilityChanged(reachable) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        deliver(message)
    }

    /// Easy setup's hello (AmikaCore SetupWire): the iPhone shows "Connected" only once this answer reaches it. Any
    /// other message sent with a reply handler is delivered as usual and answered empty.
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        if case .hello(let id, _)? = SetupWire(dictionary: message) {
            replyHandler(SetupWire.helloAck(id: id, timestamp: Date().timeIntervalSince1970).dictionary())
            return
        }
        deliver(message)
        replyHandler([:])
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        deliver(userInfo)
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if case .status(let stage, _)? = SetupWire.status(inContext: applicationContext) {  // easy setup's line
            Task { @MainActor in WatchSetupLine.shared.received(stage) }
        }
        deliver(applicationContext)
    }

    /// An hourly voice clip from the iPhone (docs/HOURLY.md), or a file of Amika's art pack (ArtPackReceiver). The
    /// file is gone once this returns: keep it now.
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        if WatchPresence.receivedFile(file.fileURL, metadata: file.metadata ?? [:]) { return }  // presence clips
        if let art = ArtPackWire(dictionary: file.metadata ?? [:]) {
            if ArtPackReceiver.received(art, file: file.fileURL) {
                Task { @MainActor in ArtPackReceiver.changed() }
            }
            return
        }
        let wipedAt = UserDefaults.standard.object(forKey: DeleteAll.handledAtKey) as? TimeInterval
        guard let meta = HourlyClipMeta(dictionary: file.metadata ?? [:]), HourlyRuntime.isSpoken(meta),  // no chimes (review B1)
              !DeleteAll.isFromBeforeWipe(meta.timestamp, wipedAt: wipedAt),  // made before a Delete All done here
              HourlyVoiceClips.keepIncoming(file.fileURL, meta: meta) else { return }
        Task { @MainActor in
            HourlyVoiceClips.shared.added(meta)
            await HourlyScheduler.shared.replan()
        }
    }

    /// Dictionaries are not Sendable: decode here, hop to the main actor with the typed message.
    nonisolated private func deliver(_ dictionary: [String: Any]) {
        if let lab = LabWire(dictionary: dictionary) {
            Task { @MainActor in self.onLab?(lab) }
            return
        }
        if let version = newerProtocol.versionToLog(dictionary) {
            AmikaLog.link.notice("the iPhone app speaks protocol_version \(version, privacy: .public), newer than this app's: update the Watch app")
        }
        if let wire = ResilienceWire(dictionary: dictionary) {  // resilience: the iPhone's link report
            Task { @MainActor in self.onResilience?(wire) }
            return
        }
        if let presence = PresenceWire(dictionary: dictionary) {  // presence: pace and Delete All of the clips
            Task { @MainActor in WatchPresence.shared.received(presence) }
            return
        }
        if case .delete? = ArtPackWire(dictionary: dictionary) {  // Delete All on the iPhone (docs/ALIVE.md)
            Task { @MainActor in ArtPackReceiver.deleteAll() }
            return
        }
        guard let message = WCMessage(dictionary: dictionary) else { return }
        Task { @MainActor in self.received(message) }
    }
}

/// Spec 22.2: a newer protocol_version is logged once per version.
private let newerProtocol = NewerProtocolLog()

/// CI's paired-simulator check (-AmikaLabWCSelfTest): one line per WatchConnectivity event, states and counts only.
private let labWCTrace = ProcessInfo.processInfo.arguments.contains("-AmikaLabWCSelfTest")

private func labTrace(_ text: String) {
    guard labWCTrace else { return }
    FileHandle.standardOutput.write(Data("AMIKA-LAB-TRACE watch \(text)\n".utf8))
}
