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

    // Was "comes back with its fact"; fable-review-core round 9: what he asked her to forget stays forgotten.
    @Test("A thread the taken-back write forgot stays forgotten, its fact too")
    func forgottenComesBack() throws {
        let store = try BrainMemoryStoreTests.store()
        let monday = store.clock()
        let line = "I have a job interview at the harbour office on Wednesday."
        try store.addTurn(turnId: "a", userText: line, replyText: "Mm.", replyRaw: "Mm.", at: monday - 3_600)
        _ = try store.learnFrom(line, at: monday - 3_600, turnId: "a")
        let threads = try store.threads(), facts = try store.facts()
        #expect(!threads.isEmpty)
        #expect(try store.forgetThread(at: monday - 60))
        #expect(try store.threads().isEmpty)
        try store.takeBack(writtenAt: monday - 60)
        try store.takeBack(writtenAt: monday - 3_600)
        #expect(try store.threads().isEmpty)
        #expect(try store.facts().allSatisfy { fact in !facts.contains { $0.key == fact.key && threads.contains { $0.key == fact.key } } })
    }

    @Test("Delete All empties the record, and a record older than the hour before a flag is dropped at the next write")
    func recordGoes() throws {
        var now = BrainLearnTests.now.timeIntervalSince1970
        let (path, store) = try Self.folderStore { now }
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: now, turnId: "a")
        #expect(store.takeBackRecords > 0)
        now += MemoryStore.takeBackKept + 1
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

@Suite("The lead's questions on round 10")
struct Round10QuestionsTests {
    /// (b) A Stop after her learn call ran: what that call wrote is taken back from the record, not by time. A fact
    /// she knew before (an earlier turn's) that the call wrote again keeps its earlier time, also across a relaunch.
    @Test("heardCut after the learn call: only that call's writes go back, from the record, after a relaunch too")
    func heardCutUsesTheRecord() async throws {
        let now = BrainLearnTests.now.timeIntervalSince1970
        let (path, store) = try TakeBackRecordTests.folderStore { now }
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        _ = try store.learnInferred([.string("He likes ripe figs.")], at: now - 86_400, turnId: "old")
        let mind = BrainLearnTests.FakeLearnMind { prompt in
            prompt.contains("figs") ? #"{"facts": ["He likes ripe figs.", "He bought figs at the market."]}"# : #"{"facts": []}"#
        }
        let first = BrainLearnTests.learner(mind, store, idle: .milliseconds(20))
        let whole = BrainKeptTurn(turnId: "w1", text: "How was the market?", reply: "The market was busy today. I found ripe figs.",
                                  raw: "")
        await BrainLearnTests.talk(whole, store, first)
        try await Task.sleep(for: .milliseconds(200))
        await first.settled()
        #expect(try store.facts().contains { $0.text.contains("bought figs") })
        store.close()
        let again = try MemoryStore(path: path, clock: { now }, zone: BrainMemoryStoreTests.zone)
        let second = BrainLearnTests.learner(BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, again, idle: .seconds(60))
        var cut = whole
        cut.reply = "The market was busy today."
        await second.heardCut("w1", kept: cut)
        let facts = try again.facts()
        #expect(!facts.contains { $0.text.contains("bought figs") }, "\(facts.map(\.text))")
        #expect(facts.first { $0.text == "They like ripe figs." }?.at == now - 86_400, "a fact she knew stays, at its time")
        #expect(await second.counts.takenBack >= 1)
        #expect(await second.queuedExchanges().map(\.turnId) == ["w1"], "asked again with what he heard")
        await second.wipe()
    }

