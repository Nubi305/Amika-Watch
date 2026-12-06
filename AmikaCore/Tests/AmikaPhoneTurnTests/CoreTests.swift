import AmikaCore
import Foundation
import Testing
@testable import AmikaPhoneTurnKit

/// Her own pieces behind the channel (Channel.Pieces.core): BrainSession's prompt and gates on MemoryStore, the eval's
/// mind as her model. Her shipped persona; a mind that records what it is asked and writes a fixed tagged reply.
@Suite struct CoreTests {
    static let persona = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../amika-brain/amika_brain/persona").standardized

    final class ScriptMind: EvalMind {
        let name = "script"
        var seen: [(messages: [Message], seed: Int, options: [String: JSON])] = []
        var raw = "[casual_smile]\"Pepper, obviously.\"[casual_neutral]\"Tea?\""
        var fail = false
        func reply(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindReply {
            seen.append((messages, seed, options))
            if fail { throw MindError("the model is gone") }
            let cut = raw.index(raw.startIndex, offsetBy: raw.count / 2)  // streamed in two pieces
            return MindReply(raw: raw, stats: ["eval_count": 9], pieces: [String(raw[..<cut]), String(raw[cut...])])
        }
    }

    func temp() -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("phone-core-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func channel(_ mind: ScriptMind, settings: JSON = [:]) async -> (Channel, URL) {
        var pieces = Channel.Pieces.core
        pieces.mind = { _, _ in mind }
        let c = Channel(pieces: pieces)
        let dir = temp()
        let open: JSON = ["id": 1, "op": "open", "persona": ["user_name": "Sam", "city": "Portland", "folder": nil,
                                                             "shipped": .string(Self.persona.path)],
                          "variant": ["name": "shipped", "options": ["top_k": 20], "mind": settings], "model": "m",
                          "num_ctx": 4096, "mind_url": "", "store": .string(dir.appendingPathComponent("memory.sqlite").path)]
        let opened = await ask(c, open)
        #expect(opened["ok"] == true, "\(opened.line())")
        return (c, dir)
    }

    func ask(_ c: Channel, _ request: JSON) async -> JSON { await answer(c, request) }

    @Test func herTurnIsBrainSessionsOnHerMemoryStore() async throws {
        let mind = ScriptMind()
        let (c, _) = await channel(mind)
        #expect(await ask(c, ["id": 2, "op": "learn", "key": "seeded:0", "kind": "said", "text": "His dog is called Pepper.", "at": 1000])["ok"] == true)
        let started = await ask(c, ["id": 3, "op": "start", "max_turns": 12])
        #expect(started["pieces"]?["turn"]?.string?.contains("BrainSession") == true)
        let got = await ask(c, ["id": 4, "op": "turn", "clock": ["mind": "2026-11-20T08:15:00", "store": 1_763_626_500],
                          "seed": 4242, "text": "What's my dog called again?", "context": "[Context: time 2026-11-20T08:15]"])
        #expect(got["ok"] == true && got["error"] == "", "\(got.line())")
        #expect(got["segments"]?.array?.first?["text"] == "Pepper, obviously.")
        #expect(got["raw"] == .string(mind.raw) && got["stats"]?["eval_count"] == 9)
        let asked = try #require(mind.seen.last)
        #expect(asked.seed == 4242 && asked.options["top_k"] == 20)
        // her prompt is BrainSession's: her persona's system message, her example exchanges, then their message last
        #expect(asked.messages.first?.role == "system" && asked.messages.count > 3)
        let last = asked.messages.last?.content ?? ""
        #expect(last.contains("His dog is called Pepper.") && last.hasSuffix("What's my dog called again?"))
        #expect(got["prompt"]?.array?.count == asked.messages.count)
        // the turn was kept (brain.py `_archive`) at the store's clock
        let counts = await ask(c, ["id": 5, "op": "counts"])["counts"]
        #expect(counts?["turns"] == 1 && counts?["facts"] == 1)
        _ = await ask(c, ["id": 6, "op": "turn", "seed": 1, "text": "And the cat?", "context": ""])
        let history = mind.seen.last?.messages.map(\.content) ?? []
        #expect(history.contains { $0.hasSuffix("What's my dog called again?") })
    }

    @Test func theLearnCallOnAnotherMindIsItsReplyAtTemperatureZeroWithoutHerPersona() async {
        let mind = ScriptMind()
        mind.raw = "{\"facts\": [\"His sister Ines lives in Lyon.\"]}"
        let (c, _) = await channel(mind)
        _ = await ask(c, ["id": 2, "op": "start", "learn": true])
        _ = await ask(c, ["id": 3, "op": "archive", "turn_id": "seed-0", "user": "My sister Ines lives in Lyon.", "reply": "Nice.", "raw": "Nice."])
        let learned = await ask(c, ["id": 4, "op": "wait_learning"])
        #expect(learned["calls"] == 1 && learned["kept"] == 1, "\(learned.line())")
        let asked = mind.seen.last
        #expect(asked?.messages.count == 1 && asked?.messages.first?.role == "user")
        #expect(asked?.options["temperature"] == 0 && asked?.options["num_predict"] == .number(Double(MemoryLearnCall.maxTokens)))
    }

