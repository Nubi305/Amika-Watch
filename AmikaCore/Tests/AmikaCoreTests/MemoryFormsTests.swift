import Foundation
import Testing
@testable import AmikaCore

// One form for a written value (MemoryForms.swift): the table tests amika-brain/amika_brain/forms.py reads too, row
// for row (Fixtures/forms/forms.json). Made-up text.
@Suite struct MemoryFormsTests {
    struct Row: Decodable { let text: String; let normalize: String; let forms: [String] }
    struct Table: Decodable { let rows: [Row] }

    @Test func everyRowOfTheTable() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/forms/forms", withExtension: "json"))
        let rows = try JSONDecoder().decode(Table.self, from: Data(contentsOf: url)).rows
        #expect(rows.count >= 150)
        let wrong = rows.filter { MemoryForms.normalize($0.text) != $0.normalize || MemoryForms.forms($0.text) != $0.forms }
            .map { "\($0.text) | \(MemoryForms.normalize($0.text)) | \(MemoryForms.forms($0.text)) (want \($0.forms))" }
        #expect(wrong == [])
    }

    @Test func theFormsTheReviewerNamedMeet() {
        let same = [("thirty-eight", "38"), ("52,000", "52k"), ("$52,000", "52 grand dollars"), ("lands at 7:30pm", "lands at 19:30"),
                    ("March 12", "the 12th of March"), ("70 kilos", "70kg"), ("twenty milligrams", "20mg"),
                    ("She is vegan.", "no animal products"), ("the telly", "the television")]
        for (a, b) in same { #expect(MemoryForms.forms(a) == MemoryForms.forms(b), "\(a) / \(b)") }
    }

    @Test func aTimeOrDateWrittenEitherWayReadsBothWays() {
        #expect(MemoryForms.forms("at 7:30") == ["t~7:30"] && MemoryForms.readings("t~7:30") == ["t:7:30", "t:19:30"])
        #expect(MemoryForms.readings("t~12:30") == ["t:0:30", "t:12:30"])
        #expect(MemoryForms.forms("3/12") == ["d~3/12"] && MemoryForms.readings("d~3/12") == ["d:3-12", "d:12-3"])
        #expect(MemoryForms.forms("25/12") == ["d:12-25"] && MemoryForms.readings("t:19:30") == ["t:19:30"])
    }

    @Test func numbersAreWrittenOneWay() {
        #expect(MemoryForms.canonNumber("7.50") == "7.5" && MemoryForms.canonNumber("007") == "7")
        #expect(MemoryForms.canonNumber("1.5", 3) == "1500" && MemoryForms.canonNumber("0.50") == "0.5")
        #expect(MemoryForms.canonNumber("2", 6) == "2000000")
    }
}
