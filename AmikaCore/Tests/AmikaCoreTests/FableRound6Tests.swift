import Foundation
import Testing
@testable import AmikaCore

// Round 6 of the independent review (docs/reviews/fable-core.md): phone-turn's f37da8d1 (C-2, C-4) and f8a58c9c
// (round 9, D-413) at 5bfb5ed2. Each test states what should hold. Nothing here fixes anything. Every line of text
// is made up.

@Suite("Review round 6: the take-back")
struct FableRound6TakeBackTests {
    /// Data loss, new with the C-2 fix. `learn` gives a fact said again with the same words the new time and writes
    /// no history row (MemoryStore.swift: `changed` is false). `takeBack(writtenAt:)` finds that fact by the time,
    /// finds no history row, and deletes it: a fact she has known for months goes because the turn before a flagged
    /// turn said it again.
    @Test("Taking back a turn leaves a fact she knew before that turn")
    func aFactSheAlreadyKnewStays() throws {
        let store = try BrainMemoryStoreTests.store()
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: 1_000)
        let known = try store.facts().map(\.text)
        #expect(!known.isEmpty)
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: 5_000)  // the turn before the flagged one says it again
        try store.takeBack(writtenAt: 5_000)
        let left = try store.facts().map(\.text)
        #expect(known.allSatisfy(left.contains), "known before: \(known); left after the take-back: \(left)")
    }

    /// The same through her learner, as the app runs it: he told her who Wren is long ago, mentions her again, and
    /// the next turn is flagged.
    @Test("A flagged turn does not make her forget what she knew before the turn before it")
    func theLearnerKeepsWhatSheKnew() async throws {
        let (before, this, verdict) = try FableRound3CrisisTests.pair()
        let store = try BrainMemoryStoreTests.store()
        _ = try store.learnFrom("My sister Wren lives in Galway.", at: store.clock() - 86_400)
        let known = try store.facts().map(\.text)
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }
        let learner = BrainLearnTests.learner(mind, store, idle: .seconds(60))
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p1", text: "My sister Wren lives in Galway. " + before, reply: "I'm listening.",
                                                 raw: "I'm listening."), store, learner, verdict: nil)
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p2", text: this, reply: "I'm here.", raw: "I'm here."), store, learner, verdict: verdict)
        let left = try store.facts().map(\.text)
        #expect(known.allSatisfy(left.contains), "known before: \(known); left: \(left)")
    }

    /// A correction in the turn before retires an older fact (history row, fact deleted). The take-back removes the
    /// correcting fact and does not put the retired one back: neither is left.
    @Test("Taking back a correction puts back what it retired")
    func aRetiredFactComesBack() throws {
        let store = try BrainMemoryStoreTests.store()
        _ = try store.learnFrom("I work at the harbour bakery in Galway.", at: 1_000)
        let known = try store.facts().map(\.text)
        _ = try store.learnFrom("Actually, I don't work at the harbour bakery anymore.", at: 5_000)
        let between = try store.facts().map(\.text)
        try store.takeBack(writtenAt: 5_000)
        let left = try store.facts().map(\.text)
        #expect(known.allSatisfy(left.contains), "known before: \(known); after the correction: \(between); after the take-back: \(left)")
    }
}

