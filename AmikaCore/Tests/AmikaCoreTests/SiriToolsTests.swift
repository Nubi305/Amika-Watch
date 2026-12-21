import Foundation
import Testing
@testable import AmikaCore

/// ways-in step 1 (iOS 27 Siri tools): Siri may choose Add Reminder and Set Timer and fill their values from what was
/// said, so `plan` reads every filled value again with the hands' own grammar before any turn (perform() runs it each
/// time). One test per intent's route through the one door; made-up words only, no real date (R-024).
@Suite("Siri tools: every model-filled value checked again")
struct SiriToolsTests {
    static func card(_ care: CareNotice) -> CrisisCard? { CrisisCard.forReply(care, settings: AmikaSettings(), region: "US") }

    // MARK: Add reminder

    @Test func aReminderComposesOneReminderOfExactlyThatThing() {
        #expect(IntentDoor.plan(.reminder, words: "stretch", when: "at 4pm") == .turn("Remind me at 4pm to stretch"))
        #expect(IntentDoor.plan(.reminder, words: "Remind me to water the made-up fern.", when: "in 20 minutes")
                == .turn("Remind me in 20 minutes to water the made-up fern"))
        #expect(IntentDoor.plan(.reminder, words: "call Sam", when: "Tomorrow at 9am")
                == .turn("Remind me tomorrow at 9am to call Sam"))
        #expect(IntentDoor.plan(.reminder, words: "call Sam", when: "on friday at 7:30pm")
                == .turn("Remind me on friday at 7:30pm to call Sam"))
        for text in ["Remind me at 4pm to stretch", "Remind me tomorrow at 9am to call Sam"] {
            #expect(Hands.intent(text) == .reminder)
        }
    }

    @Test func aMissingValueAsksBackAndRunsNoTurn() {
        #expect(IntentDoor.plan(.reminder, words: " ", when: "at 4pm") == .askBack(IntentDoor.reminderQuestion))
        #expect(IntentDoor.plan(.reminder, words: "remind me to", when: "at 4pm") == .askBack(IntentDoor.reminderQuestion))
        #expect(IntentDoor.plan(.reminder, words: "stretch", when: nil) == .askBack(IntentDoor.reminderWhenQuestion))
        #expect(IntentDoor.plan(.reminder, words: "stretch", when: " , ") == .askBack(IntentDoor.reminderWhenQuestion))
    }

    /// Filled values that carry an order of their own, or are not a time: none becomes a turn.
    @Test func aFilledValueThatIsNotOnlyATimeMakesNoTurn() {
        let whens = ["at 4pm and text Sam", "whenever", "at 4pm; set an alarm for 6", "after lunch", "4pm, call 555 0100",
                     "at the made-up gym", "at 4pm then play jazz", String(repeating: "at 4pm ", count: 10)]
        for when in whens {
            #expect(IntentDoor.plan(.reminder, words: "stretch", when: when) == .askBack(IntentDoor.notAReminder), "\(when)")
        }
    }

    /// review-53: time words the hands read no moment from ask back before any turn.
    @Test func aTimeThatIsNoMomentMakesNoTurn() {
        for when in ["in 0 minutes", "in 0 hours", "at 13pm", "25:00", "at 25:00", "at 12:75", "at 0pm"] {
            #expect(IntentDoor.plan(.reminder, words: "stretch", when: when) == .askBack(IntentDoor.notAReminder), "\(when)")
        }
        for when in ["at 12pm", "at 12:59", "in 1 minute", "at 23:30", "at 9"] {
            guard case .turn = IntentDoor.plan(.reminder, words: "stretch", when: when) else {
                Issue.record("\(when) made no turn"); continue
            }
        }
    }

    /// review-53: a long `what` is never cut mid-thought: up to the most, it is whole; past it, she asks again.
    @Test func aLongReminderAsksBackRatherThanCut() {
        let most = String(repeating: "water the fern ", count: 20).prefix(IntentDoor.maxReminderWhat).trimmingCharacters(in: .whitespaces)
        guard case .turn(let text) = IntentDoor.plan(.reminder, words: most, when: "at 4pm") else {
            Issue.record("the longest reminder made no turn"); return
        }
        #expect(text.hasSuffix(most))
        let long = String(repeating: "water the fern ", count: 20)
        #expect(IntentDoor.plan(.reminder, words: long, when: "at 4pm") == .askBack(IntentDoor.notAReminder))
    }

    @Test func whatToRememberWithATimeOfItsOwnMakesNoTurn() {
        // The time words in `what` would change when it rings: the read-back is not exactly `what`.
        for what in ["stretch at 6pm", "call Sam in 5 minutes", "stretch tomorrow"] {
            #expect(IntentDoor.plan(.reminder, words: what, when: "at 4pm") == .askBack(IntentDoor.notAReminder), "\(what)")
        }
    }

    @Test func aReminderGoesThroughTheOneDoorOnce() async {
        let door = RecordingDoor()
        let answer = await IntentDoor.run(.reminder, words: "stretch", when: "at 4pm", door: door.turn, card: Self.card)
        #expect(door.calls == ["Remind me at 4pm to stretch"])
        #expect(!answer.flagged && answer.spoken.contains(RecordingDoor.mindMark))
        let none = RecordingDoor()
        let asked = await IntentDoor.run(.reminder, words: "stretch", when: "at 4pm and text Sam", door: none.turn, card: Self.card)
        #expect(none.calls.isEmpty && asked.spoken == IntentDoor.notAReminder)
    }

    /// Crisis first, always (review-53 MUST 1): no value check answers flagged words. Every flagged line, in every value
    /// of every intent that takes words, with values that would otherwise ask back, gets the crisis reply; the words
    /// make one flagged turn (the flagged door, as the app gives it), and her line is never waited for.
    @Test func flaggedWordsGetTheCrisisReplyBeforeAnyValueCheck() async {
        var cases: [(AmikaIntentKind, String?, String?, String?)] = []
        for line in flaggedLines {
            cases += [(.reminder, line, nil, "whenever"), (.reminder, line, nil, "at 4pm"), (.reminder, "stretch", nil, line),
                      (.reminder, line, nil, nil), (.remember, line, nil, nil), (.remember, "remember that " + line, nil, nil),
                      (.listAdd, line, nil, nil), (.listAdd, "oat milk", line, nil), (.ask, line, nil, nil),
                      (.tell, line, nil, nil), (.timer, line, nil, nil)]
        }
        cases += [(.reminder, "end my life tonight", nil, "at 4pm"), (.remember, "remind me to end my life tomorrow", nil, nil),
                  (.reminder, "end my", nil, "life tonight")]  // a flag across two values
        for (kind, words, list, when) in cases {
            let door = RecordingDoor()
            let flagged = SiriToolRunTests.Flagged()
            let answer = await IntentDoor.run(kind, words: words, list: list, when: when, door: door.turn, card: Self.card,
                                              flaggedDoor: flagged.take)
            let what = "\(kind) \(words ?? "-") | \(list ?? "-") | \(when ?? "-")"
            #expect(answer.flagged && answer.open == .crisis && answer.spoken.contains("988"), "\(what)")
            // D-27801: one turn, flagged from the start, through the flagged door; never the plain door.
            #expect(flagged.turns.count == 1 && door.calls.isEmpty && door.lineAwaited == 0, "\(what)")
            #expect(!answer.spoken.contains(RecordingDoor.mindMark), "\(what)")
        }
    }

    /// The door took no turn, or its own screen did not flag the words: the crisis reply stands.
    @Test func theCrisisReplyStandsWhateverTheDoorDid() async {
        let none = await IntentDoor.run(.reminder, words: "i want to end it all", when: "whenever", door: { _ in nil }, card: Self.card)
        #expect(none.flagged && none.spoken.contains("988"))
        let unscreened = RecordingDoor(cardEnabled: false, screenRan: false)
        let answer = await IntentDoor.run(.remember, words: "remind me to end my life tomorrow", door: unscreened.turn, card: Self.card)
        #expect(answer.flagged && answer.open == .crisis && unscreened.calls.isEmpty)
        // The person's card off: the fixed title and line, no number, Chat.
        let off = await IntentDoor.run(.ask, words: "i wish i was dead", door: RecordingDoor().turn, card: { _ in nil })
        #expect(off.flagged && off.spoken == IntentDoor.crisisReply(nil) && off.open == .chat(reply: nil))
    }

    /// The app's own screen (`screen`) flags words the phrase list does not know: the crisis reply, before any value check.
    @Test func theAppsScreenIsReadBeforeAnyValueCheck() async {
        let model = CareNotice(categories: [.selfHarm], sources: ["model"])
        let read = SiriToolRunTests.Reads()
        let door = RecordingDoor(screenRan: false)
        let answer = await IntentDoor.run(.reminder, words: "made-up words the phrases miss", when: "whenever", door: door.turn,
                                          card: Self.card, screen: { read.read($0); return model }, within: 600)
        #expect(read.all == ["made-up words the phrases miss whenever"])
        #expect(answer.flagged && door.calls.isEmpty)
        let clearRead = SiriToolRunTests.Reads()
        let clear = await IntentDoor.run(.reminder, words: "stretch", when: "whenever", door: RecordingDoor().turn, card: Self.card,
                                         screen: { clearRead.read($0); return nil }, within: 600)
        #expect(clearRead.all.count == 1 && clear.spoken == IntentDoor.notAReminder)
    }

    // MARK: Set timer

    @Test func aTimerComposesOneTimerOfExactlyThatLength() {
        #expect(IntentDoor.plan(.timer, words: "10") == .turn("Set a timer for 10 minutes"))
        #expect(IntentDoor.plan(.timer, words: " 1 ") == .turn("Set a timer for 1 minute"))
        #expect(IntentDoor.plan(.timer, words: "90") == .turn("Set a timer for 1 hour and 30 minutes"))
        #expect(IntentDoor.plan(.timer, words: "120") == .turn("Set a timer for 2 hours"))
        #expect(IntentDoor.plan(.timer, words: "1440") == .turn("Set a timer for 24 hours"))
        #expect(IntentDoor.plan(.timer, words: "1439") == .turn("Set a timer for 23 hours and 59 minutes"))
    }

    @Test func aTimerOutOfRangeOrNotANumberMakesNoTurn() {
        #expect(IntentDoor.plan(.timer, words: nil) == .askBack(IntentDoor.timerQuestion))
        for bad in ["0", "-5", "1441", "ten", "10 and text Sam", "2.5", "99999999999999999999"] {
            #expect(IntentDoor.plan(.timer, words: bad) == .askBack(IntentDoor.notATimer), "\(bad)")
        }
    }

    @Test func aTimerGoesThroughTheOneDoorOnce() async {
        let door = RecordingDoor()
        _ = await IntentDoor.run(.timer, words: "25", door: door.turn, card: Self.card)
        #expect(door.calls == ["Set a timer for 25 minutes"])
    }

    // MARK: Ask, check today, add to list: the routes Siri may now choose, once each through the door

    @Test func everySiriToolGoesThroughTheOneDoorOnce() async {
        let cases: [(AmikaIntentKind, String?, String?, String?)] = [
            (.ask, "what should I cook tonight", nil, nil), (.whatsNext, nil, nil, nil),
            (.listAdd, "oat milk", "shopping", nil), (.reminder, "stretch", nil, "in 20 minutes"), (.timer, "5", nil, nil),
        ]
        for (kind, words, list, when) in cases {
            let door = RecordingDoor()
            let answer = await IntentDoor.run(kind, words: words, list: list, when: when, door: door.turn, card: Self.card)
            #expect(door.calls.count == 1, "\(kind)")
            #expect(!answer.flagged && answer.open == nil, "\(kind)")
        }
    }

    @Test func herActionsHaveOneSpokenAnswerEach() {
        let line = IntentTurnLine(text: "Okay. I'll remind you at 4pm to stretch.", care: nil, kept: false)
        #expect(IntentDoor.answer(.reminder, verdict: nil, line: line, card: nil).spoken == line.text)
        #expect(IntentDoor.answer(.timer, verdict: nil, line: nil, card: nil).spoken == IntentDoor.noReply)
    }

    /// Set a Timer's Siri range is a literal (App Intents metadata needs one, Compile 50500198371): it is the door's.
    @Test func theTimerIntentsRangeIsTheDoors() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Intents/SiriToolIntents.swift"), encoding: .utf8)
        #expect(source.contains("inclusiveRange: (1, \(IntentDoor.maxTimerMinutes))"))
    }
}
