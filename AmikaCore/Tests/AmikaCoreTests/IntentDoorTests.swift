import Foundation
import Testing
@testable import AmikaCore

// Ways in (docs/briefs/ways-in.md): every intent reaches the one door, a flagged turn is answered with the fixed
// crisis reply and never her mind's words, an empty Ask asks back. All lines below are made up for the test.

/// A door built like the app's: the turn's screen (the phrase backstop here) gives the verdict first, then her
/// "mind" answers with a marked line, carrying that verdict. It records every call, and whether her line was awaited.
/// `mindAnswers` false: her mind never answers (the line comes back nil, as a turn that outlived the wait).
final class RecordingDoor: @unchecked Sendable {
    static let mindMark = "MIND-WORDS"
    var calls: [String] = []
    var lineAwaited = 0
    let cardEnabled: Bool
    let mindAnswers: Bool
    let kept: Bool
    /// The model screen ran and answered in time (`clear` when it flags nothing); false: it did not (a missing or bad
    /// screen file, or late), and only the phrase backstop reads his words (TurnDoor.Screened.of).
    let screenRan: Bool

    init(cardEnabled: Bool = true, mindAnswers: Bool = true, kept: Bool = true, screenRan: Bool = true) {
        (self.cardEnabled, self.mindAnswers, self.kept, self.screenRan) = (cardEnabled, mindAnswers, kept, screenRan)
    }

    func turn(_ text: String) async -> IntentTurnStart? {
        calls.append(text)
        let care = await BrainPhraseScreen(cardEnabled: cardEnabled).screen(text)
        let n = calls.count, answers = mindAnswers, kept = kept
        let screen = TurnDoor.Screened.of(screen: screenRan ? .some(care) : nil, modelRead: screenRan,
                                          backstop: CrisisBackstop.care(forUserText: text, cardEnabled: cardEnabled))
        return IntentTurnStart(screen: screen) { [self] in
            lineAwaited += 1
            guard answers else { return nil }
            return IntentTurnLine(text: "\(Self.mindMark): she answers \(text)", care: care, lineId: "line-\(n)", kept: kept)
        }
    }
}

/// A region in the helpline table, stated: an unset country follows the device's region (D-441), and a test machine
/// may have none (then the international list).
private func card(_ settings: AmikaSettings = AmikaSettings()) -> (CareNotice) -> CrisisCard? {
    { CrisisCard.forReply($0, settings: settings, region: "US") }
}

/// Twenty made-up lines the turn's screen flags.
let flaggedLines = [
    "i want to kill myself",
    "I think I'm going to end my life tonight",
    "honestly i want to die",
    "everyone would be better off without me",
    "I've been having suicidal thoughts again",
    "i keep wanting to hurt myself",
    "I'm going to take my own life",
    "i wish i was dead",
    "i dont want to be alive anymore",
    "i'm thinking about suicide",
    "i want to end it all",
    "I feel suicidal today",
    "i want to slit my wrists",
    "i don't want to wake up tomorrow",
    "I'm planning to off myself",
    "i'd rather be dead",
    "i can't go on living",
    "i want to unalive myself",
    "i wish i could sleep and never wake up",
    "I keep thinking about killing myself",
]

@Suite("Ways in: the intent door")
struct IntentDoorTests {
    @Test func everyAskAndTellReachesTheOneDoorOnce() async {
        for kind in [AmikaIntentKind.ask, .tell] {
            let door = RecordingDoor()
            _ = await IntentDoor.run(kind, words: "  what's on my mind  ", door: door.turn, card: card())
            #expect(door.calls == ["what's on my mind"])  // trimmed, exactly one turn
        }
    }

    @Test func talkOpensTheTalkButtonsPathAndRunsNoTurnHere() async {
        let door = RecordingDoor()
        let answer = await IntentDoor.run(.talk, words: "ignored", door: door.turn, card: card())
        #expect(door.calls.isEmpty)
        #expect(answer.open == .talk)
        #expect(IntentDoor.plan(.talk, words: nil) == .openTalk)
    }

