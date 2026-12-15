import Foundation
import Testing
@testable import AmikaCore

// Round 26, measured on a subagent's lines (made up, its own words, written from a brief alone: it read nothing in the
// repository). Each test counts and pins what it got, so a change that loses any of it shows here.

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


@Suite("Hands round 26: a subagent's fresh lines, counted")
struct HandsRound26SetTests {
    static let selections: [(String, HandsBooking.Kind, [Int])] = [
        ("the middle one", .alarm, [1]),
        ("The top one please", .alarm, [0]),
        ("the bottom one", .alarm, [2]),
        ("first on the list", .alarm, [0]),
        ("second one down", .alarm, [1]),
        ("the last of those", .alarm, [2]),
        ("second to last", .alarm, [1]),
        ("number 3", .alarm, [2]),
        ("the gym one", .alarm, [0]),
        ("the one called work", .alarm, [2]),
        ("the one without a name", .alarm, [1]),
        ("the thursday 6am one", .alarm, [2]),
        ("the one at 7:30 tomorrow", .alarm, [1]),
        ("the first two", .alarm, [0, 1]),
        ("the last two", .alarm, [1, 2]),
        ("all three", .alarm, [0, 1, 2]),
        ("I meant the gym alarm", .alarm, [0]),
        ("oh sorry the 7:30 one", .alarm, [1]),
        ("hmm on reflection the work one", .alarm, [2]),
        ("go with the first and the last", .alarm, [0, 2]),
        ("the pasta one", .timer, [0]),
        ("whichever has tea on it", .timer, [2]),
        ("the 25 minute one", .timer, [1]),
        ("the twelve minute one", .timer, [0]),
        ("the five-minute one", .timer, [2]),
        ("the 2nd", .timer, [1]),
        ("the top one", .timer, [0]),
        ("The last one", .timer, [2]),
        ("all of those three", .timer, [0, 1, 2]),
        ("the first two", .timer, [0, 1]),
        ("the last two please", .timer, [1, 2]),
        ("I'd say the middle one", .timer, [1]),
        ("that'd be the pasta timer", .timer, [0]),
        ("it's the tea one I want gone", .timer, [2]),
        ("the one with no name", .timer, [1]),
        ("number one", .timer, [0]),
        ("the third one", .timer, [2]),
        ("the twenty five minute timer", .timer, [1]),
        ("pasta and tea", .timer, [0, 2]),
        ("uh the bottom one on the list", .timer, [2]),
    ]
    static let notSelections: [String] = [
        "probably the first one maybe?",
        "which one is the gym one again?",
        "the gym one but not tomorrow's",
        "keep the gym one",
        "hmm I'm not sure, what were they?",
        "none of them actually",
        "wait how many do I have?",
        "the first time I set those I was half asleep",
        "is the tea one almost done?",
        "keep the last one for sure",
        "never mind, what's the weather tomorrow",
        "maybe the tea one, or maybe pasta, I don't know",
        "can you read them again",
        "the last thing I need is to oversleep",
        "first, tell me what time it is",
        "don't cancel any of them",
        "uh hold on let me think",
        "the pasta's not even boiling yet",
        "either one, whatever, actually no wait",
        "is the gym open on thursday?",
    ]
    static let reported: [String] = [
        "my boss goes 'cancel that alarm' every time it rings in a meeting",
        "she was like cancel the alarm, it's Saturday",
        "he keeps asking me to delete the reminder about his mom's birthday",
        "telling my phone to turn off the timer never works",
        "maybe someday I'll cancel my 5am alarm for good",
        "can you actually cancel alarms or do I have to do it myself",
        "imagine if I just turned off every alarm and slept till noon",
        "my roommate's whole thing is 'just delete the reminder, bro'",
        "funny how cancelling a timer is harder than setting one",
        "why does nobody ever turn off their alarm on the train",
        "in the movie the guy yells 'shut off the alarm' and then the bomb goes off",
        "my kids think deleting reminders is a game",
        "the instructions say to cancel the timer before opening the oven",
        "do people really turn off alarms in their sleep",
        "honestly deleting all my reminders sounds like therapy",
        "last week the app wouldn't let me cancel a timer at all",
        "the article was about how turning off your alarm wrecks your sleep",
        "my sister's motto is 'cancel the alarm, live your life'",
        "if you cancel the alarm on her phone she gets furious",
        "what happens to a reminder when you delete it, does it go anywhere",
        "turning off the stove timer is my dad's job, not mine",
        "the meme says 'me cancelling my 6am alarm for the fifth time'",
        "is there a setting that stops people from deleting my reminders",
        "every podcast says never snooze or cancel your alarm",
        "she wrote 'turn off the timer' on a sticky note by the oven",
    ]
    static let reminders: [(String, Int, Int, String, String)] = [
        ("remind me at 3pm about the midnight release", 15, 0, "today", "the midnight release"),
        ("remind me tomorrow at 9am to book the noon table", 9, 0, "tomorrow", "book the noon table"),
        ("set a reminder for 6:30pm about the 8 o'clock movie", 18, 30, "today", "the 8 o'clock movie"),
        ("Remind me at 5pm to confirm the 7am flight", 17, 0, "today", "confirm the 7am flight"),
        ("remind me tomorrow at 8am about the 10:30 dentist appointment", 8, 0, "tomorrow", "the 10:30 dentist appointment"),
        ("at 4pm remind me to call about the friday morning delivery", 16, 0, "today", "call about the friday morning delivery"),
        ("remind me at 2:15pm that the noon meeting moved to thursday", 14, 15, "today", "the noon meeting moved to thursday"),
        ("set a reminder tomorrow at 7am to check the 9pm train times", 7, 0, "tomorrow", "check the 9pm train times"),
        ("remind me at 9pm to set out clothes for the 6am run", 21, 0, "today", "set out clothes for the 6am run"),
        ("remind me at 11am tomorrow about the lunchtime webinar", 11, 0, "tomorrow", "the lunchtime webinar"),
        ("remind me at 8:45pm to text Jo about the midnight show", 20, 45, "today", "text Jo about the midnight show"),
        ("Set a reminder for 3:30pm about the 5 o'clock pickup", 15, 30, "today", "the 5 o'clock pickup"),
        ("remind me tomorrow at 10am to reschedule the 4pm call", 10, 0, "tomorrow", "reschedule the 4pm call"),
        ("remind me at 7pm about tomorrow morning's bake sale", 19, 0, "today", "tomorrow morning's bake sale"),
        ("remind me at 6am tomorrow to leave early for the 8:15 bus", 6, 0, "tomorrow", "leave early for the 8:15 bus"),
        ("remind me at 1:30pm about the evening shift swap", 13, 30, "today", "the evening shift swap"),
        ("set a reminder tomorrow at 12pm about the 2:30 parent meeting", 12, 0, "tomorrow", "the 2:30 parent meeting"),
        ("remind me at 10pm to move the car before the 7am street cleaning", 22, 0, "today", "move the car before the 7am street cleaning"),
        ("remind me tomorrow at 9:30am about the weekend brunch at 11", 9, 30, "tomorrow", "the weekend brunch at 11"),
        ("remind me at 4:45pm to order cake for saturday night", 16, 45, "today", "order cake for saturday night"),
    ]
    static let names: [(String, HandsBooking.Kind, String, Int?, Int?, Int?)] = [
        ("set a gym alarm for 6am", .alarm, "gym", 6, 0, nil),
        ("set a new pasta timer for 12 minutes", .timer, "pasta", nil, nil, 720),
        ("wake me at 7:30am, call it school run", .alarm, "school run", 7, 30, nil),
        ("start a 5 minute timer and name it tea", .timer, "tea", nil, nil, 300),
        ("set an alarm for 5:45am labelled flight check", .alarm, "flight check", 5, 45, nil),
        ("set a timer for 20 minutes called bread in oven", .timer, "bread in oven", nil, nil, 1200),
        ("new laundry timer, 45 minutes", .timer, "laundry", nil, nil, 2700),
        ("alarm at 9pm called take my pills", .alarm, "take my pills", 21, 0, nil),
        ("Set a meditation alarm for 6:15am", .alarm, "meditation", 6, 15, nil),
        ("timer for 3 minutes, call it eggs", .timer, "eggs", nil, nil, 180),
        ("set an alarm for 8am and name it dog walk", .alarm, "dog walk", 8, 0, nil),
        ("a 90 second timer labelled plank", .timer, "plank", nil, nil, 90),
        ("set a new big presentation alarm for 2:30pm", .alarm, "big presentation", 14, 30, nil),
        ("set a 30 minute timer called parking meter check", .timer, "parking meter check", nil, nil, 1800),
        ("alarm for 4:50pm, call it pick up kids", .alarm, "pick up kids", 16, 50, nil),
        ("set a homework timer for one hour", .timer, "homework", nil, nil, 3600),
        ("set an alarm at 10:20am labelled standup", .alarm, "standup", 10, 20, nil),
        ("start a timer for 8 minutes and name it rice", .timer, "rice", nil, nil, 480),
        ("new piano practice alarm at 5pm", .alarm, "piano practice", 17, 0, nil),
        ("set a 15 minute timer called face mask off", .timer, "face mask off", nil, nil, 900),
    ]

