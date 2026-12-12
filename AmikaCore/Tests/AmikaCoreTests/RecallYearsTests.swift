import Foundation
import Testing
@testable import AmikaCore

/// A year said in words is read by value wherever it stands (recall_care, tests/test_recall_years.py): each text of the
/// ground on its own, and a run that is not one number read as the numbers in it. Made-up text.
@Suite("A year in words holds by value") struct RecallYearsTests {
    let line = BrainSegment("I'd rather not guess. Tell me?", "casual_neutral")

    func kept(_ reply: String, _ ground: [String]) -> Bool {
        let (out, _) = BrainRecallCare.check([BrainSegment(reply, "x")], ground: BrainRecallCare.Ground(ground), line: line)
        return out.map(\.text) == [reply]
    }

    @Test func aYearInWordsIsHeldByItsDigitsAndTheOtherWay() {
        let forms: [(Int, [String])] = [
            (1905, ["nineteen oh five", "nineteen hundred and five", "nineteen hundred five"]),
            (1984, ["nineteen eighty-four", "nineteen eighty four", "nineteen hundred and eighty-four"]),
            (2000, ["two thousand"]),
            (2009, ["two thousand and nine", "two thousand nine"]),
            (2021, ["twenty twenty-one", "two thousand and twenty-one", "twenty hundred and twenty one"]),
        ]
        for (year, words) in forms {
            for w in words {
                for frame in ["W.", "In W.", "Back in W.", "Since W.", "In W, you said.", "Since W \u{2014} and you loved it."] {
                    var reply = frame.replacingOccurrences(of: "W", with: w)
                    reply = reply.prefix(1).uppercased() + reply.dropFirst()
                    #expect(kept(reply, ["what year did i move there", "He said: \"I moved there in \(year).\""]), "\(reply)")
                }
                #expect(kept("In \(year).", ["what year did i move there", "I moved there in \(w)"]), "\(w)")
            }
        }
    }

    @Test func aYearEndingOneMessageDoesNotRunIntoTheNext() {
        let ground = ["what year did i move to tarn", "I moved to Tarn in two thousand and nine", "Nine years on, still here"]
        #expect(BrainRecallCare.Ground(ground).numbers.contains(2009))
        #expect(kept("In two thousand and nine.", ground))
    }

    @Test func aRunThatIsNotOneNumberIsReadAsTheNumbersInIt() {
        #expect(BrainRecallCare.numbers("in two thousand and nine and nine months later") == [[2009], [9]])
        #expect(!kept("Two thousand and nine and three months later.", ["what year did i move", "2009"]))
    }
}
