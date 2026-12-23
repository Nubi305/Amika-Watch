import Foundation
import Testing
@testable import AmikaCore

// A plain sum they ask is worked out for her (BrainSums.swift): the table amika-brain/tests/test_sums.py reads too, row
// for row (Fixtures/sums/sums.json). Made-up lines.
@Suite struct BrainSumsTests {
    struct Row: Decodable { let text: String; let sum: String; let answer: String; let line: String }
    struct Table: Decodable { let rows: [Row] }

    @Test func everyRowOfTheTable() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/sums/sums", withExtension: "json"))
        let rows = try JSONDecoder().decode(Table.self, from: Data(contentsOf: url)).rows
        #expect(rows.count >= 70)
        let wrong = rows.filter { row in
            let got = BrainSums.worked(row.text)
            return (got?.sum ?? "") != row.sum || (got?.answer ?? "") != row.answer || BrainSums.line(row.text) != row.line
        }.map { "\($0.text) | \(String(describing: BrainSums.worked($0.text))) (want \($0.sum) = \($0.answer))" }
        #expect(wrong == [])
    }

    @Test func theSumTheirPhoneGotWrongIsWorkedOut() {
        #expect(BrainSums.worked("What is two plus two?")?.answer == "4")
        #expect(BrainSums.line("what's seven times eight?")
            == "(The sum they asked, worked out for you: 7 × 8 = 56. If you answer it, this is the answer.)")
    }

    @Test func aNumberOnlyMentionedOrALongerSumGetsNoLine() {
        for text in ["I bought a 2 x 4 plank", "it was 5 - 3 at half time", "what's 2 plus 2 plus 2 plus 2",
                     "what is 7 divided by 0", "what is 3.5 plus 2", "hi"] {
            #expect(BrainSums.line(text) == "", "\(text)")
        }
    }

    @Test func anAnswerIsWrittenOneWay() {
        #expect(BrainSums.written((5, 2)) == "2.5" && BrainSums.written((-7, 1)) == "minus 7")
        #expect(BrainSums.written((10, 3)) == "about 3.33" && BrainSums.written((21, 10)) == "2.1")
        #expect(BrainSums.written((1, 8)) == "about 0.13" && BrainSums.written((0, 1)) == "0")
    }
}
