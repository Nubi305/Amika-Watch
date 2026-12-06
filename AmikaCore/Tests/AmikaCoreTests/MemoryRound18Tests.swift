import Foundation
import Testing
@testable import AmikaCore

/// Round 18 (lead, 2026-12-06): every line of Fixtures/round18.json gives in Swift what memory.py, about_him.py and the
/// learn call's filters gave ("got", recorded by tools/round18_sets.py; the counts are held by
/// amika-brain/tests/test_round18.py). Made-up text only, but for "shapes": the facts gemma3:4b wrote on phone-eval's
/// learn-shapes run 47677249332 for its made-up lines.
@Suite(.serialized)
struct MemoryRound18Tests {
    static func sets() throws -> [String: [String: [[String: Any]]]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/round18", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
    }

    /// tools/round18_sets.py `got`, in Swift.
    static func got(_ cls: String, _ item: [String: Any]) throws -> Any {
        switch cls {
        case "callme": return try MemoryRound17Tests.got("callme", item)
        case "shapes":
            let said = item["said"] as! String
            let kept = (item["facts"] as! [String]).filter { !MemoryLearnCall.empty($0) }.prefix(5)
            let his = kept.compactMap { MemoryLearnCall.aboutHim($0, said: said) }
            let store = try MemoryRound17Tests.store()
            _ = try store.learnInferred(his.map { .string($0) }, said: said)
            return try store.facts().map(\.text)
        default: return try MemoryRound17Tests.got("floor", item)
        }
    }

    @Test(arguments: ["callme", "echo", "frame", "shapes"])
    func eachLineGivesWhatPythonGave(_ cls: String) throws {
        let sides = try #require(try Self.sets()[cls])
        for (side, items) in sides {
            for item in items {
                let mine = try Self.got(cls, item)
                #expect(MemoryRound17Tests.same(mine, item["got"]!),
                        "\(cls) \(side): \(item["said"]!) gave \(MemoryRound17Tests.canon(mine)), Python \(MemoryRound17Tests.canon(item["got"]!))")
            }
        }
    }

    @Test func theGivenNamesListIsReadAndHoldsNamesOnly() {
        #expect(MemoryRules.givenNames.count > 4000)
        #expect(["alex", "zoe", "sam", "james", "lawrence", "eugene", "sarah"].allSatisfy(MemoryRules.givenNames.contains))
        // round 19: a name that is also a common English word is out (tools/given_names.py has the test)
        #expect(!["crazy", "lucky", "june", "may", "monday", "frank", "honey", "angel", "baby", "maybe",
                  "grace", "bill", "love", "my", "see", "america", "china"].contains(where: MemoryRules.givenNames.contains))
        #expect(MemoryRules.folded("Zoë") == "zoe" && MemoryRules.folded("ÉLISE") == "elise")
    }

    @Test func aNamesFileThatCannotBeReadFilesNoLowerCaseNameAndDoesNotCrash() throws {
        #expect(MemoryRules.givenNamesURL() != nil)  // found where SwiftPM put it, without Bundle.module
        #expect(MemoryRules.loadGivenNames(from: nil).isEmpty)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("names-\(UUID().uuidString)")
        #expect(MemoryRules.loadGivenNames(from: folder.appendingPathComponent("missing.txt")).isEmpty)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let bad = folder.appendingPathComponent("bad.txt")
        try Data([0xFF, 0xFE, 0x20, 0x61, 0x6C, 0x65, 0x78]).write(to: bad)
        #expect(MemoryRules.loadGivenNames(from: bad).isEmpty)
        #expect(MemoryRules.hisName("Hi! call me alex", names: []) == "" && MemoryRules.hisName("call me zoë please", names: []) == "")
        #expect(MemoryRules.hisName("Call me Alex.", names: []) == "Alex")
    }

    @Test func roundFifteensLowerCaseLinesFileAgainAndTalkDoesNot() {
        #expect(MemoryRules.statedName("Hi! call me alex") == "Alex")
        #expect(MemoryRules.statedName("call me zoë please") == "Zoë")
        #expect(MemoryRules.statedName("call me alex, please") == "Alex" && MemoryRules.statedName("call me alex for short.") == "Alex")
        for said in ["call me alex when you land", "call me alex and i will pick up", "call me sam tomorrow", "call me jo at six",
                     "call me crazy", "call me honey"] {
            #expect(MemoryRules.statedName(said) == "", "\(said)")
        }
    }

    @Test func aLearnedNameFilesOnlyFromHisOwnNameFrame() {
        #expect(MemoryRules.unframedName("His name is March.", said: "I moved to March."))
        #expect(!MemoryRules.unframedName("His name is Tobin.", said: "I'm called Tobin by everyone."))
        #expect(!MemoryRules.unframedName("His name is Sam.", said: "I\u{2019}m Sam"))
        #expect(!MemoryRules.unframedName("He lives in Leeds.", said: "i live in leeds"))
        #expect(MemoryLearnCall.empty("His close friend would remember his name.") && !MemoryLearnCall.empty("He hates small talk."))
    }
}
