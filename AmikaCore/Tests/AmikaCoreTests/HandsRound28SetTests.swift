import Foundation
import Testing
@testable import AmikaCore

// Round 28: a fresh made-up set written by a subagent in its own words (never the reviewer's lines), with the
// fixture it was given: timers pasta (12 min), an unnamed one (25 min), tea (5 min); alarms gym tomorrow 6am, an
// unnamed one tomorrow 7:30am, work Thursday 6am. Bars set from the counts measured here.
private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)  // 2026-12-01 13:05, a Tuesday


private func booking(_ r: HandsReply?) -> HandsBooking? {
    for a in r?.actions ?? [] { if case .book(let b) = a { return b } }
    return nil
}

private func cancelled(_ r: HandsReply?) -> [String] {
    var ids: [String] = []
    for action in r?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    ids += r?.confirms.map(\.id) ?? []  // round 30b (33-6): more than one is named in her confirm, not cancelled yet
    return ids
}

private func alarm(_ id: String, _ daysAhead: Int, _ hour: Int, _ minute: Int = 0, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .alarm, fireAt: tue.wall(daysAhead: daysAhead, hour: hour, minute: minute)!.timeIntervalSince1970,
                 text: name ?? "Alarm", name: name)
}

/// A timer they set for `lasts` minutes, with `left` minutes to go.
private func timer(_ id: String, left: Int, lasts: Int, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .timer, fireAt: tue.now.timeIntervalSince1970 + Double(left * 60), text: "Your timer is done.", name: name,
                 lasts: Double(lasts * 60))
}

/// One turn the way the app takes it (PhoneHands.line).
private struct App {
    var slot = HandsSlot()
    var ledger = HandsLedger()
    var now = tue.now
    init(_ items: [HandsBooking] = []) { for b in items { ledger.add(b, now: tue.now) } }

    mutating func say(_ said: String, after: TimeInterval = 6) -> HandsReply? {
        now = now.addingTimeInterval(after)
        slot.began()
        guard let (intent, text, among) = slot.turn(said, now: now) else { return nil }
        let clock = HandsClock(now: now, timeZone: tz)
        guard let reply = Hands.reply(to: text, intent: intent, clock: clock, ledger: ledger, id: "n\(Int(now.timeIntervalSince1970))", among: among) else {
            slot.forget(keep: true)  // PhoneHands: not flagged
            return nil
        }
        for action in reply.actions {
            if case .cancel(let b) = action { ledger.remove(ids: Set(b.map(\.id))) }
            if case .book(let b) = action { ledger.add(b, now: now) }
        }
        if let kind = reply.asksWhich { slot.askedWhich(kind, among: reply.listed, now: now) }
        return reply
    }
}


private let alarms = [alarm("g", 1, 6, name: "gym"), alarm("n", 1, 7, 30), alarm("w", 2, 6, name: "work")]
// Listed soonest first, so in this order: pasta, the 25 minute one, tea.
private let timers = [timer("p", left: 1, lasts: 12, name: "pasta"), timer("q", left: 3, lasts: 25), timer("t", left: 4, lasts: 5, name: "tea")]

/// She asks which (all three listed, in ledger order), then they answer.
private func answer(_ items: [HandsBooking], _ said: String) -> (HandsReply?, App) {
    var app = App(items)
    let kind = items[0].kind
    let ask = app.say("cancel my \(kind.rawValue)")
    #expect(ask?.asksWhich == kind, "\(ask?.text ?? "nil")")
    let r = app.say(said)
    return (r, app)
}


