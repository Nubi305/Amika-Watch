import Foundation
import Testing
@testable import AmikaCore

// Round 3 of the independent review (docs/reviews/fable-core.md): parity-guard's fix (PyPattern) read against Python.
// Each expectation is what Python 3.13's `re` gives for the same pattern and text. Every line of text is made up.

@Suite("Review round 3: Python's IGNORECASE inside a pattern, (?i:...)")
struct FableRound3ParityTests {
    /// PyPattern gives Python's IGNORECASE (i with ı and İ; no full case folding of a literal run) only when the
    /// whole pattern has the flag. The rules that scope it with `(?i:...)` are copied to ICU as they are.
    @Test("An inline (?i:...) group matches as Python's does")
    func inlineIgnoreCaseIsPythons() {
        #expect(PyRe(#"\b(?i:i)(?:'ve| have)?\s+moved"#).found("ı have moved"))       // Python: True
        #expect(PyRe(#"\b(?i:i)(?:'ve| have)?\s+moved"#).found("İ have moved"))       // Python: True
        #expect(!PyRe(#"(?i:my\s+sister)"#).found("my si\u{FB06}er"))                 // Python: False (ﬆ is not "st")
        #expect(!PyRe(#"(?i:my\s+boss)"#).found("my bo\u{DF}"))                       // Python: False (ß is not "ss")
        #expect(!PyRe(#"(?i:\bfine\b)"#).found("\u{FB01}ne"))                         // Python: False (ﬁ is not "fi")
    }

    /// The same through her rules: recall_care.py `people` (BrainRules.recallPerson) and memory.py's "I moved to".
    @Test("Her rules that use (?i:...) agree with Python on these letters")
    func herRulesAgree() {
        #expect(BrainRecallCare.people(["my bo\u{DF} Kara rang"]).isEmpty)            // Python: frozenset()
        #expect(MemoryRules.moved.search("\u{131} have moved to Lisbon") != nil)      // Python: a match
    }

    /// What the judge still finds after the fix (tools/parity-fuzz, seed 7 and a fresh seed 8), one case of each
    /// kind that touches her rules: a combining mark after "?" hides the question mark from Swift (a Character, not a
    /// code point), and U+0345 beside "AI" changes her honest line.
    @Test("A combining mark after the last character does not change what her rules read")
    func aMarkAfterTheQuestionMark() {
        #expect(BrainDayCare.asksHer("What do you do at night?\u{301}"))                // Python: True
        #expect(BrainRecallCare.asks("What's my brother's name?\u{301}"))               // Python: True
        #expect(Honesty.line(for: "\u{2029}AI\u{345}!?") == "Yes, I'm an AI. Your AI companion, and still me.")  // Python's
    }
}
