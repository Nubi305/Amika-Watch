import Foundation
import Testing
@testable import AmikaCore

// Round 20 (fable-review-app blind round 20 on d12ad4c4). 20-a, a data-loss blocker: after "Which one should I
// cancel?", an answer that keeps, leaves or excepts one ("keep the Thursday one", "all except the run one") cancelled
// exactly that one, or everything. The class (D-431): an answer is a selection only when the whole of it is a closed
// lead-in, a selector and a closed tail; anything that keeps, leaves or excepts cancels nothing and she asks again.
// 20-b: her lines on the answer turn speak of the ones she named only. 20-c: ordinals count in the order she spoke.
// 20-e: the app's three calls to PhoneHands.turnBegins. Made-up lines written for this file.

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

/// What the order picks: cancelled now, or (round 29: more than one) what she asks them to confirm (HandsRound29Tests:
/// nothing is cancelled before their yes).
private func cancelled(_ r: HandsReply?) -> [String] {
    var ids: [String] = []
    for action in r?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    return ids + (r?.confirms.map(\.id) ?? [])
}

/// Asks, then answers `after` seconds later, the way the app does (PhoneHands.line).
private func askThenAnswer(_ items: [HandsBooking], ask: String, answer: String, after: TimeInterval = 6)
    -> (asked: HandsReply?, listed: [String], reply: HandsReply?) {
    var l = HandsLedger()
    for b in items { l.add(b, now: tue.now) }
    var slot = HandsSlot()
    slot.began()
    guard let first = slot.turn(ask, now: tue.now),
          let asked = Hands.reply(to: first.text, intent: first.intent, clock: tue, ledger: l, id: "a", among: first.among),
          let kind = asked.asksWhich
    else { return (nil, [], nil) }
    slot.askedWhich(kind, among: asked.listed, now: tue.now)
    slot.began()
    let later = tue.now.addingTimeInterval(after)
    guard let next = slot.turn(answer, now: later) else { return (asked, asked.listed, nil) }
    let clock = HandsClock(now: later, timeZone: tz)
    return (asked, asked.listed, Hands.reply(to: next.text, intent: next.intent, clock: clock, ledger: l, id: "b", among: next.among))
}

private struct Seeded {
    var state: UInt64
    mutating func next(_ n: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((state >> 33) % UInt64(n))
    }
}