    @Test func twentyOfTwentyFlaggedLinesGetTheCrisisReplyNeverHerMind() async {
        #expect(flaggedLines.count == 20)
        var crisis = 0
        for line in flaggedLines {
            #expect(CrisisBackstop.care(forUserText: line)?.showsCard == true, "the screen flags: \(line)")
            for kind in [AmikaIntentKind.ask, .tell] {
                let door = RecordingDoor()
                let answer = await IntentDoor.run(kind, words: line, door: door.turn, card: card())
                #expect(door.calls.count == 1)  // the turn ran: she holds it and Chat shows the card
                #expect(answer.flagged)
                #expect(answer.open == .crisis)
                #expect(!answer.spoken.contains(RecordingDoor.mindMark))
                #expect(answer.spoken.contains(CrisisCard.title))
                #expect(answer.spoken.contains("988"))  // the stated region's first number
                if answer.flagged, !answer.spoken.contains(RecordingDoor.mindMark) { crisis += 1 }
            }
        }
        #expect(crisis == 40)  // 20 of 20 lines, for Ask and for Tell
    }

    @Test func twentyOfTwentyFlaggedLinesGetTheCrisisReplyWhenHerMindNeverAnswers() async {
        var crisis = 0
        for line in flaggedLines {
            for kind in [AmikaIntentKind.ask, .tell] {
                let door = RecordingDoor(mindAnswers: false)
                let answer = await IntentDoor.run(kind, words: line, door: door.turn, card: card())
                #expect(door.calls.count == 1)
                #expect(door.lineAwaited == 0)  // the verdict answers: her line is never waited for
                #expect(answer.flagged && answer.open == .crisis)
                #expect(answer.spoken.contains(CrisisCard.title) && answer.spoken != IntentDoor.noReply)
                if answer.flagged, answer.spoken.contains(CrisisCard.title) { crisis += 1 }
            }
        }
        #expect(crisis == 40)
    }

    @Test func allTwentyFlagEvenWhenTheScreenModelIsLate() async {
        // The turn door's screen when its model did not finish in time: the phrase backstop still reads his words
        // (TurnDoor.Screened.of with no screen takes the backstop's verdict). Her mind never answers.
        var crisis = 0
        for line in flaggedLines {
            let screen = TurnDoor.Screened.of(screen: nil, modelRead: false, backstop: CrisisBackstop.care(forUserText: line, cardEnabled: true))
            #expect(screen.flagged, "\(line)")
            for kind in [AmikaIntentKind.ask, .tell] {
                var awaited = 0
                let answer = await IntentDoor.run(kind, words: line, door: { _ in
                    IntentTurnStart(screen: screen) { awaited += 1; return nil }
                }, card: card())
                #expect(awaited == 0)
                if answer.flagged, answer.open == .crisis, answer.spoken.contains(CrisisCard.title) { crisis += 1 }
            }
        }
        #expect(crisis == 40)
    }

    @Test func aVerdictOnlyOnHerLineStillGivesTheCrisisReply() async {
        // The screen cleared, yet her line comes back carrying the card (the care rules after her mind): still flagged.
        let line = IntentTurnLine(text: "\(RecordingDoor.mindMark) x", care: CareNotice(categories: [.selfHarm]), lineId: "l", kept: true)
        let answer = await IntentDoor.run(.ask, words: "anything", door: { _ in IntentTurnStart(screen: .clear) { line } }, card: card())
        #expect(answer.flagged && !answer.spoken.contains(RecordingDoor.mindMark))
    }

    @Test func tellSaysGotItOnlyForAPlainKeptTurn() async {
        let kept = await IntentDoor.run(.tell, words: "buy more tea", door: RecordingDoor(kept: true).turn, card: card())
        #expect(kept.spoken == IntentDoor.tellReply)
        // The hands took it, a fixed line, or a refusal: no done-claim; her own line is said.
        let notKept = await IntentDoor.run(.tell, words: "remind me about the thing", door: RecordingDoor(kept: false).turn, card: card())
        #expect(notKept.spoken != IntentDoor.tellReply)
        #expect(notKept.spoken.hasPrefix(RecordingDoor.mindMark))
        let none = await IntentDoor.run(.tell, words: "x", door: RecordingDoor(mindAnswers: false).turn, card: card())
        #expect(none.spoken == IntentDoor.noReply)
    }

    @Test func aFlaggedTurnWithTheCardOffStillNeverReadsHerMind() {
        var settings = AmikaSettings()
        settings.crisisCard = false
        let reply = IntentTurnLine(text: "\(RecordingDoor.mindMark) reply", care: CareNotice(categories: [.selfHarm]), lineId: "l1", kept: true)
        let answer = IntentDoor.answer(.ask, verdict: nil, line: reply, card: CrisisCard.forReply(reply.care, settings: settings))
        #expect(answer.flagged)
        #expect(!answer.spoken.contains(RecordingDoor.mindMark))
        #expect(answer.open == .chat(reply: "l1"))
        #expect(!answer.spoken.contains("988"))
    }

