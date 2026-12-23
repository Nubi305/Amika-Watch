import Foundation
import Testing
@testable import AmikaCore

/// Delete All while her learn call runs (the lead's round 4 ask to phone-hands): PhoneModel.wipeThisPhone does
/// PhoneMindFiles.deleteAll (the governor's forget) and then PhoneHerMind.wipe, which drops the learner, starts its
/// `wipe()` in a Task it does not wait for, closes her store and removes her memory folder (the store and the learn
/// queue file). These tests play that order on Linux with made-up words and check that nothing of the learn call is
/// left: no learned row, no queued exchange on disk, and her next Talk starts from an empty memory and queue.
/// Not measured: the same on an iPhone with llama.cpp (the engine here is a fake).
@Suite("Delete All while her learn call runs", .serialized)
struct DeleteAllDuringLearnTests {
    /// Folders made on disk, no protection classes (Linux has none).
    struct PlainFolders: ProtectedFolders {
        func make(_ folder: URL, protection: DataProtection) throws {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        func reprotect(_ folder: URL, protection: DataProtection) throws {}
        func opening(_ file: URL) throws {}
    }

    /// A learn mind that holds every call until `release`, then answers as BrainLearnTests.answer does. It does not
    /// stop on a cut: the worst case, a reply that comes back after Delete All began.
    final class LateMind: BrainLearnMind, @unchecked Sendable {
        let release = LearnTestFlag()
        private let lock = NSLock()
        private var _prompts: [String] = []
        var prompts: [String] { lock.lock(); defer { lock.unlock() }; return _prompts }
        func learn(prompt: String, maxTokens: Int, keepGoing: @escaping @Sendable () -> Bool) throws -> BrainLearnReply {
            lock.lock(); _prompts.append(prompt); lock.unlock()
            let end = Date().addingTimeInterval(600)
            while !release.isSet, Date() < end { usleep(1000) }
            return BrainLearnReply(text: BrainLearnTests.answer(prompt), promptTokens: 300)
        }
        func waitStarted() async -> Bool {
            let end = Date().addingTimeInterval(600)
            while prompts.isEmpty, Date() < end { try? await Task.sleep(for: .milliseconds(5)) }
            return !prompts.isEmpty
        }
    }

    static func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("amika-deleteall-learn-\(UUID().uuidString)")
    }

    static func open(_ folder: URL) throws -> MemoryStore {
        try HerMemoryFiles.open(folder: folder, files: PlainFolders(), clock: { BrainMemoryStoreTests.monday + 9 * 3600 },
                                zone: BrainLearnTests.zone)
    }

    static func learner(_ mind: BrainLearnMind, _ store: MemoryStore, _ folder: URL) -> BrainLearner {
        BrainLearner(mind: mind, store: store, idle: .zero, now: { BrainLearnTests.now }, zone: BrainLearnTests.zone,
                     file: LearnQueueFile(folder: folder))
    }

    /// PhoneHerMind.wipe, in its order (round 38-C): the learner's wipe ends, then the store closes and the folder goes,
    /// so nothing of the old learner writes after the files are gone.
    static func herMindWipe(_ learner: BrainLearner, _ store: MemoryStore, _ folder: URL) -> Task<Void, Never> {
        Task {
            await learner.wipe()
            store.close()
            try? FileManager.default.removeItem(at: folder)
        }
    }

