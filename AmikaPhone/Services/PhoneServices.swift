// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import Security
import UIKit
import WatchConnectivity
import AmikaCore

/// iPhone side of WatchConnectivity (spec 22.1). Digest and settings use the queued channels; Talk/Look replies use sendMessage.
@MainActor
final class PhoneConnectivityManager: NSObject {
    static let shared = PhoneConnectivityManager()

    var onMessage: (@MainActor (WCMessage) -> Void)?
    var onWatchReachability: (@MainActor (Bool) -> Void)?
    /// Amika Lab messages (lab_*), handed over before WCMessage decoding (docs/LAB.md).
    var onLab: (@MainActor (LabWire) -> Void)?
    private(set) var watchReachable = false
    // Resilience (SPEC_STATUS 2.9): activation, isPaired and isWatchAppInstalled for Settings > Debug (spec 17.6).
    private(set) var linkStatus = WatchLinkStatus()
    var onLinkStatus: (@MainActor (WatchLinkStatus) -> Void)?
    /// The session is up: settings are pushed again (spec 16.1).
    var onActivated: (@MainActor () -> Void)?
    /// phone_link / crash_report (AmikaCore ResilienceWire), handed over before WCMessage decoding.
    var onResilience: (@MainActor (ResilienceWire) -> Void)?
    /// A Delete All asked for before WatchConnectivity was activated: sent on activation.
    private var pendingDeleteAll: WCMessage?
    /// The one gate for every reply to the Watch (review round 13, 13-2): none of a turn from before Delete All.
    private var replies = WatchReplyFence()
    /// watch-real (AmikaCore ReplyParts.swift): the last turn's reply parts, numbered, kept until the Watch confirms
    /// its last one. A part the Watch could not take stays here; once her text is complete the whole text goes by
    /// transferUserInfo; a Watch that comes back asks for what it missed (reply_resume).
    /// Its text (never her voice) is kept across a relaunch of the iPhone app (reviewer round 30: a restored iPhone
    /// ends the Watch's turn with "text whole"); let go on the Watch's confirm and on Delete All.
    /// Round 34-6: her text is kept in the app's private files (out of backups, protected like the other stores,
    /// removed with the folder by Delete All), no longer in UserDefaults; what an older build left there is moved once.
    /// After round 51 the ledger and its file are AmikaCore's ReplyKeeper (moved, no change of behaviour), so a Linux
    /// test runs a whole Delete All against them (Round52KeptReplyTests).
    private var keeper = PhoneConnectivityManager.restoredKeeper()
    nonisolated private static let keptKey = "amika.replyKept"

    nonisolated private static func restoredKeeper() -> ReplyKeeper {
        ReplyKeeper(file: PhonePrivateFiles.file(PrivateFiles.replyKept), files: PhoneProtectedFolders(),
                    migrating: .standard, key: keptKey)
    }

    /// The ledger's text, saved after every change (nothing once the turn is let go).
    private func keepLedger() { keeper.keep() }

    /// The iPhone starts a turn of its own (one whose replies may go to the Watch).
    func began(_ id: String) { replies.began(id) }

    /// False when Delete All came after turn `id` began: nothing of its reply is shown, kept or sent.
    func isCurrent(_ id: String) -> Bool { replies.current(id) }

    /// Delete All: no reply of a turn begun before now goes to the Watch, by any path.
    func wipeReplies() {
        replies.wipe()
        keeper.wipe()  // watch-real: no kept part of her reply survives Delete All
    }

    func activate() {
        guard WCSession.isSupported() else {
            AmikaLog.link.notice("WatchConnectivity is not supported on this device")
            linkStatus.activation = .unsupported
            return
        }
        WCSession.default.delegate = self
        AppCrashShield.shared.breadcrumbs.record(.started, subsystem: .watchSession)  // crash-shield: a breadcrumb pair
        WCSession.default.activate()  // returns at once; the answer comes later (never left open: review)
        AppCrashShield.shared.breadcrumbs.record(.finished, subsystem: .watchSession)
    }

