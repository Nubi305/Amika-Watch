import Foundation
import Testing
@testable import AmikaCore

// Round 4 of the independent review (docs/reviews/fable-core.md): what the judge (tools/parity-fuzz, seeds 7, 8 and 9)
// still finds in her rules after parity-guard's 10e7903. Each expectation is what Python 3.13 gives. One cause: Swift
// compares by Character, so a combining mark joins the character before it; Python compares code points.

@Suite("Review round 4: a combining mark beside a character her rules look for")
struct FableRound4ParityTests {
    /// persona.py's reply reader: "!" gives casual_happy. BrainReply.swift:90 looks for the Character "!".
    @Test("An exclamation mark with a combining mark after it still sets the tone")
    func exclamationWithAMark() {
        #expect(BrainReply.parse("Really!\u{301}").first?.tone == "casual_happy")       // Python: casual_happy
    }

    /// persona.py `resolve_emotion`: "polite/shy" is the register "polite". BrainReply.swift:49 reads the prefix
    /// "polite_" by Character, and the mark joins the "_".
    @Test("A register is read from a tag with a combining mark after its separator")
    func registerWithAMark() {
        #expect(BrainReply.resolveEmotion("[polite/\u{20E3}shy]") == "polite_neutral")  // Python: polite_neutral
    }

    /// persona.py `lean`: the Bridge's line is shortened. BrainPersona.swift:224 reads the prefix "[Context: " by
    /// Character, and a mark at the start of the first field joins the space: the line is kept whole.
    @Test("The context line is read when its first field starts with a combining mark")
    func contextLineWithAMark() {
        let line = "[Context: \u{903}time 2026-11-16t06:10]\n\nYou remember:\n- he said: \"my flight is at 9\" (2 days ago)"
        #expect(BrainContext.lean(line).1 == "\u{903}time 2026-11-16t06:10.\nYou remember:\n- he said: \"my flight is at 9\" (2 days ago)")
    }
}
