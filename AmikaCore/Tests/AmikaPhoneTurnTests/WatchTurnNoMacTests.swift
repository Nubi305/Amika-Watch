import AmikaCore
import Foundation
import Testing
@testable import AmikaPhoneTurnKit

/// ways-in take 1, measured: a turn typed on the Watch, decoded as the iPhone receives it, with no Mac paired, is chosen
/// for her mind on the iPhone (WatchTurnBrain, TurnAnswerer), and her mind's turn (BrainSession on her MemoryStore, the
/// app's own pieces; a scripted model) answers it. Not measured here: WatchConnectivity and llama.cpp on a real iPhone.
@Suite struct WatchTurnNoMacTests {
    static let persona = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../amika-brain/amika_brain/persona").standardized
    static let t0: TimeInterval = 1_800_000_000

    final class ScriptMind: EvalMind {
        let name = "script"
        var asked: [[Message]] = []
        let raw = "[casual_smile]\"Pasta with whatever greens you have.\""
        func reply(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindReply {
            asked.append(messages)
            return MindReply(raw: raw, stats: ["eval_count": 7], pieces: [raw])
        }
    }

    @Test func aWatchTurnWithNoMacIsAnsweredByTheIPhonesBrain() async throws {
        // The Watch's turn, through the wire.
        let sent = WatchTurnBrain.textRequest(id: "w1", sessionId: "s1", text: "what should I cook tonight",
                                              timestamp: Self.t0, context: WatchContext())
        guard case .textRequest(let got) = try #require(WCMessage(dictionary: WCMessage.textRequest(sent).dictionary())) else {
            Issue.record("not a text request")
            return
        }
        // The iPhone's choice: no Mac ever paired, her mind ready.
        let away = WatchTurnBrain.macAway(paired: false, lite: LiteSwitch(), herMindReady: true, now: Self.t0)
        let answerer = TurnAnswerer.decide(setting: .auto, need: nil, herMindReady: true, liteAvailable: true, macAway: away,
                                           speed: BrainSpeed(), now: Self.t0)
        #expect(got.streams && answerer.choice.brain == .iPhone && answerer.mind == .her)

        // Her mind's turn on the iPhone answers it.
        let mind = ScriptMind()
        var pieces = Channel.Pieces.core
        pieces.mind = { _, _ in mind }
        let c = Channel(pieces: pieces)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("watch-no-mac-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let open: JSON = ["id": 1, "op": "open", "persona": ["user_name": "Sam", "city": "Portland", "folder": nil,
                                                             "shipped": .string(Self.persona.path)],
                          "variant": ["name": "shipped", "options": [:], "mind": [:]], "model": "m",
                          "num_ctx": 4096, "mind_url": "", "store": .string(dir.appendingPathComponent("memory.sqlite").path)]
        #expect(await answer(c, open)["ok"] == true)
        #expect(await answer(c, ["id": 2, "op": "start", "max_turns": 4])["ok"] == true)
        let reply = await answer(c, ["id": 3, "op": "turn", "clock": ["mind": "2027-01-15T18:00:00", "store": .number(Self.t0)],
                                     "seed": 7, "text": .string(got.text), "context": "[Context: time 2027-01-15T18:00]"])
        print("MEASURE ways-in take1 watch-no-mac brain=\(answerer.choice.brain) mind=\(answerer.mind.map { "\($0)" } ?? "none") reply=\(reply["segments"]?.array?.first?["text"]?.string ?? "")")
        #expect(reply["ok"] == true && reply["error"] == "", "\(reply.line())")
        #expect(reply["segments"]?.array?.first?["text"] == "Pasta with whatever greens you have.")
        #expect(mind.asked.last?.last?.content.contains("what should I cook tonight") == true)
    }
}