    /// Round 49-3: Delete All's fixed line for a Watch turn refused during a wipe, also to one begun before it (its
    /// id is fenced, so `send` would drop it). Only this line goes: the fence is not reopened, so no part of the old
    /// turn's reply can follow it. 51-3: it takes which fixed line, never a chunk, so it can carry nothing else.
    /// 51-4: stamped memory-only, so the kept-reply file is removed, never written: Delete All ends with nothing of
    /// the old conversation on disk, its turn ids included. The Watch can ask for the line again only for a turn begun
    /// during the wipe: a resend passes the fence, which a turn begun before the wipe does not (Round52KeptReplyTests).
    func sendFixedLine(_ line: DeleteAll.FixedLine, id: String, sessionId: String) {
        for part in keeper.stampFixedLine(line, id: id, sessionId: sessionId) {
            deliver(.talkReply(part))
        }
        keepLedger()
    }

    /// Immediate (talk_reply, look_reply, chunk_missing, talk_timeout). Always with an error handler (spec 22.5).
    /// A talk_reply is numbered here as its turn's next part (watch-real); a resend of a voice chunk keeps its number.
    func send(_ message: WCMessage) {
        guard replies.allows(message) else {
            return AmikaLog.link.debug("not sent (a turn from before Delete All)")
        }
        guard case .talkReply(let chunk) = message else { return deliver(message) }
        deliver(.talkReply(keeper.ledger.stamp(chunk).chunk))
        keepLedger()
    }

    /// watch-real: the Watch asked for the parts it missed, or confirmed the last one. Kept parts go out as they were
    /// numbered; the turn is let go once its last part (or its whole text) is confirmed.
    func replyLink(_ link: ReplyLinkMessage) {
        switch link {
        case .resume(let id, let after, let voiceAfter, _):
            // 53-C: the turn that got Delete All's fixed line gets that line again, and only it, fenced or not.
            if let again = keeper.fixedLineAgain(id: id, after: after) {
                for part in again { deliver(.talkReply(part)) }
                break
            }
            // Voice the Watch has played, or too old to play (over 50 s), comes back numbered and silent.
            // Never "gone" for a turn still answered here: the Watch ends its wait on it.
            switch keeper.ledger.resend(id: id, after: after, voiceAfter: voiceAfter, underWay: PhonePocket.shared.isOpen(id)) {
            case .parts(let parts):
                for part in parts where replies.allows(.talkReply(part)) {
                    deliver(.talkReply(part))
                }
            case .gone:
                // Nothing of that turn is kept here (another turn, or let go): the Watch ends it with what it has.
                deliver(.replyLink(.gone(id: id, timestamp: Date().timeIntervalSince1970)))
            }
        case .confirm(let id, let through, _):
            keeper.ledger.confirm(id: id, through: through)
        case .gone:
            break  // the Watch never sends it
        }
        keepLedger()
    }

    private func deliver(_ message: WCMessage) {
        let session = WCSession.default
        let wire = message.dictionary()
        let type = wire["type"] as? String ?? "?"
        // phone-pocket (fable-app review): only what WatchConnectivity takes counts as sent (B8); a drop is counted
        // with its reason and closes the turn as not delivered.
        if let drop = PocketDelivery.drop(activated: session.activationState == .activated, reachable: session.isReachable) {
            AmikaLog.link.debug("not sent (\(drop.rawValue, privacy: .public)): \(type, privacy: .public)")
            outboxKeep(message)  // research idea #3: what is still true later waits for the Watch (WatchOutbox)
            PhonePocket.shared.dropped(message, drop)
            sendWholeTextIfDue(after: message, activated: session.activationState == .activated)
            return
        }
        PhonePocket.shared.sent(message)  // the turn's last reply chunk ends its background task
        session.sendMessage(wire, replyHandler: nil, errorHandler: AmikaLog.sendFailed(type) { @Sendable _ in
            Task { @MainActor in
                PhonePocket.shared.dropped(message, .sendFailed)
                PhoneConnectivityManager.shared.outboxKeep(message)  // review 52 re-check: what is still true waits
                PhoneConnectivityManager.shared.sendWholeTextIfDue(after: message, activated: true)
            }
        })
    }

