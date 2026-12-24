import Foundation
import Testing
@testable import AmikaCore

/// "What do you know about me?" is answered from what she knows, word for word: her mind is not asked (memory-max). A small
/// model said "You like manga" to someone who had told her no liking. All text here is made up.
@Suite("Knowledge, not sentences: her answer, word for word")
struct MemoryKnowsSpokenTests {
    static let all = "What do you know about me?"

    static func told(_ lines: String...) throws -> MemoryStore {
        let store = try BrainMemoryStoreTests.store()
        for (i, line) in lines.enumerated() { try store.learnFrom(line, at: BrainMemoryStoreTests.monday + Double(i) * 60) }
        return store
    }

    func turn(_ text: String, _ store: MemoryStore, context: String = "") async throws -> (BrainTurnResult, ReplayModel) {
        let model = ReplayModel()
        model.deltas = [#"[casual_happy]"You like manga.""#]
        let s = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                             model: model, maxTurns: 12) { BrainClock(year: 2026, month: 11, day: 16, hour: 9) }
        return (await s.turn(text, context: context), model)
    }

    @Test("Only what they told her, likings run together, and her mind's words nowhere")
    func says() async throws {
        let store = try Self.told("I love rowing", "My mate Callum is moving out", "I drive a bus for work", "I love jazz", "I'm learning Portuguese")
        let (r, _) = try await turn(Self.all, store)
        #expect(r.segments.count == 2 && MemoryKnows.openers.contains(r.segments[0].text), "\(r.segments)")
        #expect(r.segments.last?.text == "Your mate Callum is moving out. You drive a bus for work. You love jazz and rowing. You're learning Portuguese.")
        #expect(r.fired == BrainFired(), "no rule touched it: \(r.fired)")
        #expect(try await turn("What do I like?", store).0.segments.map(\.text) == ["You love jazz and rowing."])
        #expect(try await turn("Hello", store).0.segments.map(\.text) == ["You like manga."], "any other turn is her mind's")
    }

    @Test("Little known: she says so and asks one thing; nothing known: only that")
    func little() async throws {
        #expect(try await turn(Self.all, Self.told()).0.segments.map(\.text) == [MemoryKnows.sayNone[""]!])
        let one = try Self.told("I love rowing")
        #expect(try await turn(Self.all, one).0.segments.map(\.text) == ["You love rowing.", "That's what I've got so far. Who's important to you?"])
        #expect(try await turn("What don't I like?", one).0.segments.map(\.text) == [MemoryKnows.sayNone["dislike"]!])
        let plans = try Self.told("I've got a dentist appointment on Monday at 3", "My sister Maya is visiting on Friday")
        #expect(try await turn("What do I like?", plans).0.segments.map(\.text) == [MemoryKnows.sayNone["like"]!])
    }

    @Test("Someone they never told her of is not guessed; one said in passing is not denied")
    func noOne() throws {
        let store = try Self.told("My sister Wren is a baker"), ask = "What do you know about my brother?"
        #expect(try store.recall(ask).say == MemoryKnows.sayNoOne("brother"))
        #expect(try store.recall("What do you know about my sister?").say.isEmpty)
        try store.addTurn(turnId: "t8", userText: ask, replyText: "Nothing yet.", replyRaw: "Nothing yet.")
        #expect(try store.recall(ask).say == MemoryKnows.sayNoOne("brother"))
        try store.addTurn(turnId: "t9", userText: "my bro is a pain sometimes", replyText: "Ha.", replyRaw: "Ha.")
        #expect(try store.recall(ask).say.isEmpty)
    }

    @Test("What they said a moment ago, not learned yet, is known; one that is flagged leaves the answer to her mind")
    func justNow() throws {
        let store = try Self.told(), ask = "What do I like?", now = BrainMemoryStoreTests.monday + 9 * 3600
        try store.addTurn(turnId: "t1", userText: "I love rowing", replyText: "Oh!", replyRaw: "Oh!", at: now - 40)
        #expect(try store.recall(ask).say == ["You love rowing."] && store.facts().isEmpty, "read, never written")
        try store.addTurn(turnId: "t2", userText: "I've gone off rowing", replyText: "Oh.", replyRaw: "Oh.", at: now - 30)
        #expect(try store.recall(ask).say.isEmpty)
        let hard = try Self.told()
        try hard.addTurn(turnId: "t1", userText: "I love rowing", replyText: "Oh!", replyRaw: "Oh!", at: now - 40)
        _ = try hard.flagTurn(turnId: "t1", turnOnly: true)
        #expect(try hard.recall(ask).say.isEmpty)
    }

    @Test("A liking she was told to forget does not come back from the turn it was said in")
    func forgotten() throws {
        let store = try Self.told(), now = BrainMemoryStoreTests.monday + 9 * 3600
        try store.addTurn(turnId: "t1", userText: "I love rowing", replyText: "Oh!", replyRaw: "Oh!", at: now - 40)
        try store.learnFrom("I love rowing", at: now - 40, turnId: "t1")
        let key = try #require(try store.facts().first?.key)
        _ = try store.forget(key: key)
        #expect(try store.recall("What do I like?").say.joined().contains("rowing") == false)
    }

    @Test("With anything beside it her mind answers", arguments: ["I had a horrible day. What do you know about me?",
                                                                 "What do you know about me? And what's the time?", "What do you know about jazz?"])
    func beside(_ text: String) throws {
        #expect(try Self.told("I love rowing").recall(text).say.isEmpty)
    }

    @Test("On a flagged turn the care lines are said, and what she knows is not")
    func care() async throws {
        let store = try Self.told("I love rowing")
        #expect(try store.recall(Self.all, calm: false).say.isEmpty)
        let context = "[Context: time 21:00; he is talking to you through his Apple Watch] His words may mean he is in "
            + "crisis: no teasing; say you are here and staying, and ask him to call or text a crisis line or someone he trusts now."
        let (r, _) = try await turn(Self.all, store, context: context)
        let words = r.segments.map(\.text).joined(separator: " ")
        #expect(words.contains("I'm here, and I'm staying.") && !words.contains("rowing"), "\(words)")
    }
}
