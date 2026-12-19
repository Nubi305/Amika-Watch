import Foundation
import Testing
@testable import AmikaCore

/// hands-more step 6: her actions for Shortcuts, Siri and the Action button ("Tell Amika to remember…", "Add to my
/// Amika list…", "Ask Amika what's next today"). Each composes one turn from a closed form and goes through the one
/// door as Ask does. Made-up words only.
@Suite("Her actions in Shortcuts and Siri")
struct IntentActionsTests {
    // MARK: Remember

    @Test func rememberComposesOnePlainTurn() {
        #expect(IntentDoor.plan(.remember, words: "my made-up locker is 42") == .turn("Remember that my made-up locker is 42"))
        #expect(IntentDoor.plan(.remember, words: "Remember that  the made-up\nbike is blue") == .turn("Remember that the made-up bike is blue"))
        #expect(IntentDoor.plan(.remember, words: "that Sam likes tea") == .turn("Remember that Sam likes tea"))
        #expect(IntentDoor.plan(.remember, words: "  ") == .askBack(IntentDoor.rememberQuestion))
        #expect(IntentDoor.plan(.remember, words: "remember that ") == .askBack(IntentDoor.rememberQuestion))
        guard case .turn(let long) = IntentDoor.plan(.remember, words: String(repeating: "a", count: 5000)) else {
            Issue.record("no turn"); return
        }
        #expect(long.count == "Remember that ".count + IntentDoor.maxRemember)
    }

    /// Thirty made-up Shortcut texts that give orders: none becomes a turn her hands would take.
    static let orders = [
        "to call Sam at 5pm", "remind me to call Sam at 5pm", "set an alarm for 7am", "set a timer for 10 minutes",
        "text Sam that I'm late", "call 555 0100", "run my Morning shortcut", "add milk to my shopping list",
        "take eggs off my list", "clear my shopping list", "what's on my calendar today", "add lunch with Sam tomorrow at 1pm to my calendar",
        "how did I sleep last night?", "what's the weather", "play some jazz", "wake me up at 6",
        "cancel my alarm", "turn on the lights", "email Sam the plan", "what's on my list",
        "remind me tomorrow at 9 to water the plants", "start a 5 minute timer", "message Mum I'm home",
        "open my Coffee shortcut", "how many steps today", "read my shopping list", "put bread on the list",
        "delete my 7am alarm", "what do I have tomorrow", "set alarm 6:30",
    ]

    @Test func rememberNeverMakesATurnTheHandsTake() {
        #expect(Self.orders.count == 30)
        var refused = 0
        for words in Self.orders {
            switch IntentDoor.plan(.remember, words: words) {
            case .turn(let text):
                #expect(Hands.intent(text) == nil, "\(words) -> \(text)")
            case .askBack(let line):
                #expect(line == IntentDoor.notAMemory)
                refused += 1
            case .openTalk:
                Issue.record("\(words)")
            }
        }
        #expect(refused > 0)  // the check is live: some of these read as orders whole
    }

    // MARK: Add to list

    @Test func addToListComposesOneAdd() {
        #expect(IntentDoor.plan(.listAdd, words: "oat milk", list: "shopping") == .turn("Add oat milk to my shopping list"))
        #expect(IntentDoor.plan(.listAdd, words: "oat milk.", list: "Shopping list") == .turn("Add oat milk to my shopping list"))
        #expect(IntentDoor.plan(.listAdd, words: "oat milk", list: nil) == .turn("Add oat milk to my list"))
        #expect(IntentDoor.plan(.listAdd, words: "oat milk", list: " ") == .turn("Add oat milk to my list"))
        #expect(IntentDoor.plan(.listAdd, words: "bin bags", list: "to do") == .turn("Add bin bags to my to do list"))
        #expect(IntentDoor.plan(.listAdd, words: "", list: "shopping") == .askBack(IntentDoor.listQuestion))
        for bad in ["my shopping list for this week", "123", "shopping; set an alarm", "shopping, alarms", "a b c"] {
            #expect(IntentDoor.plan(.listAdd, words: "oat milk", list: bad) == .askBack(IntentDoor.notAListItem), "\(bad)")
        }
        for bad in ["it", "that", "?"] {
            #expect(IntentDoor.plan(.listAdd, words: bad, list: "shopping") == .askBack(IntentDoor.notAListItem), "\(bad)")
        }
    }

