import Foundation
import Testing
@testable import AmikaCore

/// Round 23 (lead, item 2): every line of Fixtures/round23.json, the denial traps, gives in Swift what the learn call's
/// path gave in Python ("got", recorded by tools/round23_sets.py; the counts are held by
/// amika-brain/tests/test_round23.py). A like he takes back in a closed form does not file; a dislike he states after
/// it does. Made-up text only.
@Suite(.serialized)
struct MemoryRound23Tests {
    static func sets() throws -> [String: [String: [[String: Any]]]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/round23", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
    }

    @Test func eachLineGivesWhatPythonGave() throws {
        let sides = try #require(try Self.sets()["traps"])
        #expect(sides.values.map(\.count).reduce(0, +) == 22)
        for (side, items) in sides {
            for item in items {
                let mine = try MemoryRound18Tests.got("shapes", item)
                #expect(MemoryRound17Tests.same(mine, item["got"]!),
                        "\(side): \(item["said"]!) gave \(MemoryRound17Tests.canon(mine)), Python \(MemoryRound17Tests.canon(item["got"]!))")
            }
        }
    }

    @Test(arguments: [
        ("He enjoys queuing.", "Oh I just adore queuing, not.", true),
        ("He loves cleaning the oven.", "I love cleaning the oven. Kidding!", true),
        ("He adores drawing.", "Back in school I adored drawing, but that's long gone.", true),
        ("He is big on cricket.", "I used to be big on cricket, long gone now.", true),
        ("He loves stamps.", "I loved stamps, but not anymore.", true),
        ("He hates mowing the lawn.", "I love mowing the lawn, just kidding, I hate it.", false),
        ("He loves mowing the lawn.", "I love mowing the lawn, just kidding, I hate it.", true),
        ("He can't stand washing up.", "I adore washing up, joking, I can't stand it.", false),
        ("He hates the bus.", "I love the bus. Kidding.", true),
        ("He loves sea fishing.", "Kidding aside, I really love sea fishing.", false),
        ("He loves a long bath.", "No kidding, I love a long bath.", false),
        ("He loves his new bike.", "My old bike is long gone, but I love the new one.", false),
        ("He loves joking around.", "I love joking around with my mates.", false),
    ])
    func likedByAnother(_ text: String, _ said: String, _ expected: Bool) {
        #expect(MemoryRules.likedByAnother(text, said: said) == expected)
    }
}
