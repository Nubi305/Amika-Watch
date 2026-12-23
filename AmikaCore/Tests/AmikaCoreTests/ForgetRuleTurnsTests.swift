import Testing
@testable import AmikaCore

/// Only "Forget that" as the whole message, and a yes to her question, delete anything (review 67's follow-up): talk with
/// "forget that" in it goes through the learn rules and nothing goes.
@Suite("Learning from talk about forgetting deletes nothing")
struct ForgetRuleTurnsTests {
    typealias T = MemoryStoreForgetTests
    static let exam = "I have a pottery exam at the old granary on Friday."

    func store() throws -> (MemoryStore, T.Clock) {
        let clock = T.Clock(T.noon - 9000)
        let store = try T.store(clock)
        try T.filler(store, count: 3, from: T.noon - 9000)
        try T.say(store, "a", Self.exam, at: T.noon - 900)
        clock.set(T.noon - 300)
        return (store, clock)
    }

    @Test(arguments: ["Oh forget that, it's nothing.", "Please don't let me forget that.", "Forget that, and tell me about the weather."])
    func notStrictTheTurnsStay(_ said: String) throws {
        #expect(!ForgetSpoken.isStrict(said))
        let (store, _) = try store()
        let threads = try store.threads()
        try T.say(store, "b", said, at: T.noon - 300)
        #expect(!(try store.read("SELECT 1 FROM turns WHERE turn_id = 'a'")).isEmpty, "the turn went: \(said)")
        #expect(!(try store.read("SELECT 1 FROM turns WHERE turn_id = 'b'")).isEmpty)
        #expect(try store.threads() == threads && !threads.isEmpty)
    }

    @Test func theStrictLineStillTakesTheTurns() throws {
        let (store, _) = try store()
        try T.say(store, "b", "Forget that.", at: T.noon - 300)
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'a'").isEmpty)
        #expect(try store.threads().isEmpty)
    }
}
