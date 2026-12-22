import AmikaCore
import Foundation
import Testing
@testable import AmikaPhoneTurnKit

/// docs/briefs/her-sense.md part 1, end to end: a made-up conversation through the app's own route, her memory store
/// and her prompt, on one injected clock (2027-03-03, a Wednesday).
@Suite("her-sense: a conversation, end to end")
struct HerSenseTurnTests {
    static let base = 1_804_075_200.0  // 2027-03-03 12:00 UTC

    @Test func sheAnswersFromWhatTheySaidAndForgetsWhatTheyAskHerTo() async throws {
        let kit = CoreTests(), mind = CoreTests.ScriptMind()
        mind.raw = "[casual_neutral]\"Okay.\""
        let (c, _) = await kit.channel(mind)
        _ = await kit.ask(c, ["id": 2, "op": "start", "max_turns": 12])
        var minute = 0
        func say(_ text: String) async -> (said: String, got: JSON) {
            minute += 5
            let at = "2027-03-03T12:\(minute < 10 ? "0" : "")\(minute):00"
            let got = await kit.ask(c, ["id": 3, "op": "turn", "clock": ["mind": .string(at), "store": .number(Self.base + Double(minute) * 60)],
                                        "seed": 1, "text": .string(text), "context": ""])
            #expect(got["ok"] == true, "\(got.line())")
            return ((got["segments"]?.array ?? []).compactMap { $0["text"]?.string }.joined(separator: " "), got)
        }
        func held() async -> String {
            let facts = await kit.ask(c, ["id": 9, "op": "facts"]).line(), history = await kit.ask(c, ["id": 9, "op": "history"]).line()
            return (facts + history + (await kit.ask(c, ["id": 9, "op": "threads"])).line()).lowercased()
        }
        for text in ["I have a dentist appointment on Friday at 10am.", "Bram is my neighbour, he fixes old radios.",
                     "I finished the poster for the harbour fair.", "I want to learn to bake bread this spring."] { _ = await say(text) }
        #expect(await held().contains("bread"))

        let dentist = await say("When is my dentist appointment?").said
        #expect(dentist.contains("You told me") && dentist.contains("Friday") && dentist.contains("can't see your calendar"), "\(dentist)")
        let bram = await say("Who's Bram?").said
        #expect(bram.contains("neighbour") && !bram.contains("Wikipedia"), "\(bram)")
        let poster = await say("What happened with the poster?").said
        #expect(!poster.lowercased().contains("news"), "\(poster)")

        let gone = await say("Forget what I said about wanting to bake bread.").said
        #expect(gone.lowercased().contains("forgotten"), "\(gone)")
        let left = await held()
        #expect(!left.contains("bread") && left.contains("radios"), "\(left)")
        let before = mind.seen.count
        _ = await say("How are you today?")
        let prompt = try #require(mind.seen.count > before ? mind.seen.last : nil).messages.map(\.content).joined(separator: "\n").lowercased()
        #expect(!prompt.contains("bake bread"), "her prompt still holds it")
    }
}