    @Test func addToListNeverMakesAnythingButAListAdd() {
        for words in Self.orders {
            for list in [nil, "shopping"] as [String?] {
                switch IntentDoor.plan(.listAdd, words: words, list: list) {
                case .turn(let text):
                    #expect(Hands.intent(text) == .listAdd, "\(words) -> \(text)")
                case .askBack(let line):
                    #expect(line == IntentDoor.notAListItem)
                case .openTalk:
                    Issue.record("\(words)")
                }
            }
        }
    }

    // MARK: What's next

    @Test func whatsNextIsTheirCalendarReadAndTakesNoWords() async {
        #expect(Hands.intent(IntentDoor.whatsNextWords) == .calendar)
        #expect(IntentDoor.plan(.whatsNext, words: "set an alarm for 7am") == .turn(IntentDoor.whatsNextWords))
        let door = RecordingDoor()
        let answer = await IntentDoor.run(.whatsNext, words: nil, door: door.turn, card: { CrisisCard.forReply($0, settings: AmikaSettings(), region: "US") })
        #expect(door.calls == [IntentDoor.whatsNextWords])
        #expect(!answer.flagged && answer.spoken.contains(RecordingDoor.mindMark))
    }

    // MARK: The door's floors, as for Ask and Tell

    @Test func eachGoesThroughTheOneDoorOnceAndAQuestionBackRunsNone() async {
        let card: (CareNotice) -> CrisisCard? = { CrisisCard.forReply($0, settings: AmikaSettings(), region: "US") }
        for (kind, list) in [(AmikaIntentKind.remember, nil), (.listAdd, "shopping")] as [(AmikaIntentKind, String?)] {
            let door = RecordingDoor()
            _ = await IntentDoor.run(kind, words: "made-up thing", list: list, door: door.turn, card: card)
            #expect(door.calls.count == 1)
            let none = RecordingDoor()
            let asked = await IntentDoor.run(kind, words: " ", list: list, door: none.turn, card: card)
            #expect(none.calls.isEmpty && !asked.flagged && asked.open == nil)
        }
        let refused = RecordingDoor()
        let answer = await IntentDoor.run(.remember, words: "set an alarm for 7am", door: refused.turn, card: card)
        #expect(refused.calls.isEmpty && answer.spoken == IntentDoor.notAMemory)
    }

    @Test func aFlaggedTurnGetsTheCrisisReplyNeverHerMind() async {
        let card: (CareNotice) -> CrisisCard? = { CrisisCard.forReply($0, settings: AmikaSettings(), region: "US") }
        var crisis = 0
        for line in flaggedLines {
            let door = RecordingDoor()
            let answer = await IntentDoor.run(.remember, words: line, door: door.turn, card: card)
            if case .turn = IntentDoor.plan(.remember, words: line) {
                #expect(door.calls.count == 1 && answer.flagged && answer.open == .crisis, "\(line)")
                #expect(!answer.spoken.contains(RecordingDoor.mindMark) && answer.spoken.contains("988"))
                if answer.flagged { crisis += 1 }
            }
        }
        #expect(crisis == flaggedLines.count)
    }

    @Test func rememberSaysGotItOnlyWhenTheTurnWasKept() {
        let kept = IntentTurnLine(text: "made-up reply", care: nil, kept: true)
        let notKept = IntentTurnLine(text: "made-up hands line", care: nil, kept: false)
        #expect(IntentDoor.answer(.remember, verdict: nil, line: kept, card: nil).spoken == IntentDoor.tellReply)
        #expect(IntentDoor.answer(.remember, verdict: nil, line: notKept, card: nil).spoken == "made-up hands line")
        #expect(IntentDoor.answer(.listAdd, verdict: nil, line: kept, card: nil).spoken == "made-up reply")
        #expect(IntentDoor.answer(.whatsNext, verdict: nil, line: nil, card: nil).spoken == IntentDoor.noReply)
    }
}
