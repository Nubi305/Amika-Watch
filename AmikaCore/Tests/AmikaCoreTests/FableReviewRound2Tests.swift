// Second review of phone-turn's fixes for D-1, D-2, B-4, B-5 (5bd71d3, 95d8770), read at be858be. Made-up text only.
import Foundation
import Testing
import XCTest
@testable import AmikaCore

/// Her model: a first sentence, then a second, then it writes on until its stream is ended.
private final class Round2TalkingModel: BrainModel, @unchecked Sendable {
    private let lock = NSLock()
    private var _prompts: [[BrainMessage]] = []
    var prompts: [[BrainMessage]] { lock.withLock { _prompts } }
    /// The first stream ignores its ending until this is set (a model that will not stop).
    let release = Flag()
    let deafFirst: Bool
    init(deafFirst: Bool = false) { self.deafFirst = deafFirst }

    func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        let first: Bool = lock.withLock { _prompts.append(messages); return _prompts.count == 1 }
        let (deaf, release) = (deafFirst && first, release)
        return AsyncThrowingStream { go in
            let ended = Flag()
            go.onTermination = { _ in ended.set() }
            Thread {
                go.yield(#"[casual_smile]"The market was busy today. "#)
                go.yield(#"[casual_happy]"I found ripe figs and a blue bowl."#)
                while !(deaf ? release.isSet : ended.isSet) { usleep(2000) }
                go.finish()
            }.start()
        }
    }
}

private final class Round2Box<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: T?
    var value: T? {
        get { lock.withLock { _value } }
        set { lock.withLock { _value = newValue } }
    }
}

@Suite("Review, round 2: a stopped reply")
struct FableReviewRound2HeardTests {
    fileprivate static func turn(_ model: Round2TalkingModel = Round2TalkingModel()) throws -> (BrainPhoneTurn, Round2TalkingModel, MemoryStore) {
        let store = try BrainMemoryStoreTests.store()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        return (BrainPhoneTurn(session: session, screen: BrainPhraseScreen()), model, store)
    }

    /// D-2, new. `finished` hands the app the turn as it was kept BEFORE the cut (BrainOnIPhone.swift:163-166 cuts the
    /// session and the store, then passes `result` unchanged). PhoneModel gives that to BrainLearner.turnEnded
    /// (PhoneModel.swift:1457-1458, :1501), so the words he never heard go into learn-queue.json and into the learn
    /// call's prompt.
    @Test("After a Stop, the turn handed to the learner holds only what he heard")
    func theLearnerGetsWhatHeHeard() async throws {
        let (turn, _, store) = try Self.turn()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-round2-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = LearnQueueFile(folder: folder)
        let learner = BrainLearner(mind: BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store: store, idle: .seconds(60),
                                   now: { BrainLearnTests.now }, zone: BrainLearnTests.zone, file: file)
        let handed = Round2Box<BrainKeptTurn>()
        for try await _ in turn.snapshots("How was the market?", verdict: nil, context: BrainTalkContext(time: "18:00"), turnId: "m1",
                                          finished: { handed.value = $0.turn.kept }) { break }  // Stop after her first sentence
        await turn.settled()
        #expect(try store.recentTurns(8).first { $0.turnId == "m1" }?.replyText == "The market was busy today.")
        #expect(handed.value?.reply == "The market was busy today.", "the app is handed: \(handed.value?.reply ?? "nil")")
        await learner.turnEnded(handed.value, verdict: nil)  // as PhoneHerMind.replied does
        let waiting = file.load().first?.reply ?? "nothing queued"
        #expect(!waiting.contains("figs"), "words he never heard wait on disk for her learn call: \(waiting)")
        await learner.wipe()
    }

