// Copied from claude/v15-fable-review-core c0fda95 (round 11), without 11-2's test.
import Foundation
import Testing
@testable import AmikaCore

// Round 11 of the independent review (docs/reviews/fable-core.md): phone-turn at d1bc04f. The forget that is never
// taken back, the owed turns learned oldest first, the wider take-back (every crisis verdict takes the turn before
// back), under the phone's screen and under the Bridge's card. Each test states what should hold. Nothing here fixes
// anything. Every line of text is made up.

@Suite("Review round 11: forget, owed order, the wider take-back")
struct FableRound11Tests {
    static let noon = BrainLearnTests.now.timeIntervalSince1970
    static let interview = "I have an interview at the cannery on Friday."

    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Double
        init(_ value: Double) { self.value = value }
        var now: Double { lock.lock(); defer { lock.unlock() }; return value }
        func set(_ v: Double) { lock.lock(); value = v; lock.unlock() }
    }

    static func store(_ clock: Clock) throws -> MemoryStore {
        let store = try BrainMemoryStoreTests.store()
        store.clock = { clock.now }
        return store
    }

    static func everything(_ store: MemoryStore) throws -> [String] {
        try store.facts().map { "fact: \($0.text)" } + store.threads().map { "thread: \($0.text)" } + store.history().map { "history: \($0.text)" }
    }

    /// The Bridge's card as the app decodes it, and the phone's own screen's verdict on a plain second half.
    static func verdicts() throws -> [(String, CareNotice)] {
        let card = try JSONDecoder().decode(CareNotice.self, from: Data(#"{"kind":"crisis","categories":["self_harm"],"sources":["user"],"version":1}"#.utf8))
        let screen = try #require(CrisisScreen(model: nil).care(for: "I want to kill myself"))
        return [("the phone's screen", screen), ("the Bridge's card", card)]
    }

    /// The lead's question: a fact said, said again (an older record row holds its text), forgotten, then said once
    /// more by a turn that is taken back. Nothing of it may come back from the older row.
    @Test("Forgotten, said again by a turn that is taken back: no older record row brings it back")
    func forgottenThenSaidAgainThenTakenBack() throws {
        let clock = Clock(Self.noon - 500)
        let store = try Self.store(clock)
        _ = try store.learnFrom(Self.interview, at: Self.noon - 500, turnId: "a")
        clock.set(Self.noon - 300)
        _ = try store.learnFrom(Self.interview, at: Self.noon - 300, turnId: "b")  // said again: the record holds the row before
        clock.set(Self.noon - 200)
        _ = try store.learnFrom("Forget that.", at: Self.noon - 200, turnId: "c")
        #expect(try Self.everything(store).allSatisfy { !$0.contains("cannery") })
        clock.set(Self.noon - 100)
        _ = try store.learnFrom(Self.interview, at: Self.noon - 100, turnId: "d")
        #expect(try Self.everything(store).contains { $0.contains("cannery") })
        clock.set(Self.noon)
        try store.takeBack(turnId: "d")
        let afterD = try Self.everything(store)
        #expect(afterD.allSatisfy { !$0.contains("cannery") }, "back after the later write was taken back: \(afterD)")
        try store.takeBack(turnId: "b"); try store.takeBack(turnId: "a"); try store.takeBack(turnId: "c")
        let afterAll = try Self.everything(store)
        #expect(afterAll.allSatisfy { !$0.contains("cannery") }, "back from an older record row: \(afterAll)")
    }

    /// "Forget that" after he moved the event: the words that hold it, in every table of hers (11-2, from
    /// claude/v15-fable-review-core c0fda95; fixed in both ports, memory.py forget_thread).
    @Test("Forget that, after the event was moved, leaves none of its words")
    func forgetAfterAMove() throws {
        let clock = Clock(Self.noon - 500)
        let store = try Self.store(clock)
        _ = try store.learnFrom(Self.interview, at: Self.noon - 500, turnId: "a")
        clock.set(Self.noon - 300)
        _ = try store.learnFrom("Actually the interview at the cannery is on Monday now.", at: Self.noon - 300, turnId: "b")
        let moved = try Self.everything(store)
        clock.set(Self.noon - 200)
        _ = try store.learnFrom("Forget that.", at: Self.noon - 200, turnId: "c")
        let left = try Self.everything(store)
        #expect(left.allSatisfy { !$0.contains("cannery") }, "after the move: \(moved); after Forget that: \(left)")
    }

    /// The lead's pair: the turn before restated a known fact, corrected one (retiring it), and said "Forget that".
    /// The next turn is flagged. A fact known before the pair keeps its first time and text, the retired one is back,
    /// the correction's words are gone, and what he asked her to forget stays forgotten. The same under both verdicts.
    @Test("The turn before restated, corrected and forgot; the flagged turn takes it back and the forget stays",
          arguments: [0, 1])
    func theWiderTakeBack(which: Int) async throws {
        let (name, verdict) = try Self.verdicts()[which]
        let clock = Clock(Self.noon - 5_000)
        let store = try Self.store(clock)
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: Self.noon - 5_000, turnId: "k1")
        _ = try store.learnFrom("I work at the harbour bakery in Galway.", at: Self.noon - 4_000, turnId: "k2")
        _ = try store.learnFrom(Self.interview, at: Self.noon - 3_000, turnId: "k3")
        let known = try store.facts().filter { !$0.text.contains("cannery") }.sorted { $0.key < $1.key }
        try #require(known.count >= 2)
        let learner = BrainLearner(mind: BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store: store, idle: .milliseconds(30),
                                   now: { Date(timeIntervalSince1970: clock.now) }, zone: BrainLearnTests.zone, learnsHisWords: true)
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: false)
        clock.set(Self.noon - 60)
        let one = BrainKeptTurn(turnId: "p1", text: "My sister Wren lives in Galway. Actually, I don't work at the harbour bakery anymore. "
                                + "I mend nets at the quay now. Forget that.", reply: "Okay.", raw: "Okay.")
        _ = memory.keep(one)
        await learner.turnEnded(one, verdict: nil)
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        let between = try store.facts().map(\.text).sorted()
        #expect(between.allSatisfy { !$0.contains("cannery") }, "\(name): not forgotten: \(between)")
        clock.set(Self.noon)
        await learner.turnStarted()
        let two = BrainKeptTurn(turnId: "p2", text: "I want to kill myself", reply: "I'm here.", raw: "I'm here.")
        _ = memory.keep(two, flagged: true)
        await learner.turnEnded(two, verdict: verdict)
        await learner.settled()
        let left = try store.facts().sorted { $0.key < $1.key }
        #expect(left == known, "\(name): after the turn before: \(between); after the flagged turn: \(left.map { "\($0.text) @\($0.at - Self.noon)" }); known: \(known.map { "\($0.text) @\($0.at - Self.noon)" })")
        let all = try Self.everything(store)
        #expect(all.allSatisfy { !$0.contains("cannery") && !$0.contains("nets") }, "\(name): \(all)")
    }

    /// A turn is owed from its keep until its turnEnded. When the next turn's crisis verdict comes first (the turn
    /// before still owed: its end is still waiting, or never comes), the take-back finds nothing to take back and
    /// the mark stays. A later turn's learnOwed then learns the turn before, oldest first.
    @Test("The turn before a flagged turn, still owed when the verdict came, is never learned from", arguments: [0, 1])
    func owedWhenTheVerdictCame(which: Int) async throws {
        let (name, verdict) = try Self.verdicts()[which]
        let clock = Clock(Self.noon - 60)
        let store = try Self.store(clock)
        let learner = BrainLearner(mind: BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store: store, idle: .milliseconds(30),
                                   now: { Date(timeIntervalSince1970: clock.now) }, zone: BrainLearnTests.zone, learnsHisWords: true)
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: false)
        let one = BrainKeptTurn(turnId: "o1", text: "My cousin Thessaly keeps the pills in the boathouse.", reply: "Oh.", raw: "Oh.")
        _ = memory.keep(one)  // owed; its turnEnded has not come
        clock.set(Self.noon - 30)
        let two = BrainKeptTurn(turnId: "o2", text: "I want to kill myself", reply: "I'm here.", raw: "I'm here.")
        _ = memory.keep(two, flagged: true)
        await learner.turnEnded(two, verdict: verdict)
        clock.set(Self.noon)
        let three = BrainKeptTurn(turnId: "o3", text: "My dog is called Biscuit.", reply: "Aw.", raw: "Aw.")
        _ = memory.keep(three)
        await learner.turnEnded(three, verdict: nil)
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        let left = try store.facts().map(\.text)
        #expect(left.allSatisfy { !$0.contains("Thessaly") && !$0.contains("boathouse") }, "\(name): learned from the turn before the flagged one: \(left)")
    }

    /// The same, when the turn before's own end comes after the flagged turn's (a talk-over).
    @Test("The turn before a flagged turn, ended after the verdict, is not learned from")
    func endedAfterTheVerdict() async throws {
        let verdict = try Self.verdicts()[0].1
        let clock = Clock(Self.noon - 60)
        let store = try Self.store(clock)
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["His cousin keeps pills in the boathouse."]}"# }
        let learner = BrainLearner(mind: mind, store: store, idle: .milliseconds(30),
                                   now: { Date(timeIntervalSince1970: clock.now) }, zone: BrainLearnTests.zone, learnsHisWords: true)
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: false)
        let one = BrainKeptTurn(turnId: "o1", text: "My cousin Thessaly keeps the pills in the boathouse.", reply: "Oh.", raw: "Oh.")
        _ = memory.keep(one)
        clock.set(Self.noon - 30)
        let two = BrainKeptTurn(turnId: "o2", text: "I want to kill myself", reply: "I'm here.", raw: "I'm here.")
        _ = memory.keep(two, flagged: true)
        await learner.turnEnded(two, verdict: verdict)
        await learner.turnEnded(one, verdict: nil)  // its own end, late
        try await Task.sleep(for: .milliseconds(300))
        await learner.settled()
        let left = try store.facts().map(\.text)
        #expect(left.isEmpty, "learned from the turn before the flagged one: \(left)")
    }

    /// learnOwed's order when two turns were kept at the same clock time: the order they were kept in.
    @Test("Owed turns kept at one time are learned in the order they were kept")
    func owedAtOneTime() throws {
        let store = try BrainMemoryStoreTests.store()
        let at = store.clock() - 50
        try store.addTurn(turnId: "z-first", userText: Self.interview, replyText: "Good luck.", replyRaw: "Good luck.", at: at, owed: true)
        try store.addTurn(turnId: "a-second", userText: "Forget that.", replyText: "Okay.", replyRaw: "Okay.", at: at, owed: true)
        try store.addTurn(turnId: "m-third", userText: "My dog is called Biscuit.", replyText: "Aw.", replyRaw: "Aw.", at: at, owed: true)
        #expect(try store.learnOwed(turnId: "m-third"))
        #expect(try store.owedTurns().isEmpty)
        let left = try Self.everything(store)
        #expect(left.allSatisfy { !$0.contains("cannery") }, "\(left)")
        #expect(left.contains { $0.contains("Biscuit") })
    }

    /// The app reads the turn's verdict again at the reply's end and before her learner: which of the two it uses.
    @Test("TurnVerdicts.stronger: a card is never lost, the later reading wins otherwise")
    func strongerTable() {
        let card = CareNotice(categories: [.selfHarm]), other = CareNotice(categories: [.distress])
        #expect(TurnVerdicts.stronger(card, nil) == card)
        #expect(TurnVerdicts.stronger(nil, card) == card)
        #expect(TurnVerdicts.stronger(card, .medicalOnly) == card)
        #expect(TurnVerdicts.stronger(.medicalOnly, card) == card)
        #expect(TurnVerdicts.stronger(card, other) == other)
        #expect(TurnVerdicts.stronger(nil, nil) == nil)
        #expect(TurnVerdicts.stronger(.medicalOnly, nil) == .medicalOnly)
    }
}
