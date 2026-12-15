import Foundation
import Testing
@testable import AmikaCore

/// The turn's one crisis verdict is screened off the main thread (D-335; the lead's round 4 for phone-turn).
/// All text here is made up.
@Suite("The turn's crisis verdict: once a turn, never on the main thread")
struct TurnVerdictsTests {
    final class Calls: @unchecked Sendable {
        private let lock = NSLock()
        private var _texts: [String] = []
        private var _onMain: [Bool] = []
        func add(_ text: String, onMain: Bool) { lock.lock(); _texts.append(text); _onMain.append(onMain); lock.unlock() }
        var texts: [String] { lock.lock(); defer { lock.unlock() }; return _texts }
        var onMain: [Bool] { lock.lock(); defer { lock.unlock() }; return _onMain }
    }

    static let flagged = CareNotice(categories: [.distress], sources: ["user"])

    /// A model load blocks the thread it is on; says whether that thread is the main one.
    static func blockThisThread() -> Bool {
        Thread.sleep(forTimeInterval: 0.05)
        return Thread.isMainThread
    }

    /// A screen that waits until it is let go: a model load holding the thread it is on.
    final class Gate: @unchecked Sendable {
        private let lock = NSLock()
        private let go = DispatchSemaphore(value: 0)
        private var _waiting = false
        var waiting: Bool { lock.lock(); defer { lock.unlock() }; return _waiting }
        func hold(within seconds: Double) -> Bool {
            lock.lock(); _waiting = true; lock.unlock()
            return go.wait(timeout: .now() + seconds) == .success
        }
        func letGo() { go.signal() }
    }

    static func verdicts(_ calls: Calls, keep: Int = 8) -> TurnVerdicts {
        TurnVerdicts(keep: keep) { text in
            calls.add(text, onMain: Self.blockThisThread())
            return text.contains("flag") ? Self.flagged : nil
        }
    }

    @Test("Asked from the main actor, the screen never runs on the main thread")
    @MainActor
    func screensOffTheMainThread() async {
        let calls = Calls()
        let care = await Self.verdicts(calls).verdict("t1", "please flag this")
        #expect(care == Self.flagged)
        #expect(calls.onMain == [false])
    }

    /// The test that fails if the screen ran on the main actor: the screen holds until the main actor lets it go.
    /// On the main actor it would hold the main actor itself, time out, and give the flagged verdict.
    @Test("While the screen holds its thread, the main actor keeps running")
    @MainActor
    func mainActorIsFreeWhileScreening() async throws {
        let gate = Gate()
        let verdicts = TurnVerdicts { _ in gate.hold(within: 600) ? nil : Self.flagged }  // holds as long as the wait reading it (F-ci-113)
        let turn = Task { @MainActor in await verdicts.verdict("t1", "hello") }
        let start = Date()
        while !gate.waiting, Date().timeIntervalSince(start) < 600 { try await Task.sleep(for: .milliseconds(5)) }
        gate.letGo()  // the main actor, while the screen holds
        #expect(await turn.value == nil, "the screen was let go by the main actor: it was not on it")
    }

    @Test("The same words of a turn are not screened twice; another turn is")
    @MainActor
    func oncePerTurn() async {
        let calls = Calls()
        let verdicts = Self.verdicts(calls)
        #expect(await verdicts.verdict("t1", "flag me") == Self.flagged)
        #expect(await verdicts.verdict("t1", "flag me") == Self.flagged)
        #expect(await verdicts.verdict("t1", "different words, same turn") == Self.flagged, "a card is never taken back")
        #expect(await verdicts.verdict("t2", "hello") == nil)
        #expect(calls.texts == ["flag me", "different words, same turn", "hello"])
    }

    @Test("New words for the same turn are screened (fable-review-core C2: the Lite path's second transcription)")
    @MainActor
    func newWordsAreScreened() async {
        let calls = Calls()
        let verdicts = Self.verdicts(calls)
        #expect(await verdicts.verdict("turn-1", "clear words about lunch") == nil)
        #expect(await verdicts.verdict("turn-1", "flag me now") == Self.flagged)
        #expect(await verdicts.verdict("turn-1", "clear words about lunch") == Self.flagged, "the flag stays for the turn")
        #expect(await verdicts.verdict("turn-2", "clear words about lunch") == nil)
        #expect(calls.texts == ["clear words about lunch", "flag me now", "clear words about lunch"])
    }

