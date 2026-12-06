import Foundation
import Testing
@testable import AmikaPhoneTurnKit

/// The character eval's channel (brains.py's PROTOCOL) on the Swift side: each op, the clock and seed every request
/// carries, errors kept to the request that caused them, and the stub pieces doing what they say.
@Suite struct ChannelTests {
    final class RecordingMind: EvalMind {
        let name = "recording"
        var seen: [(messages: [Message], seed: Int, options: [String: JSON])] = []
        var fail = false
        func reply(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindReply {
            seen.append((messages, seed, options))
            if fail { throw MindError("the model is gone") }
            return MindReply(raw: "[casual_smile]\"Pepper, obviously.\"[casual_neutral]\"Tea?\"",
                             stats: ["eval_count": 7, "prompt_eval_count": 300])
        }
    }

    func temp() -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("phone-turn-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func channel(_ mind: RecordingMind) -> Channel {
        var pieces = Channel.Pieces.stubs
        pieces.mind = { _, _ in mind }
        return Channel(pieces: pieces)
    }

    func ask(_ c: Channel, _ request: JSON) -> JSON {
        let (answer, _) = c.handle(request.line())
        return answer
    }

    func open(_ c: Channel, _ dir: URL, persona: URL? = nil) {
        let opened = ask(c, ["id": 1, "op": "open", "persona": ["user_name": "Sam", "city": "Portland",
                                                               "folder": persona.map { JSON.string($0.path) } ?? nil],
                            "variant": ["name": "shipped", "options": ["top_k": 20], "mind": [:]], "model": "test",
                            "num_ctx": 4096, "mind_url": "echo", "store": .string(dir.appendingPathComponent("memory.json").path)])
        #expect(opened["ok"] == true)
    }

    @Test func helloSaysTheProtocolAndThatThePiecesAreStubs() {
        let c = Channel()
        let hello = ask(c, ["id": 7, "op": "hello"])
        #expect(hello["id"] == 7 && hello["ok"] == true && hello["brain"] == "swift")
        #expect(hello["protocol"]?.int == Channel.protocolVersion)
        let dir = temp()
        open(c, dir)
        let started = ask(c, ["id": 2, "op": "start", "max_turns": 12, "learn": false, "preread": false])
        #expect(started["max_turns"]?.int == 12)
        #expect(started["pieces"]?["turn"]?.string?.contains("stub") == true)
        #expect(ask(c, ["id": 3, "op": "hello"])["pieces"]?["memory"]?.string?.contains("stub") == true)
        // the stub turn has no learn call: learn on is refused, never run as off
        let learnOn = ask(c, ["id": 4, "op": "start", "learn": true])
        #expect(learnOn["ok"] == false && learnOn["error"]?.string?.contains("no learn call") == true, "\(learnOn.line())")
    }

    @Test func aTurnUsesTheClockTheSeedAndRecallAndIsArchived() {
        let mind = RecordingMind()
        let c = channel(mind)
        let dir = temp()
        open(c, dir)
        #expect(ask(c, ["id": 2, "op": "learn", "key": "seeded:0", "kind": "said", "text": "His dog is called Pepper.", "at": 1000])["ok"] == true)
        _ = ask(c, ["id": 3, "op": "start", "max_turns": 12])
        let got = ask(c, ["id": 4, "op": "turn", "clock": ["mind": "2026-11-20T08:15:00", "store": 1_763_626_500],
                          "seed": 4242, "text": "What's my dog called again?", "context": "[Context: time 2026-11-20T08:15]",
                          "note": false])
        #expect(got["ok"] == true && got["error"] == "")
        #expect(got["segments"] == [["text": "Pepper, obviously.", "tone": "casual_smile"], ["text": "Tea?", "tone": "casual_neutral"]])
        #expect(got["stats"]?["eval_count"] == 7)
        #expect(mind.seen.last?.seed == 4242 && mind.seen.last?.options["top_k"] == 20)
        let last = mind.seen.last?.messages.last?.content ?? ""
        #expect(last.contains("[Context: time 2026-11-20T08:15]") && last.contains("His dog is called Pepper."))
        #expect(last.contains("Friday 08:15") && last.hasSuffix("What's my dog called again?"))
        #expect(got["prompt"]?.array?.count == mind.seen.last?.messages.count)
        let counts = ask(c, ["id": 5, "op": "counts"])["counts"]
        #expect(counts?["turns"] == 1 && counts?["facts"] == 1)
        // the next turn has it as history
        _ = ask(c, ["id": 6, "op": "turn", "text": "And the cat?", "context": "", "note": false])
        #expect(mind.seen.last?.messages.dropFirst().first?.content == "What's my dog called again?")
    }

    @Test func archiveLearnsWhatHisWordsStateAndDeleteAllForgetsIt() {
        let c = channel(RecordingMind())
        let dir = temp()
        open(c, dir)
        _ = ask(c, ["id": 2, "op": "start"])
        _ = ask(c, ["id": 3, "op": "archive", "clock": ["store": 500], "turn_id": "told-1", "user": "My sister is called Ines.",
                    "reply": "Ines. Noted.", "raw": "[casual_neutral]\"Ines. Noted.\""])
        let facts = ask(c, ["id": 4, "op": "facts"])["facts"]?.array ?? []
        #expect(facts.map { $0["text"] } == ["His sister is called Ines."])
        #expect(facts.first?["at"] == 500)
        #expect(ask(c, ["id": 5, "op": "recall", "text": "Who is my sister?", "max_turns": 12, "mark": false])["block"]?
            .string?.contains("His sister is called Ines.") == true)
        #expect(ask(c, ["id": 6, "op": "learn_from", "text": "My cat is named Tofu."])["count"] == 1)
        let deleted = ask(c, ["id": 7, "op": "delete_all"])
        #expect(deleted["deleted"]?["facts"] == 2 && deleted["deleted"]?["turns"] == 1)
        #expect(ask(c, ["id": 8, "op": "counts"])["counts"]?["facts"] == 0)
        #expect(ask(c, ["id": 9, "op": "recall", "text": "Who is my sister?"])["block"] == "")
    }

