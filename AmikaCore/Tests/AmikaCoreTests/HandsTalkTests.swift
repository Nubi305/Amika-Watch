import Foundation
import Testing
@testable import AmikaCore

// Fable app review round 8 (lead → phone-hands): Hands.intent took 4 of the reviewer's 18 made-up talk sentences as
// a request, so her hands would answer a calendar or alarm question while they tell her something heavy. The reading
// (phone-turn's for MacNeed): who does the verb. An order to her, or a question put to her about their own things, is
// a request; "I/we" + the verb, a figure of speech, or a question about their life is talk.
//
// The sets are in Fixtures/hands_talk_sets.json, read the same way by the Bridge's tests (bridge/reminders.py), so
// both languages are judged on one set. Each held-out set was committed before the rule it judges changed.
// Made-up sentences only.

struct HandsTalkSets: Decodable {
    struct Request: Decodable { let text: String; let intent: String }
    struct Reviewer: Decodable { let talk: [String]; let requests_for_the_mac: [String] }
    struct HeldOut: Decodable { let talk: [String]; let requests: [Request] }
    let reviewer: Reviewer
    let held_out_1: HeldOut
    let held_out_2: HeldOut
    let held_out_3: HeldOut
    struct Talk: Decodable { let talk: [String] }
    let reviewer_round_10: Talk

    static let shared: HandsTalkSets = {
        let url = Bundle.module.url(forResource: "Fixtures/hands_talk_sets", withExtension: "json")!
        return try! JSONDecoder().decode(HandsTalkSets.self, from: Data(contentsOf: url))
    }()

    static func taken(_ talk: [String]) -> [String] { talk.filter { Hands.intent($0) != nil } }
    static func lost(_ requests: [Request]) -> [String] {
        requests.filter { Hands.intent($0.text)?.rawValue != $0.intent }
            .map { "\($0.text) → \(Hands.intent($0.text)?.rawValue ?? "nil") (want \($0.intent))" }
    }
}

@Suite("Hands: talk is not a request (fable review round 8, rounds 1 and 2)")
struct HandsTalkTests {
    let sets = HandsTalkSets.shared

    @Test func setsAreTheirSize() {
        #expect(sets.reviewer.talk.count == 18)
        #expect(sets.reviewer.requests_for_the_mac.count == 33)
        for set in [sets.held_out_1, sets.held_out_2] {
            #expect(set.talk.count == 40)
            #expect(set.requests.count == 40)
        }
        #expect(sets.held_out_3.talk.count == 30)
        #expect(sets.held_out_3.requests.count == 20)
        #expect(sets.reviewer_round_10.talk.count == 4)
        for set in [sets.held_out_1, sets.held_out_2, sets.held_out_3] {
            #expect(set.requests.allSatisfy { HandsIntent(rawValue: $0.intent) != nil })
        }
    }

    @Test func reviewerTalkIsTalk() {
        let taken = HandsTalkSets.taken(sets.reviewer.talk + sets.reviewer_round_10.talk)
        #expect(taken.isEmpty, "taken \(taken.count) of 22: \(taken)")
    }

    /// Round 3's held-out set (D-422, precision first): at most 1 of 30 talk taken, at most 3 of 20 requests lost.
    /// Round 4: a reminder books only with a time, so round 3's one known ("Remind me to breathe, I can't") is talk.
    @Test func heldOut3() {
        let taken = HandsTalkSets.taken(sets.held_out_3.talk), lost = HandsTalkSets.lost(sets.held_out_3.requests)
        #expect(taken.isEmpty, "taken \(taken.count) of 30: \(taken)")  // round 4: 0 (bar 1)
        #expect(lost.count <= 1, "lost \(lost.count) of 20: \(lost)")  // round 4: 1 (bar 3)
    }

    /// Round 1's held-out set, seen since round 1: nothing taken, nothing lost.
    @Test func heldOut1() {
        let taken = HandsTalkSets.taken(sets.held_out_1.talk), lost = HandsTalkSets.lost(sets.held_out_1.requests)
        #expect(taken.isEmpty, "taken \(taken.count) of 40: \(taken)")
        #expect(lost.isEmpty, "lost \(lost.count) of 40: \(lost)")
    }

    /// Round 2's held-out set: at most 1 talk taken, at most 2 requests lost.
    @Test func heldOut2() {
        let taken = HandsTalkSets.taken(sets.held_out_2.talk), lost = HandsTalkSets.lost(sets.held_out_2.requests)
        #expect(taken.count <= 1, "taken \(taken.count) of 40: \(taken)")
        #expect(lost.count <= 2, "lost \(lost.count) of 40: \(lost)")
    }

    /// The same numbers amika-watch-bridge/tests/test_hands_talk.py computes from the same JSON with
    /// bridge/reminders.py: talk the reminder rule takes, and requests it reads wrong.
    @Test func reminderCountsMatchTheBridge() {
        func asks(_ t: String) -> Int { HandsReminder.asks(t) ? 1 : 0 }
        var got: [String: Int] = [
            "reviewer_talk_taken": (sets.reviewer.talk + sets.reviewer_round_10.talk).map(asks).reduce(0, +),
            "reviewer_mac_requests_as_reminders": sets.reviewer.requests_for_the_mac.map(asks).reduce(0, +),
        ]
        for (name, set) in [("held_out_1", sets.held_out_1), ("held_out_2", sets.held_out_2), ("held_out_3", sets.held_out_3)] {
            got["\(name)_talk_taken"] = set.talk.map(asks).reduce(0, +)
            got["\(name)_requests_wrong"] = set.requests.filter { HandsReminder.asks($0.text) != ($0.intent == "reminder") }.count
        }
        #expect(got == ["reviewer_talk_taken": 0, "reviewer_mac_requests_as_reminders": 0, "held_out_1_talk_taken": 0,
                        "held_out_1_requests_wrong": 0, "held_out_2_talk_taken": 0, "held_out_2_requests_wrong": 0,
                        "held_out_3_talk_taken": 0, "held_out_3_requests_wrong": 0])
    }

    @Test func whoDoesTheVerb() {
        for talk in ["I wish someone would remind me why I keep trying", "Remind me why I bother",
                     "Please don't remind me of him", "We used to remind me to eat, she and I", "Remind me that it gets better",
                     "Can you remind me why I'm still here"] {
            #expect(!HandsReminder.asks(talk), "\(talk)")
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
        for asked in ["Remind me at 4pm to stretch", "I'm late, so remind me at 5 to call the bank",
                      "hey amika, can you remind me in 20 minutes to check the oven", "I need you to remind me at 6 to call Jo",
                      "Remind me at 5 that the plumber comes", "Honestly just remind me in 15 minutes to flip the steak",
                      "Would you mind reminding me tomorrow at noon to pay rent", "remind me at 6"] {
            #expect(HandsReminder.asks(asked), "\(asked)")
            #expect(Hands.intent(asked) == .reminder, "\(asked)")
        }
    }
}
