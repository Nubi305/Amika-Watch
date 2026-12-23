import Foundation
import Testing
@testable import AmikaCore

// Round 9 of the independent review (docs/reviews/fable-core.md): phone-turn at 2537017e, the take-back record
// (`takeback`) and the owed mark (`owed`) in her memory file. Each test states what should hold. Nothing here fixes
// anything. Every line of text is made up.

@Suite("Review round 9: the take-back record")
struct FableRound9TakeBackTests {
    static func file() throws -> (URL, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("fable-r9-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (folder, folder.appendingPathComponent("memory.sqlite3"))
    }

    static func texts(_ store: MemoryStore) throws -> [String] { try store.facts().map(\.text).sorted() }

    /// A correction retires a fact and writes its own; with other facts beside them, the take-back gives back exactly
    /// what was there.
    @Test("A correction taken back leaves her memory as it was, with other facts beside it")
    func aCorrectionAmongOtherFacts() throws {
        let store = try BrainMemoryStoreTests.store()
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: 900, turnId: "a")
        _ = try store.learnFrom("I work at the harbour bakery in Galway.", at: 1_000, turnId: "b")
        let known = try Self.texts(store)
        _ = try store.learnFrom("Actually, I don't work at the harbour bakery anymore. I mend nets at the quay now.", at: 5_000, turnId: "c")
        let between = try Self.texts(store)
        let taken = try store.takeBack(turnId: "c")
        let left = try Self.texts(store)
        #expect(left == known, "before: \(known); after the correction: \(between); taken back \(taken): \(left)")
    }

    /// Privacy. "Forget that" deletes the thread he spoke of last and the words that hold it. When the next turn is
    /// flagged, the turn before is taken back, and the take-back gives the forgotten thread and fact back.
    @Test("What he asked her to forget does not come back when the next turn is flagged")
    func forgottenStaysForgotten() throws {
        let store = try BrainMemoryStoreTests.store()
        let now = store.clock()
        try store.addTurn(turnId: "a", userText: "I have an interview at the cannery on Friday.", replyText: "Mm.", replyRaw: "Mm.", at: now - 900)
        _ = try store.learnFrom("I have an interview at the cannery on Friday.", at: now - 900, turnId: "a")
        let known = try Self.texts(store)
        #expect(!known.isEmpty)
        #expect(try store.forgetSpoken("Forget that.", at: now - 80, turnId: "f")?.state == .ask)
        #expect(try store.forgetSpoken("Yes.", at: now - 60, turnId: "b")?.state == .gone)
        let forgotten = try Self.texts(store)
        #expect(forgotten.allSatisfy { !$0.contains("cannery") }, "not forgotten at all: \(forgotten)")
        try store.takeBack(turnId: "a")
        try store.takeBack(turnId: "b")  // the next turn was flagged: the turn before is taken back
        let after = try Self.texts(store)
        #expect(after.allSatisfy { !$0.contains("cannery") }, "back after the take-back: \(after)")
        #expect(try store.threads().allSatisfy { !$0.text.contains("cannery") }, "the thread is back")
    }

    /// The record holds his words (a fact's text before). Her memory's own Delete All empties it and the owed marks.
    @Test("The store's Delete All leaves no take-back record and no owed mark")
    func deleteAllEmptiesTheRecord() throws {
        let store = try BrainMemoryStoreTests.store()
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: store.clock() - 100, turnId: "a")
        _ = try store.learnFrom("My sister Wren lives in Cork now.", at: store.clock() - 50, turnId: "b")
        try store.addTurn(turnId: "c", userText: "My cousin Velmorra plays the dulcibrass.", replyText: "Oh.", replyRaw: "Oh.", owed: true)
        #expect(store.takeBackRecords > 0)
        try store.deleteAll()
        #expect(store.takeBackRecords == 0)
        #expect(try store.owedTurns().isEmpty)
        _ = try? store.learnOwed(turnId: "c")
        let left = try Self.texts(store)
        #expect(left.isEmpty, "learned after Delete All: \(left)")
    }

    /// The triggers are this connection's: a file opened again records from its first write.
    @Test("After a reopen the first write is recorded and can be taken back")
    func recordedAfterAReopen() throws {
        let (folder, path) = try Self.file()
        defer { try? FileManager.default.removeItem(at: folder) }
        var store = try MemoryStore(path: path)
        _ = try store.learnFrom("My sister Wren lives in Galway.", turnId: "a")
        let known = try Self.texts(store)
        store.close()
        store = try MemoryStore(path: path)
        _ = try store.learnFrom("My sister Wren lives in Cork now. My dog is called Biscuit.", turnId: "b")
        store.close()
        store = try MemoryStore(path: path)  // a relaunch between the write and the verdict
        try store.takeBack(turnId: "b")
        let left = try Self.texts(store)
        #expect(left == known, "\(left)")
    }

    /// Two connections on one file (the app and another opener of her memory): a write through the second is not in
    /// the first's sight, but the record is the file's.
    @Test("A key written over through another connection since is left alone by the take-back")
    func anotherConnectionWroteSince() throws {
        let (folder, path) = try Self.file()
        defer { try? FileManager.default.removeItem(at: folder) }
        let one = try MemoryStore(path: path), two = try MemoryStore(path: path)
        _ = try one.learnFrom("My sister Wren lives in Galway.", turnId: "a")
        _ = try two.learnFrom("My sister Wren lives in Cork now.", turnId: "b")
        let afterB = try Self.texts(two)
        try one.takeBack(turnId: "a")
        let left = try Self.texts(two)
        #expect(left.contains { $0.contains("Cork") }, "the kept turn's fact went with the take-back: after b \(afterB); left \(left)")
    }
}