    @Test func archiveLearnsWhatHisWordsStateAndTakesHisName() async {
        let (c, _) = await channel(ScriptMind())
        _ = await ask(c, ["id": 2, "op": "start"])
        _ = await ask(c, ["id": 3, "op": "archive", "clock": ["store": 500], "turn_id": "told-1",
                    "user": "My name is Robin. My sister is called Ines.", "reply": "Hi Robin.", "raw": "[casual_smile]\"Hi Robin.\""])
        let facts = await ask(c, ["id": 4, "op": "facts"])["facts"]?.array ?? []
        #expect(facts.contains { $0["text"]?.string?.contains("Ines") == true }, "\(facts)")
        let deleted = await ask(c, ["id": 5, "op": "delete_all"])
        #expect(deleted["deleted"]?["turns"] == 1)
        #expect(await ask(c, ["id": 6, "op": "counts"])["counts"]?["turns"] == 0)
    }

    @Test func aFailingMindIsThatTurnsErrorAndUnknownSettingsAreRefused() async {
        let mind = ScriptMind()
        mind.fail = true
        let (c, _) = await channel(mind)
        _ = await ask(c, ["id": 2, "op": "start"])
        let got = await ask(c, ["id": 3, "op": "turn", "seed": 1, "text": "Hi", "context": ""])
        #expect(got["ok"] == true && got["error"]?.string?.contains("the model is gone") == true && got["segments"] == [])
        #expect(await ask(c, ["id": 4, "op": "counts"])["counts"]?["turns"] == 0)  // nothing kept
        let (other, _) = await channel(ScriptMind(), settings: ["no_such_setting": true])
        #expect(await ask(other, ["id": 2, "op": "start"])["ok"] == false)
        let (exact, _) = await channel(ScriptMind(), settings: ["exact_history": true])
        #expect(await ask(exact, ["id": 2, "op": "start"])["ok"] == true)
    }

    /// Build A and B for phone-eval: mind.json `cant_do` puts the app's can't-do line after her persona, and
    /// `own_history` adds OwnHistoryNote after it; with neither her system message is her persona's alone.
    @Test func cantDoAndOwnHistoryEndHerSystemMessageAsTheAppWritesIt() async throws {
        func system(_ settings: JSON) async throws -> String {
            let mind = ScriptMind()
            let (c, _) = await channel(mind, settings: settings)
            #expect(await ask(c, ["id": 2, "op": "start"])["ok"] == true)
            _ = await ask(c, ["id": 3, "op": "turn", "seed": 1, "text": "Hi", "context": ""])
            return try #require(mind.seen.last?.messages.first { $0.role == "system" }?.content)
        }
        let plain = try await system([:])
        #expect(!plain.contains(CantDoNote.line(paired: true)) && !plain.contains(OwnHistoryNote.line))
        let paired = try await system(["cant_do": "paired"])
        #expect(paired == plain + "\n\n" + CantDoNote.line(paired: true))
        let unpaired = try await system(["cant_do": "unpaired"])
        #expect(unpaired == plain + "\n\n" + CantDoNote.line(paired: false))
        let both = try await system(["cant_do": "unpaired", "own_history": true])
        #expect(both == plain + "\n\n" + CantDoNote.line(paired: false) + " " + OwnHistoryNote.line)
        let off = try await system(["cant_do": "paired", "own_history": false])
        #expect(off == paired)
        for bad: JSON in [["cant_do": "maybe"], ["cant_do": true], ["own_history": "yes"]] {
            let (c, _) = await channel(ScriptMind(), settings: bad)
            #expect(await ask(c, ["id": 2, "op": "start"])["ok"] == false, "\(bad.line())")
        }
    }

    /// The lead's words, exactly; the app does not carry the line until phone-eval's verdict.
    @Test func ownHistoryIsTheLeadsWordsAndTheAppLeavesItOut() throws {
        #expect(OwnHistoryNote.line == "Your own history is yours. If he asks about his life and you don't know, say you don't "
            + "remember or ask him; never answer with your own past.")
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../..").standardized
        for file in ["AmikaPhone/Services/PhoneHerMind.swift", "AmikaPhone/Services/PhoneBrain.swift",
                     "AmikaPhone/Services/PhoneDeviceDay.swift", "AmikaCore/Sources/AmikaCore/BrainTurn.swift"] {
            let source = try String(contentsOf: app.appendingPathComponent(file), encoding: .utf8)
            #expect(!source.contains("OwnHistoryNote"), "\(file) carries the own-history line before phone-eval's verdict")
        }
    }

    @Test func theStoreIsTheSqliteFileAndOutlivesTheProcess() async {
        let (first, dir) = await channel(ScriptMind())
        _ = await ask(first, ["id": 2, "op": "add_turn", "turn_id": "seed-0", "user": "Hi", "reply": "Hi.", "raw": "Hi.", "kind": "talk", "at": 10])
        _ = await ask(first, ["id": 3, "op": "close_store"])
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("memory.sqlite").path))
        var pieces = Channel.Pieces.core
        pieces.mind = { _, _ in ScriptMind() }
        let second = Channel(pieces: pieces)
        _ = await ask(second, ["id": 1, "op": "open", "persona": ["user_name": "Sam", "city": "Portland", "shipped": .string(Self.persona.path)],
                         "variant": ["name": "shipped", "options": [:], "mind": [:]], "model": "m", "num_ctx": 4096, "mind_url": "",
                         "store": .string(dir.appendingPathComponent("memory.sqlite").path)])
        #expect(await ask(second, ["id": 2, "op": "counts"])["counts"]?["turns"] == 1)
    }

    @Test func theMindsClockIsTheRequestsMinute() async {
        let date = Channel.minute("2026-11-20T08:15:00")!
        #expect(CoreTurn.clock(date) == BrainClock(year: 2026, month: 11, day: 20, hour: 8, minute: 15))
    }
}
