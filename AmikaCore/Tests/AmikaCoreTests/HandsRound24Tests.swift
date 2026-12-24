import Foundation
import Testing
@testable import AmikaCore

// Round 24 (fable-review-app blind round 24 on 1292f7e5). 24-a: a name that is a time or day word was read as the
// time. 24-b: a question, a negation or reported speech started a cancel. 24-c: refused selections went to her mind
// with nothing said, and some honest forms were refused. 24-d: an ordinal inside talk got the re-ask. The lines in
// `named` were written by a subagent for this round (made up); the rest are mine.

private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)  // 2026-12-01 13:05, a Tuesday

private struct Line {
    var said: String, kind: HandsBooking.Kind, name: String, books: Bool, day: String?, hour: Int?, minute: Int?, seconds: Int?
}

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

private func timer(_ id: String, minutes: Int, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .timer, fireAt: tue.now.timeIntervalSince1970 + Double(minutes * 60), text: "Your timer is done.", name: name)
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

@Suite("Hands round 24: names are not times; not-orders start no cancel; honest selections; a note when nothing was picked")
struct HandsRound24Tests {
    fileprivate static let named: [Line] = [
        Line(said: "set an alarm called seven for 6:30 am", kind: .alarm, name: "seven", books: true, day: "tomorrow", hour: 6, minute: 30, seconds: nil),
        Line(said: "alarm at 9pm named friday", kind: .alarm, name: "friday", books: true, day: "today", hour: 21, minute: 0, seconds: nil),
        Line(said: "wake me up at 7 with an alarm called noon", kind: .alarm, name: "noon", books: true, day: "tomorrow", hour: 7, minute: 0, seconds: nil),
        Line(said: "set an alarm labelled tomorrow for 4:15 pm", kind: .alarm, name: "tomorrow", books: true, day: "today", hour: 16, minute: 15, seconds: nil),
        Line(said: "make an alarm \"midnight\" at 11 am on thursday", kind: .alarm, name: "midnight", books: true, day: "thursday", hour: 11, minute: 0, seconds: nil),
        Line(said: "Alarm named monday for friday at 8 am", kind: .alarm, name: "monday", books: true, day: "friday", hour: 8, minute: 0, seconds: nil),
        Line(said: "can you set an alarm called tonight at 5:45 am", kind: .alarm, name: "tonight", books: true, day: "tomorrow", hour: 5, minute: 45, seconds: nil),
        Line(said: "at 3 pm set an alarm labeled morning", kind: .alarm, name: "morning", books: true, day: "today", hour: 15, minute: 0, seconds: nil),
        Line(said: "set an alarm for 10:20 pm called \"half past\"", kind: .alarm, name: "half past", books: true, day: "today", hour: 22, minute: 20, seconds: nil),
        Line(said: "an alarm called twelve thirty for 2pm saturday", kind: .alarm, name: "twelve thirty", books: true, day: "saturday", hour: 14, minute: 0, seconds: nil),
        Line(said: "alarm named 6 at 8:45 tonight", kind: .alarm, name: "6", books: true, day: "today", hour: 20, minute: 45, seconds: nil),
        Line(said: "set an alarm labelled sunday for tomorrow at 7:10 am", kind: .alarm, name: "sunday", books: true, day: "tomorrow", hour: 7, minute: 10, seconds: nil),
        Line(said: "please set an alarm \"ten o'clock\" for 6", kind: .alarm, name: "ten o'clock", books: true, day: "today", hour: 18, minute: 0, seconds: nil),
        Line(said: "alarm at 5:30 in the morning named evening", kind: .alarm, name: "evening", books: true, day: "tomorrow", hour: 5, minute: 30, seconds: nil),
        Line(said: "Set an alarm called noon friday for 1 pm on monday", kind: .alarm, name: "noon friday", books: true, day: "monday", hour: 13, minute: 0, seconds: nil),
        Line(said: "new alarm named saturday at 9:15 am on sunday", kind: .alarm, name: "saturday", books: true, day: "sunday", hour: 9, minute: 15, seconds: nil),
        Line(said: "set an alarm called 2 pm for 4:30 pm", kind: .alarm, name: "2 pm", books: true, day: "today", hour: 16, minute: 30, seconds: nil),
        Line(said: "set an alarm labeled tomorrow morning for 11 tonight", kind: .alarm, name: "tomorrow morning", books: true, day: "today", hour: 23, minute: 0, seconds: nil),
        Line(said: "set a timer called five for 12 minutes", kind: .timer, name: "five", books: true, day: nil, hour: nil, minute: nil, seconds: 720),
        Line(said: "timer for 30 seconds named ten minutes", kind: .timer, name: "ten minutes", books: true, day: nil, hour: nil, minute: nil, seconds: 30),
        Line(said: "start a timer \"one hour\" for 45 minutes", kind: .timer, name: "one hour", books: true, day: nil, hour: nil, minute: nil, seconds: 2700),
        Line(said: "a 3 minute timer labelled twenty", kind: .timer, name: "twenty", books: true, day: nil, hour: nil, minute: nil, seconds: 180),
        Line(said: "Timer named half hour for an hour and a half", kind: .timer, name: "half hour", books: true, day: nil, hour: nil, minute: nil, seconds: 5400),
        Line(said: "set a timer for 90 seconds called two minutes", kind: .timer, name: "two minutes", books: true, day: nil, hour: nil, minute: nil, seconds: 90),
        Line(said: "set an alarm called seven", kind: .alarm, name: "seven", books: false, day: nil, hour: nil, minute: nil, seconds: nil),
        Line(said: "make an alarm named \"friday morning\"", kind: .alarm, name: "friday morning", books: false, day: nil, hour: nil, minute: nil, seconds: nil),
        Line(said: "set a timer called ten minutes", kind: .timer, name: "ten minutes", books: false, day: nil, hour: nil, minute: nil, seconds: nil),
        Line(said: "alarm labelled noon please", kind: .alarm, name: "noon", books: false, day: nil, hour: nil, minute: nil, seconds: nil),
        Line(said: "start a timer named 20", kind: .timer, name: "20", books: false, day: nil, hour: nil, minute: nil, seconds: nil),
        Line(said: "Set an alarm called tonight", kind: .alarm, name: "tonight", books: false, day: nil, hour: nil, minute: nil, seconds: nil),
    ]

