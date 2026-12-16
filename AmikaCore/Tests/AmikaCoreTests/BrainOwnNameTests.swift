import Foundation
import Testing
@testable import AmikaCore

// Her own name is not said to the person as theirs (BrainOwnName, F2-a) against amika-brain own_name.py: every row of
// the shared table (Fixtures/own_name.json) gives the same words and the same `fired`. Made-up text.
struct BrainOwnNameTests {
    @Test func everyRowOfTheTableIsTheSameInSwift() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/own_name", withExtension: "json"))
        let data = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let rows = try #require(data["rows"] as? [[String: Any]])
        #expect(rows.count >= 16)
        for row in rows {
            let text = row["text"] as? String ?? ""
            let (out, fired) = BrainOwnName.trim([BrainSegment(text, "casual_neutral")],
                                                 userName: row["user_name"] as? String ?? "", his: row["his"] as? String ?? "")
            #expect(out.map(\.text).joined(separator: " ") == row["out"] as? String, "\(text)")
            #expect(fired == row["fired"] as? Bool, "\(text)")
        }
    }

    @Test func aToneAndTheUntouchedSegmentsAreKept() {
        let segments = [BrainSegment("Ha.", "casual_laughing"), BrainSegment("Not a chance, Amika.", "casual_playful")]
        let (out, fired) = BrainOwnName.trim(segments, userName: "", his: "Can you lift my car?")
        #expect(fired)
        #expect(out == [BrainSegment("Ha.", "casual_laughing"), BrainSegment("Not a chance.", "casual_playful")])
    }

    // Through the phone's turn (BrainSession, as own_name.py is in brain.py), the persona's name not Amika.
    func session(_ reply: String) throws -> BrainSession {
        let model = ReplayModel()
        model.deltas = [reply]
        return BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                            model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
    }

    @Test func herOwnNameIsLeftOutThroughTheTurn() async throws {
        let s = try session("[casual_playful]\"Show-off, Amika.\"[casual_smile]\"Amika, that is impressive.\"")
        let r = await s.turn("I just painted the fence.", context: "")
        #expect(r.segments.map(\.text) == ["Show-off.", "That is impressive."], "\(r.segments)")
    }

    @Test func whenThePersonSaysTheirNameIsAmikaItStays() async throws {
        let s = try session("[casual_happy]\"Nice to meet you, Amika.\"")
        let r = await s.turn("My name is Amika, like you.", context: "")
        #expect(r.segments.map(\.text) == ["Nice to meet you, Amika."], "\(r.segments)")
    }
}