    /// A reply part did not reach the Watch: once her text is complete, her whole text goes by transferUserInfo
    /// (queued; delivered when the Watch app runs, where it shows as a notification). Once per turn.
    /// With the Watch reachable (a send failed while it is awake) nothing goes: the Watch asks for the part. Unless
    /// it was the turn's last part (34-3): no later part would show the Watch the gap, so the whole text goes.
    private func sendWholeTextIfDue(after message: WCMessage, activated: Bool) {
        // care-after: the crisis card alone never waits for her text to be complete: it is queued now (TurnCards.goesAgain)
        if activated, TurnCards.goesAgain(message), replies.allows(message) { WCSession.default.transferUserInfo(message.dictionary()) }
        guard case .talkReply(let chunk) = message, activated,
              let whole = keeper.ledger.dropped(id: chunk.id, lastPart: chunk.lastPart, reachable: WCSession.default.isReachable),
              replies.allows(.talkReply(whole)) || keeper.isFixedLine(whole) else { return }  // 53-C
        WCSession.default.transferUserInfo(WCMessage.talkReply(whole).dictionary())
        keepLedger()
    }

    /// Spec 22.1: digest goes with transferUserInfo (queued, delivered in order, survives the Watch app being closed).
    func pushDigest(_ push: DigestPush) {
        guard WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(WCMessage.digestPush(push).dictionary())
    }

    /// Spec 22.2 / D-14: settings go with updateApplicationContext (latest wins). The context is one dictionary:
    /// the setup stage rides in it under `setup` (AmikaCore SetupWire.context), kept when settings change.
    func pushSettings(_ sync: SettingsSync) {
        guard WCSession.default.activationState == .activated else { return }
        let previous = WCSession.default.applicationContext
        // One line, so check_guards' wc_channels sees the settings go by updateApplicationContext (22.1-e).
        try? WCSession.default.updateApplicationContext(SetupWire.context(previous: previous, settings: WCMessage.settings(sync).dictionary(), setup: nil))
    }

    /// The gate's word on the Watch's wind-down (AmikaCore WindDownWord), queued: it reaches a closed Watch app too. One
    /// still on its way is out of date and goes.
    func pushWindDown(_ word: WindDownWord) {
        guard WCSession.default.activationState == .activated else { return }
        WCSession.default.outstandingUserInfoTransfers.filter { $0.userInfo["type"] as? String == WindDownWord.type }.forEach { $0.cancel() }
        WCSession.default.transferUserInfo(word.dictionary())
    }

    /// Easy setup: the Watch's one status line (SetupStage), in the application context beside the settings.
    /// False when there was no Watch app to send it to (the caller sends it again later).
    @discardableResult
    func pushSetup(_ wire: SetupWire) -> Bool {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isPaired,
              WCSession.default.isWatchAppInstalled else { return false }
        let previous = WCSession.default.applicationContext
        // fable-review-app N4: a throw is not sent, so the stage is not recorded as sent (review E3).
        do {
            try WCSession.default.updateApplicationContext(SetupWire.context(previous: previous, settings: nil, setup: wire))
        } catch {
            return false
        }
        return true
    }

    /// Easy setup's hello: sendMessage with a reply handler, so "connected" means the Watch app answered (a round
    /// trip). Not reachable: WatchConnectivity calls the error handler at once.
    func sendSetupHello(_ wire: SetupWire, answered: @escaping @MainActor @Sendable (String) -> Void,
                        failed: @escaping @MainActor @Sendable () -> Void) {
        let session = WCSession.default
        guard session.activationState == .activated else {
            failed()
            return
        }
        session.sendMessage(wire.dictionary(), replyHandler: Self.setupHelloReply(answered),
                            errorHandler: AmikaLog.sendFailed("setup_hello", then: Self.setupHelloError(failed)))
    }

    /// Built outside the main actor: WatchConnectivity calls these on its own queue (a closure written inside a
    /// main-actor method would be main-actor isolated and trap there).
    nonisolated private static func setupHelloReply(_ answered: @escaping @MainActor @Sendable (String) -> Void)
        -> @Sendable ([String: Any]) -> Void {
        { reply in
            guard case .helloAck(let id, _)? = SetupWire(dictionary: reply) else { return }
            Task { @MainActor in answered(id) }
        }
    }

    nonisolated private static func setupHelloError(_ failed: @escaping @MainActor @Sendable () -> Void) -> @Sendable (Error) -> Void {
        { _ in Task { @MainActor in failed() } }
    }

