import Foundation
import Testing
@testable import AmikaCore

/// Round 15 (lead, 2026-12-06): talk is not filed as his name, home or job; each way of writing "I'm" is read; a place
/// joined by "and" keeps a name only when the name runs to the end of the clause. The same cases as
/// test_memory_life.py's round-15 tests. Made-up text only.
struct Round15WordsTests {
    static func filed(_ said: String) -> [String] {
        MemoryRules.factsFrom(said).filter { ["name", "home", "work"].contains($0.key) }.map(\.text)
    }

    /// The fresh talk set, written before the rule changed (27 of 30 were filed then): at most 1 of 30 now.
    @Test func theTalkSetIsAlmostNeverFiled() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/memory/talk", withExtension: "json"))
        let lines = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])["lines"] as? [String]
        let filed = (lines ?? []).filter { !Self.filed($0).isEmpty }
        #expect(lines?.count == 30 && filed.count <= 1, "\(filed)")
    }

    @Test(arguments: ["I'm called every name under the sun.", "My name's mud around here.", "I'm from the future, apparently.",
                      "I'm from money.", "I'm from a broken home.", "I'm from here.", "I've moved to Plan B.",
                      "I'm starting at Square One again.", "I am from time to time a bit sad.", "Call me sometime.",
                      "I live in bosnia and herzegovina."])
    func talkIsNotFiled(said: String) {
        #expect(Self.filed(said).isEmpty, "\(Self.filed(said))")
    }

    @Test(arguments: [
        ("Call me Sam.", "His name is Sam."), ("my name is sam", "His name is Sam."), ("My name is Sam Taylor.", "His name is Sam."),
        ("call me zoë please", "His name is Zoë."), ("Hi! My name is sam, by the way.", "His name is Sam."),
        ("Im from Leeds.", "He said he lives in or comes from Leeds."), ("Ive moved to Porto.", "He lives in Porto (he moved there)."),
        ("my names Tobin.", "His name is Tobin."), ("Im starting at Halden next Monday.", "He works at Halden now (a new job)."),
        ("I`m from Leeds.", "He said he lives in or comes from Leeds."), ("I´ve moved to Porto.", "He lives in Porto (he moved there)."),
        ("my name‘s Tobin.", "His name is Tobin."), ("I‘m starting at Halden next Monday.", "He works at Halden now (a new job)."),
        ("I'm from the UK.", "He said he lives in or comes from the UK."),
        ("I live in Bosnia and Herzegovina.", "He said he lives in or comes from Bosnia and Herzegovina."),
        ("I live in Leeds and Work is close.", "He said he lives in or comes from Leeds."),
        ("I've moved to Dover and The flat is tiny.", "He lives in Dover (he moved there)."),
        ("I've moved to Leeds and Nora helped.", "He lives in Leeds (he moved there)."),
        ("I've moved to Brighton and Hove and the movers come back on Friday.", "He lives in Brighton and Hove (he moved there)."),
    ])
    func whatHeSaysIsFiled(said: String, fact: String) {
        #expect(Self.filed(said) == [fact])
    }

    @Test(arguments: ["Im", "I`m", "I´m", "I‘m"])
    func plansCancelsMovesAndFeelingsTakeEachSpelling(iAm: String) {
        #expect(MemoryRules.planToday.test("\(iAm) having a scan today."))
        #expect(MemoryRules.cancel.test("\(iAm) out of the 10k."))
        #expect(MemoryRules.ongoing.test("\(iAm) moving next month."))
        #expect(MemoryRules.feelsRule.test("\(iAm) so nervous."))
        let we = iAm.replacingOccurrences(of: "I", with: "we").replacingOccurrences(of: "m", with: "re")
        #expect(MemoryRules.cancel.test("\(we) not going."))
        #expect(MemoryRules.calledOff.test("I can\(iAm.dropFirst().dropLast())t make it."))
        #expect(MemoryRules.planToday.test("Ive got my exam today."))
        #expect(!MemoryRules.ongoing.test("we were moving the sofa."))
    }
}
