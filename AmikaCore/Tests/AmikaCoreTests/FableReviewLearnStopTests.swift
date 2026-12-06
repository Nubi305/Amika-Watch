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

final class FableReviewLearnStopTests: XCTestCase {
    /// 5. The learn call's stop is only its onToken's false: nothing aborts its prompt read, so her next turn waits
    /// for the whole read and the first token.
    func testLearnStopDoesNotAbortThePromptRead() throws {
        let engine = LockFaithfulLearnEngine()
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