    static func dayName(_ date: Date) -> String {
        let cal = tue.calendar
        let d = cal.dateComponents([.day], from: cal.startOfDay(for: tue.now), to: cal.startOfDay(for: date)).day ?? -1
        if d == 0 { return "today" }
        if d == 1 { return "tomorrow" }
        return HandsNames.weekdays[cal.component(.weekday, from: date) - 1]
    }

    /// 24-a, the subagent's 30: a name in name position is never the time or the day; with no other time she asks.
    @Test func aNameIsNeverTheTime() {
        #expect(Self.named.count == 30)
        var wrongWhen: [String] = [], wrongName: [String] = [], missed: [String] = []
        for line in Self.named {
            var app = App()
            let r = app.say(line.said)
            guard let b = booking(r) else {
                if line.books { missed.append("\(line.said) -> \(r?.text ?? "nil")") }
                else if !(r?.text.contains("\"\(line.name)\"") ?? false) { missed.append("ask: \(line.said) -> \(r?.text ?? "nil")") }
                continue
            }
            if !line.books { wrongWhen.append("booked: \(line.said) -> \(r?.text ?? "")"); continue }
            let at = Date(timeIntervalSince1970: b.fireAt)
            if line.kind == .timer {
                if Int((b.fireAt - app.now.timeIntervalSince1970).rounded()) != line.seconds { wrongWhen.append("\(line.said) -> \(r?.text ?? "")") }
            } else {
                let (h, m) = tue.hourMinute(at)
                if h != line.hour || m != line.minute || Self.dayName(at) != line.day { wrongWhen.append("\(line.said) -> \(r?.text ?? "")") }
            }
            if b.name != line.name { wrongName.append("\(line.said) -> \(b.name ?? "nil")") }
        }
        print("round 24-a: wrong time or day \(wrongWhen.count) \(wrongWhen); wrong name \(wrongName.count) \(wrongName); missed \(missed.count) \(missed)")
        #expect(wrongWhen.isEmpty, "\(wrongWhen)")
        #expect(wrongName.count + missed.count <= 3, "\(wrongName) \(missed)")
    }

