import Foundation
import Testing
@testable import AmikaCore

/// Round 4's closed word lists: a UK and a US spelling are one word, an abbreviation with one meaning is that word,
/// and one with two meanings only reaches the second heading (never ticked). Every line here is made up.
@Suite("Forget: UK and US spellings and abbreviations")
struct WordFormsTests {
    typealias T = MemoryStoreForgetTests

    static func term(_ text: String) -> MemoryStore.Term? { MemoryStore.terms(text).first }

    @Test("A spelling either side of the Atlantic, and a one-meaning abbreviation, is one term")
    func oneTerm() throws {
        for (a, b) in [("grey", "gray"), ("colour", "color"), ("favourite", "favorite"), ("theatre", "theater"),
                       ("jewellery", "jewelry"), ("pyjamas", "pajamas"), ("yoghurt", "yogurt"), ("appt", "appointment"),
                       ("bday", "birthday"), ("tues", "tuesday"), ("thurs", "thursday"), ("govt", "government")] {
            #expect(Self.term(a)?.term == Self.term(b)?.term, "\(a) and \(b)")
        }
        #expect(Self.term("colours")?.term == Self.term("colors")?.term)
    }

    @Test("A two-meaning abbreviation is neither meaning, only reads as both")
    func twoMeanings() throws {
        let dr = try #require(Self.term("dr"))
        #expect(dr.term != Self.term("doctor")?.term && dr.term != Self.term("drive")?.term)
        #expect(Set(dr.readings) == Set([Self.term("doctor")!.term, Self.term("drive")!.term]))
        let st = try #require(Self.term("st"))
        #expect(Set(st.readings) == Set([Self.term("street")!.term, Self.term("saint")!.term]))
    }

    static func plan(_ fact: String, _ line: String) throws -> ForgetPlan {
        let store = try T.store(T.Clock(T.noon))
        _ = try store.learnInferred([.string(fact)], at: T.noon - 900)
        try store.addTurn(turnId: "other", userText: line, replyText: "Okay.", replyRaw: "Okay.", at: T.noon - 300)
        let key = try #require(try store.facts().first?.key)
        return try #require(try store.forgetPlan(key: key))
    }

    @Test("Forget: the other spelling is under the first heading; a two-meaning abbreviation only under the second")
    func headings() throws {
        let grey = try Self.plan("Their front door is painted grey.", "We painted the front door gray last spring.")
        #expect(grey.lines.contains { $0.text?.contains("gray") == true }, "the other spelling was not listed to go")
        let appt = try Self.plan("Their dentist appointment is on Tuesday.", "Dentist appt on tues, remind me.")
        #expect(appt.lines.contains { $0.text?.contains("appt") == true }, "the abbreviation was not listed to go")
        let drive = try Self.plan("They live on Linden Drive.", "The house on Linden Dr has a red gate.")
        #expect(!drive.lines.contains { $0.text?.contains("Linden Dr ") == true }, "a two-meaning abbreviation was ticked")
        #expect(drive.maybe.contains { $0.text?.contains("Linden Dr ") == true }, "a two-meaning abbreviation was not offered")
    }
}
