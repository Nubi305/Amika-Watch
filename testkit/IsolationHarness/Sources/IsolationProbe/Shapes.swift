// The apps' callback shapes, in Swift 6 mode, against FrameworkStandIn. "Old" is what the apps had; "new" is the
// rule in docs/ISOLATION.md. Each case ends the process itself: exit 0 when the callback ran, a trap otherwise.
import Dispatch
import Foundation
import FrameworkStandIn

@MainActor func finish(_ what: String) {
    print("DONE \(what)")
    exit(0)
}

/// For callbacks that must report from a background thread without touching the main actor first.
func finishFromAnywhere(_ what: String) {
    Task { @MainActor in finish(what) }
}

@MainActor
final class Shapes {
    // The framework objects are not Sendable; like the apps' `engine`, `session`, they live on the main actor.
    let session = Session()
    var frames = 0

    func consume(_ frames: Int) {
        self.frames += frames
        finish("frames=\(self.frames)")
    }

    // MARK: installTap (LiteVoice.BargeInListener, VoicePlayer.scheduleBuffer had this shape)

    func tapOld() {
        session.installTap { [weak self] buffer, _ in
            let frames = buffer.frames
            Task { @MainActor in self?.consume(frames) }
        }
    }

    func tapNew() {
        session.installTap { @Sendable [weak self] buffer, _ in
            let frames = buffer.frames  // the non-Sendable buffer stays on this thread
            Task { @MainActor in self?.consume(frames) }
        }
    }

    // MARK: sendMessage (WatchConnectivityManager.sendLab, PhoneServices)

    func replyOld() {
        session.sendMessage([:], replyHandler: { [weak self] reply in
            let count = reply.count
            Task { @MainActor in self?.consume(count) }
        }, errorHandler: nil)
    }

    func replyNew() {
        session.sendMessage([:], replyHandler: { @Sendable [weak self] reply in
            let count = reply.count
            Task { @MainActor in self?.consume(count) }
        }, errorHandler: nil)
    }

    func errorOld() {
        session.sendMessage([:], replyHandler: nil, errorHandler: { [weak self] _ in
            Task { @MainActor in self?.consume(1) }
        })
    }

    func errorNew() {
        session.sendMessage([:], replyHandler: nil, errorHandler: { @Sendable [weak self] _ in
            Task { @MainActor in self?.consume(1) }
        })
    }

    /// A handler that captures nothing and does nothing main-actor: still inferred @MainActor, still checked.
    func errorOldCapturesNothing() {
        session.sendMessage([:], replyHandler: nil) { _ in finishFromAnywhere("empty handler") }
    }

    func errorNewCapturesNothing() {
        session.sendMessage([:], replyHandler: nil) { @Sendable _ in finishFromAnywhere("empty handler") }
    }

    /// WatchConnectivityManager.send(_:onError:): our own parameter is `@Sendable`, so the caller's literal is
    /// non-isolated, and forwarding the value to the framework adds no check.
    func send(onError: @escaping @Sendable (Error) -> Void) {
        session.sendMessage([:], replyHandler: nil, errorHandler: onError)
    }

    func forwardedSendableParameter() {
        send { [weak self] _ in Task { @MainActor in self?.consume(1) } }
    }

    /// The same wrapper without `@Sendable` on our parameter: the caller's literal is @MainActor again.
    func sendUnsendable(onError: @escaping (Error) -> Void) {
        session.sendMessage([:], replyHandler: nil, errorHandler: onError)
    }

    func forwardedPlainParameter() {
        sendUnsendable { [weak self] _ in Task { @MainActor in self?.consume(1) } }
    }

    /// A framework parameter that IS `@Sendable` (what an annotated SDK gives): safe without writing it.
    func sdkSendableParameter() {
        session.sendableCompletion { [weak self] in Task { @MainActor in self?.consume(1) } }
    }

    // MARK: handler properties (NWBrowser.stateUpdateHandler, NWPathMonitor.pathUpdateHandler)

    func handlerPropertyOld() {
        session.updateHandler = { [weak self] value in Task { @MainActor in self?.consume(value) } }
        session.start()
    }

