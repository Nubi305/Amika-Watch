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
    /// Digest / reply / look requests made while the iPhone was away (spec 17.6: max 5, oldest dropped).
    private var queue = OfflineQueue<WCMessage>()

    /// Spec 22.1: activate on launch, before any UI.
    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Immediate send (Talk, Look). Always with an error handler (spec 22.5 rule).
    func send(_ message: WCMessage, onError: @escaping @Sendable (Error) -> Void) {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else {
            onError(WCError(.notReachable))
            return
        }
        session.sendMessage(message.dictionary(), replyHandler: nil, errorHandler: onError)
    }

    /// Sends now if the iPhone is reachable, else queues it. Returns false when queued.
    @discardableResult
    func sendOrQueue(_ message: WCMessage) -> Bool {
        if isReachable {
            send(message) { [weak self] _ in Task { @MainActor in self?.queue.enqueue(message) } }
            return true
        }
        queue.enqueue(message)
        return false
    }

    /// Delete All (review N8): drops what waits for the iPhone (the offline queue and transfers not yet sent).
    func wipeOutgoing() {
        _ = queue.drain()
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
        for message in queue.drain() { sendOrQueue(message) }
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
            session.sendMessage(wire.dictionary(), replyHandler: { @Sendable [weak self] reply in
                labTrace("reply type=\(reply["type"] as? String ?? "?") seq=\(reply["seq"] as? Int ?? -1)")
                guard let pong = LabWire(dictionary: reply) else { return }
                Task { @MainActor in self?.onLab?(pong) }
            }, errorHandler: { @Sendable [weak self] error in
                let code = (error as NSError).code
                labTrace("ping error=\(code)")
                Task { @MainActor in self?.lastLabErrorCode = code }
            })
        } else {
            session.sendMessage(wire.dictionary(), replyHandler: nil) { @Sendable _ in }
        }
        return true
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
        if activated { ArtPackReceiver.hello() }  // which art suits this screen, and what is kept (docs/ALIVE.md)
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
        Task { @MainActor in self.activationCompleted(activated: activated, reachable: reachable, error: text) }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in self.reachabilityChanged(reachable) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        deliver(message)
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        deliver(userInfo)
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        deliver(applicationContext)
    }

    /// An hourly voice clip from the iPhone (docs/HOURLY.md), or a file of Amika's art pack (ArtPackReceiver). The
    /// file is gone once this returns: keep it now.
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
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
        if case .delete? = ArtPackWire(dictionary: dictionary) {  // Delete All on the iPhone (docs/ALIVE.md)
            Task { @MainActor in ArtPackReceiver.deleteAll() }
            return
        }
        guard let message = WCMessage(dictionary: dictionary) else { return }
        Task { @MainActor in self.received(message) }
    }
}

/// CI's paired-simulator check (-AmikaLabWCSelfTest): one line per WatchConnectivity event, states and counts only.
private let labWCTrace = ProcessInfo.processInfo.arguments.contains("-AmikaLabWCSelfTest")

private func labTrace(_ text: String) {
    guard labWCTrace else { return }
    FileHandle.standardOutput.write(Data("AMIKA-LAB-TRACE watch \(text)\n".utf8))
}
