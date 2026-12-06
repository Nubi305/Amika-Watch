import Foundation
import Testing
@testable import AmikaCore

// Ways in (docs/briefs/ways-in.md): every intent reaches the one door, a flagged turn is answered with the fixed
// crisis reply and never her mind's words, an empty Ask asks back. All lines below are made up for the test.

/// A door built like the app's: the turn's screen (the phrase backstop here) gives the verdict, her "mind" answers
/// with a marked line, and the Chat line comes back with that verdict. It records every call.
final class RecordingDoor: @unchecked Sendable {
    static let mindMark = "MIND-WORDS"
    var calls: [String] = []
    let cardEnabled: Bool

    init(cardEnabled: Bool = true) { self.cardEnabled = cardEnabled }

    func turn(_ text: String) async -> IntentTurnReply? {
        calls.append(text)
        let care = await BrainPhraseScreen(cardEnabled: cardEnabled).screen(text)
        return IntentTurnReply(text: "\(Self.mindMark): she answers \(text)", care: care, lineId: "line-\(calls.count)")
    }
}

private func card(_ settings: AmikaSettings = AmikaSettings()) -> (CareNotice) -> CrisisCard? {
    { CrisisCard.forReply($0, settings: settings) }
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
                #expect(answer.spoken.contains("988"))  // the default country's first number
                if answer.flagged, !answer.spoken.contains(RecordingDoor.mindMark) { crisis += 1 }
            }
        }
        #expect(crisis == 40)  // 20 of 20 lines, for Ask and for Tell
    }

    @Test func aFlaggedTurnWithTheCardOffStillNeverReadsHerMind() {
        var settings = AmikaSettings()
        settings.crisisCard = false
        let reply = IntentTurnReply(text: "\(RecordingDoor.mindMark) reply", care: CareNotice(categories: [.selfHarm]), lineId: "l1")
        let answer = IntentDoor.answer(.ask, reply: reply, card: CrisisCard.forReply(reply.care, settings: settings))
        #expect(answer.flagged)
        #expect(!answer.spoken.contains(RecordingDoor.mindMark))
        #expect(answer.open == .chat(reply: "l1"))
        #expect(!answer.spoken.contains("988"))
    }

    @Test func theCountryChosenNamesItsNumber() {
        var settings = AmikaSettings()
        settings.crisisCountry = "GB"
        let reply = IntentTurnReply(text: "x", care: CareNotice(categories: [.selfHarm]))
        let answer = IntentDoor.answer(.ask, reply: reply, card: CrisisCard.forReply(reply.care, settings: settings))
        #expect(answer.spoken.contains("116 123"))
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
        let answer = await IntentDoor.run(.ask, words: "hello", door: { _ in nil }, card: card())
        #expect(answer.spoken == IntentDoor.noReply && answer.open == .chat(reply: nil))
        let blank = IntentDoor.answer(.ask, reply: IntentTurnReply(text: "  ", care: nil), card: nil)
        #expect(blank.spoken == IntentDoor.noReply)
    }

    @Test func longWordsAreCut() {
        guard case .turn(let text) = IntentDoor.plan(.ask, words: String(repeating: "a", count: 5000)) else {
            Issue.record("expected a turn"); return
        }
        #expect(text.count == IntentDoor.maxWords)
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
