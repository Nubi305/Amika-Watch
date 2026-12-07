import Foundation
import Testing
@testable import AmikaCore

/// Round 22 (lead, 2026-12-07): every line of Fixtures/round22.json, the groundedness traps and the free learn model's
/// own facts, gives in Swift what the learn call's path gave in Python ("got", recorded by tools/round22_sets.py; the
/// counts are held by amika-brain/tests/test_round22.py). A learned line is his only when it is grounded in his own
/// words of that exchange. Made-up text only.
@Suite(.serialized)
struct MemoryRound22Tests {
    static func sets() throws -> [String: [String: [[String: Any]]]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/round22", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
    }

    @Test func eachLineGivesWhatPythonGave() throws {
        let sets = try Self.sets()
        #expect(sets.values.flatMap(\.values).map(\.count).reduce(0, +) == 79)
        for (cls, sides) in sets {
            for (side, items) in sides {
                for item in items {
                    let mine = try MemoryRound18Tests.got("shapes", item)
                    #expect(MemoryRound17Tests.same(mine, item["got"]!),
                            "\(cls)/\(side): \(item["said"]!) gave \(MemoryRound17Tests.canon(mine)), Python \(MemoryRound17Tests.canon(item["got"]!))")
                }
            }
        }
    }

    @Test(arguments: [
        ("He works as an accountant.", "I fixed the shed door this morning.", true),
        ("He loves risotto.", "Not sure what to cook tonight.", true),
        ("His sister lives in Canada.", "My sister rang.", true),
        ("He plays the piano in a jazz band.", "I play the piano a bit.", true),
        ("His favourite author is Tove Arnesen.", "What should I read?", true),
        ("His brother Kofi lives in Bristol.", "My brother Kofi lives in Bristol.", false),
        ("He is flying to Oslo on 2026-12-14.", "I fly to Oslo on the 14th.", false),
        ("He has plans on 2026-12-12.", "Got plans on Saturday the 12th.", false),
        ("He is from Saint-\u{00C9}tienne.", "I'm from Saint-\u{00C9}tienne originally.", false),
        ("His friend O\u{2019}Rourke is a builder.", "My mate O'Rourke is a builder.", false),
        ("He enjoys running.", "I love to run.", false),
        ("He hates hot weather.", "The heat kills me.", true),
    ])
    func ungrounded(_ text: String, _ said: String, _ expected: Bool) {
        #expect(MemoryRules.ungrounded(text, said: said) == expected)
    }

    @Test(arguments: ["He has no pets mentioned.", "No plans with a date are mentioned.", "He has no job mentioned.", "He has no pets."])
    func whatTheExchangeDidNotSayIsNotAFact(_ fact: String) {
        #expect(MemoryLearnCall.empty(fact))
    }
}