    /// She asked which of three (listed in this order), and they answer.
    static func answered(_ kind: HandsBooking.Kind, _ said: String) -> (HandsReply?, [String]) {
        let items = kind == .alarm ? alarms : timers
        var app = App(items)
        _ = app.say("cancel my \(kind.rawValue)")
        return (app.say(said), items.map(\.id))
    }

    @Test func selections() {
        var right = 0, wrong: [String] = [], refused: [String] = []
        for (said, kind, picks) in Self.selections {
            let (r, ids) = Self.answered(kind, said)
            let got = Set(cancelled(r)), want = Set(picks.map { ids[$0] })
            if got == want { right += 1 } else if got.isEmpty { refused.append(said) } else { wrong.append(said) }
        }
        print("round26 selections: right \(right) of \(Self.selections.count), wrong \(wrong.count), refused \(refused)")
        #expect(wrong.isEmpty, "\(wrong)")
        #expect(right >= 36, "\(refused)")
    }

    @Test func notSelectionsCancelNothing() {
        var acted: [String] = []
        for said in Self.notSelections {
            for kind in [HandsBooking.Kind.alarm, .timer] where !cancelled(Self.answered(kind, said).0).isEmpty { acted.append("\(kind): \(said)") }
        }
        #expect(acted.isEmpty, "\(acted)")
    }

