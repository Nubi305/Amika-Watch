import Foundation
import Testing
@testable import AmikaCore

/// Her learn call on the iPhone (phone-turn round 5): brain.py `_learn` with ollama.py `facts`, on a made-up mind.
/// Every exchange here is made up.
@Suite("Her learn call on the iPhone: brain.py _learn")
struct BrainLearnTests {
    /// A mind that answers each learn prompt with `answer(prompt)`, or holds until it is stopped.
    final class FakeLearnMind: BrainLearnMind, @unchecked Sendable {
        private let lock = NSLock()
        private var _prompts: [String] = []
        private var _maxTokens: [Int] = []
        let answer: @Sendable (String) throws -> String
        let holds: Bool

        /// Only the first call holds until it is stopped (`holds` makes every call hold).
        let holdsFirst: Bool

        init(holds: Bool = false, holdsFirst: Bool = false, answer: @escaping @Sendable (String) throws -> String) {
            (self.holds, self.holdsFirst, self.answer) = (holds, holdsFirst, answer)
        }

        var prompts: [String] { lock.lock(); defer { lock.unlock() }; return _prompts }

        /// Callers waiting for a count of learn calls, resumed by `learn` (or, as a last resort, after 10 minutes).
        private var waiters: [(count: Int, id: UUID, done: CheckedContinuation<Bool, Never>)] = []

        /// Waits until `count` learn calls have started: on the event itself, not on the wall clock (crisis-reach saw
        /// a 60 s deadline run out once under heavy load while the call was still to come). No thread is held.
        func waitStarted(_ count: Int = 1) async -> Bool {
            let id = UUID()
            return await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
                lock.lock()
                if _prompts.count >= count { lock.unlock(); done.resume(returning: true); return }
                waiters.append((count, id, done))
                lock.unlock()
                Task.detached { [weak self] in
                    try? await Task.sleep(for: .seconds(600))
                    self?.resumeWaiters { $0.id == id ? false : nil }
                }
            }
        }

        /// Resumes and removes each waiter `answer` gives a value for.
        private func resumeWaiters(_ answer: ((count: Int, id: UUID)) -> Bool?) {
            lock.lock()
            var ready: [(CheckedContinuation<Bool, Never>, Bool)] = []
            waiters.removeAll { w in
                guard let value = answer((w.count, w.id)) else { return false }
                ready.append((w.done, value)); return true
            }
            lock.unlock()
            for (done, value) in ready { done.resume(returning: value) }
        }
        var maxTokens: [Int] { lock.lock(); defer { lock.unlock() }; return _maxTokens }
        private var _cuts = 0
        var cuts: Int { lock.lock(); defer { lock.unlock() }; return _cuts }
        func cut() { lock.lock(); _cuts += 1; lock.unlock() }

