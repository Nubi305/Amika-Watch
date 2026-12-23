import Foundation
import Testing
@testable import AmikaCore

/// Crash-hunt, review-62 SHOULD 2: a cut that lands while her reply waits for the engine stopped the WRONG reply (the
/// one holding the engine), and the cut reply later took the engine and read its whole prompt with nobody listening.
/// Her talk reply now holds a ticket: its end stops it only, and one still waiting leaves the queue. And a reply told
/// to stop that still holds the engine `MindGovernor.stuckAfter` seconds later trips a breaker: her turns go to the
/// next rung instead of each waiting behind it for its whole bound.
@Suite("A cut stops her reply only, and a stuck engine sends her turns on")
struct MindCutQueueTests {
    /// An engine whose replies hold until `release()`; with `ignoresCancel`, a cancel does not end one (llama.cpp in
    /// work that does not read its abort flag).
    final class HeldEngine: MindEngine, @unchecked Sendable {
        private let lock = NSLock()
        private var _loaded: MindCompute?
        private var _replies = 0
        private var _cancels = 0
        private var cancelled = false
        private var released = false
        var ignoresCancel = false
        var replies: Int { lock.withLock { _replies } }
        var cancels: Int { lock.withLock { _cancels } }
        var lastTurn: MindTurnRecord? { nil }
        var residentBytes: Int64? { nil }
        var loaded: MindCompute? { lock.withLock { _loaded } }
        func load(compute: MindCompute, threads: Int) throws { lock.withLock { _loaded = compute } }
        func unload() { lock.withLock { _loaded = nil } }
        func cancel() { lock.withLock { _cancels += 1; cancelled = true } }
        func clearCancel() { lock.withLock { cancelled = false } }
        func release() { lock.withLock { released = true } }