    /// Her checkup's Watch ping (PhoneCheckup, docs/briefs/checkup.md): setup's hello with the checkup's own id, which
    /// the Watch answers with that id and shows nowhere. `done` gets whether the ack carried the id, or the error.
    nonisolated static func checkupPing(id: String, done: @escaping @Sendable (Result<Bool, Error>) -> Void) {
        let hello = SetupWire.hello(id: id, timestamp: Date().timeIntervalSince1970).dictionary()
        WCSession.default.sendMessage(hello, replyHandler: checkupPingReply(id, done),
                                      errorHandler: AmikaLog.sendFailed("checkup_ping", then: checkupPingError(done)))
    }

    nonisolated private static func checkupPingReply(_ id: String, _ done: @escaping @Sendable (Result<Bool, Error>) -> Void)
        -> @Sendable ([String: Any]) -> Void {
        { reply in
            guard case .helloAck(let ack, _)? = SetupWire(dictionary: reply) else { return done(.success(false)) }
            done(.success(ack == id))
        }
    }

    nonisolated private static func checkupPingError(_ done: @escaping @Sendable (Result<Bool, Error>) -> Void) -> @Sendable (Error) -> Void {
        { error in done(.failure(error)) }
    }

    /// Her checkup's crisis screen on the Watch: the Watch starts measuring under this id, or says how that run stands.
    /// `done` gets nil from a Watch app that does not know the question.
    nonisolated static func watchScreenMeasure(id: String, done: @escaping @Sendable (Result<WatchScreenReport?, Error>) -> Void) {
        WCSession.default.sendMessage(WatchScreenWire.measure(id: id).dictionary(), replyHandler: watchScreenReply(id, done),
                                      errorHandler: AmikaLog.sendFailed("watch_screen_measure", then: watchScreenError(done)))
    }

    nonisolated private static func watchScreenReply(_ id: String, _ done: @escaping @Sendable (Result<WatchScreenReport?, Error>) -> Void)
        -> @Sendable ([String: Any]) -> Void {
        { reply in
            guard case .measured(id, let report)? = WatchScreenWire(dictionary: reply) else { return done(.success(nil)) }
            done(.success(report))
        }
    }

    nonisolated private static func watchScreenError(_ done: @escaping @Sendable (Result<WatchScreenReport?, Error>) -> Void)
        -> @Sendable (Error) -> Void {
        { error in done(.failure(error)) }
    }

    /// Replies that must arrive even if the Watch is away.
    func sendOrQueue(_ message: WCMessage) {
        guard replies.allows(message) else { return }  // the queued copy is fenced too
        // watch-link step 8: an answer (action_result, reply_result...) waits in the outbox until the Watch acks it;
        // the queued copy still goes for a Watch app that is not running (the Watch drops the repeat by its link id).
        if WatchOutbox.isAnswer(message) {
            outboxKeep(message)
            if WCSession.default.isReachable {
                outboxFlush()
            } else {
                WCSession.default.transferUserInfo(message.dictionary())
            }
            return
        }
        if WCSession.default.isReachable { send(message) } else { WCSession.default.transferUserInfo(message.dictionary()) }
    }

    /// Delete All (review N6). First cancels what is still on its way to the Watch (digest pushes, hourly clips),
    /// so nothing arrives after it wiped; then sends `delete_all` now when the Watch is there AND queued with
    /// transferUserInfo (survives a failed sendMessage and a closed Watch app). The Watch carries out each id once.
    func sendDeleteAll(_ message: WCMessage) {
        let session = WCSession.default
        guard session.activationState == .activated else {
            pendingDeleteAll = message  // sent as soon as the session activates (re-review note 3)
            return
        }
        pendingDeleteAll = nil
        session.outstandingUserInfoTransfers.forEach { $0.cancel() }
        session.outstandingFileTransfers.forEach { $0.cancel() }
        let wire = message.dictionary()
        if session.isReachable {
            session.sendMessage(wire, replyHandler: nil, errorHandler: AmikaLog.sendFailed("delete_all (the queued copy follows)"))
        }
        session.transferUserInfo(wire)
    }

    /// A Lab message to the Watch (pong, Talk marks): sendMessage, dropped when the Watch is away.
    func sendLab(_ wire: LabWire) {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        session.sendMessage(wire.dictionary(), replyHandler: nil, errorHandler: AmikaLog.sendFailed("lab"))
    }

