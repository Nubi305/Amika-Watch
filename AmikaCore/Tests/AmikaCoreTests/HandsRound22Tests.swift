import Foundation
import Testing
@testable import AmikaCore

// Round 22 (fable-review-app blind round 22 on 6597610f), D-434: a cancel acts only when the WHOLE utterance parses in a
// closed grammar with nothing left over (HandsCancelParse). 22-a names matched by substring; 22-b one timer left and
// any digit or day cancelled it; 22-c keep wording not on a list, or a negated order; 22-d a selection said as a
// question; 22-e the answer turn re-asked before Hands.intent ran. The blind lines below were written by a subagent
// for this round (made up, none of them the reviewer's).

private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)  // 2026-12-01 13:05, a Tuesday

private func alarm(_ id: String, _ daysAhead: Int, _ hour: Int, _ minute: Int = 0, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .alarm, fireAt: tue.wall(daysAhead: daysAhead, hour: hour, minute: minute)!.timeIntervalSince1970,
                 text: name ?? "Alarm", name: name)
}

private func timer(_ id: String, minutes: Int, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .timer, fireAt: tue.now.timeIntervalSince1970 + Double(minutes * 60), text: "Your timer is done.", name: name)
}

/// A: gym tomorrow (Wednesday) 6am; B: gym Thursday 6am; C: Friday 7:30am. Asked "cancel my gym alarm", she lists A, B.
private let blind = [alarm("A", 1, 6, name: "gym"), alarm("B", 2, 6, name: "gym"), alarm("C", 3, 7, 30)]

/// What the order picks: cancelled now, or (round 29: more than one) what she asks them to confirm (HandsRound29Tests:
/// nothing is cancelled before their yes).
private func cancelled(_ r: HandsReply?) -> [String] {
    var ids: [String] = []
    for action in r?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    return ids + (r?.confirms.map(\.id) ?? [])
}

private func booked(_ r: HandsReply?) -> Bool {
    (r?.actions ?? []).contains { if case .book = $0 { return true } else { return false } }
}

/// One turn the way the app takes it (PhoneHands.line): the slot, the reply, and the slot set from her reply.
private struct App {
    var slot = HandsSlot()
    var ledger = HandsLedger()
    var now = tue.now
    init(_ items: [HandsBooking]) { for b in items { ledger.add(b, now: tue.now) } }

    /// nil: not the hands' turn (her mind's).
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

private struct Seeded {
    var state: UInt64
    mutating func next(_ n: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((state >> 33) % UInt64(n))
    }
}

@Suite("Hands round 22 (D-434): a cancel acts only on a whole utterance in a closed grammar")
struct HandsRound22Tests {
    static let talk = [
        "honestly i'm so tired today",
        "um what's the weather looking like tomorrow",
        "you know what the gym has been brutal lately",
        "i slept like four hours last night",
        "ok random question do you ever get bored",
        "my boss called me into his office today and it was weird",
        "yeah the first time i went to that gym i almost passed out",
        "do you think six am is too early to work out",
        "thursday is gonna be a long day at work",
        "i love that song they were playing at the gym this morning",
        "both my brothers are coming over this weekend",
        "what's a good thing to eat before lifting",
        "man i hate waking up when it's still dark out",
        "tomorrow's my mom's birthday actually",
        "it's been raining all day here",
        "how do you even know what time it is",
        "one of my friends just got engaged",
        "all of my muscles are sore from monday",
        "my alarm clock as a kid was this ugly plastic rooster",
        "friday can't come soon enough",
        "yeah i think i'm getting a cold",
        "what's your favorite day of the week",
        "i ran like three miles today which is a lot for me",
        "my roommate leaves the tv on all night and it drives me crazy",
        "um i was thinking about getting a dog",
        "the second half of the game last night was insane",
        "is it normal to feel this tired after leg day",
        "my coworkers keep inviting me out and i never want to go with them",
        "i had pancakes for breakfast",
        "seven thirty is when the bus usually comes by my place",
        "why do mondays always feel so long",
        "today was actually pretty good",
        "ok so i finally finished that book",
        "i'm thinking about switching gyms the one by my place is too crowded",
        "i could really use a good laugh right now",
        "my sister says i should go to bed earlier and she's probably right",
        "wednesday is pizza night at my place",
        "it's kind of weird talking to my phone like this",
        "i keep thinking about what you said yesterday",
        "both of the trainers there are super nice",
    ]
    static let orders = [
        "set a timer for 20 minutes",
        "um set an alarm for 5:45 tomorrow morning",
        "remind me to call my dad at 7pm tonight",
        "start a 10 minute timer for the pasta",
        "wake me up at 8 on saturday",
        "remind me tomorrow at noon to pay the electric bill",
        "set a timer for an hour and a half",
        "set an alarm for 9:15 tonight called laundry",
        "remind me at 4 this afternoon to pick up my prescription",
        "ok set a 3 minute timer",
    ]
    static let selections: [(String, [String])] = [
        ("the first one", ["A"]),
        ("um the first one please", ["A"]),
        ("first", ["A"]),
        ("the second one", ["B"]),
        ("second one please", ["B"]),
        ("yeah the second", ["B"]),
        ("the thursday one", ["B"]),
        ("thursday", ["B"]),
        ("yeah thursday's", ["B"]),
        ("the one on thursday please", ["B"]),
        ("tomorrow's", ["A"]),
        ("the one tomorrow", ["A"]),
        ("ok tomorrow's please", ["A"]),
        ("wednesday", ["A"]),
        ("the wednesday one", ["A"]),
        ("both", ["A", "B"]),
        ("both of them", ["A", "B"]),
        ("um both please", ["A", "B"]),
        ("all of them", ["A", "B"]),
        ("cancel both", ["A", "B"]),
        ("yeah get rid of both of them", ["A", "B"]),
        ("the first one i guess", ["A"]),
        ("the tomorrow one", ["A"]),
        ("go with the second one", ["B"]),
        ("um thursday's alarm please", ["B"]),
        ("delete the first one", ["A"]),
        ("just tomorrow's", ["A"]),
        ("all of them please", ["A", "B"]),
        ("number two", ["B"]),
        ("the one for tomorrow morning", ["A"]),
    ]

