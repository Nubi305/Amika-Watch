import Foundation
import Testing
@testable import AmikaCore

/// A full stop mid-sentence (a title, e.g., a.m., St., No.) does not end her sentence: not for her first sentence (split
/// early) and not for the care rules' sentences (amika-brain/tests/test_sentence_stops.py). Every line is made up.
@Suite("A full stop mid-sentence does not end her sentence")
struct BrainSentenceStopsTests {
    static let whole: [(String, [String])] = [
        ("You're working under Dr. Okafor. Okafor.", ["You're working under Dr. Okafor.", "Okafor."]),
        ("Mr. and Mrs. Hale came. Fine.", ["Mr. and Mrs. Hale came.", "Fine."]),
        ("Prof. Lindqvist said so. Right?", ["Prof. Lindqvist said so.", "Right?"]),
        ("Bring snacks, e.g. dango. Fine.", ["Bring snacks, e.g. dango.", "Fine."]),
        ("Rest, i.e. sleep. Now.", ["Rest, i.e. sleep.", "Now."]),
        ("Tea vs. coffee? Tea.", ["Tea vs. coffee?", "Tea."]),
        ("Lunch at 1 p.m. sharp. Then home.", ["Lunch at 1 p.m. sharp.", "Then home."]),
        ("Meet me on St. Brigid's Road. Okay?", ["Meet me on St. Brigid's Road.", "Okay?"]),
        ("It's No. 4, the blue door. See you.", ["It's No. 4, the blue door.", "See you."]),
        ("Bread, milk, etc. and dango. Done.", ["Bread, milk, etc. and dango.", "Done."]),
        ("I woke at 6 a.m. Then I slept.", ["I woke at 6 a.m.", "Then I slept."]),
        ("No. I mean it.", ["No.", "I mean it."]),
        ("Ask the doctor. Okay?", ["Ask the doctor.", "Okay?"]),
        ("We met in Madr. Then left.", ["We met in Madr.", "Then left."]),
    ]

    @Test func theCareRulesReadHerSentencePastAMidSentenceStop() {
        for pattern in [BrainRules.daySentence, BrainRules.storySentence, BrainRules.recallNameSentence, BrainRules.canonSentence] {
            for (text, want) in Self.whole {
                #expect(pattern.finditer(text).map { ($0.group() ?? "").trimmingCharacters(in: .whitespaces) } == want, "\(text)")
            }
        }
    }

    @Test func herFirstSentenceGoesOnPastAMidSentenceStop() {
        for (text, want) in Self.whole {
            let at = BrainSegmentStream.firstSentence(text, clause: false)
            #expect(at.map { text.u16(0, $0) } == want[0], "\(text)")
        }
    }

    @Test(arguments: [1, 3, 7, 1000]) func splitFirstGivesTheWholeFirstSentence(step: Int) {
        let reply = Array(#"[casual_caring]"You're working under Dr. Okafor. Okafor.""#)
        let stream = BrainSegmentStream(splitFirst: "sentence")
        var got: [BrainSegment] = []
        for i in stride(from: 0, to: reply.count, by: step) { got += stream.feed(String(reply[i..<min(i + step, reply.count)])) }
        got += stream.finish()
        let split = ["You're working under Dr. Okafor.", "Okafor."]
        #expect(got.map(\.text) == (step < 1000 ? split : [split.joined(separator: " ")]))
    }

    @Test func dayCareLeavesOutTheWholeSentenceNotTheWordsBeforeTheTitle() {
        let day = BrainWords.stems("working")
        var (kept, fired) = BrainDayCare.repair([BrainSegment("You're working under Dr. Okafor. Want tea?", "casual_caring")], day: day, hisWords: [])
        #expect(fired && kept.map(\.text) == ["Want tea?"])
        (kept, fired) = BrainDayCare.repair([BrainSegment("Mr. Hale is working late. Want tea?", "casual_caring")], day: [], hisWords: [])
        #expect(!fired && kept.map(\.text) == ["Mr. Hale is working late. Want tea?"])
    }
}
