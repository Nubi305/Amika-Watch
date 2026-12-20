import Foundation
import Testing
@testable import AmikaCore

/// memory-time (docs/briefs/memory-time.md), her promises on the iPhone: what she said she would do is read from her
/// recorded replies, so what removes a turn here (Forget, Delete All) removes its promise, and Undo brings it back.
/// The parity vectors cover the rest (MemoryParityTests). Fixed clock (R-024); every name and fact is made up (D-009).
@Suite("Her promises: from her recorded replies, gone with their turn")
struct MemoryPromisesTests {
    typealias Clock = MemoryStoreForgetTests.Clock
    static let noon = MemoryStoreForgetTests.noon

    @Test("Forget takes the promise in the forgotten turn's reply, and Undo brings it back with its mark")
    func forgetAndUndo() throws {
        let clock = Clock(Self.noon - 3000)
        let store = try MemoryStoreForgetTests.store(clock)
        try MemoryStoreForgetTests.say(store, "c1", MemoryStoreForgetTests.cello, at: Self.noon - 3000,
                                       reply: "A cello up there! I'll ask you how the first concert goes.")
        let fact = try #require(try store.entries().first { $0.text.contains(MemoryStoreForgetTests.needle) })
        #expect(try store.promises().map(\.turnId) == ["c1"])
        try store.markPromise(turnId: "c1", n: 0, state: "raised", at: Self.noon - 2000)
        let gone = try #require(try store.forget(key: fact.key))
        #expect(try store.promises().isEmpty)
        // the mark holds no words: nothing of the forgotten turn is in it
        #expect(try MemoryStoreForgetTests.allRows(store).allSatisfy { !$0.lowercased().contains("concert") })
        try store.restore(gone)
        let back = try store.promises()
        #expect(back.map(\.state) == ["raised"] && back.map(\.text) == ["I'll ask you how the first concert goes."])
    }

    @Test("Delete All leaves no promise and no mark; the next memory starts with none")
    func deleteAll() throws {
        let clock = Clock(Self.noon)
        let store = try MemoryStoreForgetTests.store(clock)
        try store.addTurn(turnId: "t1", userText: "Exam on Monday.", replyText: "I'll check in after it.",
                          replyRaw: "I'll check in after it.", at: Self.noon)
        try store.markPromise(turnId: "t1", n: 0, state: "done")
        try store.deleteAll()
        let again = try MemoryStore(path: store.path, clock: { clock.now }, zone: BrainMemoryStoreTests.zone)
        #expect(try again.promises().isEmpty)
        #expect(try again.read("SELECT COUNT(*) FROM promise_marks")[0][0].int == 0)
    }

    @Test("A promise is raised half a day later, never after words of crisis, and only raised or done is a mark")
    func due() throws {
        let clock = Clock(Self.noon)
        let store = try MemoryStoreForgetTests.store(clock)
        try store.addTurn(turnId: "t1", userText: "Big shift tomorrow.", replyText: "I'll check in after your shift.",
                          replyRaw: "I'll check in after your shift.", at: Self.noon)
        #expect(try store.duePromise() == nil)
        clock.set(Self.noon + MemoryRules.promiseAfter)
        #expect(try store.duePromise()?.turnId == "t1")
        #expect(try store.markPromise(turnId: "t1", n: 0, state: "lost") == false)
        try store.markFlagged(turnId: "t2")
        try store.addTurn(turnId: "t2", userText: "I can't do this anymore.", replyText: "I'm here.", replyRaw: "I'm here.",
                          at: clock.now)
        #expect(try store.duePromise() == nil)
        #expect(try store.promises().count == 1)
    }

    @Test("Her reply to a flagged turn is never on her list, so it is never raised later (R-2200)")
    func flagged() throws {
        let clock = Clock(Self.noon)
        let store = try MemoryStoreForgetTests.store(clock)
        try store.addTurn(turnId: "h1", userText: "I can't do this anymore.", replyText: "I'm here. I'll check in tomorrow.",
                          replyRaw: "I'm here. I'll check in tomorrow.", at: Self.noon)
        try store.markFlagged(turnId: "h1")
        clock.set(Self.noon + 3 * 86400)
        #expect(try store.promises().isEmpty)
        #expect(try store.duePromise() == nil)
    }

    @Test("Why she remembers: since when, how often used, how sure, and what it said before (never a merged copy)")
    func whyLines() {
        let day: (Double) -> String = { MemoryDay.from(timestamp: $0, zone: BrainMemoryStoreTests.zone).iso }
        let why = MemoryFactWhy(key: "work", kind: "core", text: "He works at Lantern Books.", saidAt: Self.noon, validFrom: Self.noon,
                                turnId: "t2", turn: nil, seen: 1, used: 2, usedAt: Self.noon + 86400, sure: "confirmed", eventOn: nil,
                                before: [MemoryWindow(text: "He works at Fennick Bakery.", validFrom: Self.noon - 9 * 86400,
                                                      validUntil: Self.noon, why: "changed"),
                                         MemoryWindow(text: "He works at Lantern Books!", validFrom: Self.noon, validUntil: Self.noon,
                                                      why: "merged")])
        #expect(MemoryWhyText.lines(why, day: day) == [
            "Since 2026-11-16.", "She has used it 2 times, last on 2026-11-17.",
            "Before: \u{201C}He works at Fennick Bakery.\u{201D}, 2026-11-07 to 2026-11-16."])
        var unsure = why
        (unsure.sure, unsure.used, unsure.before, unsure.saidAt) = ("suspected", 0, [], Self.noon + 86400)
        #expect(MemoryWhyText.lines(unsure, day: day) == [
            "Since 2026-11-16. Last said 2026-11-17.",
            "She isn't sure of this yet, so she checks it with you rather than saying it.", "She hasn't used it in a reply yet."])
        let p = MemoryPromise(turnId: "t1", n: 0, text: "I'll ask you how it went.", saidAt: 0, state: "raised", at: 1)
        #expect(MemoryWhyText.promiseLabel(p, day: "Nov 16") == "She said: I'll ask you how it went. She brought it up. Nov 16.")
    }

    @Test("The promise line quotes her words and asks for it once")
    func line() {
        let p = MemoryPromise(turnId: "t1", n: 0, text: "I'll ask you how it went.", saidAt: 0, state: "open", at: nil)
        #expect(MemoryRules.promiseLine(p).contains("\"I'll ask you how it went.\"") && MemoryRules.promiseLine(p).contains("once"))
    }
}