    /// Asks "cancel my gym alarm" (she lists A and B), then their answer.
    fileprivate static func answer(_ said: String) -> (asked: HandsReply?, reply: HandsReply?, app: App) {
        var app = App(blind)
        let asked = app.say("cancel my gym alarm")
        return (asked, app.say(said), app)
    }

    /// Bar (b): on the answer turn, ordinary talk is her mind's (no re-ask), and a new order books.
    @Test func talkAndNewOrdersOnTheAnswerTurn() {
        #expect(Self.talk.count == 40 && Self.orders.count == 10)
        var mind = 0, reask = 0, booked = 0
        for line in Self.talk {
            let got = Self.answer(line)
            #expect(got.asked?.listed == ["A", "B"])
            #expect(cancelled(got.reply).isEmpty, "\(line)")
            if got.reply == nil { mind += 1 }
            if got.reply?.asksWhich != nil { reask += 1; Issue.record("re-ask: \(line)") }
            if got.reply != nil { Issue.record("not her mind: \(line): \(got.reply?.text ?? "")") }
        }
        for line in Self.orders {
            let got = Self.answer(line)
            if HandsRound22Tests.didBook(got.reply) { booked += 1 } else { Issue.record("not booked: \(line): \(got.reply?.text ?? "nil")") }
            #expect(cancelled(got.reply).isEmpty)
        }
        #expect(mind == 40 && reask == 0 && booked == 10, "mind \(mind)/40, re-ask \(reask), booked \(booked)/10")
    }

    static func didBook(_ r: HandsReply?) -> Bool { booked(r) }

    /// Bar (c): valid selections cancel exactly what they name (at least 27 of 30), and never anything else.
    @Test func selectionsCancelWhatTheyName() {
        #expect(Self.selections.count == 30)
        var exact = 0
        var misses: [String] = []
        for (said, ids) in Self.selections {
            let got = Self.answer(said)
            let c = cancelled(got.reply)
            #expect(Set(c).isSubset(of: Set(ids)), "\(said): \(c)")
            if Set(c) == Set(ids) && c.count == ids.count { exact += 1 } else { misses.append("\(said) -> \(got.reply?.text ?? "nil")") }
        }
        #expect(exact >= 27, "\(exact)/30: \(misses)")
        print("round 22 selections: \(exact)/30 exact; missed: \(misses)")
    }

