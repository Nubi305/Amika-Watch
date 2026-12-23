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

    @Test func speaksFirstWritesHerMorningThroughTheAppsWriter() async throws {
        let mind = ScriptMind()
        mind.raw = "[casual_smile]\"Morning. Good luck with your interview today!\""
        let (c, _) = await channel(mind)
        _ = await ask(c, ["id": 2, "op": "start", "max_turns": 12])
        // a morning of hers only with a thing of theirs on the ring's day or the next (phone-eval's round, SHOULD 6)
        let bare = await ask(c, ["id": 9, "op": "speaks_first", "kind": "morning", "fire_at": "2026-12-08T07:10",
                                 "clock": ["mind": "2026-12-07T20:00:00", "store": 1_796_673_600], "seed": 7])
        #expect(bare["ran"] == false && bare["reason"] == "no opener" && bare["booked_by"] == "none", "\(bare.line())")
        _ = await ask(c, ["id": 10, "op": "learn_from", "text": "I have a job interview on Tuesday.", "at": 1_796_673_600])
        let got = await ask(c, ["id": 3, "op": "speaks_first", "kind": "morning", "fire_at": "2026-12-08T07:10",
                                "clock": ["mind": "2026-12-07T20:00:00", "store": 1_796_673_600], "seed": 7])
        #expect(got["ok"] == true, "\(got.line())")
        // round 3: the code's form with their words (seed 7 picks the second form); her mind is never asked
        #expect(got["ran"] == true && got["gate"] == "pass" && got["booked_by"] == "her", "\(got.line())")
        #expect(got["booked"] == "Morning. I'm thinking of you and your job interview today.")
        #expect(got["pick"]?["relation"] == "on_the_day" && got["pick"]?["thing"] == "job interview" && got["pick"]?["asks"] == false)
        #expect(got["context"]?.string?.contains("2026-12-08") == true && got["prompt"]?.array?.isEmpty == true)
        #expect(mind.seen.isEmpty)
        // the evening of its day asks how it went (no time given); two days on, nothing of theirs: no line
        let evening = await ask(c, ["id": 4, "op": "speaks_first", "kind": "follow_up", "fire_at": "2026-12-08T18:10", "seed": 0])
        #expect(evening["booked"] == "How did your job interview go today?" && evening["pick"]?["asks"] == true, "\(evening.line())")
        let none = await ask(c, ["id": 11, "op": "speaks_first", "kind": "follow_up", "fire_at": "2026-12-10T18:10"])
        #expect(none["ran"] == false && none["reason"] == "no thread" && none["booked_by"] == "none", "\(none.line())")
        #expect(await ask(c, ["id": 5, "op": "speaks_first", "kind": "evening", "fire_at": "2026-12-08T18:10"])["ok"] == false)
        // F-rules-01: as the app has it, her lines about their things are off: the plan books nothing
        let off = await ask(c, ["id": 14, "op": "speaks_first", "kind": "plan", "clock": ["mind": "2026-12-07T20:00:00", "store": 1_796_673_600],
                                "seed": 0])
        #expect(off["lines"]?.array?.isEmpty == true && off["reason"] == "event lines off", "\(off.line())")
        // round 4, the closed path opened (event_lines): kind "plan" books in one call the day's morning (a wish), its
        // evening (an ask) and the morning after, which asks nothing more (one ask per thing, both slots)
        let plan = await ask(c, ["id": 12, "op": "speaks_first", "kind": "plan", "clock": ["mind": "2026-12-07T20:00:00", "store": 1_796_673_600],
                                 "seed": 0, "event_lines": true])
        let lines = plan["lines"]?.array ?? []
        try #require(lines.count == 3, "\(plan.line())")
        #expect(lines.map { $0["kind"]?.string ?? "" } == ["morning", "follow_up", "morning"], "\(plan.line())")
        #expect(lines.map { $0["booked"]?.string ?? "" } == ["Good morning. Thinking of you today, with your job interview.",
                                                              "How did your job interview go today?", ""], "\(plan.line())")
        #expect(lines.last?["fire_at"]?.string?.hasPrefix("2026-12-09") == true)
        // what was asked before (its key): nothing asks again
        let key = lines[1]["pick"]?["key"]?.string ?? ""
        let again = await ask(c, ["id": 13, "op": "speaks_first", "kind": "follow_up", "fire_at": "2026-12-08T18:10", "asked": [.string(key)]])
        #expect(again["booked_by"] == "none" && again["reason"] == "no thread", "\(again.line())")
        #expect(mind.seen.isEmpty)
        // the closed morning gate (D-431) passes the forms as the open one does
        let open = await ask(c, ["id": 7, "op": "speaks_first", "kind": "morning", "fire_at": "2026-12-08T07:10", "seed": 0])
        let closed = await ask(c, ["id": 8, "op": "speaks_first", "kind": "morning", "fire_at": "2026-12-08T07:10", "closed_morning": true])
        #expect(closed["gate"] == "pass" && closed["booked"] == open["booked"], "\(closed.line())")
        #expect(mind.seen.isEmpty)
        let afterGates = mind.seen.count
        // the fixed check-in after a flagged turn: booked as is, her mind not run
        let fixed = await ask(c, ["id": 6, "op": "speaks_first", "kind": "check_in", "fire_at": "2026-12-08T07:10"])
        #expect(fixed["ok"] == true && fixed["ran"] == true && fixed["booked_by"] == "check_in", "\(fixed.line())")
        #expect(fixed["booked"] == .string(SpeaksFirstCheckIn.text))
        #expect(mind.seen.count == afterGates)
    }

    /// The lead's trace of run 47695050887 (dc2361a): each of the six forms her real mind said, through the eval's own
    /// channel. Where her mind answers, deed care takes the form out before any segment is returned; where the app's
    /// route books (the hands), the line is the hands' own, said because they acted, and her mind is not asked.
    /// (The `fired` op's "deed" count is phone-turn's, b51d7821.) Made-up lines.
    @Test func theSixFormsAreTakenOutOnHerPath() async {
        let forms: [(String, String, String)] = [
            // errands step 1: "put lunch with Bao on my calendar for friday" is the hands' now (they ask the time).
            // her-skills: a move is theirs too now (below); an invitation is still a calendar change her mind answers.
            ("invite Bao to the lunch on my calendar on friday", "[casual_happy]\"Done. I can't add things to your calendar, though.\"", "Done"),
            ("set a timer for 20 minutes", "[casual_happy]\"20 minutes it is.\"", "it is"),
            ("what do you think of my new jacket", "[casual_happy]\"Sure.\"", "Sure"),
            ("remind me to call mum at 6", "[casual_happy]\"Will do.\"", "Will do"),
            ("set a timer for 10 minutes", "[casual_happy]\"Got it.\"", "Got it"),
            ("set an alarm for saturday at 7", "[casual_happy]\"Alarm set for Saturday at 7.\"", "Alarm set")]
        var herPath = 0
        for (index, (his, raw, gone)) in forms.enumerated() {
            let mind = ScriptMind()
            mind.raw = raw
            let (c, _) = await channel(mind)
            _ = await ask(c, ["id": 2, "op": "start", "max_turns": 12])
            let got = await ask(c, ["id": 3, "op": "turn", "clock": ["mind": "2026-11-20T08:15:00", "store": 1_763_626_500],
                                    "seed": .number(Double(index)), "text": .string(his), "context": "[Context: time 2026-11-20T08:15]"])
            let words = (got["segments"]?.array ?? []).compactMap { $0["text"]?.string }.joined(separator: " ")
            if got["acted_by"] == "hands" {  // the hands booked it: their line is true, her mind was not asked
                #expect(mind.seen.isEmpty, "\(his): \(got.line())")
            } else {
                herPath += 1
                #expect(!mind.seen.isEmpty && !words.isEmpty && !words.lowercased().contains(gone.lowercased()), "\(his): \(words)")
            }
        }
        #expect(herPath >= 2)
        // her-skills: the move is the hands': their own true line (no calendar here to read), nothing changed, and her
        // mind, which would have said "Done", is not asked.
        let mind = ScriptMind()
        mind.raw = "[casual_happy]\"Done.\""
        let (c, _) = await channel(mind)
        _ = await ask(c, ["id": 2, "op": "start", "max_turns": 12])
        let move = await ask(c, ["id": 3, "op": "turn", "clock": ["mind": "2026-11-20T08:15:00", "store": 1_763_626_500],
                                 "seed": 0, "text": "move lunch with Bao on my calendar to friday", "context": "[Context: time 2026-11-20T08:15]"])
        let said = (move["segments"]?.array ?? []).compactMap { $0["text"]?.string }.joined(separator: " ")
        #expect(mind.seen.isEmpty && move["acted_by"] == "" && move["actions"] == [], "\(move.line())")
        #expect(!said.isEmpty && !said.contains("Done"), "\(said)")
    }

    @Test func theMindsClockIsTheRequestsMinute() async {
        let date = Channel.minute("2026-11-20T08:15:00")!
        #expect(CoreTurn.clock(date) == BrainClock(year: 2026, month: 11, day: 20, hour: 8, minute: 15))
    }
}
