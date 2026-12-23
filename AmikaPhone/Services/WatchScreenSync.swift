// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// The crisis screen for the Watch, the iPhone side (docs/briefs/watch-alone.md step 1): the file in this app's bundle
// goes to the Watch with transferFile when the Watch says it reads that file and lacks it (AmikaCore WatchScreenSend:
// one at a time, not again for 6 hours). The Watch checks every byte. The file is public model weights.
import AmikaCore
import Foundation
import WatchConnectivity

@MainActor
final class WatchScreenSync {
    static let shared = WatchScreenSync()

    private var send: WatchScreenSend {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(send), forKey: WatchScreenSend.storageKey) }
    }
    /// Transfers Delete All cancelled: WatchConnectivity reports each as failed, which is not a failure to wait for.
    private var cancelled = 0

    private init() {
        send = UserDefaults.standard.data(forKey: WatchScreenSend.storageKey)
            .flatMap { try? JSONDecoder().decode(WatchScreenSend.self, from: $0) } ?? WatchScreenSend()
    }

    func received(_ wire: WatchScreenWire) {
        guard case .hello(let wants, let has) = wire else { return }
        send.hello(wants: wants, has: has)
        sendIfNeeded()
    }

    /// At activation, and at each hello.
    func sendIfNeeded() {
        let session = WCSession.default, now = Date().timeIntervalSince1970
        // A file this iPhone itself could not read as the pinned one is not sent.
        let status = PhoneCrisisScreen.shared.status
        guard status != .bad, status != .error, let url = PhoneCrisisScreen.modelURL else { return }
        let ready = session.activationState == .activated && session.isPaired && session.isWatchAppInstalled
        guard ready, send.shouldSend(phoneHas: CrisisScreenModel.sha256, ready: ready, inFlight: !Self.inFlight(session).isEmpty, now: now)
        else { return }
        send.sent(now: now)
        session.transferFile(url, metadata: WatchScreenWire.file(sha256: CrisisScreenModel.sha256).dictionary())
        AmikaLog.link.info("crisis screen file: sent to the Watch")
    }

    /// WatchConnectivity ended a transfer of it with an error.
    func transferFailed() {
        if cancelled > 0 {
            cancelled -= 1
            return
        }
        send.failed(now: Date().timeIntervalSince1970)
    }

    /// Delete All: a transfer on its way stops, and the Watch, which deletes its copy, is sent it anew when it asks.
    func deleteAll() {
        for transfer in Self.inFlight(.default) {
            cancelled += 1
            transfer.cancel()
        }
        send = WatchScreenSend()
    }

    private static func inFlight(_ session: WCSession) -> [WCSessionFileTransfer] {
        session.outstandingFileTransfers.filter {
            if case .file? = WatchScreenWire(dictionary: $0.file.metadata ?? [:]) { true } else { false }
        }
    }
}
