import Foundation
import Testing
@testable import AmikaCore

/// memory-max step 6: a person's page on the memory screen, and the statements the routines worker reads. Made up.
@Suite("What she remembers: a person's page, and what they told her")
struct MemoryPeopleTests {
    typealias F = MemoryStoreForgetTests

    static func page(_ lines: [String], of name: String) throws -> [String] {
        let store = try F.store(F.Clock(F.noon))
        for (i, line) in lines.enumerated() { try F.say(store, "p\(i)", line, at: F.noon - Double(1000 * (lines.count - i))) }
        let entries = try store.entries()
        let person = try #require(entries.first { $0.kind == "person" && $0.person == name }, "\(entries.map(\.text))")
        return MemoryScreen.about(person, in: entries).map { MemoryRules.unwrapped($0.text) }
    }

    @Test("Found by name and by what they are, the latest first; nobody else's thing is among them")
    func byNameAndRole() throws {
        let page = try Self.page(["My sister Wren plays the cello.", "My sister's got a red estate car.", "My brother Tobin keeps ferrets.",
                                  "Wren's moving to Leith in the spring.", "I saw a wren on the fence."], of: "Wren")
        #expect(page.first?.contains("Leith") == true, "\(page)")
        #expect(page.contains { $0.contains("red estate") }, "\(page)")
        #expect(!page.contains { $0.contains("ferrets") || $0.contains("fence") }, "\(page)")
    }

    @Test("With two sisters, 'my sister' is neither's: only the name counts")
    func twoSisters() throws {
        let lines = ["My sister Wren plays the cello.", "My sister Isla keeps bees.", "My sister's got a red estate car."]
        for name in ["Wren", "Isla"] {
            let page = try Self.page(lines, of: name)
            #expect(!page.contains { $0.contains("red estate") }, "\(name): \(page)")
        }
    }

    @Test("A name with an accent is found; a row that is no person's has no page")
    func accentAndNoPerson() {
        func entry(_ key: String, _ kind: String, _ text: String, person: String? = nil) -> MemoryEntry {
            MemoryEntry(key: key, kind: kind, text: text, at: 1, eventOn: nil, person: person, source: "rules", said: nil, saidAt: nil)
        }
        let zoe = entry("person:zoë", "person", "Zoë is his aunt.", person: "Zoë")
        let line = entry("a", "said", "He said: \"Zoë's, the bakery, opens at six.\"")
        #expect(MemoryScreen.about(zoe, in: [zoe, line]) == [line])
        #expect(MemoryScreen.about(line, in: [zoe, line]).isEmpty)
    }

    @Test("Statements are their own words with the turn they came from; a late flag takes them away")
    func statements() throws {
        let store = try F.store(F.Clock(F.noon))
        try F.say(store, "s1", "I water the ferns every Sunday morning.", at: F.noon - 90000)  // the day before: a flag takes back what was said just before it
        try F.say(store, "s2", "I walk the dog along the canal before work.", at: F.noon - 2000)
        try store.learn(key: "life:guess", kind: "learned", text: "He likes the canal.", at: F.noon - 1000)
        let all = try store.statements()
        #expect(all.map(\.turnId) == ["s1", "s2"], "\(all)")
        #expect(all.first?.text == "I water the ferns every Sunday morning.")
        #expect(try store.statements(after: F.noon - 2500).map(\.turnId) == ["s2"])
        _ = try store.flagTurn(turnId: "s2")
        #expect(try store.statements().map(\.turnId) == ["s1"])
    }
}