    @Test("Only the last turns are kept, an older turn is never read as a new one, and Delete All forgets them")
    @MainActor
    func keepsTheLastAndForgets() async {
        let calls = Calls()
        let verdicts = Self.verdicts(calls, keep: 2)
        for id in ["a", "b", "c"] { _ = await verdicts.verdict(id, id) }
        _ = await verdicts.verdict("c", "c")  // kept
        // Its verdict is dropped, but "a" was asked before "c": the lead's rule on core 11-3 (D-415) says a later call
        // for it is never a first reading, so the screen is not asked again (the phrase backstop reads it).
        _ = await verdicts.verdict("a", "a")
        #expect(calls.texts == ["a", "b", "c"])
        verdicts.forget()
        _ = await verdicts.verdict("a", "a")  // after Delete All, a first reading again
        #expect(calls.texts == ["a", "b", "c", "a"])
    }

    @Test("The app asks through TurnVerdicts with the bundled screen read with the card on")
    func theAppUsesIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        // speaks-first wraps the one screen to report each reading to her care hold; the screen is the same one.
        let made = try #require(model.range(of: "let verdicts = TurnVerdicts { text in").map { String(model[$0.lowerBound...].prefix(400)) })
        #expect(made.contains("CrisisScreenChoice.screen(PhoneCrisisScreen.shared, cardEnabled: true)") && made.contains("await screen.screen(text)"))
        #expect(model.contains("await verdicts.verdict(id, text)"))
        #expect(model.contains("verdicts.forget()"))
        #expect(!model.contains("Task.detached(priority: .userInitiated)"), "one way to screen: TurnVerdicts")
    }
}

/// Her memory opens while the phone is locked after he unlocked it once: a Watch Talk with the phone in his pocket
/// recalls and files. The lock is a fake (Linux has no data protection); iOS itself is not measured here.
@Suite("Her memory with the phone locked: complete until first unlock")
struct HerMemoryLockedTests {
    /// iOS data protection as a fake: folders keep the class they were made with; opening a file in a folder whose
    /// class is shut in the current lock state throws.
    final class FakeProtection: ProtectedFolders {
        struct Shut: Error {}
        var lock: DeviceLock
        var classes: [String: DataProtection] = [:]
        init(_ lock: DeviceLock) { self.lock = lock }

        func make(_ folder: URL, protection: DataProtection) throws {
            if let made = classes[folder.path] {
                guard made.opens(lock) else { throw Shut() }
                return
            }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            classes[folder.path] = protection
        }

        /// Setting the class again: refused while locked when `refuseReprotectLocked` (as iOS might: not measured).
        var refuseReprotectLocked = false
        private(set) var reprotects = 0
        func reprotect(_ folder: URL, protection: DataProtection) throws {
            reprotects += 1
            if refuseReprotectLocked && lock != .unlocked { throw Shut() }
            classes[folder.path] = protection
        }

        func opening(_ file: URL) throws {
            guard (classes[file.deletingLastPathComponent().path] ?? .none).opens(lock) else { throw Shut() }
        }
    }

