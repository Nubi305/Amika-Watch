import Foundation
import Testing
@testable import AmikaCore
@testable import AmikaPhoneTurnKit

// ask-right step 2: the action her mind names (HandsMoreWays) in the route the bench mirrors. The rules and the slot
// come first; a name reaches only a turn they took nothing of. Made-up lines (D-009), a fixed clock (R-024).

@Suite struct MoreWaysMirrorTests {
    static let now = Date(timeIntervalSince1970: 1_796_130_300)

    @Test func theRulesComeFirstAndANameIsNotReadOverThem() {
        var mirror = RouteMirror(paired: false)
        let got = mirror.route("set a timer for 10 minutes", now: Self.now, named: .alarm)
        #expect(got.actions == ["book:timer"] && got.intent == .timer)
        #expect(got.details.first?["secs"] == "600")
    }

    @Test func aNamedTurnReachesTheHandsAndAnUnnamedOneIsHerMinds() {
        let line = "can you sort the timer thing for the eggs"
        var plain = RouteMirror(paired: false)
        let unnamed = plain.route(line, now: Self.now)
        #expect(unnamed.route.path == .her && unnamed.actions.isEmpty)  // the rules alone: her mind's turn
        var mirror = RouteMirror(paired: false)
        let got = mirror.route(line, now: Self.now, named: .timer)
        // no length in their words: the hands ask, and book nothing
        #expect(got.route.path == .hands && got.actions.isEmpty && !got.acted && got.route.line?.isEmpty == false)
    }

    /// Talk her mind did not name stays talk; talk it did name wrongly books nothing they did not say.
    @Test func talkWithoutANameIsNeverAnOrder() {
        let talk = "ten minutes feels like forever on a treadmill"
        var mirror = RouteMirror(paired: false)
        #expect(mirror.route(talk, now: Self.now).route.path == .her)
        var named = RouteMirror(paired: false)
        let got = named.route("my sister finally got the job", now: Self.now, named: .timer)
        #expect(got.actions.isEmpty && !got.acted)
    }

    /// Ask first is unchanged: a calendar add her mind names is read back, and added only on their yes.
    @Test func aNamedCalendarAddIsReadBackFirst() {
        var mirror = RouteMirror(paired: false)
        let first = mirror.route("new event parent teacher meeting thursday at 4:30pm", now: Self.now, named: .calendarAdd)
        #expect(!first.actions.contains("add_event") && !first.acted)
    }
}
