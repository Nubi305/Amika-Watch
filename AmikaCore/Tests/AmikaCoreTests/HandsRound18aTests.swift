import Foundation
import Testing
@testable import AmikaCore

// Round 18-a (fable-review-app blind round 18 on d98f02a5, a data-loss blocker): after a narrowed "Which one should I
// cancel?", "both" / "all of them" cancelled every alarm or timer they had, ones she never listed included. The class:
// an answer to "Which one" can only touch the bookings she listed in that question (HandsReply.listed ->
// HandsSlot.askedWhich -> Hands.reply(among:)). The four shapes reproduced 4 of 4 on d98f02a5 before this fix.

private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)  // 2026-12-01 13:05, a Tuesday
private let days = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

private func alarm(_ id: String, _ daysAhead: Int, _ hour: Int, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .alarm, fireAt: tue.wall(daysAhead: daysAhead, hour: hour, minute: 0)!.timeIntervalSince1970,
                 text: name ?? "Alarm", name: name)
}

private func timer(_ id: String, minutes: Int, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .timer, fireAt: tue.now.timeIntervalSince1970 + Double(minutes * 60), text: "Your timer is done.", name: name)
}

/// Asks, then answers, the way the app does (PhoneHands.line): what was listed, and what was cancelled.
private func askThenAnswer(_ items: [HandsBooking], ask: String, answer: String) -> (asked: HandsReply?, listed: [String], cancelled: [String], reply: HandsReply?) {
    var l = HandsLedger()
    for b in items { l.add(b, now: tue.now) }
    var slot = HandsSlot()
    slot.began()
    guard let first = slot.turn(ask, now: tue.now),
          let asked = Hands.reply(to: first.text, intent: first.intent, clock: tue, ledger: l, id: "a", among: first.among)
    else { return (nil, [], [], nil) }
    guard let kind = asked.asksWhich else { return (asked, [], [], nil) }
    slot.askedWhich(kind, among: asked.listed, now: tue.now)
    slot.began()
    guard let next = slot.turn(answer, now: tue.now.addingTimeInterval(6)) else { return (asked, asked.listed, [], nil) }
    let reply = Hands.reply(to: next.text, intent: next.intent, clock: tue, ledger: l, id: "b", among: next.among)
    var ids: [String] = []
    for action in reply?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    ids += reply?.confirms.map(\.id) ?? []  // round 30b (33-6): more than one is named in her confirm first
    return (asked, asked.listed, ids, reply)
}

/// A small fixed-seed generator: the same cases every run.
private struct Seeded {
    var state: UInt64
    mutating func next(_ n: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((state >> 33) % UInt64(n))
    }
}

@Suite("Hands round 18-a: an answer to 'Which one' cancels only what she listed")
struct HandsRound18aTests {
    /// The four reproductions: two listed, a third not; "both" / "all of them" / "both of them" cancel the two.
    @Test func theFourReproductions() {
        let cases: [([HandsBooking], String, String, Set<String>)] = [
            ([alarm("r1", 1, 6, name: "run"), alarm("r2", 2, 6, name: "run"), alarm("n9", 0, 21)], "turn off the run alarm", "both", ["r1", "r2"]),
            ([alarm("s1", 1, 7), alarm("s2", 2, 7), alarm("n9", 0, 21)], "turn off my 7am alarm", "all of them", ["s1", "s2"]),
            ([timer("y1", minutes: 5, name: "yoga"), timer("y2", minutes: 10, name: "yoga"), timer("t45", minutes: 45)],
             "cancel the yoga timer", "both of them", ["y1", "y2"]),
            ([alarm("th1", 2, 7), alarm("th2", 2, 9), alarm("tn", 0, 21)], "cancel the thursday alarm", "both", ["th1", "th2"]),
        ]
        for (items, ask, answer, want) in cases {
            let got = askThenAnswer(items, ask: ask, answer: answer)
            #expect(Set(got.listed) == want, "\(ask): listed \(got.listed)")
            #expect(Set(got.cancelled) == want, "\(ask) / \(answer): cancelled \(got.cancelled)")
            // Round 30b (33-6): two picked are confirmed first, nothing cancelled on this turn.
            #expect(got.reply?.text.hasPrefix("Should I cancel both ") == true && got.reply?.actions.isEmpty == true, "\(got.reply?.text ?? "")")
        }
    }

    /// Un-narrowed: three listed, "both" is not three: she asks again and cancels nothing.
    @Test func bothWithThreeListedAsksAgain() {
        let got = askThenAnswer([alarm("a", 1, 6), alarm("b", 1, 7), alarm("c", 1, 8)], ask: "cancel my alarm", answer: "both")
        #expect(got.listed == ["a", "b", "c"] && got.cancelled.isEmpty)
        #expect(got.reply?.text.hasSuffix("Which one should I cancel?") == true && got.reply?.listed == ["a", "b", "c"])
    }

