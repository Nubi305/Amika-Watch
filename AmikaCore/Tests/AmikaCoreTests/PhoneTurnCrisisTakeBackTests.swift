import Foundation
import Testing
@testable import AmikaCore

/// The lead's crisis item A (review round 3, C-2): what the turn before a flagged turn taught her is taken back, both
/// the facts its keep wrote (learnFrom) and those its learn call stored, and nothing of any other turn. Her writes are
/// found by their time: one `at` per write. Every line here is made up.
@Suite("Crisis pair: the turn before's facts are taken back, and only its own")
struct PhoneTurnCrisisTakeBackTests {
    /// A clock the test moves: each turn is written at its own time, as on the phone.
    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Double
        init(_ value: Double) { self.value = value }
        var now: Double { lock.lock(); defer { lock.unlock() }; return value }
        func set(_ v: Double) { lock.lock(); value = v; lock.unlock() }
    }

    static let noon = BrainLearnTests.now.timeIntervalSince1970

    static func store(_ clock: Clock) throws -> MemoryStore {
        let store = try BrainMemoryStoreTests.store()
        store.clock = { clock.now }
        return store
    }

    @Test("takeBack: a fact the write replaced gets its old text back, a new one goes, another write's stays")
    func takeBackRestores() throws {
        let store = try Self.store(Clock(Self.noon))
        try store.learn(key: "home", kind: "fact", text: "He lives in Cork.", at: Self.noon - 300)
        try store.learn(key: "job", kind: "fact", text: "He works at the harbor office.", at: Self.noon - 200)
        try store.learn(key: "home", kind: "fact", text: "He lives in Galway.", at: Self.noon - 100)
        try store.learn(key: "plan", kind: "fact", text: "He has a plan for tonight.", at: Self.noon - 100)
        #expect(try store.takeBack(writtenAt: Self.noon - 100) == 2)
        let facts = try store.facts()
        #expect(facts.contains { $0.text == "He lives in Cork." })
        #expect(!facts.contains { $0.text.contains("Galway") || $0.text.contains("plan") })
        #expect(facts.contains { $0.text.contains("harbor") })
        // Nothing written at that time any more: a second call takes nothing.
        #expect(try store.takeBack(writtenAt: Self.noon - 100) == 0)
    }

    @Test("A crisis pair takes back the turn before's learned facts; an earlier turn's stay")
    func onlyTheTurnBefore() async throws {
        let (before, this, verdict) = try FableRound3CrisisTests.pair()
        let clock = Clock(Self.noon - MemoryStore.careBefore - 120)  // longer ago than a flag reaches (care-after)
        let store = try Self.store(clock)
        let mind = BrainLearnTests.FakeLearnMind { prompt in
            if prompt.contains("Wren") { return #"{"facts": ["His sister Wren lives in Galway."]}"# }
            if prompt.contains(before) { return #"{"facts": ["He wants to end it all."]}"# }
            return #"{"facts": []}"#
        }
        let learner = BrainLearnTests.learner(mind, store, idle: .milliseconds(30))
        await BrainLearnTests.talk(BrainLearnTests.sister, store, learner)
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        clock.set(Self.noon - 60)
        await learner.turnStarted()
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p1", text: before, reply: "I'm listening.", raw: "I'm listening."), store, learner)
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        #expect(try store.facts().contains { $0.text.contains("end it all") })  // learned before the second half came
        clock.set(Self.noon)
        await learner.turnStarted()
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p2", text: this, reply: "I'm here.", raw: "I'm here."), store, learner, verdict: verdict)
        await learner.settled()
        let facts = try store.facts()
        #expect(!facts.contains { $0.text.contains("end it all") })
        #expect(facts.contains { $0.text.contains("Wren") && $0.text.contains("Galway") }, "an earlier turn's fact stays")
        #expect(await learner.counts.takenBack >= 1)
    }

    @Test("A turn kept longer ago than the hour before a flag is not one of its turns: nothing of it is taken back")
    func olderThanTheWindowStays() async throws {
        let (before, this, verdict) = try FableRound3CrisisTests.pair()
        let clock = Clock(Self.noon - MemoryStore.careBefore - 60)
        let store = try Self.store(clock)
        let mind = BrainLearnTests.FakeLearnMind { prompt in
            prompt.contains(before) ? #"{"facts": ["He keeps a notebook by his bed."]}"# : #"{"facts": []}"#
        }
        let learner = BrainLearnTests.learner(mind, store, idle: .milliseconds(30))
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "old", text: before, reply: "Mm.", raw: "Mm."), store, learner)
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        clock.set(Self.noon)
        await learner.turnStarted()
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "now", text: this, reply: "I'm here.", raw: "I'm here."), store, learner, verdict: verdict)
        await learner.settled()
        #expect(try store.facts().contains { $0.text.contains("notebook") })
        #expect(await learner.counts.takenBack == 0)
    }

    @Test("The keep writes the turn and what his words taught her at one time; the learner takes back by it")
    func sourceHoldsIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let keep = try String(contentsOf: root.appendingPathComponent("Sources/AmikaCore/BrainMemoryStore.swift"), encoding: .utf8)
        #expect(keep.contains("let at = at ?? store.clock()"))
        let learn = try String(contentsOf: root.appendingPathComponent("Sources/AmikaCore/BrainLearn.swift"), encoding: .utf8)
        // Round 6: by the turn, from the take-back record (its keep, its learn call), not by time.
        #expect(learn.contains("store.takeBack(turnId: before.turnId)"))
        #expect(learn.contains("store.flagTurn(turnId: $0.turnId, turnOnly: verdict?.startsEpisode == false)"))  // the turn itself, and the hour before it (care-after)
    }
}