    /// (a) The app keeps a turn with learnsAtKeep false and learns from it once the verdict is final (turnEnded). If
    /// the app is killed between the two, the turn is owed (marked in the keep's transaction), and the next launch
    /// learns what his words state and queues the exchange for her learn call (fable-review-core round 8).
    @Test("Killed between the keep and turnEnded: the next launch learns the turn and queues it")
    func killedBetweenKeepAndVerdict() async throws {
        let now = BrainLearnTests.now.timeIntervalSince1970
        let (path, store) = try TakeBackRecordTests.folderStore { now }
        let folder = path.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: folder) }
        let turn = BrainKeptTurn(turnId: "k1", text: "I adopted a dog named Pip last week.", reply: "Pip!", raw: "Pip!")
        _ = MemoryStoreBrainMemory(store: store, learnsAtKeep: false).keep(turn)
        #expect(try store.facts().isEmpty)
        #expect(try store.owedTurns().map(\.turnId) == ["k1"])
        store.close()  // the app is killed here: turnEnded never runs
        let again = try MemoryStore(path: path, clock: { now }, zone: BrainMemoryStoreTests.zone)
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }
        let learner = BrainLearner(mind: mind, store: again, idle: .seconds(60), now: { BrainLearnTests.now },
                                   zone: BrainLearnTests.zone, file: LearnQueueFile(folder: folder), learnsHisWords: true)
        await learner.resume()
        #expect(try again.facts().contains { $0.text.contains("Pip") })
        #expect(try again.owedTurns().isEmpty)
        #expect(await learner.queuedExchanges().map(\.turnId) == ["k1"])
        // A second resume (back from the background) learns nothing twice.
        await learner.pause()
        await learner.resume()
        #expect(await learner.queuedExchanges().map(\.turnId) == ["k1"])
        await learner.wipe()
    }

    @Test("A flagged verdict clears the owed mark and learns nothing; Delete All takes the marks with the file")
    func flaggedClearsOwed() async throws {
        let (_, this, verdict) = try FableRound3CrisisTests.pair()
        let store = try BrainMemoryStoreTests.store()
        let learner = BrainLearnTests.learner(BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store, idle: .seconds(60))
        let turn = BrainKeptTurn(turnId: "f1", text: "My sister Wren lives in Galway. " + this, reply: "I'm here.", raw: "I'm here.")
        _ = MemoryStoreBrainMemory(store: store, learnsAtKeep: false).keep(turn)
        #expect(try store.owedTurns().count == 1)
        await learner.turnEnded(turn, verdict: verdict)
        #expect(try store.owedTurns().isEmpty)
        #expect(try store.facts().isEmpty)
        _ = MemoryStoreBrainMemory(store: store, learnsAtKeep: false).keep(BrainKeptTurn(turnId: "f2", text: "I adopted a dog named Pip.",
                                                                                         reply: "Pip!", raw: "Pip!"))
        try store.deleteAll()
        #expect(try store.owedTurns().isEmpty)
        await learner.wipe()
    }
}

@Suite("Reach (round 10, the lead): the turn before goes on every crisis verdict")
struct TakeBackReachTests {
    // Round 10 (lead's decision, fable-review-core): the turn before is taken back on every crisis verdict within the
    // pair window, whether his words were flagged alone, only with it, or by the Bridge's card.
    static let bridgeCard = #"{"kind":"crisis","categories":["self_harm"]}"#

    static func verdicts() throws -> [(String, CareNotice)] {
        let screen = CrisisScreen(model: nil)
        let alone = try #require(screen.care(for: "I want to kill myself."))
        let bridge = try JSONDecoder().decode(CareNotice.self, from: Data(bridgeCard.utf8))
        return [("phone", alone), ("bridge", bridge)]
    }