    /// D-2, open in the app. Her stream ends when the model has written (the phone writes faster than she speaks), so
    /// a Stop or barge-in while she is still speaking cuts nothing: only BrainPhoneTurn.heard(_:words:) can say how
    /// much he heard, and the app never calls it.
    @Test("The app tells her turn how much of a finished reply he heard")
    func theAppSaysWhatHeHeard() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        var calls = 0
        for path in ["AmikaPhone/Models/PhoneModel.swift", "AmikaPhone/Services/PhoneHerMind.swift"] {
            let source = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            calls += source.components(separatedBy: ", words:").count - 1
        }
        #expect(calls > 0, "nothing in PhoneModel or PhoneHerMind calls heard(_:words:)")
    }

    /// D-2 (D-413). A Stop on a flagged turn is "he heard none" of her fixed care line: his words stay in her history and
    /// her memory all the same. care-after: her mind is not asked on that turn, and is on the one after a model's flag.
    @Test("A crisis turn he stopped before she spoke still holds his words", arguments: ["model", "phrase"])
    func aStoppedCrisisTurnKeepsHisWords(source: String) async throws {
        let (turn, model, store) = try Self.turn()
        let context = BrainTalkContext(time: "18:00")
        let verdict = CareNotice(categories: [.selfHarm], sources: [source]), phrase = source == "phrase"
        let stream = turn.snapshots("Made-up words the screen flagged.", verdict: verdict, context: context, turnId: "c1")
        let end = Date().addingTimeInterval(600), line = Flag()
        let first = Task { for try await _ in stream { line.set() } }
        // Stop before a word is spoken: as her fixed line comes, or while her mind still writes (its words are held)
        while !(phrase ? line.isSet : !model.prompts.isEmpty), Date() < end { try await Task.sleep(for: .milliseconds(5)) }
        first.cancel()
        _ = try? await first.value
        await turn.settled()
        turn.heard("c1", words: 0)
        await turn.settled()
        #expect(model.prompts.isEmpty == phrase, "her mind is asked only when no phrase flagged the turn")
        let asked = model.prompts.count, given = Round2Box<[BrainMessage]>()
        // This model writes until its stream ends. Only its prompt is read here, so it is stopped once it has that; in a
        // phrase's episode it is not asked, and the prompt is read from the turn.
        let after = turn.snapshots("Are you there?", verdict: nil, context: context, turnId: "c2") { given.value = $0.turn.messages }
        let second = Task { for try await _ in after {} }
        while model.prompts.count == asked, given.value == nil, Date() < end { try await Task.sleep(for: .milliseconds(5)) }
        second.cancel()
        _ = try? await second.value
        await turn.settled()
        let next = try #require(phrase ? given.value : model.prompts.last).map(\.content).joined(separator: "\n")
        #expect(try store.recentTurns(8).contains { $0.turnId == "c1" }, "her memory has nothing of the flagged turn")
        #expect(next.contains("Made-up words the screen flagged."), "the next prompt has nothing of the flagged turn")
    }
}

@Suite("Review, round 2: her turns one after another")
struct FableReviewRound2ChainTests {
    /// B-4, measured: the chain has no timeout and needs none for a stopped turn. Her turn stops reading its model
    /// when it is cancelled, so a stopped turn ends (gates, keep) even when the model never does, and the next starts.
    @Test("A stopped turn whose model never ends still ends, and the next turn starts")
    func aStoppedTurnEndsThoughItsModelDoesNot() async throws {
        let model = Round2TalkingModel(deafFirst: true)
        let (turn, _, _) = try FableReviewRound2HeardTests.turn(model)
        let context = BrainTalkContext(time: "18:00")
        for try await _ in turn.snapshots("How was the market?", verdict: nil, context: context, turnId: "a") { break }
        let ended = Flag()
        for try await _ in turn.snapshots("And what did you buy?", verdict: nil, context: context, turnId: "b", finished: { _ in ended.set() }) { break }
        // Polls with a generous ceiling (F-ci-123): a loaded parallel run starved a 5 s one. A turn that never ends fails at 600 s.
        let end = Date().addingTimeInterval(600)
        while !ended.isSet, Date() < end { try await Task.sleep(for: .milliseconds(10)) }
        #expect(ended.isSet && model.prompts.count == 2, "the second turn did not run behind a model that never ends")
        model.release.set()
    }

