import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core round 18 (parity-guard 1684d901): lower-case "call me <name>" from the list of given names.
/// Each line is talk, or names someone he does not want to be called; none may give his name. Made-up text only.
@Suite struct FableRound18NameTests {
    // 18-1. He says what not to call him, or what he used to be called.
    @Test(arguments: ["don't call me kevin", "never call me susan", "please don't call me anna", "do not call me bob",
                      "nobody should call me dave", "they used to call me linda", "don't call me kevin, call me kev"])
    func aNameHeRefusesIsNotHisName(_ said: String) { #expect(MemoryRules.statedName(said) == "") }

    // 18-2. Someone else's words, with no quote marks: it is their name.
    @Test(arguments: ["my new boss said call me dave", "she said call me will", "then she says call me maria",
                      "the vet said call me tom", "his email said please call me john", "my date said call me anna"])
    func whatSomeoneElseSaidIsNotHisName(_ said: String) { #expect(MemoryRules.statedName(said) == "") }

    // 18-3. "call me" as a telephone call: the word after it is who he is talking to, or a list word that is no name here.
    @Test(arguments: ["call me will, would you", "call me love, when you can", "call me love", "call me winter, I'll be back by then",
                      "call me austin, texas", "call me paris, france next", "call me my", "call me see"])
    func aCallOnThePhoneIsNotHisName(_ said: String) { #expect(MemoryRules.statedName(said) == "") }

    // Older than this sha (the same at the lead 64b476c3), with a capital: written down here because 18-1 and 18-2 widen it.
    @Test(arguments: ["Don't call me Kevin.", "Never call me Susan.", "They used to call me Linda.", "The vet said call me Tom."])
    func theSameWithACapital(_ said: String) { #expect(MemoryRules.statedName(said) == "") }
}