    /// 24-a, the classes: a name that is a clock word for another hour, a relative day for another weekday, a part of
    /// the day, a number, quoted or after a label, before or after the real time; with no other time she asks.
    @Test func nameClasses() {
        let cases: [(String, String, String, Int, Int)] = [  // said, name, day, hour, minute
            ("set an alarm called eight for 6am", "eight", "tomorrow", 6, 0),
            ("alarm for 7:15pm named nine", "nine", "today", 19, 15),
            ("set an alarm named tomorrow for 9pm", "tomorrow", "today", 21, 0),
            ("an alarm called thursday at 6am on friday", "thursday", "friday", 6, 0),
            ("set an alarm \"tonight\" for 7am tomorrow", "tonight", "tomorrow", 7, 0),
            ("set an alarm labelled noon at 5pm", "noon", "today", 17, 0),
            ("at 10pm set an alarm called midnight", "midnight", "today", 22, 0),
            ("set an alarm called 7am for 8am", "7am", "tomorrow", 8, 0),
            ("set an alarm called gym tomorrow at 6am", "gym", "tomorrow", 6, 0),
            ("set an alarm called morning run for 6:30am", "morning run", "tomorrow", 6, 30),
        ]
        for (said, name, day, hour, minute) in cases {
            var app = App()
            let r = app.say(said)
            guard let b = booking(r) else { Issue.record("not booked: \(said): \(r?.text ?? "nil")"); continue }
            let at = Date(timeIntervalSince1970: b.fireAt)
            let (h, m) = tue.hourMinute(at)
            #expect(b.name == name && Self.dayName(at) == day && h == hour && m == minute, "\(said): \(r?.text ?? "")")
        }
        for said in ["set an alarm called seven thirty", "set an alarm named friday", "start a timer called five minutes",
                     "set an alarm called \"6am tomorrow\""] {
            var app = App()
            let r = app.say(said)
            #expect(booking(r) == nil, "\(said): \(r?.text ?? "")")
            #expect(r?.text.hasPrefix("I didn't") == true, "\(said): \(r?.text ?? "nil")")
        }
        // A timer named for a length keeps its own length.
        var app = App()
        let r = app.say("set a timer called ten minutes for 3 minutes")
        #expect(booking(r)?.lasts == 180 && booking(r)?.name == "ten minutes", "\(r?.text ?? "")")
    }

    /// 24-b: a question, a negation or reported speech starts no cancel; a yes / no question about what is set gets
    /// the list with no question back and nothing waiting.
    @Test func notOrdersStartNoCancel() {
        let ledger = [alarm("A", 1, 6, name: "gym"), alarm("B", 2, 6, name: "gym")]
        for said in ["did I cancel my alarm", "did you cancel all my alarms?", "did you turn off my gym alarm?"] {
            var app = App(ledger)
            let r = app.say(said)
            #expect(cancelled(r).isEmpty && r?.asksWhich == nil && r?.text.hasPrefix("You have 2 alarms") == true, "\(said): \(r?.text ?? "nil")")
            #expect(app.slot.asked == nil)
        }
        for said in ["should I cancel my alarm", "can I cancel my alarm later", "don't cancel my gym alarm", "I don't want to turn off my alarm",
                     "my brother said to cancel my alarm", "I was going to cancel my alarm", "I almost deleted my alarm",
                     "I cancelled my alarm yesterday", "never turn off my alarm", "I meant to cancel my alarm", "how do I cancel an alarm",
                     "have you turned off my alarm", "was my alarm cancelled", "have you cancelled my alarm",
                     "does my alarm cancel itself"] {
            var app = App(ledger)
            let r = app.say(said)
            #expect(r == nil && app.slot.asked == nil, "\(said): \(r?.text ?? "nil")")
        }
        // ask-right step 6: "is my gym alarm still set?" is answered from the record (it was her mind's): nothing cancelled, no slot
        var asked = App(ledger)
        let still = asked.say("is my gym alarm still set?")
        #expect(cancelled(still).isEmpty && still?.actions.isEmpty == true && still?.text.hasPrefix("Yes. You have 2 alarms") == true && asked.slot.asked == nil)
        for said in ["cancel my alarm", "could you cancel my gym alarm please", "would you mind turning off my alarm", "please turn my alarm off"] {
            var app = App(ledger)
            #expect(app.say(said)?.asksWhich == .alarm, "\(said)")
        }
    }