    func handlerPropertyNew() {
        session.updateHandler = { @Sendable [weak self] value in Task { @MainActor in self?.consume(value) } }
        session.start()
    }

    // MARK: NotificationCenter observers with queue nil

    func observerOld() {
        session.addObserver { [weak self] note in
            let count = note.count
            Task { @MainActor in self?.consume(count) }
        }
    }

    func observerNew() {
        session.addObserver { @Sendable [weak self] note in
            let count = note.count
            Task { @MainActor in self?.consume(count) }
        }
    }

    // MARK: continuations (SFSpeechRecognizer.requestAuthorization inside withCheckedContinuation)

    func continuationOld() async {
        let frames = await withCheckedContinuation { (c: CheckedContinuation<Int, Never>) in
            session.installTap { buffer, _ in c.resume(returning: buffer.frames) }
        }
        consume(frames)
    }

    func continuationNew() async {
        let frames = await withCheckedContinuation { (c: CheckedContinuation<Int, Never>) in
            session.installTap { @Sendable buffer, _ in c.resume(returning: buffer.frames) }
        }
        consume(frames)
    }

    // MARK: the work in a nonisolated helper (the other allowed fix)

    func helperNew() {
        Self.tap(session) { [weak self] frames in Task { @MainActor in self?.consume(frames) } }
    }

    /// Non-isolated and synchronous: a closure literal written here is not @MainActor, and the non-Sendable
    /// session never leaves the caller's thread.
    nonisolated private static func tap(_ session: Session, _ report: @escaping @Sendable (Int) -> Void) {
        session.installTap { buffer, _ in report(buffer.frames) }
    }

    // MARK: safe as written

    /// A synchronous, non-escaping block (AVAudioConverter's input block): runs on the caller's thread.
    func synchronousBlockOnMain() {
        let frames = session.convert { _ in Buffer(frames: 3) }
        consume(frames)
    }

    /// A callback the framework delivers on the main queue (a Timer scheduled on the main run loop).
    func mainQueueCallback() {
        session.onMainQueue { [weak self] in self?.consume(1) }
    }

    /// The same, written the way the rule asks where the framework documents the main queue.
    func mainQueueAssumeIsolated() {
        session.onMainQueue { @Sendable [weak self] in MainActor.assumeIsolated { self?.consume(1) } }
    }

    /// Dispatch's own `async` takes a `@Sendable` block (PairingScanner, CameraManager): no check, runs off-main.
    func dispatchQueueAsync() {
        DispatchQueue.global().async { finishFromAnywhere("dispatch") }
    }

    /// A literal nested in a `Task { @MainActor in }` that a nonisolated function starts: @MainActor again.
    nonisolated func nestedInMainActorTaskOld(_ session: sending Session) {
        Task { @MainActor in
            session.installTap { buffer, _ in finishFromAnywhere("frames=\(buffer.frames)") }
        }
    }
}

/// MicRecorder, WakeCapture, VadMic, HealthReader: not isolated to any actor, so their literals carry no check.
final class NonisolatedCapture: @unchecked Sendable {
    private let session = Session()
    func start() {
        session.installTap { [weak self] buffer, _ in self?.consume(buffer) }
    }
    private func consume(_ buffer: Buffer) {
        // The converter's input block, on the tap's thread.
        let frames = session.convert { _ in buffer }
        finishFromAnywhere("frames=\(frames)")
    }
}

// MARK: delegates called on the framework's queue

/// Old: the witness is @MainActor (the conformance is @preconcurrency), so the call off-main is checked.
@MainActor
final class DelegateOld: @preconcurrency SessionDelegate {
    let session = DelegatingSession()
    func start() {
        session.delegate = self
        session.fire()
    }
    func sessionDidChange(_ value: Int) { finish("delegate=\(value)") }
}

/// New: `nonisolated`, and it hops (WatchConnectivityManager's WCSessionDelegate methods).
@MainActor
final class DelegateNew: SessionDelegate {
    let session = DelegatingSession()
    func start() {
        session.delegate = self
        session.fire()
    }
    nonisolated func sessionDidChange(_ value: Int) {
        Task { @MainActor in finish("delegate=\(value)") }
    }
}
