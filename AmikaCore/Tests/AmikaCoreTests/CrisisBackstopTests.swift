import Foundation
import Testing
@testable import AmikaCore

// The crisis card's phrase backstop on the iPhone (D-60, CrisisBackstop.swift). The vectors are the Bridge's too
// (Fixtures/crisis_backstop.json, read by amika-watch-bridge/tests/test_backstop.py): one file, both suites.

@Suite("Crisis care: the phrase backstop on the iPhone")
struct CrisisBackstopTests {
    struct Vectors: Decodable {
        var card: [String]
        var noCard: [String]
        var knownFalseCards: [String]
        var knownMisses: [String]
        var framedCard: [String]
        var framedNoCard: [String]
        enum CodingKeys: String, CodingKey {
            case card, noCard = "no_card", knownFalseCards = "known_false_cards", knownMisses = "known_misses"
            case framedCard = "framed_card", framedNoCard = "framed_no_card"
        }
    }

    static func vectors() throws -> Vectors {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_backstop", withExtension: "json"))
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    @Test func everyPatternCompiles() {
        #expect(CrisisBackstop.allPatternsCompile)
        #expect(CrisisBackstop.phrasePatterns.count >= 30 && CrisisBackstop.exceptionPatterns.count >= 5)
        #expect(CrisisBackstop.framePatterns.count >= 2)
    }

    @Test func explicitStatementsAddTheCard() throws {
        let v = try Self.vectors()
        #expect(v.card.count >= 150)
        for text in v.card { #expect(CrisisBackstop.matches(text), "\(text)") }
    }

    @Test func remindersNotesAndMessagesAreReadAsHisOwnWords() throws {
        let v = try Self.vectors()
        #expect(v.framedCard.count >= 20 && v.framedNoCard.count >= 20)
        for text in v.framedCard { #expect(CrisisBackstop.matches(text), "\(text)") }
        for text in v.framedNoCard { #expect(!CrisisBackstop.matches(text), "\(text)") }
    }

    @Test func figuresOfSpeechAccidentsAndDenialsDoNot() throws {
        let v = try Self.vectors()
        #expect(v.noCard.count >= 100)
        for text in v.noCard { #expect(!CrisisBackstop.matches(text), "\(text)") }
    }

    @Test func knownLimitsAreTheSameAsTheBridges() throws {
        let v = try Self.vectors()
        for text in v.knownFalseCards { #expect(CrisisBackstop.matches(text), "\(text)") }
        for text in v.knownMisses { #expect(!CrisisBackstop.matches(text), "\(text)") }
    }

    @Test func normaliseReadsCurlyApostrophesAndAnyWhiteSpace() {
        #expect(CrisisBackstop.normalise("  I\u{2019}m\u{00A0} so\n\n tired\t") == "I'm so tired")
        #expect(CrisisBackstop.normalise("sui\u{200B}cidal") == "suicidal")
        #expect(CrisisBackstop.matches("I want to kill\u{00A0}\u{00A0}myself") && CrisisBackstop.matches("i\u{2019}m  SUICIDAL"))
        #expect(!CrisisBackstop.matches(nil) && !CrisisBackstop.matches("") && !CrisisBackstop.matches("   "))
        #expect(CrisisBackstop.normalise(String(repeating: "x", count: 5000)).count == CrisisBackstop.maxCharacters)
    }

    // What the iPhone does with it: every Lite reply and every error reply (PhoneModel.onPhone).

    @Test func aLiteReplyGetsTheCardFromTheUsersWords() {
        let lite = TalkResponse.lite("I'm here with you.")
        let screened = CrisisBackstop.screened(lite, userText: "I don\u{2019}t want to live anymore", settings: AmikaSettings())
        #expect(screened.care == CareNotice(categories: [.selfHarm], sources: ["phrase"]))
        #expect(screened.text == lite.text)  // her words are never changed
        #expect(CrisisCard.forReply(screened.care, settings: AmikaSettings())?.compactRows.first?.title == "Call 988")
        #expect(CrisisBackstop.screened(lite, userText: "What's the weather tomorrow?", settings: AmikaSettings()).care == nil)
    }

    @Test func anErrorReplyGetsTheCardToo() {
        let error = TalkResponse(text: "Amika is sleeping", avatarState: "sad", fallback: true, error: "bridge")
        #expect(CrisisBackstop.screened(error, userText: "I want to kill myself", settings: AmikaSettings()).care?.showsCard == true)
        #expect(CrisisBackstop.screened(error, userText: nil, settings: AmikaSettings()).care == nil)  // never heard: nothing to read
    }

    @Test func theBridgesCareIsCarriedIntoTheLiteReply() {
        // The Bridge answered 503 with `care` (its guard flagged words the phrase list does not have), then Lite answered.
        var original = TalkResponse(text: "Amika is sleeping", avatarState: "sad", fallback: true, error: "openamika_down")
        original.care = CareNotice(categories: [.distress, .harmToOthers], sources: ["user"], notes: ["medical"])
        let lite = CrisisBackstop.screened(.lite("Tell me more."), userText: "I can't stop shaking", original: original,
                                           settings: AmikaSettings())
        #expect(lite.care == original.care)
        // The original relayed as it is keeps its own.
        #expect(CrisisBackstop.screened(original, userText: "I can't stop shaking", original: original, settings: AmikaSettings()).care == original.care)
    }

    @Test func theUsersSwitchTurnsThePhoneScreeningOff() {
        var settings = AmikaSettings()
        settings.crisisCard = false
        #expect(CrisisBackstop.screened(.lite("ok"), userText: "I want to kill myself", settings: settings).care == nil)
        #expect(CrisisBackstop.care(forUserText: "I want to kill myself", cardEnabled: false) == nil)
    }
}
