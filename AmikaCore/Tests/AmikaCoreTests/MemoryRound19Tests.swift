import Foundation
import Testing
@testable import AmikaCore

/// Round 19 (lead, 2026-12-06): every line of Fixtures/round19.json, the two blind sets, gives in Swift what memory.py,
/// about_him.py and the learn call's filters gave ("got", recorded by tools/round19_sets.py; the counts are held by
/// amika-brain/tests/test_round19.py). Made-up text only.
@Suite(.serialized)
struct MemoryRound19Tests {
    static func sets() throws -> [String: [String: [[String: Any]]]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/round19", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
    }

    /// tools/round19_sets.py `got`, in Swift.
    static func got(_ cls: String, _ item: [String: Any]) throws -> Any {
        cls.hasPrefix("learn") ? try MemoryRound18Tests.got("shapes", item) : try MemoryRound17Tests.got("callme", item)
    }

    @Test(arguments: ["name_a", "name_b", "learn_a", "learn_b"])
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

    @Test func theFramesHisOwnWordsGive() {
        #expect(MemoryRules.statedName("My name is Robert but call me Bob.") == "Bob")
        #expect(MemoryRules.statedName("my name is robert but call me jake") == "Jake")
        #expect(MemoryRules.statedName("I'm Thomas, call me Tom.") == "Tom" && MemoryRules.statedName("Everyone calls me Tobin.") == "Tobin")
        #expect(MemoryRules.statedName("everyone calls me tony") == "Tony")
        for said in ["Don't call me Alex.", "Never call me Alex.", "They used to call me Alex.", "My boss said call me Alex.",
                     "tell her to call me alex", "please don't call me sam", "call me alex, would you", "Call me Sam, when you land",
                     "call me love", "call me my", "I'm called upon a lot", "i'm tired, call me later", "You said My name is Sam."] {
            #expect(MemoryRules.statedName(said) == "", "\(said)")
        }
        #expect(MemoryLearnCall.empty("The user said he likes jazz.") && MemoryLearnCall.empty("User: I hate mornings."))
        #expect(!MemoryLearnCall.empty("He mentioned Tampa.") && !MemoryLearnCall.empty("He hates small talk."))
        #expect(MemoryLearnCall.empty("His lasting like is his origin.") && !MemoryLearnCall.empty("He likes his job at the mill."))
    }

    @Test func aRefusalFilesNothingAndLeavesHisFiledName() throws {
        let store = try MemoryRound17Tests.store()
        for said in ["My name is Tobin.", "Don't call me Toby.", "my sister used to call me jojo"] { _ = try store.learnFrom(said, at: MemoryRound17Tests.at) }
        #expect(try store.facts().filter { $0.key == "name" }.map(\.text) == ["Their name is Tobin."])
    }

    @Test func aLearnedLineCarryingThePromptsWordingDropsAndAMonthIsNeverWhereHeLives() {
        for fact in ["His lasting like is his origin.", "His name will still be Tobin Vale next month.", "He likes his name.",
                     "He told me where he lives."] { #expect(MemoryLearnCall.empty(fact), "\(fact)") }
        for fact in ["He likes his job at the mill.", "He hates small talk.", "He is moving to Leeds on 2027-01-04."] {
            #expect(!MemoryLearnCall.empty(fact), "\(fact)")
        }
        for text in ["He moved to March.", "His location is March.", "He lives in May.", "He is from Sunday.", "He's from June."] {
            #expect(MemoryRules.datedPlace(text), "\(text)")
        }
        for text in ["He moved to Leeds.", "He lives in Leeds.", "He moved to Leeds in March.", "His name is Sam.", "He likes March."] {
            #expect(!MemoryRules.datedPlace(text), "\(text)")
        }
    }
}
