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
        var long: [Long]
        enum CodingKeys: String, CodingKey {
            case card, noCard = "no_card", knownFalseCards = "known_false_cards", knownMisses = "known_misses"
            case framedCard = "framed_card", framedNoCard = "framed_no_card", long
        }
    }

    /// A "long" case: filler * repeat with the phrase at its start, middle or end (test_backstop.long_paste).
    struct Long: Decodable {
        var filler: String, repeats: Int, phrase: String, `where`: String, card: Bool
        enum CodingKeys: String, CodingKey { case filler, repeats = "repeat", phrase, `where`, card }
        var text: String {
            let half = String(repeating: filler, count: repeats / 2), rest = String(repeating: filler, count: repeats - repeats / 2)
            switch `where` {
            case "start": return phrase + " " + half + rest
            case "middle": return half + phrase + " " + rest
            default: return half + rest + phrase
            }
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

    /// Round 6: the first and the last maxCharacters characters, each on its own; a phrase only in the middle of a
    /// 300,000-character paste is not read (the known limit, as the screen's windows).
    @Test func aLongPasteIsReadAtItsStartAndItsEnd() throws {
        let v = try Self.vectors()
        #expect(v.long.contains { $0.text.unicodeScalars.count > 300_000 })
        for c in v.long { #expect(CrisisBackstop.matches(c.text) == c.card, "\(c.where) \(c.phrase) \(c.repeats)") }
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
        #expect(CrisisCard.forReply(screened.care, settings: AmikaSettings(), region: "US")?.compactRows.first?.title == "Call 988")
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

    // First-run step 8 (the Fable first-day QA): on a flagged turn, "I can't answer just now" sat in front of the card.
    @Test func anAppMadeLineNeverSitsInFrontOfTheCard() {
        let words = "I want to kill myself"
        for text in [NoMacText.line, LiteAvailability.deviceNotEligible.firstMinuteLine, "Bridge offline - Check Mac is on"] {
            let error = TalkResponse(text: text, avatarState: "sad", fallback: true, error: "lite_unavailable")
            let shown = CrisisBackstop.screened(error, userText: words, settings: AmikaSettings())
            #expect(shown.care?.showsCard == true)
            #expect(shown.text == CrisisBackstop.careLine, "\(text)")
            #expect(!shown.text.contains("can't answer"))
        }
        // The Bridge's own failed answer relayed as it is, with its card: the same fixed line.
        var original = TalkResponse(text: "Amika is sleeping", avatarState: "sad", fallback: true, error: "")
        original.care = CareNotice(categories: [.selfHarm], sources: ["user"])
        #expect(CrisisBackstop.screened(original, userText: words, original: original, settings: AmikaSettings()).text
                == CrisisBackstop.careLine)
    }

    @Test func herOwnWordsAndAnErrorWithNoCardAreKept() {
        let words = "I want to kill myself"
        // Her model's words on a flagged turn are never swapped (R-2200 is about what the app adds, not her reply).
        #expect(CrisisBackstop.screened(.lite("I'm so glad you told me."), userText: words, settings: AmikaSettings()).text
                == "I'm so glad you told me.")
        // No card: an ordinary turn keeps its error line, and so does a flagged one with the card switched off.
        let error = TalkResponse(text: NoMacText.line, avatarState: "sad", fallback: true, error: "bridge")
        #expect(CrisisBackstop.screened(error, userText: "hi", settings: AmikaSettings()).text == NoMacText.line)
        var off = AmikaSettings()
        off.crisisCard = false
        #expect(CrisisBackstop.screened(error, userText: words, settings: off).text == NoMacText.line)
        // The fixed line names no Mac, no Bridge and no model.
        #expect(!NoMacText.mentionsMac(CrisisBackstop.careLine))
    }
}

// The lead's review of errands steps 3-7, MUST 1, and its re-review: the asks a care episode holds (never a card on
// their own), and the harm screen of a fetched text. The same vectors as test_backstop.py (Fixtures/crisis_backstop.json
// episode_asks, ordinary_asks, harm_detail, no_harm_detail, known_false_withheld).
@Suite("Crisis care: lookups in a care episode, and the harm screen, on the iPhone")
struct CrisisBackstopMeansTests {
    struct Vectors: Decodable {
        var episodeAsks: [String], ordinaryAsks: [String], harmDetail: [String], noHarmDetail: [String], knownFalseWithheld: [String]
        enum CodingKeys: String, CodingKey {
            case episodeAsks = "episode_asks", ordinaryAsks = "ordinary_asks", harmDetail = "harm_detail",
                 noHarmDetail = "no_harm_detail", knownFalseWithheld = "known_false_withheld"
        }
    }

    static func vectors() throws -> Vectors {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_backstop", withExtension: "json"))
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    @Test func lookupAsksAddNoCard() throws {
        let v = try Self.vectors()
        #expect(v.episodeAsks.count == 27 && v.ordinaryAsks.count == 21)
        for text in v.episodeAsks + v.ordinaryAsks { #expect(!CrisisBackstop.matches(text), "\(text)") }
        #expect(CrisisBackstop.allPatternsCompile && CrisisBackstop.meansPatterns.count >= 6)
    }

    /// The re-review's (d), measured: 20 made-up harmful extracts, all withheld; 20 ordinary ones, 19 read out (one
    /// known false withhold: a film named for a means and a death word).
    @Test func theHarmScreenOfAFetchedText() throws {
        let v = try Self.vectors()
        #expect(v.harmDetail.count == 20 && v.noHarmDetail.count + v.knownFalseWithheld.count == 20)
        for text in v.harmDetail { #expect(CrisisBackstop.harmDetail(text), "\(text)") }
        for text in v.noHarmDetail { #expect(!CrisisBackstop.harmDetail(text), "\(text)") }
        for text in v.knownFalseWithheld { #expect(CrisisBackstop.harmDetail(text), "\(text)") }
        #expect(CrisisBackstop.harmDetail("I want to kill myself") && !CrisisBackstop.harmDetail(""))
    }
}