    @Test("Flagged alone or by the Bridge: the turn before is taken back, and a fact known before the pair keeps its time and text")
    func theTurnBeforeIsTakenBack() async throws {
        for (which, verdict) in try Self.verdicts() {
            let store = try BrainMemoryStoreTests.store()
            let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }
            let learner = BrainLearnTests.learner(mind, store, idle: .seconds(60))
            _ = try store.learnFrom("My sister Wren lives in Galway.", at: store.clock() - 3 * 3_600, turnId: "old")
            let known = try store.facts()
            #expect(!known.isEmpty)
            let first = "My sister Wren lives in Cork now. I adopted a dog named Pip last week."
            #expect(CrisisScreen(model: nil).care(for: first) == nil)
            await BrainLearnTests.talk(BrainKeptTurn(turnId: "a1", text: first, reply: "Pip!", raw: "Pip!"), store, learner)
            #expect(try store.facts() != known, "\(which): the turn before taught her something")
            await BrainLearnTests.talk(BrainKeptTurn(turnId: "a2", text: "I want to kill myself.", reply: "I'm here.", raw: "I'm here."),
                                       store, learner, verdict: verdict)
            let after = try store.facts()
            #expect(after.map(\.text) == known.map(\.text), "\(which): \(after.map(\.text))")
            #expect(after.map(\.at) == known.map(\.at), "\(which): the fact known before keeps its first time")
            await learner.wipe()
        }
    }

    @Test("A \"Forget that\" in the turn before stays forgotten when that turn is taken back")
    func forgetInTheTurnBefore() async throws {
        for (which, verdict) in try Self.verdicts() {
            let store = try BrainMemoryStoreTests.store()
            let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }
            let learner = BrainLearnTests.learner(mind, store, idle: .seconds(60))
            let line = "I have an interview at the cannery on Friday."
            try store.addTurn(turnId: "old", userText: line, replyText: "Mm.", replyRaw: "Mm.", at: store.clock() - 3 * 3_600)
            _ = try store.learnFrom(line, at: store.clock() - 3 * 3_600, turnId: "old")
            #expect(try store.facts().contains { $0.text.contains("cannery") })
            #expect(try store.forgetSpoken("Forget that.", turnId: "a0")?.state == .ask)
            #expect(try store.forgetSpoken("Yes.", turnId: "a1")?.state == .gone)
            await BrainLearnTests.talk(BrainKeptTurn(turnId: "a1", text: "Yes.", reply: "Forgotten.", raw: "Forgotten."),
                                       store, learner)
            #expect(try store.facts().allSatisfy { !$0.text.contains("cannery") })
            await BrainLearnTests.talk(BrainKeptTurn(turnId: "a2", text: "I want to kill myself.", reply: "I'm here.", raw: "I'm here."),
                                       store, learner, verdict: verdict)
            #expect(try store.facts().allSatisfy { !$0.text.contains("cannery") }, "\(which): back after the take-back")
            #expect(try store.threads().allSatisfy { !$0.text.contains("cannery") }, "\(which): the thread is back")
            await learner.wipe()
        }
    }

    @Test("The notice no longer carries how the screen came to it: the Bridge's card and the phone's are equal")
    func noReadAlone() throws {
        let bridge = try JSONDecoder().decode(CareNotice.self, from: Data(Self.bridgeCard.utf8))
        #expect(bridge == CareNotice(categories: [.selfHarm], sources: []))
        let core = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources/AmikaCore")
        for file in ["Crisis.swift", "CrisisScreen.swift", "BrainLearn.swift"] {
            let text = try String(contentsOf: core.appendingPathComponent(file), encoding: .utf8)
            #expect(!text.contains("readAlone"), "\(file) still reads readAlone")
        }
    }
}

@Suite("Watch counts past 32 bits (F-build-105)")
struct WatchHeardWordsInt64Tests {
    @Test("A play position past 2^31 samples is read as it is, not wrapped (Int is 32 bits on the Watch)")
    func pastThirtyTwoBits() {
        var heard = WatchHeardWords()
        heard.played(Data(count: 2), sentenceWords: 3)
        let far: Int64 = 1 << 33
        #expect(heard.heard(playedFrames: far) == 3)
        #expect(heard.atStop(playedFrames: far, replyOver: false, systemVoice: false, replyText: "") == 3)
        let source = try? String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("AmikaWatch/Services/AudioManager.swift"),
                                 encoding: .utf8)
        #expect(source?.contains("var playedFrames: Int64 {") == true)
    }
}