    /// 24-c (1): the forms the reviewer named, each the whole answer.
    @Test func moreSelections() {
        let three = [alarm("x", 1, 6, name: "gym"), alarm("y", 2, 6, name: "gym"), alarm("z", 3, 6, name: "gym")]
        func answer(_ items: [HandsBooking], ask: String, _ said: String) -> HandsReply? {
            var app = App(items)
            _ = app.say(ask)
            return app.say(said)
        }
        #expect(Set(cancelled(answer(three, ask: "cancel my gym alarm", "the first two"))) == ["x", "y"])
        #expect(Set(cancelled(answer(three, ask: "cancel my gym alarm", "all three"))) == ["x", "y", "z"])
        #expect(cancelled(answer(three, ask: "cancel my gym alarm", "all two")).isEmpty)
        #expect(cancelled(answer(three, ask: "cancel my gym alarm", "the first four")).isEmpty)
        let named = [alarm("r", 1, 6, name: "run"), alarm("s", 1, 7, name: "swim")]
        #expect(cancelled(answer(named, ask: "cancel my alarm", "the one called swim")) == ["s"])
        for said in ["go with the second one", "the first one i guess", "let's do the second one", "make it the first one",
                     "um, i think the second one", "i guess both"] {
            let r = answer(named, ask: "cancel my alarm", said)
            #expect(!cancelled(r).isEmpty, "\(said): \(r?.text ?? "nil")")
        }
        // A timer by its length, when exactly one she listed has it.
        var app = App()
        _ = app.say("set a timer for 10 minutes")
        _ = app.say("set a timer for 25 minutes")
        #expect(app.say("cancel my timer")?.asksWhich == .timer)
        let byLength = app.say("the 25 minute one")
        #expect(cancelled(byLength).count == 1 && byLength?.text.contains("timer") == true, "\(byLength?.text ?? "nil")")
        #expect(app.ledger.pending(.timer, now: app.now).count == 1)
        var two = App()
        _ = two.say("set a timer for 10 minutes")
        _ = two.say("set a timer called eggs for 10 minutes")
        _ = two.say("cancel my timer")
        #expect(cancelled(two.say("the ten minute one")).isEmpty)  // two have that length: she asks again
    }

    /// 24-c (2): an answer turn that picks nothing and goes to her mind leaves her a note; any other turn does not.
    @Test func aNoteWhenNothingWasPicked() {
        var app = App([alarm("A", 1, 6, name: "gym"), alarm("B", 2, 6, name: "gym")])
        _ = app.say("cancel my gym alarm")
        #expect(app.slot.notPicked == nil)
        #expect(app.say("ugh my knee hurts today") == nil)
        #expect(app.slot.notPicked == .alarm)
        #expect(HandsLine.notPickedNote(.alarm) == "she asked him which alarm to cancel; he has not picked one, and nothing is cancelled")
        // Round 26: the question waits one more turn; that turn picks nothing either, so the note is still true.
        _ = app.say("how are you")
        #expect(app.slot.notPicked == .alarm && app.slot.asked == nil)
        _ = app.say("what a day")
        #expect(app.slot.notPicked == nil)
        // A question on the answer turn: her mind's, with the note.
        var q = App([alarm("A", 1, 6, name: "gym"), alarm("B", 2, 6, name: "gym")])
        _ = q.say("cancel my gym alarm")
        #expect(q.say("wait, which one is earlier?") == nil && q.slot.notPicked == .alarm)
        // A pick, or a new order, leaves no note.
        var p = App([alarm("A", 1, 6, name: "gym"), alarm("B", 2, 6, name: "gym")])
        _ = p.say("cancel my gym alarm")
        _ = p.say("the second one")
        #expect(p.slot.notPicked == nil)
        var o = App([alarm("A", 1, 6, name: "gym"), alarm("B", 2, 6, name: "gym")])
        _ = o.say("cancel my gym alarm")
        _ = o.say("set a timer for 5 minutes")
        #expect(o.slot.notPicked == nil)
        // The note holds no words of theirs.
        #expect(Mirror(reflecting: o.slot).children.contains { $0.label == "notPicked" })
    }

