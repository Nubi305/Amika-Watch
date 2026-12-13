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

    @Test("Forget: the other spelling leads the second heading (its first group); a two-meaning abbreviation is only offered")
    func headings() throws {
        let grey = try Self.plan("Their front door is painted grey.", "We painted the front door gray last spring.")
        #expect(grey.saysGroup.contains { $0.text?.contains("gray") == true }, "the other spelling was not in the first group")
        #expect(!grey.lines.contains { $0.text?.contains("gray") == true }, "a line said in other words goes by default")
        let appt = try Self.plan("Their dentist appointment is on Tuesday.", "Dentist appt on tues, remind me.")
        #expect(appt.saysGroup.contains { $0.text?.contains("appt") == true }, "the abbreviation was not in the first group")
        let drive = try Self.plan("They live on Linden Drive.", "The house on Linden Dr has a red gate.")
        #expect(!drive.saysGroup.contains { $0.text?.contains("Linden Dr ") == true }, "a two-meaning abbreviation was in the first group")
        #expect(drive.maybe.contains { $0.text?.contains("Linden Dr ") == true }, "a two-meaning abbreviation was not offered")
    }

    @Test("A name of the fact that starts a sentence inside a place's name is another name: not in the first group")
    func placeAtTheStartOfASentence() throws {
        let lane = try Self.plan("Her son is called Rowan.", "Rowan Lane is where the school bus stops now.")
        #expect(!lane.saysGroup.contains { $0.text?.hasPrefix("Rowan Lane") == true }, "a street named like him was in the first group")
        let school = try Self.plan("Her son is called Rowan.", "Rowan Hill School closed early for the snow.")
        #expect(!school.saysGroup.contains { $0.text?.hasPrefix("Rowan Hill") == true }, "a school named like him was in the first group")
        // still said: the name alone at the start of a sentence
        let alone = try Self.plan("Her son is called Rowan.", "Rowan finally learned to swim, my son is so proud.")
        #expect(alone.saysGroup.contains { $0.text?.hasPrefix("Rowan finally") == true }, "the name said alone was not in the first group")
    }
}