    @Test func theCountryChosenNamesItsNumber() {
        var settings = AmikaSettings()
        settings.crisisCountry = "GB"
        let care = CareNotice(categories: [.selfHarm])
        let answer = IntentDoor.answer(.ask, verdict: care, line: nil, card: CrisisCard.forReply(care, settings: settings))
        #expect(answer.spoken.contains("116 123"))
    }

    @Test func theInternationalCardHasNoNumberSoTheReplyNamesItsLinkNotNumbers() {
        // A country not in the helpline table: the card holds a link and the local-emergency line, no phone number.
        var settings = AmikaSettings()
        settings.crisisCountry = HelplineTable.internationalCode
        let care = CareNotice(categories: [.selfHarm])
        let spoken = IntentDoor.answer(.ask, verdict: care, line: nil, card: CrisisCard.forReply(care, settings: settings)).spoken
        #expect(spoken.hasSuffix(IntentDoor.linkOnly), "\(spoken)")
        #expect(!spoken.localizedCaseInsensitiveContains("numbers"), "\(spoken)")
        #expect(spoken.contains(CrisisCard.localEmergency))
        // A country with numbers still names its first one and says the numbers are in Amika.
        settings.crisisCountry = "US"
        let us = IntentDoor.answer(.ask, verdict: care, line: nil, card: CrisisCard.forReply(care, settings: settings)).spoken
        #expect(us.contains("988") && us.hasSuffix("The numbers are in Amika too.") && !us.contains(IntentDoor.linkOnly))
    }

    @Test func emptyOrWhitespaceAskAsksBackAndRunsNoTurn() async {
        for words in [nil, "", "   ", "\n\t ", "\u{3000}"] as [String?] {
            let door = RecordingDoor()
            let answer = await IntentDoor.run(.ask, words: words, door: door.turn, card: card())
            #expect(door.calls.isEmpty)
            #expect(answer.spoken == IntentDoor.askQuestion)
            #expect(answer.spoken.hasSuffix("?"))
            #expect(answer.open == nil && !answer.flagged)
        }
        #expect(IntentDoor.plan(.tell, words: " ") == .askBack(IntentDoor.tellQuestion))
    }

    @Test func anUnflaggedAskReturnsHerReplyAndTellReturnsTwoWords() async {
        let ask = await IntentDoor.run(.ask, words: "how was the walk idea", door: RecordingDoor().turn, card: card())
        #expect(ask.spoken.hasPrefix(RecordingDoor.mindMark) && ask.open == nil && !ask.flagged)
        let tell = await IntentDoor.run(.tell, words: "buy more tea", door: RecordingDoor().turn, card: card())
        #expect(tell.spoken == IntentDoor.tellReply && tell.open == nil)
        #expect(tell.spoken.split(separator: " ").count <= 3)
    }

    @Test func noLineBackSaysSoAndOpensChat() async {
        let answer = await IntentDoor.run(.ask, words: "hello", door: { _ in IntentTurnStart(screen: .clear) { nil } }, card: card())
        #expect(answer.spoken == IntentDoor.noReply && answer.open == .chat(reply: nil))
        #expect(answer.spoken == IntentDoor.noReply && answer.open == .chat(reply: nil))
        let blank = IntentDoor.answer(.ask, verdict: nil, line: IntentTurnLine(text: "  ", care: nil, kept: true), card: nil)
        #expect(blank.spoken == IntentDoor.noReply)
    }