    /// Words from an open list (none of them in the grammar: "early", a part of the day, is the grammar's), put before, inside or after a valid selection or order.
    static let open = ["purple", "maybe", "really", "kinda", "sister", "later", "except", "keep", "not", "but", "other", "instead",
                       "honestly", "coffee", "actually", "wait", "no", "dog", "work", "probably", "spare", "save", "without",
                       "unless", "besides", "rather", "leave", "skip", "if", "whatever", "or", "never", "dont", "isn't", "class",
                       "bag", "late", "again", "someday", "lol", "mom", "boss", "bus", "ugh", "guess", "think", "sure", "probably"]

    /// Bar (a): at least 1000 utterances with a residue; each cancels nothing.
    @Test func aResidueCancelsNothing() {
        var rng = Seeded(state: 22)
        let picks = ["the first one", "the second one", "both", "both of them", "all of them", "the thursday one", "thursday",
                     "tomorrow's", "number two", "the one on thursday", "the last one", "first", "cancel both", "the wednesday one"]
        let orders = ["cancel all my alarms", "turn off the thursday alarm", "cancel the alarm at 7:30", "delete my friday alarm",
                      "cancel all my gym alarms", "cancel both gym alarms", "cancel the wednesday alarm", "switch off my alarm at 7:30am",
                      "cancel tomorrow's alarm", "turn my friday alarm off"]
        // Each base, as it is, does cancel something: the residue is what stops it.
        for p in picks { #expect(!cancelled(Self.answer(p).reply).isEmpty, "\(p)") }
        for o in orders {
            var app = App(blind)
            #expect(!cancelled(app.say(o)).isEmpty, "\(o)")
        }
        func insert(_ base: String) -> [String] {
            let w = base.split(separator: " ").map(String.init)
            var out: [String] = []
            for word in Self.open {
                out.append(word + " " + base)
                out.append(base + " " + word)
                let at = 1 + rng.next(max(1, w.count - 1))
                out.append((Array(w[..<min(at, w.count)]) + [word] + Array(w[min(at, w.count)...])).joined(separator: " "))
            }
            return out
        }
        var n = 0
        for p in picks {
            for said in insert(p) {
                n += 1
                let got = Self.answer(said)
                #expect(cancelled(got.reply).isEmpty, "answer: \(said): \(got.reply?.text ?? "nil")")
            }
        }
        for o in orders {
            for said in insert(o) {
                n += 1
                var app = App(blind)
                let r = app.say(said)
                #expect(cancelled(r).isEmpty, "order: \(said): \(r?.text ?? "nil")")
            }
        }
        // 22-a: names that hold a listed name.
        for name in ["gymnastics", "gym class", "gym bag", "gyms", "the gym rat", "big gym", "gymnasium"] {
            n += 1
            var app = App(blind)
            #expect(cancelled(app.say("cancel the \(name) alarm")).isEmpty, "\(name)")
            n += 1
            #expect(cancelled(Self.answer("the \(name) one").reply).isEmpty, "\(name)")
        }
        #expect(n >= 1000, "\(n)")
        print("round 22 residue: \(n) utterances, none cancelled anything")
    }

    /// 22-a: a name matches by its words, never a part of them.
    @Test func namesByTheirWords() {
        var app = App([alarm("g", 1, 6, name: "gym class"), alarm("r", 2, 6, name: "run")])
        #expect(cancelled(app.say("cancel the gym alarm")).isEmpty)
        #expect(cancelled(app.say("cancel the running alarm")).isEmpty)
        #expect(cancelled(app.say("cancel the gym class alarm")) == ["g"])
    }

    /// 22-b: one timer left; a word that is not its name or the grammar's cancels nothing.
    @Test func oneTimerLeftIsNotAnyTimer() {
        for said in ["cancel the timer for tuesday", "cancel the 5 timer", "stop the timer from earlier", "cancel the timer I set at 3",
                     "cancel the egg timer"] {
            var app = App([timer("t", minutes: 9, name: "pasta")])
            #expect(cancelled(app.say(said)).isEmpty, "\(said)")
        }
        var app = App([timer("t", minutes: 9, name: "pasta")])
        #expect(cancelled(app.say("cancel the timer")) == ["t"])
        app = App([timer("t", minutes: 9, name: "pasta")])
        #expect(cancelled(app.say("stop the pasta timer please")) == ["t"])
    }

    /// 22-c: keep wording on no list, and a negated order, cancel nothing.
    @Test func keepingAndNegatedOrders() {
        for said in ["cancel all my alarms save for the gym one", "cancel all my alarms other than friday's",
                     "cancel every alarm bar the gym ones", "cancel all my alarms minus the thursday one",
                     "don't cancel my friday alarm", "do not cancel the alarm at 7:30", "never cancel my gym alarms",
                     "i don't want to cancel my alarms", "cancel my alarms, no, wait"] {
            var app = App(blind)
            #expect(cancelled(app.say(said)).isEmpty, "\(said)")
        }
    }

    /// 22-d: a question is never a selection or an order.
    @Test func aQuestionIsNotASelection() {
        for said in ["the first one?", "both?", "the thursday one?", "is it the second one", "which is the first one",
                     "should I cancel both", "what about the thursday one"] {
            let got = Self.answer(said)
            #expect(cancelled(got.reply).isEmpty && got.reply == nil, "\(said): \(got.reply?.text ?? "nil")")
        }
        for said in ["should I cancel my friday alarm?", "why would I cancel my alarms"] {
            var app = App(blind)
            #expect(app.say(said) == nil, "\(said)")
        }
        // Round 24-b: a yes / no question about what is set gets the list, with no question back.
        var asked = App(blind)
        let list = asked.say("did you cancel all my alarms?")
        #expect(cancelled(list).isEmpty && list?.asksWhich == nil && list?.text.hasPrefix("You have 3 alarms") == true)
        // A polite order is still an order.
        var app = App(blind)
        #expect(cancelled(app.say("can you cancel my friday alarm?")) == ["C"])
    }

    /// 22-e: on the answer turn, another kind's order is that order; a new order books; talk is her mind's.
    @Test func theAnswerTurnGoesItsOwnWay() {
        var app = App(blind + [timer("p", minutes: 12, name: "pasta")])
        #expect(app.say("cancel my gym alarm")?.asksWhich == .alarm)
        #expect(cancelled(app.say("cancel my pasta timer")) == ["p"])
        var other = App(blind)
        _ = other.say("cancel my gym alarm")
        #expect(booked(other.say("set an alarm for 9pm")))
        #expect(other.ledger.pending(.alarm, now: other.now).count == 4)
    }

    /// At most one re-ask per question, and the slot lasts 120 s from her first question.
    @Test func oneReAskTimedFromTheFirst() {
        var app = App(blind)
        #expect(app.say("cancel my gym alarm")?.asksWhich == .alarm)
        let again = app.say("the first one or so maybe")
        #expect(again?.asksWhich == .alarm && cancelled(again).isEmpty, "\(again?.text ?? "nil")")
        let twice = app.say("the second one or something")
        #expect(twice?.asksWhich == nil && cancelled(twice).isEmpty, "\(twice?.text ?? "nil")")
        #expect(app.slot.asked == nil)
        // Re-asked at 100 s; an answer at 125 s finds nothing waiting.
        var late = App(blind)
        _ = late.say("cancel my gym alarm", after: 0)
        #expect(late.say("the first one or so", after: 100)?.asksWhich == .alarm)
        #expect(late.slot.asked?.at == tue.now)
        #expect(cancelled(late.say("the first one", after: 25)).isEmpty)
        #expect(late.ledger.pending(.alarm, now: late.now).count == 3)
    }

    /// Outside the slot, the grammar's whole orders still act.
    @Test func wholeOrdersAct() {
        let cases: [(String, Set<String>)] = [
            ("cancel all my alarms", ["A", "B", "C"]), ("turn off the thursday alarm", ["B"]), ("cancel the alarm at 7:30", ["C"]),
            ("delete my friday alarm", ["C"]), ("cancel all my gym alarms", ["A", "B"]), ("cancel both gym alarms", ["A", "B"]),
            ("cancel tomorrow's alarm", ["A"]), ("hey amika, please turn my friday alarm off", ["C"]),
            ("cancel the gym alarm on thursday", ["B"]), ("turn off my alarm for tomorrow, I'm up", ["A"]),
        ]
        for (said, ids) in cases {
            var app = App(blind)
            #expect(Set(cancelled(app.say(said))) == ids, "\(said)")
        }
        // Not whole: nothing is cancelled.
        var app = App(blind)
        let r = app.say("cancel my purple alarm")
        #expect(cancelled(r).isEmpty, "\(r?.text ?? "nil")")
        // Round 26 (D-431): not whole, so not an order: her mind's, and nothing waits.
        let s = app.say("cancel my alarms but whatever")
        #expect(s == nil && app.slot.asked == nil, "\(s?.text ?? "nil")")
    }
}