    /// Her next Talk after Delete All, as PhoneHerMind.prepareIfReady makes it: a new store and learner in the same
    /// folder. Nothing of before is there, and only the new exchange is learned.
    static func nextTalkStartsClean(_ folder: URL) async throws {
        let store = try open(folder)
        #expect(try store.facts().isEmpty, "no row of before Delete All")
        #expect(try store.recentTurns(8).isEmpty)
        let mind = BrainLearnTests.FakeLearnMind { BrainLearnTests.answer($0) }
        let learner = learner(mind, store, folder)
        #expect(await learner.queued == 0, "no exchange of before waits in the new queue")
        await learner.resume()
        await BrainLearnTests.talk(BrainLearnTests.work, store, learner)
        await learner.settled()
        #expect(mind.prompts.count == 1 && mind.prompts.allSatisfy { !$0.contains("Wren") })
        let facts = try store.facts().map(\.text).joined(separator: " | ")
        #expect(facts.contains("harbor"))
        #expect(!facts.contains("Galway") && !facts.contains("Wren"), "nothing of the wiped Talk")
        store.close()
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("On her mind's governor: Delete All mid-call stores no row, leaves no queue file, and her next Talk starts clean")
    func onTheGovernor() async throws {
        let folder = Self.folder()
        let store = try Self.open(folder)
        let engine = MindGovernorLearnMindTests.JSONEngine()
        engine.holding = true
        let governor = MindGovernor(engine: engine)
        let learner = Self.learner(MindGovernorLearnMind(governor), store, folder)
        await learner.resume()
        await BrainLearnTests.talk(BrainLearnTests.sister, store, learner)
        await BrainLearnTests.talk(BrainLearnTests.work, store, learner)
        let queueFile = LearnQueueFile(folder: folder)
        #expect(FileManager.default.fileExists(atPath: queueFile.url.path), "two exchanges wait on disk")
        let end = Date().addingTimeInterval(600)
        while !engine.held.isSet, Date() < end { try await Task.sleep(for: .milliseconds(5)) }
        try #require(engine.held.isSet, "the learn call never reached the engine")

        // wipeThisPhone: PhoneMindFiles.deleteAll (the governor forgets, cutting the reply in the engine), then
        // PhoneHerMind.wipe.
        governor.forget()
        #expect(engine.cancels >= 1, "the learn call in the engine is cut")
        let wiping = Self.herMindWipe(learner, store, folder)
        engine.release.set()
        await wiping.value
        await learner.settled()

        #expect(await learner.counts.factsStored == 0)
        #expect(await learner.queued == 0)
        #expect(!FileManager.default.fileExists(atPath: queueFile.url.path), "no exchange of his left on disk")
        #expect(!FileManager.default.fileExists(atPath: folder.path), "her memory folder is gone")
        try await Self.nextTalkStartsClean(folder)
    }

    @Test("A reply that comes back after the store closed, before the learner's wipe ran: still no row and no queue file")
    func lateReply() async throws {
        let folder = Self.folder()
        let store = try Self.open(folder)
        let mind = LateMind()
        let learner = Self.learner(mind, store, folder)
        await learner.resume()
        await BrainLearnTests.talk(BrainLearnTests.sister, store, learner)
        await BrainLearnTests.talk(BrainLearnTests.work, store, learner)
        try #require(await mind.waitStarted(), "the learn call started")

        // The worst order: the store closed and the folder removed, the reply back, and only then the learner's wipe.
        store.close()
        try? FileManager.default.removeItem(at: folder)
        mind.release.set()
        await learner.settled()  // both exchanges were asked against the closed store; the queue's save had no folder
        #expect(await learner.counts.factsStored == 0, "a closed store takes no row")
        #expect(!FileManager.default.fileExists(atPath: folder.path), "the queue's save did not make the folder again")
        await learner.wipe()
        #expect(await learner.queued == 0)
        try await Self.nextTalkStartsClean(folder)
    }

    /// PhoneModel.answerOnIPhone's ending (review fable-core round 5): `fenceFirst` is the order now (the WipeFence check,
    /// then herMind.replied); false is the order before. Returns whether the learner was given the turn.
    static func appEnding(_ kept: BrainKeptTurn, fence: WipeFence, learner: BrainLearner, fenceFirst: Bool) async -> Bool {
        if fenceFirst {
            guard fence.current(kept.turnId) else { return false }
            await learner.turnEnded(kept, verdict: nil)
            return true
        }
        await learner.turnEnded(kept, verdict: nil)  // before: the learner first, then the fence (for Chat's line only)
        return true
    }

    @Test("A turn Delete All came during, ended after the next turn made her mind again, is never given to the new learner",
          arguments: [true, false])
    func outlivingTurnAndTheNewLearner(fenceFirst: Bool) async throws {
        let folder = Self.folder()
        var fence = WipeFence()
        let old = try Self.open(folder)
        let oldLearner = Self.learner(BrainLearnTests.FakeLearnMind { BrainLearnTests.answer($0) }, old, folder)
        fence.start(BrainLearnTests.sister.turnId)                       // his Talk begins (brain.started)
        _ = MemoryStoreBrainMemory(store: old).keep(BrainLearnTests.sister)  // her session keeps it as it runs
        fence.wipe()                                                     // Delete All: PhoneBrain.wipe
        await Self.herMindWipe(oldLearner, old, folder).value             // PhoneHerMind.wipe
        // His next turn: prepareIfReady makes her mind again, with a new store and learner in the same folder.
        let new = try Self.open(folder)
        let mind = BrainLearnTests.FakeLearnMind { BrainLearnTests.answer($0) }
        let learner = Self.learner(mind, new, folder)
        await learner.resume()
        // The turn from before Delete All ends now.
        let given = await Self.appEnding(BrainLearnTests.sister, fence: fence, learner: learner, fenceFirst: fenceFirst)
        await learner.settled()
        #expect(given == !fenceFirst, fenceFirst ? "the fence comes first: the learner never sees it" : "the order before")
        #expect(await learner.queued == 0 && mind.prompts.isEmpty)
        #expect(await learner.counts.skippedNotKept == (fenceFirst ? 0 : 1),
                "before the fix only the learner's own check (the new store has no such turn) kept it out")
        #expect(!FileManager.default.fileExists(atPath: LearnQueueFile(folder: folder).url.path))
        #expect(try new.facts().isEmpty && new.recentTurns(8).isEmpty)
        new.close()
        try? FileManager.default.removeItem(at: folder)
    }

