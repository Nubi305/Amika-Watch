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

    @Test(arguments: ["He has no pets mentioned.", "No plans with a date are mentioned.", "He has no job mentioned."])
    func whatTheExchangeDidNotSayIsNotAFact(_ fact: String) {
        #expect(MemoryLearnCall.empty(fact))
    }

    /// The lead's ruling on the round-22 empty phrases (2026-12-13): a whole empty answer is empty, a negative fact of
    /// his own is not (test_round22.py's cases).
    @Test(arguments: ["He has no pets.", "He has no siblings.", "He is not religious.", "He doesn't drink.", "He never learned to drive."])
    func aNegativeFactOfHisIsNotEmpty(_ fact: String) {
        #expect(!MemoryLearnCall.empty(fact))
        #expect(MemoryRules.words(fact).count >= 2 || MemoryRules.hisNegative.test(fact))
    }

    @Test(arguments: ["He has no pets mentioned.", "No plans with a date are mentioned.", "Pets: none mentioned.", "N/A", "None.",
                      "His job is not mentioned."])
    func aWholeEmptyAnswerIsEmpty(_ fact: String) {
        #expect(MemoryLearnCall.empty(fact))
    }

    /// memory.py `test_a_negative_line_files_only_on_his_own_word` (the lead's ruling after phone-eval's count).
    @Test(arguments: [
        ("I can't stand olives.", ["He can't stand olives.", "He does not like mushrooms."], ["He can't stand olives."]),
        ("No kids, just me and my partner.", ["He has no children."], ["He has no children."]),
        ("I don't have any pets.", ["He has no pets.", "He has no siblings."], ["He has no pets."]),
    ])
    func aNegativeLineFilesOnlyOnHisOwnWord(_ said: String, _ items: [String], _ filed: [String]) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-neg-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { 1796572800.0 },
                                    zone: TimeZone(identifier: "UTC")!)
        _ = try store.learnInferred(items.map(MemoryJSON.string), said: said)
        #expect(try store.facts().filter { $0.kind == "learned" }.map(\.text).sorted() == filed.sorted())
    }
}