    /// 24-d: an ordinal or a listed name inside talk is her mind's, not the re-ask.
    @Test func talkWithAnOrdinalIsTalk() {
        for said in ["the first time I went there the first one was awful", "my second one of the day was the best coffee",
                     "honestly I think the gym one is overrated, the classes are better", "I liked the last one we watched",
                     "it was both of them who were late"] {
            var app = App([alarm("A", 1, 6, name: "gym"), alarm("B", 2, 6, name: "gym")])
            _ = app.say("cancel my gym alarm")
            let r = app.say(said)
            #expect(r == nil, "\(said): \(r?.text ?? "nil")")
        }
    }

    // A subagent's lines (made up, its own words): 40 that mention a cancel but give no order, 15 orders, and 30 lines of
    // talk said right after she asked which one.
    fileprivate static let notOrders: [String] = [
        "did I cancel my 6am alarm already",
        "is my laundry timer still on or did it get turned off",
        "have you deleted the reminder about the dentist",
        "was the pasta timer cancelled",
        "did my wake up alarm get switched off last night",
        "is the reminder to call grandma still there or did you delete it",
        "have I turned off the weekend alarms yet",
        "was my medication reminder deleted by accident",
        "did you stop the oven timer when it went off",
        "is the 5:30 alarm still set or did I cancel it",
        "should I cancel my alarm for tomorrow since it's a holiday",
        "can I turn off an alarm just by saying stop",
        "why did my reminder about the bins get deleted",
        "what happens if I cancel a timer halfway through",
        "how do I stop a reminder from repeating every week",
        "would it be bad to turn off all my alarms on vacation",
        "why does my alarm keep turning itself off",
        "how do you delete a reminder on this thing anyway",
        "can my kids cancel my timers from their tablets",
        "what if I stop the timer and the bread isn't done",
        "don't cancel my 7am alarm",
        "I don't want to turn off the reminder for my pills",
        "never delete my birthday reminders",
        "please don't stop the timer, the eggs need two more minutes",
        "I really don't want my alarm cancelled this week",
        "do not turn off the alarm for the flight",
        "no, don't delete that reminder, I still need it",
        "I wouldn't cancel the gym alarm even if I'm tired",
        "you shouldn't ever turn off my morning alarm without asking",
        "don't you dare delete my reminder about mom's anniversary",
        "my wife said to cancel the alarm but I think we need it",
        "I was going to turn off the timer but then I forgot",
        "I almost deleted my reminder about the meeting",
        "I cancelled my alarm yesterday and overslept",
        "I meant to stop the timer before the rice burned",
        "my boss told me to delete the reminder for the review",
        "last week I turned off every alarm on my phone by mistake",
        "my son keeps saying I should cancel the 5am alarm",
        "I thought about deleting the parking reminder earlier",
        "yesterday I stopped the timer too early and the cake sank",
    ]
    fileprivate static let orders: [(String, HandsBooking.Kind)] = [
        ("cancel my 7am alarm", .alarm),
        ("could you please turn off the pasta timer", .timer),
        ("would you mind deleting my reminder about the dry cleaning", .reminder),
        ("turn my alarm off", .alarm),
        ("stop the timer", .timer),
        ("delete the reminder to buy milk", .reminder),
        ("please cancel tomorrow's wake up alarm", .alarm),
        ("can you cancel the ten minute timer for me", .timer),
        ("get rid of my dentist reminder please", .reminder),
        ("switch off the 6:30 alarm", .alarm),
        ("kill the oven timer", .timer),
        ("remove the reminder about calling the bank", .reminder),
        ("hey, cancel my saturday alarm", .alarm),
        ("could you stop the laundry timer now", .timer),
        ("please delete my reminder for the parent teacher meeting", .reminder),
    ]
    fileprivate static let talkAfterWhich: [String] = [
        "the first time i tried yoga i fell right over",
        "both my kids are home sick today",
        "oh hey, is it going to rain later",
        "my gym buddy just moved to denver",
        "thursday is my mom's birthday, i still need a present",
        "what's a good recipe for dinner tonight",
        "the second season of that show was way better",
        "i saw a deer in the backyard just now",
        "tomorrow is going to be a long day honestly",
        "all my plants are dying and i don't know why",
        "one of my coworkers brought donuts in today",
        "can you tell me a joke",
        "the last movie i watched was so boring",
        "i've been thinking about getting a dog",
        "my knee hurts a little after that run",
        "the gym near my house is getting a pool",
        "how far is the moon from earth",
        "both of my sisters are coming to visit next month",
        "i came in first in the office trivia quiz",
        "what time does the pharmacy close",
        "my neighbor's music is so loud right now",
        "the second i sat down the phone rang",
        "i'm thinking of ordering thai food",
        "all the stores are closed on sunday here",
        "that was the last slice of pizza and my brother took it",
        "one thing i love about fall is the smell of leaves",
        "i forgot to water the tomatoes again",
        "tomorrow my daughter has her first piano recital",
        "the gym was packed on thursday last week",
        "what's the weather looking like for the weekend",
    ]