        func learn(prompt: String, maxTokens: Int, keepGoing: @escaping @Sendable () -> Bool) throws -> BrainLearnReply {
            lock.lock(); _prompts.append(prompt); _maxTokens.append(maxTokens); let first = _prompts.count == 1
            let started = _prompts.count; lock.unlock()
            resumeWaiters { $0.count <= started ? true : nil }
            if holds || (holdsFirst && first) {
                let end = Date().addingTimeInterval(600)
                while keepGoing(), Date() < end { usleep(2000) }
            }
            return BrainLearnReply(text: try answer(prompt), promptTokens: 300, cachedTokens: 0, seconds: 0.5)
        }
    }

    struct ModelGone: Error {}

    static let now = Date(timeIntervalSince1970: BrainMemoryStoreTests.monday + 9 * 3600)
    static let zone = BrainMemoryStoreTests.zone

    static let sister = BrainKeptTurn(turnId: "t1", text: "My sister Wren moved to Galway last year. I miss her.",
                                      reply: "Galway suits her, I bet. Does Ollie miss her too?", raw: "Galway suits her, I bet.")
    static let work = BrainKeptTurn(turnId: "t2", text: "I start nights at the harbor office on December 14.",
                                    reply: "Nights! I'll keep you company.", raw: "Nights! I'll keep you company.")

    /// The facts her mind gives: one from his words, and one only her reply holds (Ollie), which is not his.
    static func answer(_ prompt: String) -> String {
        if prompt.contains("Wren") { return #"{"facts": ["His sister Wren lives in Galway.", "He has a dog called Ollie."]}"# }
        if prompt.contains("harbor") { return #"{"facts": ["He works nights at the harbor office from 2026-12-14."]}"# }
        return #"{"facts": []}"#
    }

    static func learner(_ mind: FakeLearnMind, _ store: MemoryStore, idle: Duration = .zero) -> BrainLearner {
        BrainLearner(mind: mind, store: store, idle: idle, now: { now }, zone: zone)
    }

    /// Her session's keep (brain.py `_archive`), then the end of the turn.
    static func talk(_ turn: BrainKeptTurn, _ store: MemoryStore, _ learner: BrainLearner, verdict: CareNotice? = nil) async {
        _ = MemoryStoreBrainMemory(store: store).keep(turn)
        await learner.turnEnded(turn, verdict: verdict)
    }

    @Test("What she learns is stored as brain.py stores it: facts' parse, then learn_inferred(said: his words)")
    func storedAsPythonStores() async throws {
        let store = try BrainMemoryStoreTests.store(), byHand = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind { Self.answer($0) }
        let learner = Self.learner(mind, store)
        await Self.talk(Self.sister, store, learner)
        await learner.settled()
        await Self.talk(Self.work, store, learner)
        await learner.settled()

        for turn in [Self.sister, Self.work] {
            _ = MemoryStoreBrainMemory(store: byHand).keep(turn)
            let prompt = MemoryLearnCall.prompt(userText: turn.text, replyText: turn.reply, now: Self.now, zone: Self.zone)
            try byHand.learnInferred(MemoryLearnCall.parse(Self.answer(prompt)).map(MemoryJSON.string), said: turn.text)
        }
        #expect(try store.facts() == byHand.facts())
        #expect(try store.facts().contains { $0.text.contains("Galway") })
        #expect(try !store.facts().contains { $0.text.contains("Ollie") }, "only her reply named Ollie: not his")
        #expect(mind.prompts == [Self.sister, Self.work].map {
            MemoryLearnCall.prompt(userText: $0.text, replyText: $0.reply, now: Self.now, zone: Self.zone)
        })
        #expect(mind.maxTokens == [MemoryLearnCall.maxTokens, MemoryLearnCall.maxTokens])
        let counts = await learner.counts
        #expect(counts.asked == 2 && counts.malformed == 0 && counts.promptTokens == 600)
    }

    @Test("A turn the crisis screen flagged is never learned from")
    func crisisLearnsNothing() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind { Self.answer($0) }
        let learner = Self.learner(mind, store)
        await Self.talk(Self.sister, store, learner, verdict: CareNotice(categories: [.distress]))
        await learner.settled()
        #expect(mind.prompts.isEmpty)
        #expect(await learner.counts.skippedCrisis == 1)
        #expect(try !store.facts().contains { $0.kind == "learned" })
    }

    @Test("A medical note alone is not a crisis: that turn is learned from")
    func medicalOnlyIsLearned() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind { Self.answer($0) }
        let learner = Self.learner(mind, store)
        await Self.talk(Self.sister, store, learner, verdict: .medicalOnly)
        await learner.settled()
        #expect(mind.prompts.count == 1)
    }

    @Test("A new turn stops the call in flight: nothing of it is stored; the exchange is asked again after that turn")
    func stoppedCallStoresNothing() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind(holds: true) { Self.answer($0) }
        let learner = Self.learner(mind, store)
        await Self.talk(Self.sister, store, learner)
        #expect(await mind.waitStarted(), "the learn call started")
        let before = try store.facts()  // what the rules kept from his words; the learn call is in flight
        await learner.turnStarted()  // he talks
        await learner.settled()
        #expect(try store.facts() == before, "the stopped call stored nothing")
        #expect(await learner.counts.stopped == 1)
        #expect(await learner.queued == 1)
        #expect(mind.cuts == 1, "cut too, for a call still reading its prompt")
    }

    @Test("A crisis turn takes the turn before it off the queue: neither half of a flagged pair is learned from")
    func neitherHalfOfAPair() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind { Self.answer($0) }
        let learner = Self.learner(mind, store, idle: .seconds(30))  // both turns come within the quiet
        await Self.talk(Self.sister, store, learner)
        #expect(await learner.queued == 1)
        await Self.talk(Self.work, store, learner, verdict: CareNotice(categories: [.selfHarm], sources: ["model"]))
        #expect(await learner.queued == 0)
        #expect(await learner.counts.skippedCrisis == 2)
        // The Bridge's flag alone: the app passes the card it showed (PhoneModel answerOnIPhone).
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("verdict: shown?.showsCard == true ? shown : lastVerdict"))  // read again (app round 6)
        #expect(mind.prompts.isEmpty)
    }

    @Test("No call running: his turn cuts nothing in the mind")
    func nothingToCut() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind { Self.answer($0) }
        let learner = Self.learner(mind, store)
        await learner.turnStarted()
        await learner.wipe()
        #expect(mind.cuts == 0)
    }

    @Test("After a stop, the same learner asks the waiting exchange again when the next turn ends")
    func askedAgainAfterTheNextTurn() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind(holdsFirst: true) { Self.answer($0) }
        let learner = Self.learner(mind, store)
        await Self.talk(Self.sister, store, learner)
        #expect(await mind.waitStarted(), "the learn call started")
        await learner.turnStarted()
        await learner.settled()
        #expect(await learner.queued == 1)
        await Self.talk(Self.work, store, learner)  // the next turn ends: both are asked, oldest first
        await learner.settled()
        #expect(await learner.queued == 0)
        #expect(mind.prompts.filter { $0.contains("Wren") }.count == 2 && mind.prompts.last?.contains("harbor") == true)
        #expect(try store.facts().contains { $0.text.contains("Galway") })
    }

    @Test("A reply that does not parse stores nothing and is counted; the next one is still learned")
    func malformedStoresNothing() async throws {
        let store = try BrainMemoryStoreTests.store()
        let replies = Replies([#"Sure! Here are the facts: Wren"#, #"{"facts": "His sister Wren lives in Galway."}"#,
                               #"["His sister Wren lives in Galway."]"#, #"{"facts": ["He works nights at the harbor office."]}"#])
        let mind = FakeLearnMind { _ in replies.next() }
        let learner = Self.learner(mind, store)
        let before = try store.facts()
        for (i, turn) in [Self.sister, Self.sister, Self.sister].enumerated() {
            var t = turn
            t.turnId = "m\(i)"
            await Self.talk(t, store, learner)
            await learner.settled()
        }
        let afterBad = try store.facts()
        #expect(!afterBad.contains { $0.kind == "learned" })
        #expect(!afterBad.contains { $0.text == "Their sister Wren lives in Galway." })
        #expect(await learner.counts.malformed == 3)
        await Self.talk(Self.work, store, learner)
        await learner.settled()
        #expect(try store.facts().contains { $0.text.contains("harbor") })
        #expect(MemoryLearnCall.parseChecked(#"{"facts": []}"#) == [])
        #expect(MemoryLearnCall.parseChecked("not json") == nil)
    }

    @Test("Where brain.py does not learn: her own note, and a turn her memory did not keep")
    func whereBrainPySkips() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind { Self.answer($0) }
        let learner = Self.learner(mind, store)
        var note = Self.sister
        note.kind = "note"
        await Self.talk(note, store, learner)
        await learner.turnEnded(Self.work, verdict: nil)  // never kept (a full disk): not learned from
        await learner.turnEnded(nil, verdict: nil)  // she said nothing
        await learner.settled()
        #expect(mind.prompts.isEmpty)
        #expect(await learner.counts.skippedNotKept == 1)
    }

    @Test("Never ahead of the next turn: a turn that starts in the quiet before the call means no call")
    func quietFirst() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = FakeLearnMind { Self.answer($0) }
        let learner = Self.learner(mind, store, idle: .milliseconds(300))
        await Self.talk(Self.sister, store, learner)
        await learner.turnStarted()
        try await Task.sleep(for: .milliseconds(500))
        #expect(mind.prompts.isEmpty)
        #expect(await learner.queued == 1)
    }

    @Test("The model failing drops what waits; Delete All drops it too")
    func failureAndWipe() async throws {
        let store = try BrainMemoryStoreTests.store()
        let failing = FakeLearnMind { _ in throw ModelGone() }
        let learner = Self.learner(failing, store)
        await Self.talk(Self.sister, store, learner)
        await learner.settled()
        #expect(await learner.counts.failed == 1)
        #expect(await learner.queued == 0)

        let waiting = Self.learner(FakeLearnMind { Self.answer($0) }, store, idle: .seconds(30))
        await Self.talk(Self.work, store, waiting)
        await waiting.wipe()
        await waiting.settled()
        #expect(await waiting.queued == 0)
    }

    final class Gate: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func first() -> Bool { lock.lock(); defer { done = true; lock.unlock() }; return !done }
    }

    final class Replies: @unchecked Sendable {
        private let lock = NSLock()
        private var left: [String]
        init(_ replies: [String]) { left = replies }
        func next() -> String { lock.lock(); defer { lock.unlock() }; return left.isEmpty ? "{}" : left.removeFirst() }
    }
}

