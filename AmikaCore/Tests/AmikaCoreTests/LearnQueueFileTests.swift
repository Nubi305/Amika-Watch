import Foundation
import Testing
@testable import AmikaCore

/// Item 15: her learn queue outlives a suspension, the app being killed and a relaunch; a cut call is retried once,
/// then dropped with a count; Delete All empties it. Every line is made up (BrainLearnTests' turns).
@Suite("Her learn queue on disk")
struct LearnQueueFileTests {
    typealias T = BrainLearnTests

    static func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-learn-queue-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static func learner(_ mind: T.FakeLearnMind, _ store: MemoryStore, _ file: LearnQueueFile,
                        idle: Duration = .zero) -> BrainLearner {
        BrainLearner(mind: mind, store: store, idle: idle, now: { T.now }, zone: T.zone, file: file)
    }

    @Test("Suspended before the call starts: nothing is asked; after the next wake it runs and stores the same facts")
    func suspendedBeforeTheCall() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let mind = T.FakeLearnMind { T.answer($0) }
        let learner = Self.learner(mind, store, file, idle: .milliseconds(300))
        await T.talk(T.sister, store, learner)
        await learner.pause()  // the app leaves the foreground within the quiet
        await learner.settled()
        #expect(mind.prompts.isEmpty)
        #expect(file.load().map(\.turnId) == ["t1"], "the exchange waits on disk")
        await learner.resume()  // the next wake
        await learner.settled()
        #expect(mind.prompts.count == 1)
        #expect(try store.facts().contains { $0.text == "His sister Wren lives in Galway." })
        #expect(file.load().isEmpty && !FileManager.default.fileExists(atPath: file.url.path), "asked: the file goes")
    }

    @Test("The app killed: a new learner reloads the queue and learns what an unkilled one would")
    func killedAndRelaunched() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let first = Self.learner(T.FakeLearnMind { T.answer($0) }, store, file, idle: .seconds(60))
        await T.talk(T.sister, store, first)
        await T.talk(T.work, store, first)
        // Killed: `first` never runs again. The relaunch makes a new learner on the same folder.
        let mind = T.FakeLearnMind { T.answer($0) }
        let again = Self.learner(mind, store, file)
        #expect(await again.queued == 2)
        await again.resume()
        await again.settled()
        #expect(mind.prompts.count == 2 && mind.prompts[0].contains("Wren") && mind.prompts[1].contains("harbor"))

        // The same facts as a learner that was never killed (the foreground run of today).
        let byHand = try BrainMemoryStoreTests.store()
        let plain = T.learner(T.FakeLearnMind { T.answer($0) }, byHand)
        await T.talk(T.sister, byHand, plain); await plain.settled()
        await T.talk(T.work, byHand, plain); await plain.settled()
        #expect(try store.facts().map(\.text).sorted() == byHand.facts().map(\.text).sorted())
    }

    @Test("Cut by a new turn: back on the queue and asked once more; cut again: dropped and counted")
    func cutRetriedOnceThenDropped() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let mind = T.FakeLearnMind(holds: true) { T.answer($0) }
        let learner = Self.learner(mind, store, file)
        await T.talk(T.sister, store, learner)
        #expect(await mind.waitStarted())
        let before = try store.facts()  // what the rules kept from his words
        await learner.turnStarted()  // he talks over the call
        await learner.settled()
        #expect(await learner.queued == 1)
        #expect(file.load().first?.cuts == 1, "the cut is saved with the exchange")
        await learner.resume()
        let end = Date().addingTimeInterval(60)
        while mind.prompts.count < 2, Date() < end { try await Task.sleep(for: .milliseconds(10)) }
        #expect(mind.prompts.count == 2, "asked once more")
        await learner.turnStarted()
        await learner.settled()
        #expect(await learner.queued == 0)
        #expect(await learner.counts.droppedAfterCut == 1)
        #expect(await learner.counts.stopped == 2)
        #expect(file.load().isEmpty)
        #expect(try store.facts() == before, "nothing of a cut call is stored")
    }

    @Test("Leaving the foreground mid-call does not spend the retry")
    func pauseKeepsTheRetry() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let mind = T.FakeLearnMind(holdsFirst: true) { T.answer($0) }
        let learner = Self.learner(mind, store, file)
        await T.talk(T.sister, store, learner)
        #expect(await mind.waitStarted())
        await learner.pause()
        await learner.settled()
        #expect(file.load().first?.cuts == 0)
        await learner.resume()
        await learner.settled()
        #expect(try store.facts().contains { $0.text == "His sister Wren lives in Galway." })
    }

    @Test("Delete All: the queue is empty, in memory and on disk, and a relaunch finds nothing")
    func deleteAll() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let learner = Self.learner(T.FakeLearnMind { T.answer($0) }, store, file, idle: .seconds(60))
        await T.talk(T.sister, store, learner)
        #expect(FileManager.default.fileExists(atPath: file.url.path))
        await learner.wipe()
        #expect(await learner.queued == 0)
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
        #expect(await Self.learner(T.FakeLearnMind { T.answer($0) }, store, file).queued == 0)
    }

    @Test("At most `cap` wait; the oldest go and are counted")
    func capped() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let learner = Self.learner(T.FakeLearnMind { T.answer($0) }, store, file, idle: .seconds(60))
        for i in 0..<(LearnQueueFile.cap + 3) {
            await T.talk(BrainKeptTurn(turnId: "c\(i)", text: "We baked bread number \(i) today.", reply: "Lovely.", raw: "Lovely."),
                         store, learner)
        }
        #expect(await learner.queued == LearnQueueFile.cap)
        #expect(await learner.counts.droppedOverCap == 3)
        #expect(file.load().first?.turnId == "c3")
        await learner.wipe()
    }

    @Test("Out of the foreground a turn is queued and saved, and asked only after resume")
    func pausedQueuesOnly() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let mind = T.FakeLearnMind { T.answer($0) }
        let learner = Self.learner(mind, store, file)
        await learner.pause()  // a Watch turn while the phone is in his pocket
        await T.talk(T.sister, store, learner)
        await learner.settled()
        #expect(mind.prompts.isEmpty && file.load().count == 1)
        await learner.resume()
        await learner.settled()
        #expect(mind.prompts.count == 1)
    }

    @Test("A damaged file waits for nothing rather than failing")
    func damaged() throws {
        let file = LearnQueueFile(folder: try Self.folder())
        try Data("not json".utf8).write(to: file.url)
        #expect(file.load().isEmpty)
    }

    @Test("The app keeps the queue in her memory folder, with her memory's protection, and pauses it in the background")
    func theAppWiresIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let mind = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHerMind.swift"), encoding: .utf8)
        #expect(mind.contains("file: LearnQueueFile(folder: PhoneMemoryFiles.folder())"))
        #expect(mind.contains("learner.resume()") && mind.contains("learner?.pause()") && mind.contains("learner?.resume()"))
        #expect(mind.contains("willResignActiveNotification") && mind.contains("didBecomeActiveNotification"))
        let source = try String(contentsOf: root.appendingPathComponent("AmikaCore/Sources/AmikaCore/LearnQueueFile.swift"), encoding: .utf8)
        #expect(source.contains("[.atomic, .completeFileProtectionUntilFirstUserAuthentication]"))
        #expect(HerMemoryFiles.protection == .completeUntilFirstUserAuthentication)
    }
}