    /// Her model: the first call holds until `release`; every call is counted with the words it was given.
    final class CountingModel: BrainModel, @unchecked Sendable {
        let started = LearnTestFlag(), release = LearnTestFlag()
        private let lock = NSLock()
        private var _asked: [String] = []
        var asked: [String] { lock.withLock { _asked } }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            let first = lock.withLock { _asked.append(messages.last?.content ?? ""); return _asked.count == 1 }
            return AsyncThrowingStream { go in
                Thread { [started, release] in
                    go.yield(#"[casual_smile]"I think so. "#)
                    if first {
                        started.set()
                        while !release.isSet { usleep(2000) }
                    }
                    go.yield(#"[casual_smile]"Tell me more."#)
                    go.finish()
                }.start()
            }
        }
    }

    /// Two turns, the second waiting behind the first; `between` runs while it waits. Returns how the second ended
    /// and what her model was asked.
    static func waitingTurn(_ between: (MemoryStore) -> Void) async throws -> (Error?, [String]) {
        let store = try BrainMemoryStoreTests.store()
        let model = CountingModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let context = BrainTalkContext(time: "18:00")
        let one = turn.snapshots("How was the market today?", verdict: nil, context: context, turnId: "a")
        let first = Task { for try await _ in one {} }
        while !model.started.isSet { try await Task.sleep(for: .milliseconds(5)) }
        let two = turn.snapshots("Do you remember my cousin Velmorra?", verdict: nil, context: context, turnId: "b")
        let second = Task { () -> Error? in
            do { for try await _ in two {}; return nil } catch { return error }
        }
        try await Task.sleep(for: .milliseconds(50))
        between(store)
        model.release.set()
        _ = try? await first.value
        let ended = await second.value
        await turn.settled()
        store.close()
        MemoryRules.forgetCachedText()
        return (ended, model.asked)
    }

    @Test("A turn that waited through Delete All is dropped before her model: its message was said before Delete All")
    func waitingTurnDropped() async throws {
        let (ended, asked) = try await Self.waitingTurn { store in
            store.close()  // Delete All
            MemoryRules.forgetCachedText()
        }
        #expect((ended as? BrainTurnFailed)?.reason == BrainTurnFailed.deleted)
        #expect(asked.count == 1 && !asked.joined().contains("Velmorra"), "her model never got the waiting message")
    }

    @Test("A memory warning alone (her store open) drops no turn: the waiting turn runs whole")
    func memoryWarningDropsNothing() async throws {
        let (ended, asked) = try await Self.waitingTurn { _ in MemoryRules.forgetCachedText() }
        #expect(ended == nil)
        #expect(asked.count == 2 && asked[1].contains("Velmorra"))
    }

    @Test("A Watch turn her mind dropped at Delete All is released at once (talk_timeout), as an idle turn is, not after 30 s")
    func droppedWatchTurnReleased() {
        var wake = PocketWake()
        #expect(wake.activity(turn: "w1", at: 0) == [.begin(turn: "w1")])
        #expect(wake.dropped(turn: "w1", at: 2) == [.tellWatch(turn: "w1"), .end(reason: .idle)], "told and released now")
        #expect(wake.tick(at: PocketWake.idleLimit + 1, remaining: 100).isEmpty, "nothing waits for the idle limit")
        #expect(wake.dropped(turn: "w1", at: 3).isEmpty, "once")

        // The idle path gives the Watch the same: talk_timeout, then the task ends (idle).
        var idle = PocketWake()
        _ = idle.activity(turn: "w2", at: 0)
        #expect(idle.tick(at: PocketWake.idleLimit, remaining: 100) == [.tellWatch(turn: "w2"), .end(reason: .idle)])

        // Another turn still open keeps the task: only the dropped one is told.
        var two = PocketWake()
        _ = two.activity(turn: "a", at: 0)
        _ = two.activity(turn: "b", at: 1)
        #expect(two.dropped(turn: "a", at: 2) == [.tellWatch(turn: "a")])
        #expect(two.isHolding)
        // A turn whose last chunk already went out is not told again.
        _ = two.finished(turn: "b", at: 3)
        #expect(two.dropped(turn: "b", at: 4).isEmpty)
    }