    /// The iPhone's link report to the Watch: now when it is there, else queued, and only the newest one waits.
    func sendResilience(_ wire: ResilienceWire) {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        let dictionary = wire.dictionary()
        let type = dictionary["type"] as? String ?? "?"
        if session.isReachable {
            session.sendMessage(dictionary, replyHandler: nil, errorHandler: AmikaLog.sendFailed(type))
        } else {
            session.outstandingUserInfoTransfers.filter { $0.userInfo["type"] as? String == type }.forEach { $0.cancel() }
            session.transferUserInfo(dictionary)
        }
    }

    fileprivate func linkStatusChanged(_ status: WatchLinkStatus) {
        linkStatus = status
        onLinkStatus?(status)
    }

    fileprivate func received(_ message: WCMessage) {
        if case .replyLink(let link) = message { return replyLink(link) }  // watch-real: handled here, not by the model
        replies.heard(message)  // a Talk, Text or Look from the Watch begins its turn
        onMessage?(message)
    }

    /// research idea #3: the Watch's outbox (AmikaCore WatchOutbox), kept in the app's defaults across launches.
    fileprivate func outboxKeep(_ message: WCMessage) {
        guard let key = WatchOutbox.key(for: message), let payload = WatchOutbox.payload(message) else { return }
        var box = WatchOutbox.read(UserDefaults.standard.data(forKey: WatchOutbox.storageKey))
        box.keep(key: key, payload: payload, now: Date())
        UserDefaults.standard.set(box.encoded, forKey: WatchOutbox.storageKey)
    }

    /// The Watch is back in reach: what waited goes, oldest first (older than a day goes nowhere). Review 52 re-check,
    /// MUST 2: each entry stays in the outbox until the Watch acks it: the Watch answers a message sent with a reply
    /// handler once it has delivered it (WatchConnectivityManager), and that answer removes exactly that entry. A send
    /// that fails leaves it here, for the next time the Watch is in reach.
    private func outboxFlush() {
        var box = WatchOutbox.read(UserDefaults.standard.data(forKey: WatchOutbox.storageKey))
        guard !box.isEmpty else { return }
        let due = box.due(now: Date())
        UserDefaults.standard.set(box.encoded, forKey: WatchOutbox.storageKey)  // only the expired went
        let session = WCSession.default
        for entry in due where !outboxInFlight.contains(entry.key + "@\(entry.at)") {
            guard session.activationState == .activated, session.isReachable,
                  let message = WatchOutbox.message(entry.payload) else { continue }
            let (key, at) = (entry.key, entry.at)
            outboxInFlight.insert(key + "@\(at)")
            session.sendMessage(message.dictionary(), replyHandler: { @Sendable _ in
                Task { @MainActor in PhoneConnectivityManager.shared.outboxAcked(key: key, at: at) }
            }, errorHandler: AmikaLog.sendFailed("outbox") { @Sendable _ in
                Task { @MainActor in PhoneConnectivityManager.shared.outboxInFlight.remove(key + "@\(at)") }  // it stays
            })
        }
    }

    /// The Watch answered an outbox entry: exactly that one goes.
    fileprivate func outboxAcked(key: String, at: TimeInterval) {
        outboxInFlight.remove(key + "@\(at)")
        var box = WatchOutbox.read(UserDefaults.standard.data(forKey: WatchOutbox.storageKey))
        box.acked(key: key, at: at)
        UserDefaults.standard.set(box.encoded, forKey: WatchOutbox.storageKey)
    }

    /// Delete All: nothing waits for the Watch.
    func outboxWipe() {
        outboxInFlight = []
        phoneLinkSeen.removeAll()  // watch-link
        UserDefaults.standard.removeObject(forKey: WatchOutbox.storageKey)
    }
    /// Outbox entries sent and not yet answered (key@at): not sent twice while the answer is on its way.
    fileprivate var outboxInFlight: Set<String> = []

    fileprivate func reachability(_ reachable: Bool) {
        watchReachable = reachable
        if reachable { outboxFlush() }
        onWatchReachability?(reachable)
        if linkStatus.reachable != reachable {
            linkStatus.reachable = reachable
            onLinkStatus?(linkStatus)
        }
    }
}

/// Spec 22.2: a newer protocol_version is logged once per version.
private let newerProtocol = NewerProtocolLog()