    /// Her line names each one: in the confirm (round 30b, 33-6), and again once their yes cancels them.
    @Test func herLineNamesEach() {
        let got = askThenAnswer([alarm("r1", 1, 6, name: "run"), alarm("r2", 2, 6, name: "run"), alarm("n9", 0, 21)],
                                ask: "turn off the run alarm", answer: "both")
        #expect(got.reply?.text == "Should I cancel both alarms: run tomorrow at 6am; run on Thursday at 6am? Say yes to cancel them, or no to keep them.")
        #expect(HandsAfter.reply(confirmed: got.reply?.confirms ?? [], clock: tue).text == "Okay. I cancelled 2 alarms: run tomorrow at 6am; run on Thursday at 6am.")
        #expect(askThenAnswer([alarm("a", 1, 6), alarm("b", 2, 7)], ask: "cancel my alarm", answer: "the second one").cancelled == ["b"])
    }

    /// The invariant, over generated ledgers (2 to 5 bookings, 2 to 4 listed, every answer form): what is cancelled is
    /// always a subset of what she listed; "both" cancels only when exactly two were listed.
    @Test func whatIsCancelledIsAlwaysWhatSheListed() {
        var rng = Seeded(state: 18)
        let names = ["run", "gym", "yoga", "pasta", "bins", "school", "meds"]
        var cases = 0
        var narrowed = 0
        for round in 0..<120 {
            let isTimer = rng.next(3) == 0
            let total = 2 + rng.next(4)               // 2...5
            let listedCount = min(total, 2 + rng.next(3))  // 2...4
            let shared = names[rng.next(names.count)]
            let mode = isTimer ? (rng.next(2) == 0 ? "name" : "all") : ["name", "day", "time", "all"][rng.next(4)]
            let sharedDay = 1 + rng.next(6)
            let sharedHour = 5 + rng.next(4)
            var items: [HandsBooking] = []
            for i in 0..<total {
                let inGroup = mode == "all" || i < listedCount
                let id = "b\(round)-\(i)"
                if isTimer {
                    let name = mode == "name" ? (inGroup ? shared : names.filter { $0 != shared }[i % (names.count - 1)] + "\(i)") : names[rng.next(names.count)]
                    items.append(timer(id, minutes: 3 + i * 7 + rng.next(5), name: name))
                } else {
                    switch mode {
                    case "name":
                        let other = names.filter { $0 != shared }[i % (names.count - 1)]
                        items.append(alarm(id, 1 + i, 6 + rng.next(4), name: inGroup ? shared : other))
                    case "day":
                        let day = inGroup ? sharedDay : ((sharedDay + i) % 6) + 1 == sharedDay ? 0 : ((sharedDay + i) % 6) + 1
                        items.append(alarm(id, day, inGroup ? 5 + i : 13 + i, name: rng.next(2) == 0 ? names[rng.next(names.count)] : nil))
                    case "time":
                        items.append(alarm(id, 1 + i, inGroup ? sharedHour : 20 + (i % 3)))
                    default:
                        items.append(alarm(id, 1 + rng.next(6), 5 + i))
                    }
                }
            }
            let noun = isTimer ? "timer" : "alarm"
            let ask: String
            switch mode {
            case "name": ask = "turn off the \(shared) \(noun)"
            case "day": ask = "cancel the \(days[(2 + sharedDay) % 7]) alarm"
            case "time": ask = "turn off my \(sharedHour)am alarm"
            default: ask = "cancel my \(noun)"
            }
            let answers = ["both", "both of them", "all of them", "all", "everything", "the first one", "the second one",
                           "the third one", "the last one", "the \(days[rng.next(7)]) one", "the \(names[rng.next(names.count)]) one",
                           "the one at \(5 + rng.next(8))", "the \(5 + rng.next(8))am one", "never mind", "seven", "neither",
                           "cancel all my \(noun)s", "um, both please", "all of them thanks"]
            for answer in answers {
                let got = askThenAnswer(items, ask: ask, answer: answer)
                guard got.asked?.asksWhich != nil else { continue }
                cases += 1
                if got.listed.count < items.count { narrowed += 1 }
                #expect(Set(got.cancelled).isSubset(of: Set(got.listed)),
                        "\(ask) / \(answer): listed \(got.listed), cancelled \(got.cancelled)")
                if answer.contains("both") && got.listed.count != 2 { #expect(got.cancelled.isEmpty, "\(ask) / \(answer)") }
                #expect(got.listed.count >= 2 && got.listed.count <= HandsTimer.listed)
            }
        }
        #expect(cases >= 200, "\(cases) cases")
        #expect(narrowed >= 100, "\(narrowed) narrowed cases")
    }
}
