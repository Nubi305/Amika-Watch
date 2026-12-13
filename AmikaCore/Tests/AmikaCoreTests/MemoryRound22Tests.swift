import Foundation
import Testing
@testable import AmikaCore

/// Round 22 (lead, 2026-12-07): every line of Fixtures/round22.json, the groundedness traps and the free learn model's
/// own facts, gives in Swift what the learn call's path gave in Python ("got", recorded by tools/round22_sets.py; the
/// counts are held by amika-brain/tests/test_round22.py). Round 22's veto is out (lead's ruling, 2026-12-13); the
/// fixture holds the learn path's answers without it. Made-up text only.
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

    @Test(arguments: ["He has no pets mentioned.", "No plans with a date are mentioned.", "He has no job mentioned.", "He has no pets."])
    func whatTheExchangeDidNotSayIsNotAFact(_ fact: String) {
        #expect(MemoryLearnCall.empty(fact))
    }
}
