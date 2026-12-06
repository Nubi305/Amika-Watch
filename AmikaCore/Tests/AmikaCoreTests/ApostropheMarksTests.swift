import Foundation
import Testing
@testable import AmikaCore

/// Round 15, the lead's call: every rule of her memory reads his words with their apostrophe marks straightened, at one
/// entry (MemoryRules.straight, inside PyRegex); what she keeps stays as he wrote it. The same cases as
/// test_memory_life.py. Made-up text only.
struct ApostropheMarksTests {
    static let diet = ["I can’t eat gluten.", "I can´t eat mushrooms.", "I don`t eat pork.", "I can‘t eat shellfish.", "I won´t touch dairy."]
    static let dislike = ["I can´t stand olives.", "I don`t like coriander.", "I can‘t bear raw onion.", "I don´t like mushrooms.",
                          "Cheese doesn`t agree with me."]
    static let distress = ["I can’t take it anymore.", "I don´t want to be here anymore.", "I can`t go on.", "I can‘t do this anymore.",
                           "I don´t want to live."]

    @Test(arguments: diet + dislike)
    func whatHeCannotEatIsReadWhateverMarkHeTypes(said: String) {
        #expect(MemoryRules.isDiet(said))
        #expect(MemoryRules.dietRank(said) == (Self.dislike.contains(said) ? 1 : 0))
    }

    @Test(arguments: distress)
    func wordsOfCrisisAreReadWhateverMarkHeTypes(said: String) {
        #expect(MemoryRules.distress.test(said))
    }

    @Test(arguments: ["I cant eat gluten.", "I dont eat pork.", "I wont touch dairy.", "Cheese doesnt agree with me.",
                      "I cant go on.", "I dont want to live."])
    func theSameWithoutAnApostrophe(said: String) {
        #expect(MemoryRules.isDiet(said) || MemoryRules.distress.test(said))
    }

    @Test func whatSheKeepsStaysAsHeWroteIt() {
        let work = MemoryRules.factsFrom("I work at Joe’s Café.").map(\.text)
        #expect(work.contains("About his work, he said: \"I work at Joe’s Café\""), "\(work)")
        #expect(MemoryRules.factsFrom("I can’t eat gluten.").map(\.text).contains("He said: \"I can’t eat gluten.\""))
        #expect(MemoryRules.work.search("I work at Joe’s Café")?.group(1) == "Joe’s Café")
        #expect(MemoryRules.straight("I can’t, I won´t, I don`t, I‘m, Iʼm") == "I can't, I won't, I don't, I'm, I'm")
    }
}