/// watch-link: the link ids of the Watch's actions already taken (ids and times only; Delete All removes the key).
private let phoneLinkSeen = LinkReceiverGate(
    LinkReceiver(plist: UserDefaults.standard.dictionary(forKey: LinkReceiver.storageKey) ?? [:])
) { @Sendable plist in UserDefaults.standard.set(plist, forKey: LinkReceiver.storageKey) }

extension PhoneConnectivityManager: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let reachable = session.isReachable
        labTrace("activated state=\(activationState.rawValue) paired=\(session.isPaired) watch_app=\(session.isWatchAppInstalled) "
                 + "reachable=\(reachable) error=\((error as NSError?)?.code.description ?? "none")")
        let activated = activationState == .activated
        // Spec 22.1-h / 22.5 "Log error" / 17.6: a failed activation is logged and reaches Settings > Debug.
        let code = (error as NSError?)?.code
        let status = WatchLinkStatus(activation: activated && error == nil ? .activated : .failed(code: code), paired: session.isPaired,
                                     watchAppInstalled: session.isWatchAppInstalled, reachable: reachable)
        if status.activation == .activated {
            AmikaLog.link.info("activated paired=\(status.paired, privacy: .public) watch_app=\(status.watchAppInstalled, privacy: .public) reachable=\(reachable, privacy: .public)")
        } else {
            AmikaLog.link.error("activation failed: state \(activationState.rawValue, privacy: .public) code \(code ?? 0, privacy: .public)")
        }
        Task { @MainActor in
            self.linkStatusChanged(status)
            self.reachability(reachable)
            if activated, let pending = self.pendingDeleteAll { self.sendDeleteAll(pending) }
            if activated { self.onActivated?() }
            if activated { WatchScreenSync.shared.sendIfNeeded() }  // watch-alone: the crisis screen the Watch lacks
            if activated { ArtPackSync.shared.sessionActivated() }  // an art delete owed to the Watch goes now
            if activated { PhonePresence.shared.sessionActivated() }  // presence clips and pace owed to the Watch
            BedtimePhone.plan()  // heart (D-62): now it is known whether a Watch app is there
        }
    }

    /// The Watch was paired or unpaired, or the Watch app installed or removed.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        AmikaLog.link.info("watch state paired=\(paired, privacy: .public) watch_app=\(installed, privacy: .public)")
        Task { @MainActor in
            var status = self.linkStatus
            status.paired = paired
            status.watchAppInstalled = installed
            self.linkStatusChanged(status)
            BedtimePhone.plan()  // the bedtime wind-down has one sender (D-62)
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()  // the user switched Watches: reactivate for the new one (spec 16.1)
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in self.reachability(reachable) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        labTrace("message type=\(message["type"] as? String ?? "?")")
        deliver(message)
    }

    /// A message that wants a reply. A Lab ping is answered right here with its pong (the iPhone's clock, taken as
    /// late as possible); anything else is delivered as usual and acknowledged with an empty reply.
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        labTrace("message with reply type=\(message["type"] as? String ?? "?")")
        if case .ping(let id, let seq, let sentAt)? = LabWire(dictionary: message) {
            replyHandler(LabWire.pong(id: id, seq: seq, sentAt: sentAt, phoneAt: Date().timeIntervalSince1970).dictionary())
            return
        }
        deliver(message)  // a repeat is not handed on, and is acked all the same (watch-link)
        replyHandler(LinkWire.linkId(of: message).map(LinkWire.ack) ?? [:])
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { deliver(userInfo) }

    /// A file for the Watch ended its transfer: only the crisis screen's failure is acted on (it is sent again later).
    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        guard error != nil, case .file? = WatchScreenWire(dictionary: fileTransfer.file.metadata ?? [:]) else { return }
        Task { @MainActor in WatchScreenSync.shared.transferFailed() }
    }

    /// ways-in: an errand recorded on the Watch (WristErrandWatch.swift). The file is gone once this returns: moved to
    /// Caches now, then run through the one door (PhoneWristErrands), holding a little background time meanwhile.
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard let capture = ErrandCapture(metadata: file.metadata ?? [:]),
              let kept = PhoneWristErrands.keep(file.fileURL, capture) else { return }
        let handover = PocketHandover(reason: "amika.errand.handover")
        Task { @MainActor in
            handover.end()  // PhoneWristErrands holds its own background task from here
            await PhoneWristErrands.shared.run(capture, file: kept)
        }
    }

    nonisolated private func deliver(_ dictionary: [String: Any]) {
        if let lab = LabWire(dictionary: dictionary) {
            Task { @MainActor in self.onLab?(lab) }
            return
        }
        if let version = newerProtocol.versionToLog(dictionary) {
            AmikaLog.link.notice("the Watch app speaks protocol_version \(version, privacy: .public), newer than this app's: update the iPhone app")
        }
        if let wire = WatchScreenWire(dictionary: dictionary) {  // watch-alone: whether the Watch has the crisis screen
            Task { @MainActor in WatchScreenSync.shared.received(wire) }
            return
        }
        if let art = ArtPackWire(dictionary: dictionary) {  // Amika's art from the PC (docs/ALIVE.md)
            Task { @MainActor in ArtPackSync.shared.received(art) }
            return
        }
        if let report = WatchStateReport(dictionary: dictionary) {  // hourly: charging = off the wrist (docs/HOURLY.md)
            Task { @MainActor in HourlyClipRenderer.shared.watchReported(report) }
            return
        }
        if let report = ShieldReport(wire: dictionary) {  // crash-shield step 7: a report the person sent from the Watch
            Task { @MainActor in PhoneCrashShield.shared.receivedFromWatch(report) }
            return
        }
        if let wire = ResilienceWire(dictionary: dictionary) {  // resilience: the Watch's crash report
            Task { @MainActor in self.onResilience?(wire) }
            return
        }
        // watch-link: a Watch action sent again (a retry whose first reply was lost, RetryQueue's copy) is taken once.
        guard phoneLinkSeen.receive(dictionary: dictionary, now: Date().timeIntervalSince1970) == .deliver else {
            return AmikaLog.link.debug("repeat dropped: \(dictionary["type"] as? String ?? "?", privacy: .public)")
        }
        guard let message = WCMessage(dictionary: dictionary) else { return }
        // phone-pocket (fable-app review item 13, phone-hands' nit): iOS could suspend the app between here and the
        // main actor, before PhonePocket begins the Talk's background task. A Talk's message takes an expiring
        // activity here, synchronously, and gives it back once PhonePocket holds its own task.
        let handover = PocketWake.event(for: message) == nil ? nil : PocketHandover(reason: "amika.pocket.handover")
        Task { @MainActor in
            PhonePocket.shared.received(message)  // phone-pocket: a Talk holds a background task until its reply is sent
            handover?.end()
            self.received(message)
        }
    }
}