    /// B-4, new and small. A turn stopped while it waits its place (he spoke again, twice) still runs when its place
    /// comes: it reads her memory (a follow-up is marked asked) and gives her model its prompt, cancelled as it is.
    @Test("A turn stopped before its place came does not ask her model")
    func aTurnStoppedWhileWaitingAsksNothing() async throws {
        let (turn, model, _) = try FableReviewRound2HeardTests.turn()
        let context = BrainTalkContext(time: "18:00")
        let one = turn.snapshots("How was the market?", verdict: nil, context: context, turnId: "a")
        let first = Task { for try await _ in one {} }
        while model.prompts.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
        let ended = Flag()
        let two = turn.snapshots("And what did you buy?", verdict: nil, context: context, turnId: "b", finished: { _ in ended.set() })
        let second = Task { for try await _ in two {} }
        try await Task.sleep(for: .milliseconds(100))
        second.cancel()  // stopped while the first is still speaking
        _ = try? await second.value
        #expect(model.prompts.count == 1 && !ended.isSet, "the waiting turn started before the first ended")
        first.cancel()
        _ = try? await first.value
        await turn.settled()
        #expect(model.prompts.count == 1, "her model was given the prompt of a turn that was stopped before it began")
    }
}

/// B-5, new. The watcher added for B-5 (BrainLearn.swift:312-317) calls MindGovernor.stop() every 10 ms for as long as
/// the stopped learn call is "inside", and `inside` is set before the call has the governor (:307). MindGovernor.stop()
/// cuts whatever reply is in the engine (MindGovernor.swift:166-170).
final class FableReviewRound2LearnStopTests: XCTestCase {
    private func request() -> MindRequest {
        MindRequest(messages: [MindMessage(role: "user", content: "made-up words")], prefixCount: 0, sampling: .her(seed: 1))
    }

    /// A stopped learn call that reaches the governor while her reply to him is in the engine cuts her reply.
    func testAStoppedLearnCallBehindHerReplyDoesNotCutHerReply() throws {
        let engine = LockFaithfulLearnEngine()
        engine.holdUntilCancelled = true
        let governor = MindGovernor(engine: engine, appActive: true)
        _ = try governor.load(.gpu, threads: 4)
        let started = DispatchSemaphore(value: 0)
        engine.onReplyStarted = { started.signal() }
        let hers = Round2Box<MindStop>()
        let herDone = DispatchSemaphore(value: 0)
        let herRequest = request()
        Thread {
            hers.value = (try? governor.reply(herRequest) { _ in true })?.1
            herDone.signal()
        }.start()
        XCTAssertEqual(started.wait(timeout: .now() + 600), .success, "her reply never reached the engine")
        engine.onReplyStarted = nil
        // The learn call was stopped before it began (his turn started: BrainLearner.turnStarted set its stop), and
        // it comes to the governor behind her reply.
        let learn = MindGovernorLearnMind(governor)
        let learnDone = DispatchSemaphore(value: 0)
        Thread {
            _ = try? learn.learn(prompt: "made-up exchange", maxTokens: 8) { false }
            learnDone.signal()
        }.start()
        Thread.sleep(forTimeInterval: 0.3)
        let cancelsWhileHers = engine.cancels
        let herEndedEarly = herDone.wait(timeout: .now()) == .success
        XCTAssertEqual(cancelsWhileHers, 0, "the stopped learn call told the engine to stop while her reply was in it")
        XCTAssertFalse(herEndedEarly, "her reply to him was cut (it ended \(String(describing: hers.value)))")
        // Let both end.
        if !herEndedEarly { governor.stop(); _ = herDone.wait(timeout: .now() + 600) }
        engine.holdUntilCancelled = false  // the learn call, stopped, ends at its first token if nothing cuts it
        XCTAssertEqual(learnDone.wait(timeout: .now() + 600), .success, "the learn call never ended")
    }

    /// The watcher's stop can land after the engine cleared its abort and before the governor marks the reply out
    /// (B-6's window, here widened with the fake's hook): the abort stays set and her next reply ends at once.
    func testTheWatchersStopDoesNotCutHerNextReply() throws {
        let engine = LockFaithfulLearnEngine()
        engine.prefillSeconds = 0.05
        let governor = MindGovernor(engine: engine, appActive: true)
        _ = try governor.load(.gpu, threads: 4)
        let seen = Flag()
        engine.afterClear = {
            if seen.isSet { return }  // only after the learn call's reply
            seen.set()
            Thread.sleep(forTimeInterval: 0.05)  // the engine has returned its abort; the governor still has the call
        }
        let learn = MindGovernorLearnMind(governor)
        _ = try learn.learn(prompt: "made-up exchange", maxTokens: 8) { false }
        var said = ""
        let hers = try governor.reply(request()) { said += $0; return true }
        XCTAssertEqual(hers.1, .end, "her next reply was cut by the stopped learn call's watcher")
        XCTAssertEqual(said, "w1 w2 w3 ")
    }
}

