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
    /// watch-link step 8: the link gave up on a request and the offline queue keeps it for when the iPhone is back
    /// (still pending: not "Not sent").
    var onRequeued: (@MainActor (WCMessage) -> Void)?
    /// watch-link step 1 (AmikaCore WatchLink): the user's actions are acked by the iPhone and sent again with backoff
    /// until they are, or until their window ends; the iPhone drops a repeat by its link id.
    private var link = LinkSender()
    /// What each acked message's caller is told when the link gives up on it (`LinkGaveUpError`).
    private var linkGiveUps: [String: @Sendable (Error) -> Void] = [:]
    private var linkWake: Task<Void, Never>?
    /// Link ids of queued requests an earlier attempt may have delivered (a reply that never came).
    private var mayHaveArrived: Set<String> = []
    /// watch-link step 8 (review-60 MUST 3): what each caller is told when the iPhone acks its message, by link id. Kept
    /// while the message waits in the offline queue too; dropped when it is given up.
    private var linkAckHandlers: [String: @MainActor @Sendable () -> Void] = [:]

    /// The honest outcome of a request given up on (watch-link step 3): `unknown` when an attempt may have arrived.
    func outcomeOfGiveUp(_ message: WCMessage) -> ActionOutcome {
        guard let id = LinkWire.linkId(of: message) else { return .notSent }
        return mayHaveArrived.remove(id) != nil ? .unknown : .notSent
    }

    /// Spec 22.1: activate on launch, before any UI.
    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Immediate send (Talk, Look). Always with an error handler (spec 22.5 rule). The user's actions (AmikaCore
    /// LinkPolicy) go through the acked link: `onError` comes once, with a `LinkGaveUpError`, only when it gave up.
    func send(_ message: WCMessage, onError: @escaping @Sendable (Error) -> Void) {
        if LinkPolicy.isAcked(message) { return submitAcked(message, onGiveUp: onError) }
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

    /// watch-alone: a typed turn kept while the iPhone was away. Not queued here: the Watch keeps it until `onAcked`.
    func sendKept(_ message: WCMessage, onAcked: @escaping @MainActor @Sendable () -> Void, onGiveUp: @escaping @Sendable (Error) -> Void) {
        if let id = LinkWire.linkId(of: message) { linkAckHandlers[id] = onAcked }
        send(message, onError: onGiveUp)
    }

    /// Sends now if the iPhone is reachable, else queues it. Returns false when queued. A send that fails is queued
    /// for its one retry when the iPhone is back (spec 22.5). `onAcked` runs once, when the iPhone acks it (watch-link
    /// step 8): only then may the Watch say "sent" (an acked type only; LinkPolicy).
    @discardableResult
    func sendOrQueue(_ message: WCMessage, onAcked: (@MainActor @Sendable () -> Void)? = nil) -> Bool {
        let now = Date().timeIntervalSince1970
        if let onAcked, LinkPolicy.isAcked(message), let id = LinkWire.linkId(of: message) { linkAckHandlers[id] = onAcked }
        if isReachable {
            send(message) { [weak self] error in
                // watch-link: one that may have arrived is sent again later all the same (the iPhone drops a repeat by
                // its link id); if it is given up in the end, the Watch says it is not sure, never "not sent".
                let unsure = (error as? LinkGaveUpError)?.why == .unknown
                Task { @MainActor in
                    if unsure, let id = LinkWire.linkId(of: message) { self?.mayHaveArrived.insert(id) }
                    self?.sendFailed(QueuedRequest(message: message, queuedAt: now, attempts: 1))
                }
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
        link.removeAll()
        linkGiveUps = [:]
        linkAckHandlers = [:]
        mayHaveArrived = []
        linkWake?.cancel()
        watchLinkSeen.removeAll()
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

    // MARK: - the acked link (watch-link step 1)

    private func submitAcked(_ message: WCMessage, onGiveUp: @escaping @Sendable (Error) -> Void) {
        let session = WCSession.default
        let reachable = session.activationState == .activated && session.isReachable
        if let id = LinkWire.linkId(of: message), linkGiveUps[id] == nil { linkGiveUps[id] = onGiveUp }
        run(link.submit(message, now: Date().timeIntervalSince1970, reachable: reachable))
    }

    private func linkTick() {
        let session = WCSession.default
        run(link.tick(now: Date().timeIntervalSince1970, reachable: session.activationState == .activated && session.isReachable))
    }

    private func run(_ actions: [LinkSender.Action]) {
        for action in actions {
            switch action {
            case .send(let id, let message):
                let wire = message.dictionary()
                let type = wire["type"] as? String ?? "?"
                // Both handlers run on WCSession's queue: built outside the main actor, @Sendable, and they hop
                // (docs/ISOLATION.md, F-crash-27800).
                WCSession.default.sendMessage(wire, replyHandler: Self.linkReply(self, id: id),
                                              errorHandler: AmikaLog.sendFailed(type, then: Self.linkError(self, id: id)))
            case .gaveUp(let id, let message, let why):
                AmikaLog.link.notice("gave up (\(why.rawValue, privacy: .public)): \(message.type, privacy: .public)")
                linkGiveUps.removeValue(forKey: id)?(LinkGaveUpError(why: why))
            }
        }
        scheduleLinkWake()
    }

    private func linkAcked(_ id: String) {
        link.acked(id)
        mayHaveArrived.remove(id)  // it arrived: done
        linkGiveUps[id] = nil
        linkAckHandlers.removeValue(forKey: id)?()  // watch-link step 8: the caller may say "sent" now
        scheduleLinkWake()
    }

    private func linkFailed(_ id: String, mayHaveArrived: Bool) {
        link.failed(id, now: Date().timeIntervalSince1970, mayHaveArrived: mayHaveArrived)
        scheduleLinkWake()
    }

    private func scheduleLinkWake() {
        linkWake?.cancel()
        let now = Date().timeIntervalSince1970
        guard let wake = link.nextWake(now: now) else { return }
        let delay = max(0.05, wake - now)
        linkWake = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.linkTick()
        }
    }

    nonisolated private static func linkReply(_ manager: WatchConnectivityManager, id: String) -> @Sendable ([String: Any]) -> Void {
        { [weak manager] _ in Task { @MainActor in manager?.linkAcked(id) } }  // any reply is the ack (an older iPhone app sends [:])
    }

    nonisolated private static func linkError(_ manager: WatchConnectivityManager, id: String) -> @Sendable (Error) -> Void {
        { [weak manager] error in
            // A reply that timed out may follow a message that arrived; every other error came before it left.
            let mayHaveArrived = (error as NSError).code == WCError.Code.messageReplyTimedOut.rawValue
            Task { @MainActor in manager?.linkFailed(id, mayHaveArrived: mayHaveArrived) }
        }
    }

    private func flushQueue() {
        guard !queue.isEmpty else { return }
        let due = queue.takeDue(now: Date().timeIntervalSince1970)
        saveQueue()
        AmikaLog.link.info("iPhone is back: \(due.send.count, privacy: .public) queued sent, \(due.expired.count, privacy: .public) too old")
        for item in due.expired {
            if let id = LinkWire.linkId(of: item.message) { linkAckHandlers[id] = nil }
            onGaveUp?(item.message, true)
        }
        for item in due.send {
            onRetrySent?(item.message)
            send(item.message) { [weak self] error in
                let unsure = (error as? LinkGaveUpError)?.why == .unknown  // watch-link step 3
                Task { @MainActor in
                    if unsure, let id = LinkWire.linkId(of: item.message) { self?.mayHaveArrived.insert(id) }
                    self?.sendFailed(item)
                }
            }
        }
    }

    private func sendFailed(_ item: QueuedRequest) {
        let kept = queue.sendFailed(item, now: Date().timeIntervalSince1970)
        saveQueue()
        if kept {
            onRequeued?(item.message)
            return
        }
        if let id = LinkWire.linkId(of: item.message) { linkAckHandlers[id] = nil }
        onGaveUp?(item.message, false)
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
        if reachable {
            flushQueue()
            linkTick()  // what waited in the acked link goes now
        }
    }

    fileprivate func activationCompleted(activated: Bool, reachable: Bool, error: String?) {
        isActivated = activated
        activationFailed = !activated || error != nil
        if activated, !shieldReportsWaiting.isEmpty {  // crash-shield: the reports tapped before activation
            for wire in shieldReportsWaiting { WCSession.default.transferUserInfo(wire) }
            shieldReportsWaiting = []
        }
        if activated { WatchCrisisScreen.shared.activated() }  // watch-alone: the crisis screen's file, here or asked for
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
        // Her checkup on the iPhone measures the crisis screen on this Watch: starts the run, or says how it stands.
        if case .measure(let id)? = WatchScreenWire(dictionary: message) {
            replyHandler(WatchScreenWire.measured(id: id, WatchCrisisScreen.shared.measure(id: id)).dictionary())
            return
        }
        deliver(message)  // a repeat is not handed on, and is acked all the same (watch-link)
        replyHandler(LinkWire.linkId(of: message).map(LinkWire.ack) ?? [:])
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
        if case .file(let sha256)? = WatchScreenWire(dictionary: file.metadata ?? [:]) {  // the crisis screen (watch-alone)
            return WatchCrisisScreen.shared.received(sha256: sha256, file: file.fileURL)
        }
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
        if let word = WindDownWord(dictionary: dictionary) {  // the gate's word on tonight's wind-down, new or taken back
            Task { @MainActor in MomentsWatch.shared.heard(word) }
            return
        }
        if let version = newerProtocol.versionToLog(dictionary) {
            AmikaLog.link.notice("the iPhone app speaks protocol_version \(version, privacy: .public), newer than this app's: update the Watch app")
        }
        if let wire = ResilienceWire(dictionary: dictionary) {  // resilience: the iPhone's link report
            Task { @MainActor in self.onResilience?(wire) }
            return
        }
        // watch-link: an answer the iPhone sent again (its outbox, a transfer after a sendMessage) is taken once.
        guard watchLinkSeen.receive(dictionary: dictionary, now: Date().timeIntervalSince1970) == .deliver else {
            return AmikaLog.link.debug("repeat dropped: \(dictionary["type"] as? String ?? "?", privacy: .public)")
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

/// watch-link: the link ids of the iPhone's answers already taken (ids and times only; Delete All removes the key).
private let watchLinkSeen = LinkReceiverGate(
    LinkReceiver(plist: UserDefaults.standard.dictionary(forKey: LinkReceiver.storageKey) ?? [:])
) { @Sendable plist in UserDefaults.standard.set(plist, forKey: LinkReceiver.storageKey) }

/// The acked link stopped trying (AmikaCore LinkGiveUp): `.notSent` nothing can have arrived, `.unknown` it may have.
struct LinkGaveUpError: Error {
    let why: LinkGiveUp
}

/// CI's paired-simulator check (-AmikaLabWCSelfTest): one line per WatchConnectivity event, states and counts only.
private let labWCTrace = ProcessInfo.processInfo.arguments.contains("-AmikaLabWCSelfTest")

private func labTrace(_ text: String) {
    guard labWCTrace else { return }
    FileHandle.standardOutput.write(Data("AMIKA-LAB-TRACE watch \(text)\n".utf8))
}