@Suite("Review round 6: a re-read")
struct FableRound6RereadTests {
    /// C-4, one case left. TurnVerdicts decides `rereading` from `made.last?.id == id`, and `made` gets the turn only
    /// when its first screen has ended. Other words for the turn that come while the first screen still runs (the
    /// first turn's screen reads the model file; a reply waits at most 2 s and goes on) are not a re-read: they are
    /// paired with the first reading of the same turn.
    @Test("Other words for a turn whose first screen still runs are read with the turn before")
    @MainActor func aRereadWhileTheFirstStillRuns() async throws {
        let (before, this, _) = try FableRound3CrisisTests.pair()
        let screen = CrisisScreen(model: nil)
        let slow = Flag(), started = Flag(), firstRead = Flag()
        // As CrisisScreen's lock orders them: the first reading holds the screen (its model file is being read), the
        // second waits behind it.
        let verdicts = TurnVerdicts { text in
            if text == "the soup was good" {
                started.set()
                while !slow.isSet { usleep(2000) }
                defer { firstRead.set() }
                return screen.care(for: text)
            }
            if text != before { while !firstRead.isSet { usleep(2000) } }
            return screen.care(for: text)
        }
        #expect(await verdicts.verdict("turn-1", before) == nil)
        let first = Task { @MainActor in await verdicts.verdict("turn-2", "the soup was good") }
        while !started.isSet { try await Task.sleep(for: .milliseconds(5)) }
        let second = Task { @MainActor in await verdicts.verdict("turn-2", this) }
        try await Task.sleep(for: .milliseconds(50))
        slow.set()
        _ = await first.value
        #expect(await second.value?.kind == "crisis", "the second reading was not paired with the turn before")
    }
}

@Suite("Review round 6: a stopped turn and Delete All")
struct FableRound6StoppedTurnTests {
    /// Her model: a first sentence, then nothing more until it is let go or the turn is stopped.
    final class WaitingModel: BrainModel, @unchecked Sendable {
        let started = Flag(), release = Flag()
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                Thread { [started, release] in
                    go.yield(#"[casual_smile]"I'm here with you. "#)
                    started.set()
                    while !release.isSet { usleep(2000) }
                    go.finish()
                }.start()
            }
        }
    }

    /// Round 9 keeps a flagged turn he stopped (D-413). Delete All while that turn is still ending: the store is
    /// closed and its files go; the turn's tail (the cut, the keep) must write nothing and leave none of his words
    /// in a cache or in the turn handed to the app.
    @Test("A turn stopped just before Delete All leaves nothing of his words when it ends", arguments: [nil, "model", "phrase"])
    func aStoppedTurnLeavesNothing(source: String?) async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("fable-r6-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.db"))
        let model = WaitingModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let flagged = source == "phrase"
        let verdict = source.map { CareNotice(categories: [.selfHarm], sources: [$0]) }
        let handed = Handed(), spoke = Flag()
        let stream = turn.snapshots("Quillfeather and my zanderhorn are gone and I am done.", verdict: verdict,
                                    context: BrainTalkContext(time: "18:00"), turnId: "w1") { handed.set($0.turn.kept) }
        let reader = Task { for try await _ in stream { spoke.set() } }
        // care-after: a turn a phrase flagged has her fixed line and never asks her mind; any other waits for her mind here.
        let end = Date().addingTimeInterval(600)
        while !(flagged ? spoke : model.started).isSet, Date() < end { try await Task.sleep(for: .milliseconds(5)) }
        #expect(model.started.isSet != flagged)
        reader.cancel()                  // Stop
        store.close()                    // Delete All, as PhoneHerMind.wipe: the store closed (the caches emptied) ...
        MemoryRules.forgetCachedText()
        try FileManager.default.removeItem(at: folder)  // ... and PhoneMemoryFiles.deleteAll
        model.release.set()
        _ = try? await reader.value
        await turn.settled()
        let cached = ["quillfeather", "zanderhorn"].filter { BrainWords.cacheHolds($0) || MemoryRules.cacheHolds($0) }
        MemoryRules.forgetCachedText()
        #expect(cached.isEmpty, "back in a stem cache after Delete All: \(cached)")
        #expect(!FileManager.default.fileExists(atPath: folder.path), "her memory folder is back after Delete All")
        _ = handed  // the turn handed to the app is a local of PhoneModel's turn: read there, not asserted here
    }

    final class Handed: @unchecked Sendable {
        private let lock = NSLock()
        private var turn: BrainKeptTurn?
        var value: BrainKeptTurn? { lock.lock(); defer { lock.unlock() }; return turn }
        func set(_ t: BrainKeptTurn?) { lock.lock(); turn = t; lock.unlock() }
    }
}
