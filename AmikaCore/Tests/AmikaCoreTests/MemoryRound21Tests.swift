import Foundation
import Testing
@testable import AmikaCore

/// Round 21 (lead, 2026-12-07): every line of Fixtures/round21.json, the liking traps, gives in Swift what the learn
/// call's path gave in Python ("got", recorded by tools/round21_sets.py; the counts are held by
/// amika-brain/tests/test_round21.py). A liking word counts as his only in his own frame. Made-up text only.
@Suite(.serialized)
struct MemoryRound21Tests {
    static func sets() throws -> [String: [String: [[String: Any]]]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/round21", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
    }

    @Test func eachLineGivesWhatPythonGave() throws {
        let sides = try #require(try Self.sets()["traps"])
        #expect(sides.values.map(\.count).reduce(0, +) == 85)
        for (side, items) in sides {
            for item in items {
                let mine = try MemoryRound18Tests.got("shapes", item)
                #expect(MemoryRound17Tests.same(mine, item["got"]!),
                        "\(side): \(item["said"]!) gave \(MemoryRound17Tests.canon(mine)), Python \(MemoryRound17Tests.canon(item["got"]!))")
            }
        }
    }

    @Test(arguments: [
        ("He loves gardening.", "My wife loves gardening.", true),
        ("He hates his boss.", "I don't hate my boss, he's just a lot.", true),
        ("He dislikes spicy food.", "I don't like spicy food.", false),
        ("He loves westerns.", "My dad always said 'I love a good western'.", true),
        ("He loves boats.", "Suppose I won, I'd love a boat.", true),
        ("He loves quiz nights.", "Me and the wife love a good quiz night.", false),
        ("He enjoys train journeys.", "I got the train into Harwick.", false),
        ("He is into woodworking.", "I\u{2019}m really into woodworking.", false),
        ("He loves fishing.", "Fishing's my thing.", false),
        ("He prefers walking.", "I'd rather walk than drive.", false),
        ("He loves pottery.", "I tried pottery last spring and loved it.", false),
        ("He loves the new sofa.", "I came home and my wife loves the new sofa.", true),
        ("He loves the opera.", "I, of all people, love the opera.", false),
        ("He loves karaoke.", "Honestly, if I'm honest, I love a bit of karaoke.", false),
        ("He loves golf.", "Honestly, my brother says he loves golf.", true),
        ("He loves curry.", "I always say 'I love a good curry' and I mean it.", false),
        ("He loves his old Mini.", "I've never loved a car as much as that old Mini.", false),
        ("He likes naps.", "I feel like a nap.", true),
        ("He loves football.", "I used to love football but not anymore.", true),
        ("He loves Mondays.", "I love Mondays. Just kidding.", true),
        ("He loves fishing.", "My wife thinks I love fishing, I really don't.", true),
        ("He loves the new place.", "I think I love the new place.", false),
    ])
    func likedByAnother(_ text: String, _ said: String, _ expected: Bool) {
        #expect(MemoryRules.likedByAnother(text, said: said) == expected)
    }

    @Test func anotherPersonsLikeIsNotMovedOntoThem() {
        #expect(!MemoryRules.unliked("His wife loves gardening.", said: "My wife loves gardening."))
    }
}