    @Test("The app releases a dropped Watch turn: no word sent, Delete All's fence, PhonePocket.dropped")
    func appReleasesDroppedWatchTurn() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("if !brain.current(id) || gone(id), fromWatch, !relay.hasSentAnything { PhonePocket.shared.dropped(id) }\n        guard brain.current(id), !gone(id) else { return true }"))
        let pocket = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhonePocket.swift"), encoding: .utf8)
        #expect(pocket.contains("func dropped(_ id: String) { apply(wake.dropped(turn: id, at: now)) }"))
    }

    /// Review fable-core round 8: MemoryRules.turnEpoch is a TaskLocal, so a stem of his words made off the turn's task
    /// (a detached task, a Thread, a dispatch queue) would be kept. These are the places in AmikaCore that leave the
    /// task, each read for that: none stems his words. A new one fails here until it is read and listed.
    @Test("No stem of his words is made off her turn's task: every place that leaves the task is known")
    func noStemOffTheTurnsTask() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources/AmikaCore")
        let leaves = try NSRegularExpression(pattern: #"Task\.detached|\bThread \{|\bThread\(|DispatchQueue\.[a-z]+\.async|DispatchQueue\(label|detachNewThread"#)
        var found: Set<String> = []
        for name in try FileManager.default.contentsOfDirectory(atPath: sources.path) where name.hasSuffix(".swift") {
            let text = try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
                .split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
            if leaves.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil { found.insert(name) }
        }
        let known: [String: String] = [
            "BrainLearn.swift": "the learn call and its cut on their own threads; the reply is parsed and stored on the actor",
            "BrainMindModel.swift": "her model's tokens on a thread; the gates read them on the turn's task",
            "MemoryStoreNear.swift": "the memory screen's Forget and Fix plans (MemoryPlanLoad), run in the epoch they started in",
            "OnceLookup.swift": "a slow value made once (the Watch's system voice)",
            "PocketMindAdapter.swift": "governor calls for the pocket (thermal, load)",
            "PocketTurn.swift": "the crisis screen's model loaded off the main thread",
            "TurnVerdicts.swift": "the crisis screen run off main, before her turn is asked (no turn epoch then)",
            "CrashShieldBreadcrumbs.swift": "crash-shield's breadcrumb file written on its own queue; a crumb has no text field",
            "HerMessages.swift": "the crisis screen (CrisisScreen.fullRead) on a contact's text, outside any turn of hers; no stem",
            "SoulTurnOrder.swift": "the crisis screen over the soul screen texts, off main, before her turn is asked; no stem",
            "LookOnPhone.swift": "the crisis screen over her description of a picture and their words, off the caller's actor, before her turn; no stem",
            "TurnsAtWork.swift": "calendar and contacts reads on a queue of their own (OffMain); it runs closures it is given and stems nothing",
            "LatestWins.swift": "a serial worker for the app's pet snapshot and Chat file writes; it runs closures it is given and makes no text",
        ]
        #expect(found == Set(known.keys), "a new place leaves the turn's task: read it for stems of his words, then list it")
        // The stems are made in these files only; none is in the list above.
        let stemming = ["BrainCare.swift", "MemoryRules.swift", "MemoryStore.swift"]
        #expect(Set(stemming).isDisjoint(with: found))
    }

    @Test("The app's Delete All keeps this order: the governor forgets, then her mind's wipe drops the learner first")
    func appOrder() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let mindFiles = try #require(model.range(of: "PhoneMindFiles.deleteAll()"))
        let herMind = try #require(model.range(of: "await PhoneHerMind.shared.wipe()"))
        #expect(mindFiles.lowerBound < herMind.lowerBound)
        let her = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHerMind.swift"), encoding: .utf8)
        let wipe = try #require(her.range(of: "func wipe() async {"))
        let body = String(her[wipe.lowerBound...].prefix(600))
        let order = ["self.learner = nil", "await learner?.wipe()", "store?.close()", "PhoneMemoryFiles.deleteAll()"]
        let at = order.compactMap { body.range(of: $0)?.lowerBound }
        #expect(at.count == order.count && at == at.sorted(), "learner dropped and wiped, store closed, folder removed")
    }
}
