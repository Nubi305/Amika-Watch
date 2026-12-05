import AmikaCore
import Foundation
import XCTest

/// A stand-in engine that locks the way MindLlamaEngine does: one NSLock held for the whole of reply()
/// (MindLlamaEngine.swift:374) and taken by `loaded` (line 262) and load/unload; cancel only sets a separate flag
/// (line 351), cleared when a reply ends (line 375). Made-up text only.
final class LockFaithfulEngine: MindEngine, @unchecked Sendable {
    private let lock = NSLock()          // the engine's lock
    private let flagLock = NSLock()      // the abort flag's own lock
    private var abort = false
    private var _loaded: MindCompute?
    private let statLock = NSLock()
    private var _cancels = 0
    private var _replies: [(MindCompute, MindStop, Int)] = []

    var loadSeconds = 0.0
    /// Seconds of work before the first token that does poll the abort flag (a prompt read).
    var prefillSeconds = 0.0
    /// Seconds of work that does NOT poll the abort flag (a state-file read or save), after `tokensBeforeDeaf` tokens.
    var deafSeconds = 0.0
    var tokensBeforeDeaf = 0
    var tokens = 3
    /// Hold the reply (saying nothing) until cancelled.
    var holdUntilCancelled = false
    var onReplyStarted: (@Sendable () -> Void)?
    /// Runs after the abort flag was cleared at the end of reply (the engine's `defer`), before reply returns.
    var afterClear: (@Sendable () -> Void)?

    var cancels: Int { statLock.lock(); defer { statLock.unlock() }; return _cancels }
    var replies: [(MindCompute, MindStop, Int)] { statLock.lock(); defer { statLock.unlock() }; return _replies }
    var abortSet: Bool { flagLock.lock(); defer { flagLock.unlock() }; return abort }

    var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }
    var residentBytes: Int64? { loaded == nil ? nil : 1 }
    func load(compute: MindCompute, threads: Int) throws {
        lock.lock(); defer { lock.unlock() }
        if loadSeconds > 0 { Thread.sleep(forTimeInterval: loadSeconds) }
        _loaded = compute
    }
    func unload() { lock.lock(); _loaded = nil; lock.unlock() }
    func cancel() {
        statLock.lock(); _cancels += 1; statLock.unlock()
        flagLock.lock(); abort = true; flagLock.unlock()
    }

    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        lock.lock(); defer { lock.unlock() }
        guard let on = _loaded else { throw MindError.modelMissing("not loaded") }
        var made = 0
        var stop = MindStop.end
        defer {
            statLock.lock(); _replies.append((on, stop, made)); statLock.unlock()
            flagLock.lock(); abort = false; flagLock.unlock()
            afterClear?()
        }
        onReplyStarted?()
        let prefillEnd = Date().addingTimeInterval(prefillSeconds)
        while holdUntilCancelled || Date() < prefillEnd {
            if abortSet { stop = .stopped; return (MindCounts(), stop) }
            Thread.sleep(forTimeInterval: 0.002)
        }
        while made < tokens {
            if abortSet { stop = .stopped; break }
            made += 1
            if !onToken("w\(made) ") { stop = .stopped; break }
            if made == tokensBeforeDeaf, deafSeconds > 0 { Thread.sleep(forTimeInterval: deafSeconds) }
        }
        return (MindCounts(generatedTokens: made), stop)
    }
}

private func request() -> MindRequest {
    MindRequest(messages: [MindMessage(role: "user", content: "made-up words")], prefixCount: 0, sampling: .greedy(maxTokens: 8))
}

private func background(_ body: @escaping @Sendable () -> Void) -> DispatchSemaphore {
    let done = DispatchSemaphore(value: 0)
    Thread.detachNewThread { body(); done.signal() }
    return done
}

final class GovernorLockTests: XCTestCase {
    /// 1. A status read (loadedCompute, what PocketTurn.conditions asks at each turn's start) during a GPU reply parks
    /// on the engine's lock while holding the governor's: resign-active and Stop then cannot get in.
    func testStatusReadDuringReplyBlocksResignAndStop() {
        let engine = LockFaithfulEngine()
        engine.holdUntilCancelled = true
        let started = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { started.signal() }
        let governor = MindGovernor(engine: engine, policy: MindPolicy(resignWaitSeconds: 0.2), appActive: true)
        let reply = background { _ = try? governor.reply(request()) { _ in true } }
        XCTAssertEqual(started.wait(timeout: .now() + 5), .success)
        let status = background { _ = governor.loadedCompute }
        Thread.sleep(forTimeInterval: 0.2)
        let resign = background { governor.appWillResignActive() }
        let stop = background { governor.stop() }
        let resigned = resign.wait(timeout: .now() + 3)
        let stopped = stop.wait(timeout: .now() + 0.1)
        XCTAssertEqual(resigned, .success, "appWillResignActive did not return within 3 s (resignWaitSeconds 0.2)")
        XCTAssertEqual(stopped, .success, "stop() did not return")
        XCTAssertGreaterThan(engine.cancels, 0, "the GPU reply was never asked to stop")
        engine.cancel()  // let the test end
        _ = reply.wait(timeout: .now() + 5); _ = status.wait(timeout: .now() + 5)
        _ = resign.wait(timeout: .now() + 5); _ = stop.wait(timeout: .now() + 5)
    }

