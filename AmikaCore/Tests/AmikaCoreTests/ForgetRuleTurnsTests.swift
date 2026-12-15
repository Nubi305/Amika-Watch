import Testing
@testable import AmikaCore

/// Blind round 64-4: only the sheet's tap and the strict closed line ("Forget that.") remove transcript turns. When
/// the old spoken learn rule files a Forget from talk that is not a strict ask ("Oh forget that, it's nothing."), the
/// thread it takes goes from memory as before (the rule is parity-guard's, memory.py's), but the turns stay.
@Suite("A Forget filed by the learn rule leaves the transcript")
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
        #expect(MemoryRules.forget.test(said) && !ForgetSpoken.isStrict(said), "the case is the rule firing on talk")
        let (store, _) = try store()
        try T.say(store, "b", said, at: T.noon - 300)
        #expect(!(try store.read("SELECT 1 FROM turns WHERE turn_id = 'a'")).isEmpty, "the turn went: \(said)")
        #expect(!(try store.read("SELECT 1 FROM turns WHERE turn_id = 'b'")).isEmpty)
    }

    @Test func theStrictLineStillTakesTheTurns() throws {
        let (store, _) = try store()
        try T.say(store, "b", "Forget that.", at: T.noon - 300)
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'a'").isEmpty)
        #expect(try store.threads().isEmpty)
    }
}