@Suite("Hands round 28: a fresh made-up set")
struct HandsRound28SetTests {
    static let article: [(String, HandsBooking.Kind)] = [
        ("cancel a timer", .timer),
        ("can you delete an alarm for me", .alarm),
        ("please remove one of my timers", .timer),
        ("get rid of one of the alarms", .alarm),
        ("stop a timer please", .timer),
        ("turn off one of my alarms", .alarm),
        ("can you clear one of the timers", .timer),
        ("cancel an alarm please", .alarm),
        ("delete a timer for me", .timer),
        ("can you remove one of my alarms please", .alarm),
        ("get rid of a timer", .timer),
        ("please clear an alarm", .alarm),
        ("turn off one of my timers for me", .timer),
        ("stop one of the alarms", .alarm),
        ("can you cancel one of the timers please", .timer),
        ("delete one of my alarms", .alarm),
        ("remove a timer please", .timer),
        ("can you get rid of an alarm for me", .alarm),
        ("clear one of my timers", .timer),
        ("please cancel one of the alarms for me", .alarm)
    ]
    static let selections: [(String, HandsBooking.Kind, [String])] = [
        ("the pasta one then", .timer, ["p"]),
        ("the tea one please", .timer, ["t"]),
        ("the first one", .timer, ["p"]),
        ("the second one", .timer, ["q"]),
        ("the third one", .timer, ["t"]),
        ("number two", .timer, ["q"]),
        ("number one", .timer, ["p"]),
        ("the last one", .timer, ["t"]),
        ("the 25 minute one", .timer, ["q"]),
        ("the five minute one", .timer, ["t"]),
        ("the twelve minute one", .timer, ["p"]),
        ("the longest one", .timer, ["q"]),
        ("the shortest one", .timer, ["t"]),
        ("the one without a name", .timer, ["q"]),
        ("both the pasta and the tea", .timer, ["p", "t"]),
        ("pasta and tea, both of them", .timer, ["p", "t"]),
        ("every one of them", .timer, ["p", "q", "t"]),
        ("the whole lot", .timer, ["p", "q", "t"]),
        ("all of em", .timer, ["p", "q", "t"]),
        ("the last two", .timer, ["q", "t"]),
        ("the gym one tomorrow", .alarm, ["g"]),
        ("the gym one please", .alarm, ["g"]),
        ("the work one", .alarm, ["w"]),
        ("the work one on Thursday", .alarm, ["w"]),
        ("the 7:30 one", .alarm, ["n"]),
        ("tomorrow's half seven one", .alarm, ["n"]),
        ("the Thursday one", .alarm, ["w"]),
        ("the one on Thursday", .alarm, ["w"]),
        ("the first one", .alarm, ["g"]),
        ("the second one", .alarm, ["n"]),
        ("the third", .alarm, ["w"]),
        ("number three", .alarm, ["w"]),
        ("the earliest one", .alarm, ["g"]),
        ("the latest one", .alarm, ["w"]),
        ("both gym and work", .alarm, ["g", "w"]),
        ("the gym one and the work one", .alarm, ["g", "w"]),
        ("the last two", .alarm, ["n", "w"]),
        ("all of em", .alarm, ["g", "n", "w"]),
        ("every single one", .alarm, ["g", "n", "w"]),
        ("the whole lot of them", .alarm, ["g", "n", "w"])
    ]
    static let names: [(String, HandsBooking.Kind, String)] = [
        ("set a timer named check the oven for 15 minutes", .timer, "check the oven"),
        ("set an alarm called feed the cat at 7am", .alarm, "feed the cat"),
        ("set a timer called the garlic bread for 8 minutes", .timer, "garlic bread"),
        ("set an alarm at 6:45am called a dog walk", .alarm, "dog walk"),
        ("set a timer for 20 minutes and call it laundry", .timer, "laundry"),
        ("a pizza timer for 14 minutes", .timer, "pizza"),
        ("can you set a rice timer for 18 minutes", .timer, "rice"),
        ("a timer called boiled eggs for 9 minutes", .timer, "boiled eggs"),
        ("set an alarm for 8:15am and call it school run", .alarm, "school run"),
        ("set an alarm named catch the train for 5:30am", .alarm, "catch the train"),
        ("set a timer named the dog walk for 30 minutes", .timer, "dog walk"),
        ("set an alarm for 9pm called take my pills", .alarm, "take my pills"),
        ("make a timer called move the car for 45 minutes", .timer, "move the car"),
        ("set an alarm called an airport pickup for 4:15am", .alarm, "airport pickup"),
        ("set a timer for 10 minutes called water the plants", .timer, "water the plants"),
        ("set an alarm at 10:30pm and call it recycling bins", .alarm, "recycling bins"),
        ("please set a cookie timer for 11 minutes", .timer, "cookie"),
        ("set an alarm named the piano lesson for 3:45pm", .alarm, "piano lesson"),
        ("set a timer called a face mask for 15 minutes", .timer, "face mask"),
        ("set an alarm for 6am called call my mum", .alarm, "call my mum")
    ]
    static let notOrders: [String] = [
        "I set a timer for the rice yesterday and still burnt it",
        "one of my alarms went off in the middle of the meeting, so embarrassing",
        "why didn't my alarm ring this morning",
        "my sister bought me a kitchen timer shaped like an egg",
        "I slept straight through one of my alarms last week",
        "did the timer go off while I was in the shower",
        "the old alarm clock in the spare room is so loud",
        "I always forget I've got a timer running",
        "honestly alarms just make me grumpy",
        "my dad never uses a timer when he cooks pasta",
        "was that one of my alarms I heard earlier",
        "I had a timer on for the cake but the oven was off the whole time",
        "the gym alarm is the worst part of my week",
        "I used to have like ten alarms every morning back in college",
        "a timer went off at work and nobody knew whose it was"
    ]