@Suite("Hands round 20: keep / leave / except is not a selection; lines speak of what she named; ordinals as she said")
struct HandsRound20Tests {
    /// The grammar (D-434 replaced 20-a's): a selection is the whole answer; what keeps, leaves or excepts is not one.
    @Test func whatIsASelection() {
        // Thursday 6am, Friday 6am "run", Saturday 7am "gym"; asked at Tuesday 13:05.
        let listed = [alarm("thu", 2, 6), alarm("fri", 3, 6, name: "run"), alarm("sat", 4, 7, name: "gym")]
        let spoken = listed.map(\.id)
        func read(_ said: String) -> HandsCancelParse.Answer {
            HandsCancelParse.answer(said, kind: .alarm, spoken: spoken, listed: listed, clock: tue)
        }
        func picked(_ said: String) -> [String]? {
            if case .pick(let b) = read(said) { return b.map(\.id) }
            return nil
        }
        let picks: [(String, [String])] = [
            ("all of them", spoken), ("um, all of them please", spoken), ("the second one", ["fri"]), ("just the first one", ["thu"]),
            ("The Thursday one.", ["thu"]), ("thursday", ["thu"]), ("the 7am one", ["sat"]), ("7am", ["sat"]),
            ("the run one", ["fri"]), ("only the gym one please", ["sat"]), ("cancel the saturday one", ["sat"]),
            ("number three", ["sat"]), ("the last one", ["sat"]), ("the run one and the gym one", ["fri", "sat"]),
        ]
        for (said, ids) in picks { #expect(picked(said) == ids, "\(said)") }
        for said in ["keep the thursday one", "not the first one", "leave the run one", "all except the gym one",
                     "all of them but the friday one", "don't cancel the second one", "both, no wait, keep the 7am one",
                     "everything except tomorrow's", "the thursday one, not the friday one", "cancel the one I didn't set",
                     "the gymnastics one", "the first one i think maybe"] {
            #expect(picked(said) == nil, "\(said)")
        }
        for said in ["never mind", "neither", "forget it"] {
            guard case .nothing = read(said) else { Issue.record("\(said)"); continue }
        }
        for said in ["how was your day", "my first gym session was rough", "both of my kids are sick", "is the second one set?"] {
            guard case .notMine = read(said) else { Issue.record("\(said)"); continue }
        }
    }

    /// The property: for every listed booking and every keep / leave / not / except frame around a selector (with and
    /// without "one", lower case, a filler first), nothing is cancelled; and the 18-a subset property still holds.
    @Test func keepingOneCancelsNothing() {
        var rng = Seeded(state: 20)
        let names = ["run", "gym", "yoga", "pasta", "bins", "school", "meds"]
        let frames = ["keep the %@", "keep the %@ one", "leave the %@ one", "leave %@", "not the %@ one", "not the %@",
                      "don't cancel the %@ one", "do not cancel the %@", "all except the %@ one", "all of them except %@",
                      "everything but the %@ one", "cancel all but the %@", "all of them but not the %@ one", "the other one, not %@",
                      "skip the %@ one", "spare the %@ one", "cancel them all apart from the %@", "not %@ one",
                      "i want to keep the %@ one", "the %@ one stays, cancel the other", "the %@ one instead of the other"]
        let fillers = ["", "um ", "ok so ", "oh "]
        var cases = 0
        var narrowed = 0
        for round in 0..<40 {
            let isTimer = rng.next(3) == 0
            let total = 2 + rng.next(4)
            let listedCount = min(total, 2 + rng.next(3))
            let shared = names[rng.next(names.count)]
            var items: [HandsBooking] = []
            for i in 0..<total {
                let inGroup = i < listedCount
                let id = "k\(round)-\(i)"
                if isTimer {
                    items.append(timer(id, minutes: 3 + i * 7, name: inGroup ? shared : names.filter { $0 != shared }[i % 6] + "x"))
                } else {
                    items.append(alarm(id, 1 + i, inGroup ? 6 : 20, name: inGroup ? shared : nil))
                }
            }
            let noun = isTimer ? "timer" : "alarm"
            let ask = isTimer ? "cancel the \(shared) timer" : "turn off my 6am alarm"
            // Selectors for each listed one: its ordinal, its day, its time, its name.
            let ordinals = ["first", "second", "third", "fourth"]
            for li in 0..<listedCount {
                var selectors = [ordinals[li], shared]
                if !isTimer { selectors += [days[(2 + 1 + li) % 7], "6am", "6"] }
                for _ in 0..<3 {
                    let frame = frames[rng.next(frames.count)]
                    let sel = selectors[rng.next(selectors.count)]
                    let said = fillers[rng.next(fillers.count)] + String(format: frame, sel)
                    let got = askThenAnswer(items, ask: ask, answer: said)
                    guard got.asked?.asksWhich != nil else { continue }
                    cases += 1
                    if got.listed.count < items.count { narrowed += 1 }
                    #expect(cancelled(got.reply).isEmpty, "\(ask) / \(said): \(got.reply?.text ?? "nil")")
                    #expect(Set(cancelled(got.reply)).isSubset(of: Set(got.listed)))
                    if let text = got.reply?.text { #expect(!text.contains("You have no"), "\(said): \(text)") }
                    _ = noun
                }
            }
        }
        #expect(cases >= 300, "\(cases) cases")
        #expect(narrowed >= 100, "\(narrowed) narrowed")
    }

    /// The same meanings as a whole order, outside the answer turn: she cancels nothing and asks.
    @Test func aCancelThatKeepsSomeAsks() {
        var l = HandsLedger()
        for b in [alarm("t", 2, 7), alarm("f", 3, 7), alarm("r", 3, 6, name: "run")] { l.add(b, now: tue.now) }
        for said in ["cancel all my alarms except the thursday one", "turn off all my alarms but leave the run one",
                     "delete every alarm apart from friday's", "cancel my alarms, not the run one", "cancel all alarms but keep thursday"] {
            let intent = Hands.intent(said) ?? .cancelAlarm
            let r = Hands.reply(to: said, intent: intent, clock: tue, ledger: l, id: "x")
            #expect(cancelled(r).isEmpty, "\(said): \(r?.text ?? "nil")")
        }
        // Plain cancels are unchanged.
        let all = Hands.reply(to: "cancel all my alarms", intent: .cancelAlarm, clock: tue, ledger: l, id: "x")
        #expect(Set(cancelled(all)) == ["t", "f", "r"])
    }

    /// 20-b: on the answer turn, a booking outside her list: she does not say they have none, nor count her list as all.
    @Test func herLinesSpeakOfWhatSheNamed() {
        let items = [alarm("r1", 1, 6, name: "run"), alarm("r2", 2, 6, name: "run"), alarm("g", 0, 21, name: "gym")]
        // D-434: a name she did not list is no selection, and nothing is cancelled. Round 28: shaped as a selection,
        // it gets her one re-ask of what she named, not her mind.
        let gym = askThenAnswer(items, ask: "turn off the run alarm", answer: "the gym one")
        #expect(gym.reply?.asksWhich == .alarm && cancelled(gym.reply).isEmpty, "\(gym.reply?.text ?? "nil")")
        #expect(gym.reply?.text.contains("gym") == false)
        for answer in ["the tonight one", "the one at 9pm", "the saturday one"] {
            let got = askThenAnswer(items, ask: "turn off the run alarm", answer: answer)
            #expect(cancelled(got.reply).isEmpty, "\(answer)")
            let text = got.reply?.text ?? ""
            #expect(!text.contains("You have no") && !text.contains("You have 2"), "\(answer): \(text)")
            #expect(text.hasPrefix("That's not one I named, so I cancelled nothing. The 2 I named: "), "\(answer): \(text)")
        }
        let keep = askThenAnswer(items, ask: "turn off the run alarm", answer: "keep the thursday one")
        #expect(keep.reply?.text == nil)  // D-434: not a selection, and no listed name, ordinal or both / all in it: her mind's
        // Round 24-d: the re-ask is for an answer that opens with its selector; "keep the run one" is her mind's.
        let keepRun = askThenAnswer(items, ask: "turn off the run alarm", answer: "keep the run one")
        #expect(keepRun.reply?.text == nil && cancelled(keepRun.reply).isEmpty)
        let runAnd = askThenAnswer(items, ask: "turn off the run alarm", answer: "the run one or whatever")
        #expect(runAnd.reply?.text == "I cancelled nothing. The 2 I named: run tomorrow at 6am; run on Thursday at 6am. Which one should I cancel?")
        #expect(runAnd.reply?.listed == ["r1", "r2"])
    }

    /// 20-c: "the first one" is the first she said, even if it has finished; with the same name twice her line says
    /// which by the time left.
    @Test func ordinalsCountAsSheSaid() {
        let items = [timer("y1", minutes: 1, name: "yoga"), timer("y2", minutes: 10, name: "yoga"), timer("p", minutes: 30, name: "pasta")]
        // The first fires before they answer.
        let gone = askThenAnswer(items, ask: "cancel the yoga timer", answer: "the first one", after: 90)
        #expect(gone.listed == ["y1", "y2"])
        #expect(cancelled(gone.reply).isEmpty, "\(gone.reply?.text ?? "")")
        #expect(gone.reply?.text.hasPrefix("The first one I named has finished already, so I cancelled nothing.") == true, "\(gone.reply?.text ?? "")")
        let second = askThenAnswer(items, ask: "cancel the yoga timer", answer: "the second one", after: 90)
        #expect(cancelled(second.reply) == ["y2"])
        #expect(second.reply?.text == "Okay. I cancelled your yoga timer with 9 minutes left.", "\(second.reply?.text ?? "")")
        // While both run, the line still says which.
        let first = askThenAnswer(items, ask: "cancel the yoga timer", answer: "the first one")
        #expect(cancelled(first.reply) == ["y1"] && first.reply?.text == "Okay. I cancelled your yoga timer with 1 minute left.",
                "\(first.reply?.text ?? "")")
        // "both" counts what she said: one finished, the other is cancelled.
        let both = askThenAnswer(items, ask: "cancel the yoga timer", answer: "both", after: 90)
        #expect(cancelled(both.reply) == ["y2"], "\(both.reply?.text ?? "")")
    }

    /// 20-e: the app calls PhoneHands.turnBegins at each turn's three entries (the lead's PhoneModel).
    @Test func theAppBeginsEachTurn() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.components(separatedBy: "PhoneHands.shared.turnBegins()").count - 1 >= 3)
    }
}
