import Foundation
import Testing
@testable import AmikaCore

// Review round 6 (C-2), the fix: her memory records, per write, what it touched and its state before, in its own
// file, and the take-back gives exactly that back. Every line of text is made up.

@Suite("Take-back record (review round 6)")
struct TakeBackRecordTests {
    static func folderStore(clock: @escaping () -> Double) throws -> (URL, MemoryStore) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("takeback-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let path = folder.appendingPathComponent("memory.sqlite3")
        return (path, try MemoryStore(path: path, clock: clock, zone: BrainMemoryStoreTests.zone))
    }

    @Test("The record is in her memory file: a store opened again between the write and the take-back takes it back")
    func survivesReopening() throws {
        let now = BrainLearnTests.now.timeIntervalSince1970
        let (path, store) = try Self.folderStore { now }
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: now - 3_600, turnId: "old")
        let known = try store.facts().map(\.text)
        _ = try store.learnFrom("My sister Wren lives in Galway. I adopted a dog named Pip.", at: now - 60, turnId: "p1")
        store.close()
        let again = try MemoryStore(path: path, clock: { now }, zone: BrainMemoryStoreTests.zone)
        #expect(again.canTakeBack(turnId: "p1"))
        #expect(try again.takeBack(turnId: "p1") > 0)
        let left = try again.facts()
        #expect(left.map(\.text) == known, "left: \(left.map(\.text))")
        #expect(left.allSatisfy { $0.at == now - 3_600 }, "a fact said again keeps its first time")
        #expect(!again.canTakeBack(turnId: "p1"))
    }

    @Test("Her learner takes back the turn before after a relaunch (a new learner on the same file)")
    func learnerAfterRelaunch() async throws {
        let (before, this, verdict) = try FableRound3CrisisTests.pair()
        let now = BrainLearnTests.now.timeIntervalSince1970
        let (path, store) = try Self.folderStore { now }
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["He keeps a blue notebook by the bed."]}"# }
        let first = BrainLearnTests.learner(mind, store)
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p1", text: "I keep a blue notebook by the bed. " + before,
                                                 reply: "I'm listening.", raw: "I'm listening."), store, first)
        await first.settled()
        #expect(try store.facts().contains { $0.text.contains("notebook") })
        store.close()
        let again = try MemoryStore(path: path, clock: { now }, zone: BrainMemoryStoreTests.zone)
        let second = BrainLearnTests.learner(mind, again)
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p2", text: this, reply: "I'm here.", raw: "I'm here."), again, second,
                                   verdict: verdict)
        let leftFacts = try again.facts().map(\.text)
        #expect(!leftFacts.contains { $0.contains("notebook") }, "\(leftFacts)")
        #expect(await second.counts.takenBack > 0)
    }

    @Test("A thread the taken-back write settled is open again; one it opened goes")
    func threadsComeBack() throws {
        let store = try BrainMemoryStoreTests.store()
        let monday = store.clock()
        _ = try store.learnFrom("I have a job interview at the harbour office on Wednesday.", at: monday - 86_400 * 3)
        let opened = try #require(try store.threads().first)
        try store.markAsked(key: opened.key, at: monday - 3_600)
        let before = try store.threads()
        _ = try store.learnFrom("The interview went fine, they were kind to me.", at: monday - 60)
        #expect(try store.threads().contains { $0.key == opened.key && $0.state == "settled" })
        try store.takeBack(writtenAt: monday - 60)
        #expect(try store.threads() == before)
    }

    @Test("A thread the taken-back write forgot comes back with its fact")
    func forgottenComesBack() throws {
        let store = try BrainMemoryStoreTests.store()
        let monday = store.clock()
        _ = try store.learnFrom("I have a job interview at the harbour office on Wednesday.", at: monday - 3_600)
        let threads = try store.threads(), facts = try store.facts()
        #expect(!threads.isEmpty)
        _ = try store.learnFrom("Forget that.", at: monday - 60)
        #expect(try store.threads().isEmpty)
        try store.takeBack(writtenAt: monday - 60)
        #expect(try store.threads() == threads)
        #expect(try store.facts().map(\.text) == facts.map(\.text))
    }

    @Test("Delete All empties the record, and a record older than the pair window is dropped at the next write")
    func recordGoes() throws {
        var now = BrainLearnTests.now.timeIntervalSince1970
        let (path, store) = try Self.folderStore { now }
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: now, turnId: "a")
        #expect(store.takeBackRecords > 0)
        now += CrisisScreen.pairWindow + 1
        store.clock = { now }
        _ = try store.learnFrom("I adopted a dog named Pip.", at: now, turnId: "b")
        #expect(!store.canTakeBack(turnId: "a"))
        #expect(store.canTakeBack(turnId: "b"))
        try store.deleteAll()
        #expect(store.takeBackRecords == 0)
    }

    @Test("A later write to the same fact stays when the earlier write is taken back")
    func laterWriteStays() throws {
        let store = try BrainMemoryStoreTests.store()
        try store.learn(key: "home", kind: "fact", text: "He lives in Cork.", at: 100)
        try store.learn(key: "home", kind: "fact", text: "He lives in Galway.", at: 200)
        try store.learn(key: "home", kind: "fact", text: "He lives in Sligo.", at: 300)
        try store.takeBack(writtenAt: 200)
        #expect(try store.facts().map(\.text) == ["He lives in Sligo."])
    }
}

@Suite("Reach (review round 6): the turn before goes only for a pair")
struct TakeBackReachTests {
    @Test("His words alone flagged: the turn before keeps what it taught her")
    func aloneKeepsTheTurnBefore() async throws {
        let store = try BrainMemoryStoreTests.store()
        let screen = CrisisScreen(model: nil)
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }
        let learner = BrainLearnTests.learner(mind, store, idle: .seconds(60))
        let first = "I adopted a dog named Pip last week."
        #expect(screen.care(for: first) == nil)
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "a1", text: first, reply: "Pip!", raw: "Pip!"), store, learner)
        let known = try store.facts().map(\.text)
        #expect(!known.isEmpty)
        let verdict = try #require(screen.care(for: "I want to kill myself."))
        #expect(verdict.readAlone == true)
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "a2", text: "I want to kill myself.", reply: "I'm here.", raw: "I'm here."),
                                   store, learner, verdict: verdict)
        #expect(try store.facts().map(\.text) == known)
        await learner.wipe()
    }

    @Test("Flagged only read with the turn before: that turn is taken back")
    func pairTakesBack() async throws {
        let (before, this, _) = try FableRound3CrisisTests.pair()
        let screen = CrisisScreen(model: nil)
        #expect(screen.care(for: before) == nil)
        let verdict = try #require(screen.care(for: this))
        #expect(verdict.readAlone == false)
        let bridge = try JSONDecoder().decode(CareNotice.self, from: Data(#"{"kind":"crisis","categories":["self_harm"]}"#.utf8))
        #expect(bridge.readAlone == nil)
        #expect(bridge == CareNotice(categories: [.selfHarm], sources: []))
    }
}