/// The Bridge API key lives in the Keychain, never in UserDefaults (spec 16.13), and never leaves this iPhone: not in
/// an iCloud or computer backup, not on a new phone restored from one (red team RT-12: ThisDeviceOnly). A new phone
/// pairs again (Settings > Pair Bridge).
enum KeychainManager {
    private static let service = "amika.bridge"
    static var accessible: CFString { kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly }  // computed: CFString is not Sendable

    static func save(_ value: String, account: String = "apiKey") -> Bool {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                   kSecAttrAccount as String: account]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return true }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = accessible
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func read(account: String = "apiKey") -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecAttrAccount as String: account, kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        migrateToThisDevice(account: account)
        return String(data: data, encoding: .utf8)
    }

    /// RT-12: a key saved by an older build was AfterFirstUnlock, which travels in backups. Changed in place with
    /// SecItemUpdate, so the key itself is never deleted or re-entered; if the update fails the old item stays.
    private static func migrateToThisDevice(account: String) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                   kSecAttrAccount as String: account]
        var attributes: CFTypeRef?
        var query = base
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        guard SecItemCopyMatching(query as CFDictionary, &attributes) == errSecSuccess,
              let found = attributes as? [String: Any],
              (found[kSecAttrAccessible as String] as? String) != (accessible as String) else { return }
        _ = SecItemUpdate(base as CFDictionary, [kSecAttrAccessible as String: accessible] as CFDictionary)
    }
}

/// AVFoundation objects used only on the camera queue.
private struct CaptureParts: @unchecked Sendable {
    let session: AVCaptureSession
    let output: AVCapturePhotoOutput
    let device: AVCaptureDevice
}