        func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
            lock.withLock { _replies += 1 }
            // R-97200: bounded at 600 s
            for _ in 0..<600_000 {
                let (stop, go) = lock.withLock { (cancelled && !ignoresCancel, released) }
                if stop { return (MindCounts(), .stopped) }
                if go { break }
                Thread.sleep(forTimeInterval: 0.001)
            }
            _ = onToken("ok")
            return (MindCounts(generatedTokens: 1), .end)
        }
    }

    let request = MindRequest(messages: [MindMessage(role: "user", content: "hi")], prefixCount: 0, sampling: .greedy())

    /// Polls `ok` (R-97200: bounded at 600 s, never a fixed wait).
    private func within(seconds: Double = 600, _ ok: () -> Bool) -> Bool {
        for _ in 0..<Int(seconds * 100) where !ok() { Thread.sleep(forTimeInterval: 0.01) }
        return ok()
    }

    /// Her turn's model on the governor, as the app makes it (BrainMindModel, PhoneHerMind).
    private func herModel(_ governor: MindGovernor) -> BrainMindModel<MindGovernor> {
        BrainMindModel(governor, prefixCount: 0) { messages, prefix in
            MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix, sampling: .greedy())
        }
    }

    @Test func aCutReplyStillWaitingLeavesTheQueueAndTheHolderGoesOn() async throws {
        let engine = HeldEngine()
        let governor = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false))
        let held = Flag()
        let holder = Thread { _ = try? governor.reply(self.request) { _ in true }; held.set() }  // the turn before (or her learn call)
        holder.start()
        #expect(within { engine.replies == 1 })
        // Her reply asks while the engine is held; her bound cuts it (the stream's end, as BoundedBrainModel does).
        // Whether the cut lands before or after her reply reaches the queue, it ends without the engine.
        let reader = Task { for try await _ in herModel(governor).stream([BrainMessage(role: "user", content: "hi")]) {} }
        reader.cancel()
        _ = try? await reader.value
        #expect(engine.cancels == 0)  // the holder was not cut in her reply's place
        engine.release()
        #expect(within { held.isSet })  // the holder finished its reply
        // Her cut reply never takes the engine: a window of 1 s after the holder left (a negative needs one).
        #expect(!within(seconds: 1) { engine.replies > 1 })
    }

    @Test func aStoppedReplyThatKeepsTheEngineTripsTheBreakerUntilItLeaves() async throws {
        let engine = HeldEngine()
        engine.ignoresCancel = true
        let clock = TestClock()
        let governor = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false), clock: clock.read)
        let reader = Task { for try await _ in herModel(governor).stream([BrainMessage(role: "user", content: "hi")]) {} }
        #expect(within { engine.replies == 1 })
        #expect(!governor.stuck)
        reader.cancel()  // her bound's cut: the engine is told to stop, and does not
        _ = try? await reader.value
        #expect(within { engine.cancels == 1 })
        #expect(!governor.stuck)  // a stop takes a moment
        clock.advance(MindGovernor.stuckAfter - 1)
        #expect(!governor.stuck)
        clock.advance(1)
        #expect(governor.stuck)  // her next turns go to the next rung
        engine.release()
        #expect(within { !governor.stuck })  // it left the engine: her mind answers again
    }

    @Test func aReplyNobodyStoppedIsNeverStuckHoweverLongItRuns() async throws {
        let engine = HeldEngine()
        let clock = TestClock()
        let governor = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false), clock: clock.read)
        let holder = Thread { _ = try? governor.reply(self.request) { _ in true } }
        holder.start()
        #expect(within { engine.replies == 1 })
        clock.advance(10_000)
        #expect(!governor.stuck)  // slow is not stuck: only a reply told to stop that stays
        engine.release()
    }

    // Review-62 SHOULD 3: her first-token bound covers waiting, loading and reading her prompt together; how long the
    // reading took is now visible while it runs (and on the stage log at a cut and after each reply).
    @Test func promptReadingIsVisibleUntilHerFirstToken() async throws {
        let engine = HeldEngine()
        let clock = TestClock()
        let governor = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false), clock: clock.read)
        #expect(governor.readingPrompt == nil)
        let holder = Thread { _ = try? governor.reply(self.request) { _ in true } }
        holder.start()
        #expect(within { engine.replies == 1 })
        #expect(within { governor.readingPrompt != nil })
        clock.advance(42)
        #expect(governor.readingPrompt == 42)  // reading her prompt, no token yet: 42 s of the bound went here
        engine.release()  // her first token
        #expect(within { governor.readingPrompt == nil })
    }

    @Test func thePromptReadLineSaysWhatWasReadAndHowLong() {
        let record = MindTurnRecord(prefixCount: 0, prefixUse: .none, promptTokens: 900, cachedTokens: 300, readTokens: 600,
                                    generatedTokens: 5, keepMs: 0, restoreMs: 0, prefillMs: 97_000, llamaPrefillMs: 96_000,
                                    firstTokenMs: 97_400, decodeTokensPerSecond: 10, compute: .cpu, metal: false, kvBytes: 0,
                                    sideSequence: false, stop: .end)
        #expect(MindGovernor.promptReadDetail(record, compute: .cpu, attempt: 2)
                == "compute=cpu attempt=2 prompt=900 cached=300 read=600 prefix=none side=false prefillMs=97000 firstTokenMs=97400")
        var beside = record
        beside.prefixUse = .reused
        beside.sideSequence = true
        #expect(MindGovernor.promptReadDetail(beside, compute: .gpu, attempt: 1).contains(" prefix=reused side=true "))
        #expect(MindGovernor.promptReadDetail(nil, compute: .gpu, attempt: 1) == "compute=gpu attempt=1 record=none")
        let source = try? String(contentsOf: PhoneHandsTurnBeginsWiringTests.root
            .appendingPathComponent("AmikaCore/Sources/AmikaCore/MindGovernor.swift"), encoding: .utf8)
        #expect(source?.contains("TurnStages.mark(\"prompt-read\"") == true)
        #expect(source?.contains("TurnStages.mark(\"cut-reading-prompt\"") == true)
    }

    // The app's side, pinned on Linux: her turn asks the breaker before her mind counts as ready.
    @Test func herTurnAsksTheBreakerBeforeHerMindCountsAsReady() throws {
        let root = PhoneHandsTurnBeginsWiringTests.root
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("let stuck = herMind.engineStuck"))
        #expect(model.contains("let plan = stuck ? nil : await Deadline.value("))
        #expect(model.contains("let herReady = plan.map { PocketTurn.herMindReady(mindMade: herMind.ready, plan: $0) } ?? false"))
        let mind = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHerMind.swift"), encoding: .utf8)
        #expect(mind.contains("var engineStuck: Bool { mind?.governor.stuck ?? false }"))
    }
}