@Suite("Her learn call on her mind's governor")
struct MindGovernorLearnMindTests {
    final class JSONEngine: MindEngine, @unchecked Sendable {
        private let lock = NSLock()
        private var _requests: [MindRequest] = []
        private var _loaded: MindCompute?
        var requests: [MindRequest] { lock.lock(); defer { lock.unlock() }; return _requests }
        var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }
        func load(compute: MindCompute, threads: Int) throws { lock.lock(); _loaded = compute; lock.unlock() }
        func unload() { lock.lock(); _loaded = nil; lock.unlock() }
        private var _cancels = 0
        var cancels: Int { lock.lock(); defer { lock.unlock() }; return _cancels }
        func cancel() { lock.lock(); _cancels += 1; lock.unlock() }
        /// Holds inside the engine until `release` (the learn call reading its prompt). The 600 s cap is only against a
        /// hang: a full run can stall a test's task for more than 30 s, and a hold that let go by itself at 30 s left
        /// the engine before the test's cut (the lead's finding on BrainLearnTests:330).
        let held = LearnTestFlag(), release = LearnTestFlag()
        var holding = false
        func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
            lock.lock(); _requests.append(request); lock.unlock()
            if holding {
                held.set()
                // Until the test releases it. A cap only keeps a broken test from hanging forever: in a full run
                // (about 1,800 tests on 4 cores) the test's task can wait over 30 s to resume, and a 30 s cap let the
                // call leave before the test's cut, which then cut nothing (cancels 0: runs on 71117b8b and 80578096).
                let end = Date().addingTimeInterval(600)
                while !release.isSet, Date() < end { usleep(1000) }
            }
            for piece in [#"{"facts": ["#, #""His sister Wren lives in Galway.""#, "]}"] where !onToken(piece) {
                return (MindCounts(promptTokens: 312, generatedTokens: 1), .stopped)
            }
            return (MindCounts(promptTokens: 312, generatedTokens: 3), .end)
        }
    }

    @Test("One user message, no prefix, JSON grammar, greedy, the cap kept; the reply and its prompt tokens come back")
    func theRequest() throws {
        let engine = JSONEngine()
        let mind = MindGovernorLearnMind(MindGovernor(engine: engine))
        let reply = try mind.learn(prompt: "the prompt", maxTokens: MemoryLearnCall.maxTokens) { true }
        #expect(MemoryLearnCall.parseChecked(reply.text) == ["His sister Wren lives in Galway."])
        #expect(reply.promptTokens == 312)
        let request = try #require(engine.requests.first)
        #expect(request.messages == [MindMessage(role: "user", content: "the prompt")] && request.prefixCount == 0)
        #expect(request.sampling == .json(maxTokens: MemoryLearnCall.maxTokens))
        #expect(request.sampling.grammar != nil && request.sampling.temperature == 0 && request.sampling.maxTokens == 200)
    }

    @Test("Stopped at a token: the reply ends there")
    func stops() throws {
        let mind = MindGovernorLearnMind(MindGovernor(engine: JSONEngine()))
        let reply = try mind.learn(prompt: "p", maxTokens: 200) { false }
        #expect(MemoryLearnCall.parseChecked(reply.text) == nil)
    }

    @Test("Cut reaches the engine's abort only while the learn call is in the governor")
    func cutWhileReading() async throws {
        let engine = JSONEngine()
        engine.holding = true
        let mind = MindGovernorLearnMind(MindGovernor(engine: engine))
        mind.cut()
        #expect(engine.cancels == 0, "no learn call: nothing is cut")
        // The blocking fake runs on a thread of its own, never the pool (F-ci-107: held on a pool thread, it waited
        // for this test to resume on another one, and a full pool stalled every suite for its 30 s).
        let returned = LearnTestFlag()
        Thread { _ = try? mind.learn(prompt: "p", maxTokens: 200) { true }; returned.set() }.start()
        let end = Date().addingTimeInterval(600)
        while !engine.held.isSet, Date() < end { try await Task.sleep(for: .milliseconds(5)) }
        try #require(engine.held.isSet, "the learn call never reached the engine")
        mind.cut()
        #expect(engine.cancels == 1, "cut while reading its prompt")
        engine.release.set()
        while !returned.isSet { try await Task.sleep(for: .milliseconds(5)) }
        mind.cut()
        #expect(engine.cancels == 1, "after the call: nothing is cut")
    }

    @Test("A cut while the learn call waits behind her Talk stops the learn call only: her Talk is not cut")
    func cutWhileWaitingLeavesHerTalk() async throws {
        let engine = JSONEngine()
        engine.holding = true
        let governor = MindGovernor(engine: engine)
        let mind = MindGovernorLearnMind(governor)
        let talkDone = LearnTestFlag(), learnDone = LearnTestFlag()
        let talkStop = StopBox(), learnStop = StopBox()
        Thread {
            let talk = MindRequest(messages: [MindMessage(role: "user", content: "made-up talk")], prefixCount: 0, sampling: .json(maxTokens: 20))
            talkStop.set(try? governor.reply(talk) { _ in true }.1); talkDone.set()
        }.start()
        let end = Date().addingTimeInterval(600)
        while !engine.held.isSet, Date() < end { try await Task.sleep(for: .milliseconds(5)) }
        try #require(engine.held.isSet, "her Talk never reached the engine")
        Thread { learnStop.set(try? mind.learn(prompt: "p", maxTokens: 200) { true }.stop); learnDone.set() }.start()
        // Cut until the learn call is out: a cut before it has its ticket does nothing, one after stops it alone (no
        // sleep to guess when it has the ticket: a full run stalls tasks for longer than any such guess).
        while !learnDone.isSet, Date() < end { mind.cut(); try await Task.sleep(for: .milliseconds(5)) }
        try #require(learnDone.isSet)
        #expect(learnStop.value == .stopped, "the learn call ended before it read anything")
        #expect(engine.cancels == 0, "her Talk in the engine was not cut")
        #expect(!talkDone.isSet)
        engine.release.set()
        while !talkDone.isSet, Date() < end { try await Task.sleep(for: .milliseconds(5)) }
        #expect(talkStop.value == .end, "her Talk ended whole")
        #expect(engine.requests.count == 1, "the learn call never reached the engine")
    }
}

final class StopBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: MindStop?
    var value: MindStop? { lock.lock(); defer { lock.unlock() }; return _value }
    func set(_ v: MindStop?) { lock.lock(); _value = v; lock.unlock() }
}

final class LearnTestFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return flag }
    func set() { lock.lock(); flag = true; lock.unlock() }
}
