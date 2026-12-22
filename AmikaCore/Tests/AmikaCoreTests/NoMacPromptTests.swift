import Foundation
import Testing
@testable import AmikaCore

// review-56: with no Mac paired, her instructions on the iPhone (Lite and her own mind) never tell the model there is
// a Mac, asleep or to do things from, and call the person they/them (R-2201). A model's words are never swapped
// afterwards, so the prompt is what has to be right. With a Mac paired, the words are as they were.

@Suite("Her instructions with no Mac (review-56)")
struct NoMacPromptTests {
    static let full = LiteContext(time: "made-up time", device: "watch", quietHours: true, healthContextEnabled: true,
                                  heartRate: 70, stepsToday: 1000, workoutActive: true, digestSummary: "2 made-up messages",
                                  digestAge: "as of made-up time", lastLookDescription: "a made-up desk")

    static func noMac(_ c: LiteContext = full) -> LiteContext {
        var c = c
        c.macPaired = false
        return c
    }

    static let he = try! NSRegularExpression(pattern: #"\b(?:he|his|him|he's)\b"#, options: [.caseInsensitive])
    static func saysHe(_ text: String) -> Bool {
        he.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    @Test func liteWithNoMacNamesNoMacAndSaysThey() {
        for persona in [PersonaSummary.neutral, .neutralNoMac] {
            for c in [Self.noMac(), Self.noMac(LiteContext(time: "made-up time"))] {
                let text = LitePrompt.build(persona: persona, context: c)
                #expect(!NoMacText.mentionsMac(text), "\(text)")
                #expect(!Self.saysHe(text), "\(text)")
                #expect(!text.contains("asleep") && !text.contains("when the Mac is back"))
                #expect(text.contains("their iPhone"))
            }
        }
        let withHealth = LitePrompt.build(persona: .neutral, context: Self.noMac())
        #expect(withHealth.contains(PromptPerson.they.medicalNote))
        #expect(withHealth.contains("they are talking to you through their Apple Watch"))
    }

    @Test func herMindWithNoMacNamesNoMacAndSaysThey() {
        for c in [Self.noMac(), Self.noMac(LiteContext(time: "made-up time", device: "phone"))] {
            let text = PhonePrompt.build(persona: .neutral, context: c)
            #expect(!NoMacText.mentionsMac(text), "\(text)")
            #expect(!Self.saysHe(text), "\(text)")
            #expect(!text.contains("say you will do it from the Mac") && !text.contains("quicker than"))
            #expect(text.contains(PhonePrompt.honestyNoMacNote))
        }
    }

    @Test func withAMacTheWordsAreUnchanged() {
        let lite = LitePrompt.build(persona: .neutral, context: Self.full)
        #expect(lite.contains(LitePrompt.liteNote) && lite.contains("Your full self lives on his Mac."))
        #expect(lite.contains("he is talking to you through his Apple Watch") && lite.contains(LitePrompt.medicalNote))
        let phone = PhonePrompt.build(persona: .neutral, context: Self.full)
        #expect(phone.contains(PhonePrompt.phoneNote) && phone.contains(PhonePrompt.honestyNote))
        #expect(phone.contains(PhonePrompt.quietNote))
        #expect(PromptPerson.he.medicalNote == LitePrompt.medicalNote, "the he-form is the old note, word for word")
        #expect(PromptPerson.he.quiet == PhonePrompt.quietNote)
    }

    @Test func herOwnPersonaIsKeptTheFallbackIsNot() {
        let own = PersonaSummary(summary: "You are Amika, a made-up persona.", source: "openamika", fetchedAt: "made-up")
        #expect(own.forPrompt(macPaired: false) == own)
        #expect(PersonaSummary.neutral.forPrompt(macPaired: false) == .neutralNoMac)
        #expect(PersonaSummary.neutral.forPrompt(macPaired: true) == .neutral)
        #expect(!NoMacText.mentionsMac(PersonaSummary.neutralNoMac.summary))
        #expect(LitePrompt.build(persona: own, context: Self.noMac()).hasPrefix(own.summary))
    }

    @Test func bothFitTheirCaps() {
        #expect(LitePrompt.build(persona: .neutral, context: Self.noMac()).count <= LitePrompt.maxChars)
        #expect(PhonePrompt.build(persona: .neutral, context: Self.noMac()).count <= PhonePrompt.maxChars)
    }

    /// The app tells the prompt whether a Mac is paired.
    @Test func theAppPassesWhetherAMacIsPaired() {
        let text = EasySetupSourceTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(text.contains("macPaired: macPaired)  // no Mac: her instructions name none (review-56)"))
    }
}
