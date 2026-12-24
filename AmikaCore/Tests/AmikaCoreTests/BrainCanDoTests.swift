import Foundation
import Testing
@testable import AmikaCore

// Asked what she can do, she is given what she really can (BrainCanDo.swift): the table amika-brain/tests/test_can_do.py
// reads too, row for row (Fixtures/can_do/can_do.json). Made-up lines.
@Suite struct BrainCanDoTests {
    struct Row: Decodable { let text: String; let asks: Bool; let line: String }
    struct Fact: Decodable { let text: String; let fact: Bool }
    struct Table: Decodable { let rows: [Row]; let facts: [Fact] }

    @Test func everyRowOfTheTable() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/can_do/can_do", withExtension: "json"))
        let rows = try JSONDecoder().decode(Table.self, from: Data(contentsOf: url)).rows
        #expect(rows.filter(\.asks).count >= 12 && rows.filter { !$0.asks }.count >= 12)
        #expect(rows.filter { BrainCanDo.asks($0.text) != $0.asks || BrainCanDo.line($0.text) != $0.line }.map(\.text) == [])
    }

    @Test func theLineNamesOnlyWhatItWasGiven() {
        let line = BrainCanDo.line("What can you help me with?")
        #expect(BrainCanDo.standing.allSatisfy { line.contains($0) } && line.contains("Claim nothing else"))
        #expect(BrainCanDo.line("what can you do?", things: ["look at a photo he shows you"]).contains("look at a photo"))
        #expect(BrainCanDo.line("what can you do?", things: []) == "")
    }

    @Test func aQuestionAboutOneThingGetsNoLine() {
        for text in ["what can you do about this noise?", "can you help me with my homework?", "what can I do?", "hi"] {
            #expect(BrainCanDo.line(text) == "", "\(text)")
        }
    }

    @Test func askedForAFunFactSheIsToldToGiveATrueOne() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/can_do/can_do", withExtension: "json"))
        let facts = try JSONDecoder().decode(Table.self, from: Data(contentsOf: url)).facts
        #expect(facts.filter(\.fact).count >= 8 && facts.filter { !$0.fact }.count >= 8)
        #expect(facts.filter { !BrainCanDo.factLine($0.text).isEmpty != $0.fact }.map(\.text) == [])
        #expect(BrainCanDo.factLine("tell me a fun fact") == BrainCanDo.factText && BrainCanDo.factLine("that's a fun fact") == "")
    }
}