@Suite("Review round 9: owed")
struct FableRound9OwedTests {
    static let said = "My name is Tavi. My sister Wren is moving to Galway on Friday."

    static func learner(_ store: MemoryStore, _ folder: URL) -> BrainLearner {
        BrainLearner(mind: BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store: store, idle: .seconds(60),
                     now: { Date() }, zone: BrainLearnTests.zone, file: LearnQueueFile(folder: folder), learnsHisWords: true)
    }

    /// Kept, the app ended, relaunched (what was owed is learned), then the turn's flagged verdict comes late.
    @Test("A turn learned at the next launch is taken back when its flagged verdict comes after")
    func killedThenFlaggedLate() async throws {
        let (folder, path) = try FableRound9TakeBackTests.file()
        defer { try? FileManager.default.removeItem(at: folder) }
        var store = try MemoryStore(path: path)
        let turn = BrainKeptTurn(turnId: "k1", text: Self.said, reply: "Friday, then.", raw: "Friday, then.")
        _ = MemoryStoreBrainMemory(store: store, learnsAtKeep: false).keep(turn)
        store.close()
        store = try MemoryStore(path: path)
        let learner = Self.learner(store, folder)
        await learner.resume()
        #expect(try !store.facts().isEmpty, "not learned at the launch")
        await learner.resume()  // a second resume learns nothing twice
        let once = try store.facts().count
        await learner.turnEnded(turn, verdict: CareNotice(categories: [.selfHarm], sources: ["user"]))
        let left = try store.facts().map(\.text)
        #expect(left.isEmpty, "\(once) facts at launch; left after the flagged verdict: \(left)")
        #expect(await learner.queued == 0)
    }

    /// A turn owed, then he asks her to forget in the next turn while the first is still owed (her reply to the first
    /// is still being spoken, or the launch's resume has not come). The owed words must not be learned after.
    @Test("Owed words he then asked her to forget are not learned after")
    func owedThenForgotten() throws {
        let store = try BrainMemoryStoreTests.store()
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: false)
        _ = memory.keep(BrainKeptTurn(turnId: "o1", text: "I have an interview at the cannery on Friday.", reply: "Good luck.", raw: "Good luck."))
        #expect(try store.forgetSpoken("Forget that.", turnId: "o2")?.state == .ask)
        _ = memory.keep(BrainKeptTurn(turnId: "o2", text: "Forget that.", reply: "Forget it?", raw: "Forget it?"))
        #expect(try store.forgetSpoken("Yes.", turnId: "o3")?.state == .gone)
        _ = memory.keep(BrainKeptTurn(turnId: "o3", text: "Yes.", reply: "Forgotten.", raw: "Forgotten."))
        _ = try store.learnOwed(turnId: "o3")
        _ = try store.learnOwed(turnId: "o2")  // the second turn's end comes first
        _ = try store.learnOwed(turnId: "o1")
        let left = try store.facts().map(\.text) + (try store.threads().map(\.text))
        #expect(left.allSatisfy { !$0.contains("cannery") }, "learned after he asked her to forget: \(left)")
    }
}
