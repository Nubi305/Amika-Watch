import Foundation
import Testing
@testable import AmikaCore

/// Round 20 (lead, 2026-12-06): every line of Fixtures/round20.json, the liking-word traps, gives in Swift what the learn
/// call's path gave in Python ("got", recorded by tools/round20_sets.py; the counts are held by
/// amika-brain/tests/test_round20.py). A learned like or dislike does not file when his words only state a plain fact
/// and carry no liking word (the lead's ruling (B)).
/// Made-up text only.
@Suite(.serialized)
struct MemoryRound20Tests {
    static func sets() throws -> [String: [String: [[String: Any]]]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/round20", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
    }

    @Test(arguments: ["traps", "blind_a", "blind_b"])
    func eachLineGivesWhatPythonGave(_ cls: String) throws {
        let sides = try #require(try Self.sets()[cls])
        for (side, items) in sides {
            for item in items {
                let mine = try MemoryRound18Tests.got("shapes", item)
                #expect(MemoryRound17Tests.same(mine, item["got"]!),
                        "\(cls) \(side): \(item["said"]!) gave \(MemoryRound17Tests.canon(mine)), Python \(MemoryRound17Tests.canon(item["got"]!))")
            }
        }
    }

    @Test(arguments: [
        ("He likes Easter Island.", "I'm from Easter Island.", true),
        ("He loves his dog Rex.", "My dog is called Rex.", true),
        ("He likes Easter Island.", "I\u{2019}m from Easter Island and I love it.", false),
        ("He loves fishing.", "Fishing's my thing.", false),
        ("He likes jazz.", "Do you like jazz? I live in Leeds.", true),
        ("He lives in Leeds.", "I moved to Leeds.", false),
    ])
    func unliked(_ text: String, _ said: String, _ expected: Bool) {
        #expect(MemoryRules.unliked(text, said: said) == expected)
    }
}
