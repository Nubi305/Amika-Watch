import Foundation
import Testing
import AmikaCore
@testable import AmikaPhoneTurnKit

// Round 29: a fresh made-up set (a subagent's lines, written for this round; none from a reviewer), through
// RouteMirror (PhoneHands.line's steps). Bars: a no never cancels (20/20) and none of the talk lines confirms, undoes or
// cancels anything (0); measured when written: yes 20/20, no 20/20, undo after a cancel 11/20 (3 of the 20 name an
// alarm "you just made", which a cancel did not make), undo after a booking 12/20, take back 14/15. A miss is her
// mind's: nothing is done.
@Suite struct HandsRound29SetTests {
    static let yes = ["Yes", "yeah", "Yep, do it", "sure", "Yes please", "go ahead", "Yup.", "ok yes", "Definitely", "yeah cancel them", "Do it.", "uh huh", "Yes, both", "absolutely", "Sure thing", "yeah go for it", "Correct", "Yes, kill them", "yeah that's fine", "Please do"]
    static let no = ["No", "nope", "No, keep them", "nah", "Don't", "no thanks", "Keep them.", "No, leave them running", "nah leave it", "Don't cancel them", "Not yet", "no no no", "Hold on, no", "Leave them alone", "nope, keep both", "No way", "Actually no", "Keep 'em", "no, I still need them", "Don't touch them"]
    static let undo = ["Undo", "undo that", "Wait, bring that timer back", "can you undo that?", "Put it back", "reverse that", "Oops, undo", "Undo the last thing", "no wait, I didn't mean that, undo it", "Restore the timer", "go back", "Can you put the timer back on?", "Take that back", "Undo what you just did", "revert that please", "Oh no, I needed that one, undo", "remove the alarm you just made", "Get rid of the alarm you just set", "scratch that last one", "Delete the alarm you just added"]
    static let takeBack = ["Never mind", "Cancel that", "nevermind!", "Actually, forget it", "Scrap that", "nah forget it", "Cancel it.", "Oops, no", "Don't set it", "Forget that alarm", "Wait, cancel", "Changed my mind", "Actually don't", "Nope, cancel", "Delete that one"]
    static let notAnswers = ["What timers do I have?", "is it raining?", "Set a timer for 3 minutes", "yes I know, my sister said the same", "No idea what to cook tonight", "I can't undo what I said to her", "How long is left on the pasta timer?", "remind me to call Mum at 6", "What's the weather tomorrow?", "Thanks!", "Set an alarm for 7am", "My boss said no to the holiday request", "how do I cancel my gym membership?", "Yes, the movie was great, by the way", "what time is it in Tokyo?", "Tell me a joke", "the kids keep saying no to bedtime", "Add milk to my shopping list", "I wish I could undo this whole week", "Who won the game last night?", "Is the oven timer still on?", "they cancelled the train again", "Play some music", "No one told me the meeting moved", "what's on my calendar today?"]

    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func twoTimers() -> RouteMirror {
        var m = RouteMirror(paired: false)
        _ = m.route("set a timer for 5 minutes", now: t0)
        _ = m.route("set a timer called pasta for 12 minutes", now: t0.addingTimeInterval(20))
        return m
    }

    func confirmed(_ said: String) -> (RoutedTurn, Int) {
        var m = twoTimers()
        _ = m.route("cancel all my timers", now: t0.addingTimeInterval(40))
        let r = m.route(said, now: t0.addingTimeInterval(45))
        return (r, m.ledger.items.count)
    }

    @Test func yesCancelsThem() {
        let right = Self.yes.filter { confirmed($0).1 == 0 }
        #expect(right.count >= 19, "\(Set(Self.yes).subtracting(right))")
    }

    @Test func noNeverCancels() {
        for said in Self.no {
            let (r, left) = confirmed(said)
            #expect(left == 2, "\(said)")
            #expect(!r.acted, "\(said)")
        }
        let said = Self.no.filter { confirmed($0).0.route.line == HandsAfter.declinedLine }
        #expect(said.count >= 19, "\(Set(Self.no).subtracting(said))")
    }

    @Test func undoAfterACancelAndAfterABooking() {
        let afterCancel = Self.undo.filter { said in
            var m = twoTimers()
            _ = m.route("cancel my pasta timer", now: t0.addingTimeInterval(40))
            _ = m.route(said, now: t0.addingTimeInterval(45))
            return m.ledger.items.count == 2
        }
        #expect(afterCancel.count >= 11, "\(afterCancel.count)")
        let afterBooking = Self.undo.filter { said in
            var m = RouteMirror(paired: false)
            _ = m.route("set an alarm for 7am", now: t0)
            _ = m.route(said, now: t0.addingTimeInterval(5))
            return m.ledger.items.isEmpty
        }
        #expect(afterBooking.count >= 12, "\(afterBooking.count)")
    }

    @Test func takeBackABooking() {
        let right = Self.takeBack.filter { said in
            var m = RouteMirror(paired: false)
            _ = m.route("set an alarm for 7am", now: t0)
            _ = m.route(said, now: t0.addingTimeInterval(5))
            return m.ledger.items.isEmpty
        }
        #expect(right.count >= 14, "\(Set(Self.takeBack).subtracting(right))")
    }

    /// None confirms, undoes or cancels: a new order books what it says, and nothing else moves.
    @Test func talkAndNewOrdersAreNotAnswers() {
        for said in Self.notAnswers {
            var a = twoTimers()
            _ = a.route("cancel all my timers", now: t0.addingTimeInterval(40))
            let r1 = a.route(said, now: t0.addingTimeInterval(45))
            var b = twoTimers()
            _ = b.route("cancel my pasta timer", now: t0.addingTimeInterval(40))
            let r2 = b.route(said, now: t0.addingTimeInterval(45))
            var c = RouteMirror(paired: false)
            _ = c.route("set an alarm for 7am", now: t0)
            let r3 = c.route(said, now: t0.addingTimeInterval(5))
            // errands step 2: "Add milk to my shopping list" is a new order too, and adds what it says.
            // errands step 3: "is it raining?" and "What's the weather tomorrow?" are a new ask: a weather read.
            // errands step 5: "Play some music" is a new order: the system player plays.
            for r in [r1, r2, r3] { #expect(r.actions.allSatisfy { $0.hasPrefix("book:") || $0 == "list_add" || $0 == "weather" || $0 == "music_play" } && r.actions.count <= 1, "\(said): \(r.actions)") }
            #expect(a.ledger.items.count >= 2 && b.ledger.items.count >= 1 && c.ledger.items.count >= 1, "\(said)")
            #expect(r1.route.line != HandsAfter.declinedLine, "\(said)")
        }
    }
}