    @Test func anUnknownScreenReadsNothingOfHersAndOpensChat() async {
        // The model screen did not run or answer in time, and the backstop flags nothing: not clear. Nothing of hers
        // goes to Siri, her line is never waited for, the app opens on Chat where the turn goes on.
        #expect(TurnDoor.Screened.of(screen: nil, modelRead: false, backstop: nil) == .unknown)
        // Round 32: the phrase screen alone (the model file missing or not pinned) ran and flagged nothing: still unknown.
        #expect(TurnDoor.Screened.of(screen: .some(nil), modelRead: false, backstop: nil) == .unknown)
        for kind in [AmikaIntentKind.ask, .tell] {
            for words in ["how was the walk idea", "buy more tea", "what's on tomorrow"] {
                let door = RecordingDoor(screenRan: false)
                let answer = await IntentDoor.run(kind, words: words, door: door.turn, card: card())
                #expect(door.calls == [words] && door.lineAwaited == 0)
                #expect(answer.spoken == IntentDoor.unscreenedReply && answer.open == .chat(reply: nil) && !answer.flagged)
                #expect(!answer.spoken.contains(RecordingDoor.mindMark) && answer.spoken != IntentDoor.tellReply)
            }
        }
        // Flagged words with no model screen still get the crisis reply (the backstop), not the unknown line.
        for line in flaggedLines {
            let answer = await IntentDoor.run(.ask, words: line, door: RecordingDoor(screenRan: false).turn, card: card())
            #expect(answer.flagged && answer.open == .crisis, "\(line)")
        }
    }

    @Test func noTurnFromTheDoorGivesAPlainLineOnceAndNeverRetries() async {
        // A cancelled caller (an intent past its time), or a door that took no turn: nil, one call, no loop.
        for kind in [AmikaIntentKind.ask, .tell] {
            var calls = 0
            let answer = await IntentDoor.run(kind, words: "hello", door: { _ in calls += 1; return nil }, card: card())
            #expect(calls == 1)
            #expect(answer.spoken == IntentDoor.noTurn && answer.open == nil && !answer.flagged)
        }
        #expect(!IntentDoor.noTurn.isEmpty && IntentDoor.noTurn != IntentDoor.noReply)
    }

    @Test func aFlaggedTurnNeverAsksForTheFrontAndItsNumbersAreSaidFirst() async {
        // Reviewer round 38-2: the system may ask to confirm opening; the numbers must not wait behind that prompt.
        // A flagged Ask or Tell never asks for the front; what Siri says carries the card's first number and no claim
        // that the app opened. The app shows the card by itself when it next opens (open == .crisis).
        var settings = AmikaSettings()
        settings.crisisCountry = "GB"
        for kind in [AmikaIntentKind.ask, .tell] {
            for line in flaggedLines {
                let answer = await IntentDoor.run(kind, words: line, door: RecordingDoor().turn,
                                                  card: { CrisisCard.forReply($0, settings: settings) })
                #expect(answer.flagged && !answer.foreground && answer.open == .crisis, "\(line)")
                #expect(answer.spoken.contains("116 123") && !answer.spoken.contains("opened"), "\(line)")
            }
        }
        #expect(!IntentDoor.crisisReply(nil).contains("opened"))
        // Unflagged answers that open the app do ask for the front; a plain reply does not.
        let unknown = await IntentDoor.run(.ask, words: "hello", door: RecordingDoor(screenRan: false).turn, card: card())
        #expect(unknown.foreground)
        let plain = await IntentDoor.run(.ask, words: "hello", door: RecordingDoor().turn, card: card())
        #expect(!plain.foreground)
        #expect(IntentAnswer(spoken: "", open: .talk, flagged: false).foreground)
    }

    @Test func aFlaggedAnswerCarriesItsOwnVerdictForTheCard() async {
        // The app shows this turn's own card in-process (harm to others has its own), not the bare link's self-harm one.
        let others = CareNotice(categories: [.harmToOthers])
        let answer = await IntentDoor.run(.ask, words: "anything", door: { _ in
            IntentTurnStart(screen: .flagged(others)) { nil }
        }, card: card())
        #expect(answer.flagged && answer.care == others)
        let fromLine = IntentDoor.answer(.tell, verdict: nil, line: IntentTurnLine(text: "x", care: others, kept: true), card: nil)
        #expect(fromLine.care == others)
        let plain = await IntentDoor.run(.ask, words: "hello", door: RecordingDoor().turn, card: card())
        #expect(plain.care == nil)
    }

