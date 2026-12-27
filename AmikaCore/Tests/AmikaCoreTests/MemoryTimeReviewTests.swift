import Foundation
import Testing
@testable import AmikaCore

/// memory-time, the review of d80df2d and the crisis audit's hole 11, on the iPhone's side: a turn the crisis screen
/// flagged gets no "check it lightly" line and counts nothing, and no check line, follow-up or "why" screen quotes a
/// turn the crisis screen flagged, even when the flag came later. The rest (words of crisis in the message, the nightly
/// pass's dated follow-ups, closed windows) is in the parity vectors (test_memory_time.py). Fixed clock (R-024); every
/// name and fact is made up (D-009).
@Suite("memory-time review: nothing checked, counted or quoted from a turn the crisis screen flagged")
struct MemoryTimeReviewTests {
    typealias Clock = MemoryStoreForgetTests.Clock
    static let noon = MemoryStoreForgetTests.noon
    static let bakery = "They work early shifts at a bakery."
    static let ask = "Any tips for early shifts at the bakery?"

    /// A fact her mind drew a day ago (suspected), from turn `turnId`.
    static func drawn(_ store: MemoryStore, turnId: String, at: Double) throws -> String {
        try store.addTurn(turnId: turnId, userText: "Off to the bakery early again.", replyText: "Early starts!",
                          replyRaw: "Early starts!", at: at)
        _ = try store.learnInferred([.string(bakery)], at: at, said: "Off to the bakery early again.", turnId: turnId)
        return try #require(try store.facts().first { $0.kind == "learned" }).key
    }

    static func marks(_ store: MemoryStore, _ key: String) throws -> (checked: Double?, used: Int) {
        let row = try #require(try store.read("SELECT checked_at, used FROM facts WHERE key = ?", [.text(key)]).first)
        return (row[0].real, Int(row[1].int ?? -1))
    }

    @Test("Her turn on a message the crisis screen flagged: no check line in her memory's block, nothing counted")
    func flaggedTurn() async throws {
        let clock = Clock(Self.noon - 86400)
        let store = try MemoryStoreForgetTests.store(clock)
        let key = try Self.drawn(store, turnId: "t1", at: Self.noon - 86400)
        clock.set(Self.noon)
        let model = ReplayModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 2) { BrainClock(year: 2026, month: 11, day: 16, hour: 12) }
        model.deltas = [#"[care]"I'm here with you.""#]
        let flagged = await session.turn(Self.ask, context: "[Context: time 12:00]\n" + BrainRules.crisisMark, turnId: "t2")
        #expect(!flagged.recall.block.contains("You are not sure"), "\(flagged.recall.block)")
        let after = try Self.marks(store, key)
        #expect(after.checked == nil && after.used == 0, "\(after)")
        clock.set(Self.noon + 2 * 86400)  // the care episode after it is over (care-after)
        model.deltas = [#"[casual_smile]"Bring a flask.""#]
        let calm = await session.turn(Self.ask, context: "[Context: time 12:05]", turnId: "t3")
        #expect(calm.recall.block.contains("You are not sure"), "the same turn, not flagged, checks it: \(calm.recall.block)")
        #expect(try Self.marks(store, key).used == 1)
        store.close()
    }

    @Test("A fact from a turn flagged later is never in a check line")
    func noCheckFromAFlaggedTurn() throws {
        // three days back: past the day after a flagged turn, when no check line comes anyway (lowLately)
        let clock = Clock(Self.noon - 3 * 86400)
        let store = try MemoryStoreForgetTests.store(clock)
        let key = try Self.drawn(store, turnId: "t1", at: Self.noon - 3 * 86400)
        clock.set(Self.noon)
        #expect(try store.recall(Self.ask, mark: false).check.contains(Self.bakery))
        try store.markFlagged(turnId: "t1")
        #expect(try store.recall(Self.ask).check == "")
        #expect(try Self.marks(store, key).checked == nil)
    }

    @Test("A follow-up from a turn flagged later never comes up")
    func noFollowUpFromAFlaggedTurn() throws {
        let clock = Clock(Self.noon)
        let store = try MemoryStoreForgetTests.store(clock)
        try MemoryStoreForgetTests.say(store, "t1", "I've got a job interview at the bakery on Friday.", at: Self.noon)
        clock.set(Self.noon + 5 * 86400 - 3 * 3600)  // Saturday 09:00, the day after
        #expect(try store.recall("Hi!", mark: false).followUp != "")
        try store.markFlagged(turnId: "t1")
        #expect(try store.recall("Hi!").followUp == "")
        #expect(try store.dueThread() == nil)
        #expect(try store.threads().map(\.state) == ["open"])
    }

    @Test("Why she remembers a fact names no words of a flagged turn")
    func whyHidesAFlaggedTurn() throws {
        let clock = Clock(Self.noon)
        let store = try MemoryStoreForgetTests.store(clock)
        try MemoryStoreForgetTests.say(store, "t1", MemoryStoreForgetTests.cello, at: Self.noon)
        let key = try #require(try store.entries().first { $0.text.contains(MemoryStoreForgetTests.needle) }).key
        #expect(try store.why(key: key)?.turn == MemoryStoreForgetTests.cello)
        try store.markFlagged(turnId: "t1")
        let why = try #require(try store.why(key: key))
        #expect(why.turn == nil && why.turnId == "t1")
    }

    @Test("The UI probe's made-up promise is on her list (-AmikaSeedPromise)")
    func seededPromise() throws {
        let clock = Clock(Self.noon)
        let store = try MemoryStoreForgetTests.store(clock)
        try MemoryScreenSeed.seedPromise(store, now: Self.noon)
        #expect(try store.promises().map(\.text) == [MemoryScreenSeed.promise])
    }
}
