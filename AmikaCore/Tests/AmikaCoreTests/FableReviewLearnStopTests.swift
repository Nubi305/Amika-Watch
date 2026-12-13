// fable-review-core B-5, taken with its fix (docs/reviews/fable-core.md on origin/claude/v15-fable-review-core): the
// reviewer's engine (renamed, so the reviewer's own file can land beside it) and test, as written. Made-up text only.
import AmikaCore
import Foundation
import XCTest

/// A stand-in engine that locks the way MindLlamaEngine does: one NSLock held for the whole of reply()
/// (MindLlamaEngine.swift:374) and taken by `loaded` (line 262) and load/unload; cancel only sets a separate flag
/// (line 351), cleared when a reply ends (line 375). Made-up text only.
final class LockFaithfulLearnEngine: MindEngine, @unchecked Sendable {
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
    /// As MindLlamaEngine.clearCancel (MindLlamaEngine.swift:371, abortFlag.clear()): the governor clears a cancel
    /// no reply took once its reply is out (phone-mind B-1). Without it this fake kept a stale abort the real engine
    /// does not (round 2's testTheWatchersStopDoesNotCutHerNextReply).
    func clearCancel() { flagLock.lock(); abort = false; flagLock.unlock() }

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

/// A flag two threads read (made for these tests).
private final class LearnStopFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var on = false
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return on }
    func set() { lock.lock(); on = true; lock.unlock() }
}

final class FableReviewLearnStopTests: XCTestCase {
    /// A prompt read far longer than `bound`: a stop that is not delivered holds the mind for all of it, so the
    /// bound has seconds of room on a loaded machine and still tells the two apart.
    private let prefill = 6.0
    private let bound = 3.0

    /// The stop reaches a learn call one of two ways, by which thread runs first (MindGovernor.stop(ticket)): once
    /// the call is in the engine, the engine is told to stop and the read ends; before that, the governor ends the
    /// call and the engine never runs it (no cancel is sent, and none is owed). Either way it ends `.stopped`, with
    /// nothing written, well inside the read. (The first version of test 5 asked for a cancel always: under load
    /// the watcher ran first, the engine never had the call, and the count was 0 with the stop delivered.)
    private func assertStopped(_ reply: BrainLearnReply, took: Double, engine: LockFaithfulLearnEngine,
                               file: StaticString = #filePath, line: UInt = #line) {
        let ran = engine.replies
        XCTAssertEqual(reply.stop, .stopped, file: file, line: line)
        XCTAssertEqual(reply.generatedTokens, 0, file: file, line: line)
        XCTAssertLessThan(took, bound, "a stopped learn call held the mind for \(took) s", file: file, line: line)
        if ran.isEmpty {
            XCTAssertEqual(engine.cancels, 0, "a cancel was sent to an engine that never had the call", file: file, line: line)
        } else {
            XCTAssertEqual(ran.count, 1, file: file, line: line)
            XCTAssertGreaterThan(engine.cancels, 0, "the call was in the engine and the engine was never told to stop",
                                 file: file, line: line)
            XCTAssertEqual(ran[0].1, .stopped, file: file, line: line)
            XCTAssertEqual(ran[0].2, 0, file: file, line: line)
        }
        XCTAssertFalse(engine.abortSet, "a cancel was left behind for the next reply", file: file, line: line)
    }

    /// 5. The learn call's stop is only its onToken's false: nothing aborts its prompt read, so her next turn waits
    /// for the whole read and the first token. Stopped before it began: whichever thread runs first.
    func testLearnStopDoesNotAbortThePromptRead() throws {
        let engine = LockFaithfulLearnEngine()
        engine.prefillSeconds = prefill
        let governor = MindGovernor(engine: engine, appActive: true)
        _ = try governor.load(.gpu, threads: 4)
        let learn = MindGovernorLearnMind(governor)
        let t0 = Date()
        let reply = try learn.learn(prompt: "made-up exchange", maxTokens: 8) { false }
        assertStopped(reply, took: Date().timeIntervalSince(t0), engine: engine)
    }

    /// 5a. The same, with the order fixed: the stop is asked only once the engine has the call (it is reading the
    /// prompt), so the engine must be told. No waiting on the clock: the engine itself says when it began.
    func testLearnStopAskedDuringThePromptReadReachesTheEngine() throws {
        let engine = LockFaithfulLearnEngine()
        engine.prefillSeconds = prefill
        let began = LearnStopFlag()
        engine.onReplyStarted = { began.set() }
        let governor = MindGovernor(engine: engine, appActive: true)
        _ = try governor.load(.gpu, threads: 4)
        let learn = MindGovernorLearnMind(governor)
        let t0 = Date()
        let reply = try learn.learn(prompt: "made-up exchange", maxTokens: 8) { !began.isSet }
        assertStopped(reply, took: Date().timeIntervalSince(t0), engine: engine)
        XCTAssertEqual(engine.replies.count, 1, "the engine had the call")
        XCTAssertGreaterThan(engine.cancels, 0, "the engine was never told to stop")
    }

    /// 5b. The same, stopped while her mind still loads (nothing loaded before the call): the call ends when the
    /// load lands or, if the stop came later than that, in the engine; never after the whole read.
    func testLearnStopAskedWhileTheMindLoadsEndsTheCall() throws {
        let engine = LockFaithfulLearnEngine()
        engine.prefillSeconds = prefill
        engine.loadSeconds = 0.3
        let governor = MindGovernor(engine: engine, appActive: true)
        let learn = MindGovernorLearnMind(governor)
        let t0 = Date()
        let reply = try learn.learn(prompt: "made-up exchange", maxTokens: 8) { false }
        assertStopped(reply, took: Date().timeIntervalSince(t0), engine: engine)
    }

    /// 5c. Her next reply after a stopped learn call is whole (no cancel left over), by either order.
    func testTheReplyAfterAStoppedLearnCallIsWhole() throws {
        let engine = LockFaithfulLearnEngine()
        engine.prefillSeconds = 0.05
        let governor = MindGovernor(engine: engine, appActive: true)
        _ = try governor.load(.gpu, threads: 4)
        let learn = MindGovernorLearnMind(governor)
        _ = try learn.learn(prompt: "made-up exchange", maxTokens: 8) { false }
        var said = ""
        let (_, why) = try governor.reply(MindGovernorLearnMind.request("made-up line", maxTokens: 8)) { said += $0; return true }
        XCTAssertEqual(why, .end)
        XCTAssertEqual(said, "w1 w2 w3 ")
    }
}