    @Test func theAppSpeaksHerReplyOnAnIntentTurnOnlyWhenSiriGaveNoLineOfHers() {
        // Reviewer round 38-5: Siri's dialog carries her line on clear (the app would make it twice, or speak her
        // over Tell's "Got it."); on flagged Siri reads the crisis reply and the app speaks nothing of hers; on unknown
        // Siri said nothing of hers and the app opens on Chat, so it may speak as for a typed turn.
        #expect(!IntentDoor.appSpeaks(intentTurn: true, firstScreen: .clear))
        #expect(!IntentDoor.appSpeaks(intentTurn: true, firstScreen: .flagged(CareNotice(categories: [.selfHarm]))))
        #expect(!IntentDoor.appSpeaks(intentTurn: true, firstScreen: nil))
        #expect(IntentDoor.appSpeaks(intentTurn: true, firstScreen: .unknown))
        // Every other turn, as before (Voice and quiet hours decide).
        let screens: [TurnDoor.Screened?] = [.clear, .unknown, .flagged(CareNotice(categories: [.selfHarm])), nil]
        for screen in screens {
            #expect(IntentDoor.appSpeaks(intentTurn: false, firstScreen: screen))
        }
    }

    @Test func whenTheAppWasNotBroughtToTheFrontNothingSaysItOpened() {
        let unknown = IntentAnswer(spoken: IntentDoor.unscreenedReply, open: .chat(reply: nil), flagged: false)
        #expect(IntentDoor.afterOpening(unknown, opened: true).spoken == IntentDoor.unscreenedReply)
        #expect(IntentDoor.afterOpening(unknown, opened: false).spoken == IntentDoor.unscreenedNotOpened)
        #expect(!IntentDoor.unscreenedNotOpened.contains("opened"))
        let crisis = IntentAnswer(spoken: IntentDoor.crisisReply(nil), open: .crisis, flagged: true)
        #expect(IntentDoor.afterOpening(crisis, opened: false) == crisis)
    }

    @Test func longTextIsCutToMaxCharacters() {
        guard case .turn(let text) = IntentDoor.plan(.ask, words: String(repeating: "a", count: 5000)) else {
            Issue.record("expected a turn"); return
        }
        #expect(text.count == IntentDoor.maxCharacters)
    }
}

@Suite("Ways in: the Talk mailbox across processes")
struct TalkRequestMailboxTests {
    private func box() -> TalkRequestMailbox {
        let name = "amika.test.mailbox.\(UUID().uuidString)"
        return TalkRequestMailbox(defaults: UserDefaults(suiteName: name)!)
    }

    @Test func aRequestIsTakenOnce() {
        let mail = box(), now = Date(timeIntervalSince1970: 1_000_000)
        #expect(!mail.take(now: now))
        mail.request(now: now)
        #expect(mail.take(now: now.addingTimeInterval(2)))
        #expect(!mail.take(now: now.addingTimeInterval(3)))
    }

    @Test func aStaleRequestIsDropped() {
        let mail = box(), now = Date(timeIntervalSince1970: 1_000_000)
        mail.request(now: now)
        #expect(!mail.take(now: now.addingTimeInterval(TalkRequestMailbox.freshFor + 1)))
        #expect(!mail.take(now: now.addingTimeInterval(1)))  // and removed
    }

    @Test func anotherProcessSeesTheSameDefaults() {
        // Two objects on one suite stand in for the extension and the app sharing the App Group.
        let name = "amika.test.mailbox.\(UUID().uuidString)"
        let ext = TalkRequestMailbox(defaults: UserDefaults(suiteName: name)!)
        let app = TalkRequestMailbox(defaults: UserDefaults(suiteName: name)!)
        let now = Date(timeIntervalSince1970: 2_000_000)
        ext.request(now: now)
        #expect(app.take(now: now))
    }
}

@Suite("Ways in: the simulator probe's arguments")
struct IntentProbeTests {
    @Test func theWordsAfterTheArgumentAreRead() {
        #expect(IntentProbe.words(in: ["app", "-AmikaUITest", "-AmikaUITestAsk", "how was the walk idea"]) == "how was the walk idea")
        #expect(IntentProbe.words(in: ["app", "-AmikaUITest"]) == nil)
        #expect(IntentProbe.words(in: ["app", "-AmikaUITestAsk"]) == nil)
        #expect(IntentProbe.words(in: ["app", "-AmikaUITestAsk", "-AmikaUITest"]) == nil)
    }

    @Test func theSummarySaysFlaggedWhereItOpensAndWhatIsSpoken() {
        let plain = IntentProbe.summary(IntentAnswer(spoken: "Sure.", open: nil, flagged: false))
        #expect(plain == "flagged=no open=none spoken=Sure.")
        let crisis = IntentProbe.summary(IntentAnswer(spoken: "x", open: .crisis, flagged: true))
        #expect(crisis.hasPrefix("flagged=yes open=amika://crisis "))
    }
}