    /// 24-b and 24-d measured on the subagent's lines: no cancel and no question back from a line that gives no order;
    /// every order still acts or asks; talk after "which one" goes to her mind.
    @Test func subagentLines() {
        func ledger() -> [HandsBooking] {
            [alarm("a1", 1, 7, name: nil), alarm("a2", 2, 6, name: "gym"),
             timer("t1", minutes: 10, name: "pasta"),
             timer("t2", minutes: 40, name: "laundry"),
             HandsBooking(id: "r1", kind: .reminder, fireAt: tue.wall(daysAhead: 1, hour: 10, minute: 0)!.timeIntervalSince1970, text: "call the dentist"),
             HandsBooking(id: "r2", kind: .reminder, fireAt: tue.wall(daysAhead: 1, hour: 11, minute: 0)!.timeIntervalSince1970, text: "buy milk")]
        }
        var acted: [String] = []
        for said in Self.notOrders {
            var app = App(ledger())
            let r = app.say(said)
            if !cancelled(r).isEmpty || r?.asksWhich != nil || app.slot.asked != nil { acted.append("\(said) -> \(r?.text ?? "")") }
        }
        #expect(acted.isEmpty, "\(acted.count) of \(Self.notOrders.count) acted: \(acted)")
        var lost: [String] = []
        for (said, kind) in Self.orders {
            var app = App(ledger())
            let r = app.say(said)
            // "You have no …" is the honest refusal: this ledger has no 6:30 or Saturday alarm.
            if cancelled(r).isEmpty && r?.asksWhich != kind && r?.text.hasPrefix("You have no") != true { lost.append(said) }
        }
        // Round 30 (29-b): the three the reading never had ("wake up alarm" after a possessive day, "kill", a reminder
        // named by "for the …") reach the hands now that the gate is the parser's own grammar.
        #expect(lost.isEmpty, "\(lost)")
        var reAsked: [String] = []
        for said in Self.talkAfterWhich {
            var app = App([alarm("A", 1, 6, name: "gym"), alarm("B", 3, 6, name: "gym")])
            #expect(app.say("cancel my gym alarm")?.asksWhich == .alarm)
            let r = app.say(said)
            if r != nil { reAsked.append("\(said) -> \(r?.text ?? "")") }
        }
        #expect(reAsked.isEmpty, "\(reAsked.count) of \(Self.talkAfterWhich.count) answered by the hands: \(reAsked)")
    }
}
