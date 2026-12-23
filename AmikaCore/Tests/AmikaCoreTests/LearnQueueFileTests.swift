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
        #expect(try store.facts().contains { $0.text == "Their sister Wren lives in Galway." })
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
        #expect(await mind.waitStarted(2), "asked once more")  // on the call itself, not a deadline
        #expect(mind.prompts.count == 2)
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
        #expect(try store.facts().contains { $0.text == "Their sister Wren lives in Galway." })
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

    @Test("An import: what waited from the memory before it is dropped, on disk too, and nothing of it reaches the new one")
    func importDropsTheQueue() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let mind = T.FakeLearnMind { T.answer($0) }
        let learner = Self.learner(mind, store, file, idle: .seconds(60))
        await T.talk(T.sister, store, learner)
        #expect(file.load().map(\.turnId) == ["t1"])
        await learner.wipe()  // PhoneHerMind.letGo, before the import
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
        let again = Self.learner(mind, store, file)  // takeBack: her learner made again on the same folder
        await again.resume()
        await again.settled()
        #expect(await again.queued == 0 && mind.prompts.isEmpty)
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

    /// A mind whose reply ends as the governor says: `.stopped` (resign-active cut it) or `.length` (maxTokens).
    final class EndingMind: BrainLearnMind, @unchecked Sendable {
        private let lock = NSLock()
        private var _ends: [MindStop]
        private var _asked = 0
        init(_ ends: [MindStop]) { _ends = ends }
        var asked: Int { lock.withLock { _asked } }
        func learn(prompt: String, maxTokens: Int, keepGoing: @escaping @Sendable () -> Bool) throws -> BrainLearnReply {
            let end: MindStop = lock.withLock { _asked += 1; return _ends.isEmpty ? .end : _ends.removeFirst() }
            switch end {
            case .stopped: return BrainLearnReply(text: #"{"facts": ["His sis"#, stop: .stopped)
            case .length: return BrainLearnReply(text: #"{"facts": ["His sister Wren lives in Galway and"#, stop: .length)
            case .end: return BrainLearnReply(text: T.answer(prompt), stop: .end)
            }
        }
    }

    @Test("D-1: a call the governor cut (resign-active) is not malformed: the exchange waits and is learned later")
    func governorCutRequeues() async throws {
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try Self.folder())
        let mind = EndingMind([.stopped])
        let learner = BrainLearner(mind: mind, store: store, idle: .zero, now: { T.now }, zone: T.zone, file: file)
        await T.talk(T.sister, store, learner)
        await learner.settled()
        #expect(await learner.counts.cutByPhone == 1)
        #expect(await learner.counts.malformed == 0)
        #expect(await learner.queued == 1 && file.load().first?.cuts == 0, "it waits with its retry unspent")
        await learner.resume()
        await learner.settled()
        #expect(mind.asked == 2)
        #expect(try store.facts().contains { $0.text == "Their sister Wren lives in Galway." })
    }

    @Test("D-1: a reply cut at maxTokens is counted as such, not as malformed, and the next exchange is still asked")
    func lengthIsItsOwnCount() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = EndingMind([.length])
        let learner = BrainLearner(mind: mind, store: store, idle: .zero, now: { T.now }, zone: T.zone)
        await T.talk(T.sister, store, learner)
        await learner.settled()
        let counts = await learner.counts
        #expect(counts.cutAtLength == 1 && counts.malformed == 0)
        #expect(await learner.queued == 0)
    }

    @Test("F-ci-107: the learn call and its cut never run on the cooperative pool")
    func offThePool() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent("AmikaCore/Sources/AmikaCore/BrainLearn.swift"), encoding: .utf8)
        #expect(!source.contains("Task.detached"))
        #expect(source.contains("await Self.waitOnItsOwnThread { [mind] in mind.cut() }"))
        #expect(source.contains("reply = try await Self.onItsOwnThread {"))
        let tests = try String(contentsOf: root.appendingPathComponent("AmikaCore/Tests/AmikaCoreTests/BrainLearnTests.swift"), encoding: .utf8)
        #expect(!tests.contains("Task.detached { _ = try? mind.learn("))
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
