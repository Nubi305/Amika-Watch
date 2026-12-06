import Foundation
import Testing
@testable import AmikaCore

// Fable app review round 8 (lead → phone-hands): Hands.intent took 4 of the reviewer's 18 made-up talk sentences as
// a request, so her hands would answer a calendar or alarm question while he tells her something heavy. The reading
// (phone-turn's for MacNeed): who does the verb. An order to her, or a question put to her about his own things, is
// a request; "I/we" + the verb, a figure of speech, or a question about his life is talk.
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
            #expect(set.requests.allSatisfy { HandsIntent(rawValue: $0.intent) != nil })
        }
    }

    @Test func reviewerTalkIsTalk() {
        let taken = HandsTalkSets.taken(sets.reviewer.talk)
        #expect(taken.isEmpty, "taken \(taken.count) of 18: \(taken)")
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
}
