import Foundation
import Testing
@testable import AmikaCore

// BrainStoreMemory on a store shaped like phone-memory's MemoryStore (its signatures, in memory): the calls her turn
// makes are the calls brain.py makes to memory.py. The same adapter on the real MemoryStore is checked at integration.

struct FakeRecall: BrainRecallShape {
    var lines: [String]
    var followUp: String
    func block() -> String { (lines + (followUp.isEmpty ? [] : [followUp])).joined(separator: "\n") }
}

struct FakeStoredTurn: BrainStoredTurnShape {
    var turnId, kind, userText, replyText, replyRaw: String
}

struct FakeStoreFailure: Error {}

final class FakeStore: BrainMemoryBackend {
    var turns: [FakeStoredTurn] = []
    var learned: [String] = []
    var recalls: [(message: String, skipRecent: Int, note: Bool, mark: Bool)] = []
    var failing = false

    func recall(_ message: String, skipRecent: Int = 12, maxFacts: Int = 12, maxMoments: Int = 2, budgetTokens: Int? = nil,
                note: Bool = false, mark: Bool = true) throws -> FakeRecall {
        if failing { throw FakeStoreFailure() }
        recalls.append((message, skipRecent, note, mark))
        return FakeRecall(lines: learned.map { "- \($0)" }, followUp: note ? "" : "Ask him how the interview went.")
    }

    func recentTurns(_ count: Int) throws -> [FakeStoredTurn] {
        if failing { throw FakeStoreFailure() }
        return Array(turns.suffix(count))
    }

    func addTurn(turnId: String, userText: String, replyText: String, replyRaw: String, kind: String = "talk", at: Double? = nil) throws {
        if failing { throw FakeStoreFailure() }
        turns.append(FakeStoredTurn(turnId: turnId, kind: kind, userText: userText, replyText: replyText, replyRaw: replyRaw))
    }

    func learnFrom(_ userText: String, at: Double? = nil) throws -> Int {
        if failing { throw FakeStoreFailure() }
        learned.append(userText)
        return 1
    }
}

private func namesIn(_ text: String) -> String { text.hasPrefix("My name is ") ? String(text.dropFirst(11)).pyStrip(".") : "" }

@Suite("Her memory on a MemoryStore") struct BrainStoreMemoryTests {
    @Test func recallAsksAsTheBrainDoes() {
        let store = FakeStore()
        let memory = BrainStoreMemory(store, statedName: namesIn)
        let got = memory.recall("How was my day?", maxTurns: 12, note: true, mark: false)
        #expect(store.recalls.count == 1)
        #expect(store.recalls[0].skipRecent == 12 && store.recalls[0].note && !store.recalls[0].mark)
        #expect(got == BrainRecalled(block: "", followUp: ""))
        #expect(memory.recall("x", maxTurns: 6, note: false, mark: true).followUp == "Ask him how the interview went.")
    }

    @Test func aKeptTalkIsFiledLearnedAndItsNameTaken() {
        let store = FakeStore()
        let memory = BrainStoreMemory(store, statedName: namesIn)
        let name = memory.keep(BrainKeptTurn(turnId: "t1", text: "My name is Sam.", reply: "Hi Sam.", raw: #"[casual_happy]"Hi Sam.""#))
        #expect(name == "Sam")
        #expect(store.turns.map(\.turnId) == ["t1"] && store.learned == ["My name is Sam."])
        // her own note is filed, never learned from, and names no one
        #expect(memory.keep(BrainKeptTurn(turnId: "n1", text: "It is morning.", reply: "Morning!", raw: "", kind: "note")) == "")
        #expect(store.turns.count == 2 && store.learned.count == 1)
        #expect(memory.recentTurns(12).map(\.turnId) == ["t1", "n1"] && memory.recentTurns(1).map(\.kind) == ["note"])
    }

    @Test func aFailingStoreIsNotSpoken() {
        let store = FakeStore()
        store.failing = true
        let memory = BrainStoreMemory(store, statedName: namesIn)
        #expect(memory.recall("hi", maxTurns: 12, note: false, mark: true) == BrainRecalled())
        #expect(memory.keep(BrainKeptTurn(turnId: "t1", text: "My name is Sam.", reply: "Hi", raw: "")) == "")
        #expect(memory.recentTurns(12).isEmpty)
        #expect(memory.lastFailure == "FakeStoreFailure")
    }

    /// A session restarted on the store has the turns it filed, and her name for him is the one he stated.
    @Test func aSessionKeepsAndRestoresThroughTheStore() async throws {
        let store = FakeStore()
        let memory = BrainStoreMemory(store, statedName: namesIn)
        let model = ReplayModel()
        model.deltas = [#"[casual_happy]"Nice to meet you, Sam.""#]
        let persona = try BrainPersona(folder: BrainVectors.personaFolder)
        let clock = { BrainClock(year: 2026, month: 12, day: 3, hour: 10) }
        let first = BrainSession(persona: persona, memory: memory, model: model, maxTurns: 12, clock: clock)
        let got = await first.turn("My name is Sam.", context: "[Context: time 10:00]", turnId: "t1")
        #expect(got.kept?.reply == "Nice to meet you, Sam." && persona.userName == "Sam")
        let again = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: memory, model: model, maxTurns: 12, clock: clock)
        #expect(again.history.map(\.text) == ["My name is Sam."] && again.historyFor().map(\.0) == ["My name is Sam."])
    }
}