@Suite("Review, round 2: her learn call")
struct FableReviewRound2LearnTests {
    typealias T = BrainLearnTests

    /// A mind whose replies end as given.
    final class EndingMind: BrainLearnMind, @unchecked Sendable {
        private let lock = NSLock()
        private var _ends: [BrainLearnReply]
        private var _asked = 0
        init(_ ends: [BrainLearnReply]) { _ends = ends }
        var asked: Int { lock.withLock { _asked } }
        func learn(prompt: String, maxTokens: Int, keepGoing: @escaping @Sendable () -> Bool) throws -> BrainLearnReply {
            lock.withLock { _asked += 1; return _ends.isEmpty ? BrainLearnReply(text: T.answer(prompt), stop: .end) : _ends.removeFirst() }
        }
    }

    static func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-round2-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// D-1, measured: cut by the phone three times, the exchange still waits with its retry unspent, on disk too; a
    /// cut by a new turn after that is its first.
    @Test("Cut by the phone again and again: it waits, unspent, and is learned in the end")
    func cutByThePhoneManyTimes() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let cut = BrainLearnReply(text: #"{"facts": ["His sis"#, stop: .stopped)
        let mind = EndingMind([cut, cut, cut])
        let learner = BrainLearner(mind: mind, store: store, idle: .zero, now: { T.now }, zone: T.zone, file: file)
        await T.talk(T.sister, store, learner)
        await learner.settled()
        for _ in 0..<2 { await learner.resume(); await learner.settled() }
        #expect(await learner.counts.cutByPhone == 3)
        #expect(await learner.queued == 1 && file.load().first?.cuts == 0)
        await learner.resume(); await learner.settled()
        #expect(mind.asked == 4)
        #expect(try store.facts().contains { $0.text == "Their sister Wren lives in Galway." })
        #expect(file.load().isEmpty)
    }

    /// D-1, measured: after the governor's cut nothing asks again by itself; the exchange waits for resume() or the
    /// next turn's end.
    @Test("After the phone's cut the exchange is not asked again until resume or a turn")
    func nothingAsksAgainByItself() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = EndingMind([BrainLearnReply(text: "", stop: .stopped)])
        let learner = BrainLearner(mind: mind, store: store, idle: .zero, now: { T.now }, zone: T.zone)
        await T.talk(T.sister, store, learner)
        await learner.settled()
        try await Task.sleep(for: .milliseconds(300))
        let queued = await learner.queued
        #expect(mind.asked == 1 && queued == 1)
    }

    /// D-1, the half about maxTokens: the reply cut at maxTokens is counted under its own name now, and the exchange
    /// is dropped with everything in it. The lead ruled this by design (round 9: "Out of scope: D-1's whole-drop at
    /// maxTokens"), so phone-turn turned the reviewer's expectation round: the finished fact is NOT stored.
    @Test("A reply cut at maxTokens is dropped whole, its finished facts too (D-1, by design)")
    func lengthKeepsFinishedFacts() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = EndingMind([BrainLearnReply(text: #"{"facts": ["His sister Wren lives in Galway.", "He misses"#, stop: .length)])
        let learner = BrainLearner(mind: mind, store: store, idle: .zero, now: { T.now }, zone: T.zone)
        await T.talk(T.sister, store, learner)
        await learner.settled()
        let counts = await learner.counts
        let queued = await learner.queued
        #expect(counts.cutAtLength == 1 && queued == 0)
        #expect(try !store.facts().contains { $0.text == "Their sister Wren lives in Galway." },
                "by design (the lead, round 9): an exchange cut at maxTokens is dropped whole")
    }
}