    @Test func theStoreOutlivesTheProcessAsTheSqliteFileDoes() {
        let dir = temp()
        let first = channel(RecordingMind())
        open(first, dir)
        _ = ask(first, ["id": 2, "op": "add_turn", "turn_id": "seed-0", "user": "Hi", "reply": "Hi.", "raw": "Hi.", "kind": "talk", "at": 10])
        _ = ask(first, ["id": 3, "op": "close_store"])
        let second = channel(RecordingMind())
        open(second, dir)
        #expect(ask(second, ["id": 2, "op": "counts"])["counts"]?["turns"] == 1)
    }

    @Test func aFailingMindFailsThatTurnOnlyAndUnknownOpsAreRefused() {
        let mind = RecordingMind()
        mind.fail = true
        let c = channel(mind)
        open(c, temp())
        _ = ask(c, ["id": 2, "op": "start"])
        let got = ask(c, ["id": 3, "op": "turn", "text": "Hi", "context": ""])
        #expect(got["ok"] == true && got["error"]?.string?.contains("the model is gone") == true && got["segments"] == [])
        #expect(ask(c, ["id": 4, "op": "fired"]).object?.keys.filter { Channel.firedNames.contains($0) }.count == Channel.firedNames.count)
        let refused = ask(c, ["id": 5, "op": "dance"])
        #expect(refused["ok"] == false && refused["id"] == 5)
        #expect(Channel().handle("not json").0["ok"] == false)
        #expect(ask(Channel(), ["id": 6, "op": "turn", "text": "Hi"])["ok"] == false)  // before open/start
    }

    @Test func runAnswersEachLineInOrderUntilBye() throws {
        let hello: JSON = ["id": 1, "op": "hello"], bye: JSON = ["id": 2, "op": "bye"], late: JSON = ["id": 3, "op": "hello"]
        var lines = [hello.line(), "", bye.line(), late.line()]
        var out: [String] = []
        Channel().run(read: { lines.isEmpty ? nil : lines.removeFirst() }, write: { out.append($0) })
        #expect(out.count == 2)
        #expect(try JSON.parse(out[1])["id"] == 2)
    }

    @Test func personaFilesAreHerSystemMessageAndTagsAreHerSegments() throws {
        let persona = temp()
        try "You are Amika.".write(to: persona.appendingPathComponent("character.md"), atomically: true, encoding: .utf8)
        try "Not her.".write(to: persona.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        let mind = RecordingMind()
        let c = channel(mind)
        open(c, temp(), persona: persona)
        _ = ask(c, ["id": 2, "op": "start"])
        _ = ask(c, ["id": 3, "op": "turn", "text": "Hi", "context": "[Context: x]"])
        let system = mind.seen.last?.messages.first?.content ?? ""
        #expect(system.hasPrefix("You are Amika.") && !system.contains("Not her.") && system.contains("Sam calls you Amika"))
        #expect(StubTurn.segments("no tags here").map(\.text) == ["no tags here"])
        #expect(StubTurn.segments("[sad]\"\"").isEmpty)
    }

    @Test func llamaServerGetsHerMessagesSeedAndOptionsAndItsAnswerReadsAsOllamas() throws {
        let body = LlamaServerMind.body([Message(role: "user", content: "Hi")], seed: 9, options: ["num_predict": 60, "top_p": 0.9, "nope": 1])
        #expect(body["seed"] == 9 && body["max_tokens"] == 60 && body["top_p"] == 0.9 && body["nope"] == nil)
        #expect(body["temperature"] == 0.8 && body["top_k"] == 64 && body["messages"] == [["role": "user", "content": "Hi"]])
        #expect(body["model"] == nil && LlamaServerMind.body([], seed: 1, options: [:], model: "gemma3:4b")["model"] == "gemma3:4b")
        let reply = try LlamaServerMind.read(["choices": [["message": ["content": "[happy]\"Hi!\""]]],
                                              "usage": ["completion_tokens": 4, "prompt_tokens": 812],
                                              "timings": ["predicted_ms": 120.5, "prompt_ms": 900, "prompt_n": 12]])
        #expect(reply.raw == "[happy]\"Hi!\"" && reply.stats["eval_count"] == 4 && reply.stats["prompt_eval_count"] == 812)
        #expect(reply.stats["eval_duration"] == 120_500_000 && reply.stats["prompt_eval_duration"] == 900_000_000)
        #expect(throws: MindError.self) { try LlamaServerMind.read(["error": "no"]) }
        // its scores must never pass for the phone's: the name (the run's meta pieces.mind) says so
        let name = LlamaServerMind(baseURL: URL(string: "http://127.0.0.1:8080")!, model: "her.gguf").name
        #expect(name.contains("one-pass prefill") && name.contains("not the phone's engine path"))
    }

    @Test func aMindThatIsNotThereIsAnErrorNotAHang() {
        let mind = LlamaServerMind(baseURL: URL(string: "http://127.0.0.1:9")!, model: "x", timeout: 5)
        #expect(throws: MindError.self) { try mind.reply([Message(role: "user", content: "Hi")], seed: 1, options: [:]) }
    }
}