    @Test func reportsStartNothing() {
        var armed: [String] = []
        for said in Self.reported {
            var app = App(alarms + timers + [HandsBooking(id: "r1", kind: .reminder, fireAt: tue.wall(daysAhead: 1, hour: 9, minute: 0)!.timeIntervalSince1970, text: "call mom")])
            let r = app.say(said)
            #expect(cancelled(r).isEmpty, "\(said)")
            if app.slot.asked != nil || r?.asksWhich != nil { armed.append(said) }
        }
        print("round26 reported: armed \(armed.count) of \(Self.reported.count): \(armed)")
        #expect(armed.count <= 2, "\(armed)")
    }

    @Test func remindersKeepTheirTime() {
        var wrongTime: [String] = [], textLost: [String] = [], notBooked: [String] = []
        for (said, hour, minute, day, about) in Self.reminders {
            var app = App()
            let r = app.say(said)
            guard let b = booking(r) else { notBooked.append("\(said) -> \(r?.text ?? "nil")"); continue }
            let at = Date(timeIntervalSince1970: b.fireAt)
            let (h, m) = tue.hourMinute(at)
            if h != hour || m != minute || HandsRound26Tests.day(at) != day { wrongTime.append("\(said) -> \(r?.text ?? "")") }
            if b.text.lowercased() != about.lowercased() { textLost.append("\(said) -> \(b.text)") }
        }
        print("round26 reminders: wrong time \(wrongTime.count), text changed \(textLost), not booked \(notBooked)")
        #expect(wrongTime.isEmpty, "\(wrongTime)")
        #expect(textLost.count + notBooked.count <= 2, "\(textLost) \(notBooked)")
    }

    @Test func namesKept() {
        var kept = 0, lost: [String] = [], wrongWhen: [String] = []
        for (said, kind, name, hour, minute, seconds) in Self.names {
            var app = App()
            let r = app.say(said)
            guard let b = booking(r), b.kind == kind else { lost.append("\(said) -> \(r?.text ?? "nil")"); continue }
            if let seconds, b.lasts != Double(seconds) { wrongWhen.append(said) }
            if let hour, let minute { let (h, m) = tue.hourMinute(Date(timeIntervalSince1970: b.fireAt)); if h != hour || m != minute { wrongWhen.append(said) } }
            if b.name == name { kept += 1 } else { lost.append("\(said) -> \(b.name ?? "none")") }
        }
        print("round26 names: kept \(kept) of \(Self.names.count), wrong time \(wrongWhen), lost \(lost)")
        #expect(wrongWhen.isEmpty, "\(wrongWhen)")
        #expect(kept >= 17, "\(lost)")
    }
}