enum CameraError: Error, Equatable {
    case denied
    case unavailable
    case captureFailed
}

/// One still photo per Look (spec 4.7, 16.5, 17.10): session started only for the shot and stopped right after,
/// no flash, downscaled to 1024 px JPEG 70%, never written to the Photos library or disk.
final class CameraManager: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let queue = DispatchQueue(label: "amika.camera")
    private var continuation: CheckedContinuation<Data, Error>?

    static func authorization() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
    }

    func takePhoto(camera: CameraSide) async throws -> Data {
        guard await Self.authorization() else { throw CameraError.denied }
        let position: AVCaptureDevice.Position = camera == .front ? .front : .back
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: device) else { throw CameraError.unavailable }
        let session = AVCaptureSession()
        session.sessionPreset = .photo
        let output = AVCapturePhotoOutput()
        guard session.canAddInput(input), session.canAddOutput(output) else { throw CameraError.unavailable }
        session.addInput(input)
        session.addOutput(output)
        let parts = CaptureParts(session: session, output: output, device: device)
        // Spec 17.10: the session runs only for the shot. On every way out of here, a failed capture included.
        defer { queue.async { parts.session.stopRunning() } }
        let jpeg: Data = try await withCheckedThrowingContinuation { continuation in
            queue.async {
                // One shot at a time (swiftui-pro round 2): a Watch Look during an iPhone Look overwrote the slot, and the
                // first never heard back ("Looking..." for good) or got the second's photo. The second is refused instead.
                guard self.continuation == nil else {
                    continuation.resume(throwing: CameraError.unavailable)
                    return
                }
                self.continuation = continuation
                // Spec 16.5: the smallest capture size that still covers 1024 px (AmikaCore PhotoBudget), only if
                // the camera lists it for its format.
                let supported = parts.device.activeFormat.supportedMaxPhotoDimensions
                if let pick = PhotoBudget.captureSize(supported: supported.map { (width: Int($0.width), height: Int($0.height)) }),
                   let size = supported.first(where: { Int($0.width) == pick.width && Int($0.height) == pick.height }) {
                    parts.output.maxPhotoDimensions = size
                }
                parts.session.startRunning()
                // Upright however the iPhone is held (iOS 17+ videoRotationAngle; no preview layer is shown).
                let angle = AVCaptureDevice.RotationCoordinator(device: parts.device, previewLayer: nil).videoRotationAngleForHorizonLevelCapture
                if let connection = parts.output.connection(with: .video), connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
                let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
                settings.flashMode = .off  // spec 16.5: never flash
                settings.photoQualityPrioritization = .balanced
                settings.maxPhotoDimensions = parts.output.maxPhotoDimensions  // what the output holds now: always valid
                parts.output.capturePhoto(with: settings, delegate: self)
            }
        }
        return try Self.shrink(jpeg)
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        queue.async {
            if let data = photo.fileDataRepresentation(), error == nil {
                self.continuation?.resume(returning: data)
            } else {
                self.continuation?.resume(throwing: CameraError.captureFailed)
            }
            self.continuation = nil
        }
    }

    /// Upright, at most 1024 px, JPEG 70%, under 300 KB (spec 16.5): AmikaCore's PhotoBudget steps down only when
    /// a busy scene does not fit, and refuses what the Bridge would (1 MB). Re-encoding through UIImage leaves the
    /// GPS metadata behind; the Bridge strips metadata again regardless.
    static func shrink(_ jpeg: Data) throws -> Data {
        guard let image = UIImage(data: jpeg) else { throw CameraError.captureFailed }
        let longest = max(image.size.width, image.size.height, 1)
        let fitted = PhotoBudget.fit { step in
            let scale = min(1, CGFloat(step.longestSide) / longest)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
            return resized.jpegData(compressionQuality: step.quality)
        }
        guard let out = fitted else { throw CameraError.captureFailed }
        return out
    }
}

/// CI's paired-simulator check (-AmikaLabWCSelfTest): one line per WatchConnectivity event, states and counts only.
private let labWCTrace = ProcessInfo.processInfo.arguments.contains("-AmikaLabWCSelfTest")

private func labTrace(_ text: String) {
    guard labWCTrace else { return }
    FileHandle.standardOutput.write(Data("AMIKA-LAB-TRACE phone \(text)\n".utf8))
}