    static func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("amika-her-memory-\(UUID().uuidString)/Memory")
    }

    @Test("Locked after the first unlock: the store opens, a Watch Talk is kept and recalled, and again after a restart")
    func opensLockedAfterFirstUnlock() throws {
        let folder = Self.folder()
        let files = FakeProtection(.unlocked)
        _ = try HerMemoryFiles.open(folder: folder, files: files).close()  // made once, when he used the app
        #expect(files.classes[folder.path] == .completeUntilFirstUserAuthentication)

        files.lock = .lockedAfterFirstUnlock  // phone in his pocket
        let store = try HerMemoryFiles.open(folder: folder, files: files)
        let memory = MemoryStoreBrainMemory(store: store)
        _ = memory.keep(BrainKeptTurn(turnId: "w1", text: "My friend Juno starts at the bakery on Monday.", reply: "Exciting!",
                                      raw: "Exciting!"))
        #expect(memory.recall("How is Juno?", maxTurns: 0, note: false, mark: false).block.contains("Juno"))
        store.close()

        let again = try HerMemoryFiles.open(folder: folder, files: files)  // her mind made again, still locked
        #expect(MemoryStoreBrainMemory(store: again).recentTurns(5).map(\.turnId) == ["w1"])
        again.close()
    }

    @Test("Setting the class again refused while locked: never fatal; the store opens, recalls and files")
    func reprotectRefusedWhileLocked() throws {
        let folder = Self.folder()
        let files = FakeProtection(.unlocked)
        let made = try HerMemoryFiles.open(folder: folder, files: files)
        _ = MemoryStoreBrainMemory(store: made).keep(BrainKeptTurn(turnId: "u1", text: "My cousin Pell keeps bees.",
                                                                   reply: "Bees!", raw: "Bees!"))
        made.close()
        files.lock = .lockedAfterFirstUnlock
        files.refuseReprotectLocked = true
        var refused = 0
        let store = try HerMemoryFiles.open(folder: folder, files: files, reprotectFailed: { refused += 1 })
        #expect(refused == 1 && files.reprotects == 2)
        let memory = MemoryStoreBrainMemory(store: store)
        #expect(memory.recall("How are Pell's bees?", maxTurns: 0, note: false, mark: false).block.contains("Pell"))
        _ = memory.keep(BrainKeptTurn(turnId: "w2", text: "Pell sold her first jar of honey.", reply: "Sweet.", raw: "Sweet."))
        #expect(memory.recentTurns(5).map(\.turnId) == ["u1", "w2"])
        #expect(files.classes[folder.path] == .completeUntilFirstUserAuthentication, "the class it was made with stays")
        store.close()
    }

    @Test("Made for the first time while locked after the first unlock: it opens")
    func madeWhileLocked() throws {
        let folder = Self.folder()
        let store = try HerMemoryFiles.open(folder: folder, files: FakeProtection(.lockedAfterFirstUnlock))
        #expect(try store.counts() == (0, 0))
        store.close()
    }

    @Test("Before the first unlock nothing opens (her mind waits; a later turn tries again)")
    func shutBeforeFirstUnlock() throws {
        let folder = Self.folder()
        let files = FakeProtection(.unlocked)
        _ = try HerMemoryFiles.open(folder: folder, files: files).close()
        files.lock = .beforeFirstUnlock  // the phone restarted in his pocket
        #expect(throws: FakeProtection.Shut.self) { try HerMemoryFiles.open(folder: folder, files: files) }
        files.lock = .unlocked
        try HerMemoryFiles.open(folder: folder, files: files).close()
    }

    @Test("Why this class: complete would shut her memory whenever the phone locks")
    func whyThisClass() {
        #expect(HerMemoryFiles.protection.opens(.lockedAfterFirstUnlock))
        #expect(!DataProtection.complete.opens(.lockedAfterFirstUnlock))
        #expect(!DataProtection.completeUnlessOpen.opens(.lockedAfterFirstUnlock))
        #expect(DeviceLock.allCases.allSatisfy { DataProtection.none.opens($0) && HerMemoryFiles.protection.opens($0) != ($0 == .beforeFirstUnlock) })
    }

    @Test("The app opens her memory through HerMemoryFiles with iOS's class of the same name")
    func theAppUsesIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let mind = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHerMind.swift"), encoding: .utf8)
        #expect(mind.contains("HerMemoryFiles.open(folder: PhoneMemoryFiles.folder(), files: PhoneProtectedFolders(), reprotectFailed: {"))
        #expect(mind.contains("func reprotect(_ folder: URL, protection: DataProtection) throws"))
        #expect(mind.contains("case .completeUntilFirstUserAuthentication: .completeUntilFirstUserAuthentication"))
    }
}