    /// 2. resignWaitSeconds is not a bound: after the timed wait, `engine.loaded` (MindGovernor.swift:186) waits for
    /// the engine's lock, so resign-active returns only when the reply does; it then counts a timeout and leaves the
    /// GPU model loaded, though the reply is over.
    func testResignWaitIsNotBoundedAndLeavesGPUModelLoaded() {
        let engine = LockFaithfulEngine()
        engine.tokens = 2; engine.tokensBeforeDeaf = 1; engine.deafSeconds = 1.5
        let spoke = DispatchSemaphore(value: 0)
        let governor = MindGovernor(engine: engine, policy: MindPolicy(resignWaitSeconds: 0.2), appActive: true)
        let reply = background { _ = try? governor.reply(request()) { _ in spoke.signal(); return true } }
        XCTAssertEqual(spoke.wait(timeout: .now() + 5), .success)
        Thread.sleep(forTimeInterval: 0.05)
        let t0 = Date()
        governor.appWillResignActive()
        let took = Date().timeIntervalSince(t0)
        XCTAssertLessThan(took, 0.8, "resign-active took \(took) s with resignWaitSeconds 0.2")
        _ = reply.wait(timeout: .now() + 5)
        XCTAssertNil(governor.loadedCompute, "the GPU model is still loaded after resign-active and the reply's end")
        XCTAssertEqual(governor.stats.resignTimeouts, 0)
    }

    /// 3. The governor's lock is held for the whole model load (enterEngine and load): the calls PhoneMind makes on
    /// the main thread (thermal change, memory warning, the idle timer, resign-active) wait for the load.
    func testMainThreadCallsWaitForTheLoad() {
        let engine = LockFaithfulEngine()
        engine.loadSeconds = 1.0
        let governor = MindGovernor(engine: engine, appActive: true)
        let load = background { _ = try? governor.load(.gpu, threads: 4) }
        Thread.sleep(forTimeInterval: 0.1)
        let t0 = Date()
        governor.setThermal(.fair)
        let took = Date().timeIntervalSince(t0)
        XCTAssertLessThan(took, 0.3, "setThermal waited \(took) s behind the load")
        _ = load.wait(timeout: .now() + 5)
    }

    /// 4. A Stop that arrives after the engine's reply has returned (its abort flag cleared) and before the governor
    /// has marked the reply as out of the engine sets the flag again: the next reply is the one cut.
    func testLateStopCutsTheNextReply() {
        let engine = LockFaithfulEngine()
        let governor = MindGovernor(engine: engine, appActive: true)
        let first = DispatchSemaphore(value: 1)
        engine.afterClear = {
            guard first.wait(timeout: .now()) == .success else { return }  // only after the first reply
            let done = background { governor.stop() }
            _ = done.wait(timeout: .now() + 2)
        }
        let one = try? governor.reply(request()) { _ in true }
        XCTAssertEqual(one?.1, .end)
        var said = ""
        let two = try? governor.reply(request()) { said += $0; return true }
        XCTAssertEqual(two?.1, .end, "the second reply was cut by the first one's Stop")
        XCTAssertEqual(said, "w1 w2 w3 ")
    }

    /// 5. The learn call's stop is only its onToken's false: nothing aborts its prompt read, so her next turn waits
    /// for the whole read and the first token.
    func testLearnStopDoesNotAbortThePromptRead() throws {
        let engine = LockFaithfulEngine()
        engine.prefillSeconds = 1.0
        let governor = MindGovernor(engine: engine, appActive: true)
        _ = try governor.load(.gpu, threads: 4)
        let learn = MindGovernorLearnMind(governor)
        let t0 = Date()
        let reply = try learn.learn(prompt: "made-up exchange", maxTokens: 8) { false }  // stopped before it began
        let took = Date().timeIntervalSince(t0)
        XCTAssertGreaterThan(engine.cancels, 0, "the engine was never told to stop")
        XCTAssertLessThan(took, 0.3, "a stopped learn call held the mind for \(took) s; it wrote \(reply.generatedTokens) token(s)")
    }
}