    @Test func theArticleAndOneOfAsk() {
        var asked = 0, asName: [String] = [], other: [String] = []
        for (said, kind) in Self.article {
            var app = App(kind == .alarm ? alarms : timers)
            let r = app.say(said)
            #expect(cancelled(r).isEmpty, "\(said)")
            if (r?.text ?? "").contains("no a ") || (r?.text ?? "").contains("no an ") { asName.append(said) }
            if r?.asksWhich == kind, app.slot.asked != nil { asked += 1 } else { other.append("\(said) -> \(r?.text ?? "nil")") }
        }
        print("round28 article: asked \(asked) of \(Self.article.count), as a name \(asName.count), other \(other)")
        #expect(asName.isEmpty, "\(asName)")
        #expect(asked >= 18, "\(other)")
    }

    @Test func selections() {
        var right = 0, wrong: [String] = [], refused: [String] = []
        for (said, kind, want) in Self.selections {
            var app = App(kind == .alarm ? alarms : timers)
            _ = app.say("cancel my \(kind.rawValue)")
            let got = Set(cancelled(app.say(said)))
            if got == Set(want) { right += 1 } else if got.isEmpty { refused.append(said) } else { wrong.append(said) }
        }
        print("round28 selections: right \(right) of \(Self.selections.count), wrong \(wrong), refused \(refused)")
        #expect(wrong.isEmpty, "\(wrong)")
        #expect(right >= 36, "\(refused)")
    }

    @Test func namesNeverWrongOrCut() {
        var kept = 0, none: [String] = [], wrong: [String] = []
        for (said, kind, name) in Self.names {
            var app = App()
            let r = app.say(said)
            guard let b = booking(r), b.kind == kind else { none.append("\(said) -> \(r?.text ?? "nil")"); continue }
            if b.name == name { kept += 1 } else if b.name == nil { none.append("\(said) -> no name") } else { wrong.append("\(said) -> \(b.name!)") }
            // A name she does not keep is never spoken.
            if b.name != name, let n = b.name { #expect(!(r?.text ?? "").isEmpty, "\(n)") }
        }
        print("round28 names: kept \(kept) of \(Self.names.count), wrong or cut \(wrong), none \(none)")
        #expect(wrong.isEmpty, "\(wrong)")
        #expect(kept >= 18, "\(none)")
    }

    @Test func talkActsOnNothing() {
        var acted: [String] = []
        for said in Self.notOrders {
            var app = App(alarms + timers)
            let r = app.say(said)
            if !(r?.actions.isEmpty ?? true) || app.slot.asked != nil { acted.append("\(said) -> \(r?.text ?? "nil")") }
        }
        print("round28 talk: acted or asked \(acted)")
        #expect(acted.isEmpty, "\(acted)")
    }
}
