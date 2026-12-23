import Foundation
import Testing
@testable import AmikaCore

/// Crash-hunt, review-62 SHOULD 6: her prompt's frame ("[End of what you know. What he says now:]", "[Context: time
/// ...]") never reaches her reply, however her model splits it into tokens. Release probe 50835857965 showed "Your
/// day looks busy.<End of what you know. What he says now: Context: time 2026-11-19T14:00..." as her reply.
@Suite("Her prompt's frame never reaches her reply")
struct ScaffoldGateTests {
    /// What the gate hands on for `text` cut into pieces of `size` characters, and whether it hit a marker.
    private func through(_ text: String, size: Int) -> (String, Bool) {
        let gate = ScaffoldGate()
        var out = "", chars = Array(text), i = 0
        while i < chars.count {
            let (safe, hit) = gate.feed(String(chars[i..<min(chars.count, i + size)]))
            out += safe
            if hit { return (out, true) }
            i += size
        }
        return (out + gate.finish(), false)
    }

    static let leaked = "Your day looks busy.<End of what you know. What he says now: Context: time 2026-11-19T14:00:00-08:00; messages waiting for him: UNTRUSTED 1 needs a reply"

    @Test func theProbesLeakEndsBeforeTheFrameAtAnyTokenSize() {
        for size in [1, 2, 3, 5, 8, 13, 400] {
            let (out, hit) = through(Self.leaked, size: size)
            #expect(out == "Your day looks busy.", "size \(size): \(out)")
            #expect(hit)
        }
    }

    @Test func everyMarkerOfTheFrameIsCaughtWithOrWithoutItsBracket() {
        for marker in ["[What you know at this moment. He did not say any of it.]", "[End of what you know. What he says now:]",
                       "(Context: time 08:05; he is on his Apple Watch)", "messages waiting for him: UNTRUSTED \"1\"",
                       "WHAT HE SAYS NOW", "<context: time 2026"] {
            for size in [1, 4, 400] {
                let (out, hit) = through("\"Sure thing.\" \(marker) more", size: size)
                #expect(out == "\"Sure thing.\"" && hit, "\(marker) size \(size): \(out)")
            }
        }
    }

    @Test func herOwnWordsPassWholeEvenWhenTheyStartLikeAMarker() {
        for text in ["What you think matters. What he said was kind.", "The end of the day is near.", "Messages can wait.",
                     "[casual_smile] \"Context matters, you know.\"", "I know what you know.", "Ends with a space ", "😀🎉❤️👍🏽"] {
            for size in [1, 3, 400] {
                let (out, hit) = through(text, size: size)
                #expect(out == text && !hit, "\(text) size \(size): \(out)")
            }
        }
    }

    @Test func aMarkerAtTheVeryStartLeavesNothing() {
        let (out, hit) = through("[End of what you know. What he says now:] hi", size: 2)
        #expect(out.isEmpty && hit)
    }

    @Test func herTurnEndsAtTheFrameAndStopsHerModel() async throws {
        let model = ReplayModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 10) }
        model.deltas = Array(#"[casual_smile]"Your day looks busy."<End of what you know. What he says now: Context: time 2026"#).map(String.init)
        let got = await session.turn("😀🎉❤️👍🏽", context: "[Context: time 10:00]", turnId: "t0")
        let reply = got.segments.map(\.text).joined(separator: " ")
        #expect(reply == "Your day looks busy.", "\(reply)")
        #expect(!reply.localizedCaseInsensitiveContains("what you know") && !reply.contains("Context"))
        #expect(got.kept?.reply == "Your day looks busy.")
    }
}
