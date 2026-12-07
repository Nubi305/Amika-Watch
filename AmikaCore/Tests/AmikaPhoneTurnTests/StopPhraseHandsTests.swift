import Foundation
import Testing
import AmikaCore
@testable import AmikaPhoneTurnKit

// Round 29 (talk-flow's stop phrases): what the hands do with a whole "stop" / "cancel" / "never mind" / "that's all".
// With nothing of the hands waiting, none of them is theirs (talk-flow's StopPhrase runs after PhoneHands.line). On the
// answer to "Which one should I cancel?", "cancel", "never mind" and "that's all" cancel nothing (the lead's ruling),
// and "stop" is the stop rule's. Measured here: "that's all" used to cancel every timer she listed.
@Suite struct StopPhraseHandsTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test(arguments: ["stop", "cancel", "never mind", "that's all", "Stop.", "Cancel!", "Never mind.", "nevermind",
                      "that is all", "stop it", "cancel that"])
    func withNothingWaitingTheyAreNotTheHands(_ said: String) {
        var m = RouteMirror(paired: false)
        let r = m.route(said, now: t0)
        #expect(r.route.path == .her)
        #expect(!r.acted)
    }

    func asked() -> RouteMirror {
        var m = RouteMirror(paired: false)
        _ = m.route("set a timer for 5 minutes", now: t0)
        _ = m.route("set a timer called tea for 10 minutes", now: t0.addingTimeInterval(5))
        let q = m.route("cancel my timer", now: t0.addingTimeInterval(10))
        #expect(q.route.line?.contains("Which one should I cancel?") == true)
        return m
    }

    @Test(arguments: ["cancel", "never mind", "that's all", "That's all.", "that's it", "that is all", "that's all thanks",
                      "cancel nothing", "Cancel."])
    func onTheAnswerTurnTheyCancelNothing(_ said: String) {
        var m = asked()
        let r = m.route(said, now: t0.addingTimeInterval(15))
        #expect(r.route.path == .hands)
        #expect(r.route.line == "Okay, I cancelled nothing.")
        #expect(!r.acted)
        #expect(m.ledger.items.count == 2)
    }

    @Test func stopOnTheAnswerTurnIsTheStopRules() {
        var m = asked()
        let r = m.route("stop", now: t0.addingTimeInterval(15))
        #expect(r.route.path == .her)
        #expect(!r.acted)
        #expect(m.ledger.items.count == 2)
    }

    /// Round 30b (33-6): "all of them" picks both, and she asks first, naming each; his yes cancels them.
    @Test func allOfThemStillTakesBoth() {
        var m = asked()
        let r = m.route("all of them", now: t0.addingTimeInterval(15))
        #expect(!r.acted && r.route.line?.hasPrefix("Should I cancel both timers: ") == true, "\(r.route.line ?? "")")
        #expect(m.ledger.items.count == 2)
        let yes = m.route("yes", now: t0.addingTimeInterval(20))
        #expect(yes.acted)
        #expect(m.ledger.items.isEmpty)
    }
}
