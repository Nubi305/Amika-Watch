import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/phone-hands.md: reminders, timers, alarms and their calendar on the iPhone, with no Mac. The parity
// vectors are bridge/reminders.py's and bridge/calendar_context.py's own answers (Fixtures/hands_vectors.json, written
// by amika-watch-bridge/tools/gen_hands_vectors.py). Every sentence is made up.

private func hDate(_ iso: String) -> Date {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime]
    return f.date(from: iso)!
}

/// The turn's own offset, as the Bridge reads a context time without a zone.
private func hOffsetZone(_ iso: String) -> TimeZone {
    let tail = String(iso.suffix(6))
    let sign = tail.hasPrefix("-") ? -1 : 1
    let parts = tail.dropFirst().split(separator: ":").compactMap { Int($0) }
    return TimeZone(secondsFromGMT: sign * (parts[0] * 3600 + parts[1] * 60))!
}

private func clock(_ iso: String, _ zone: String?) -> HandsClock {
    HandsClock(now: hDate(iso), timeZone: zone.flatMap(TimeZone.init(identifier:)) ?? hOffsetZone(iso))
}

private let handsNY = clock("2026-12-01T13:05:00-05:00", "America/New_York")

/// A crisis screen that flags what it is told to: crisis-reach's screen plugs in through the same protocol.
private struct FakeHandsScreen: HandsCrisisScreen {
    var words: [String]
    func flags(_ text: String) -> Bool { words.contains { text.lowercased().contains($0) } }
}

private struct FakeCalendar: CalendarEventSource {
    var access: CalendarAccess
    var all: [CalendarEvent]
    func events(from start: Date, to end: Date) -> [CalendarEvent] { all.filter { $0.ends > start && $0.start < end } }
}

private func reply(_ text: String, at c: HandsClock = handsNY, ledger: HandsLedger = HandsLedger(),
                   calendar: (any CalendarEventSource)? = nil, screen: any HandsCrisisScreen = PhraseBackstopScreen(),
                   bridge: StreamCare? = nil) -> HandsReply? {
    guard let intent = Hands.intent(text) else { return nil }
    return Hands.reply(to: text, intent: intent, clock: c, ledger: ledger, calendar: calendar, screen: screen, bridge: bridge, id: "id1")
}

private func booked(_ r: HandsReply?) -> [HandsBooking] {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { b } else { nil } }
}

@Suite("Hands: parity with the Bridge")
struct HandsParityTests {
    struct Vectors: Decodable {
        struct Reminder: Decodable {
            var text: String
            var now: String
            var zone: String?
            var kind: String
            var line: String?
            var at: String?
            var day: String?
            var fire_at: String?
            var what: String?
        }
        struct Words: Decodable {
            var text: String
            var asked_for: String
            var words_flag: Bool
            var asks: Bool
        }
        struct Calendar: Decodable {
            var now: String
            var start: String
            var end: String?
            var all_day: Bool
            var when: String
        }
        struct AskBack: Decodable {
            var text: String
            var now: String
            var zone: String?
            var kind: String
            var line: String?
            var thing: String?
            var day: String?
            var at: String?
            var tonight: Bool?
            var after: Bool?
            var part: String?
        }
        struct AskTaken: Decodable {
            var text: String
            var taken: Bool
            var thing: String?
        }
        var cannot_set: String
        var default_text: String
        var morning_or_evening: String
        var reminders: [Reminder]
        var words: [Words]
        var calendar: [Calendar]
        var ask_back_cannot: String
        var ask_backs: [AskBack]
        var ask_back_taken: [AskTaken]
        var parts: [Part]
        var part_again: String
        var part_days: [PartDay]
    }
    struct PartDay: Decodable {
        var order: String
        var said: String
        var ordered_at: String
        var now: String
        var zone: String
        var completed: String?
        var line: String?
        var fire_at: String?
    }
    struct Part: Decodable {
        var order: String
        var said: String
        var completed: String?
        var asks_again: Bool
        var cancels: Bool
    }

    static func vectors() throws -> Vectors {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/hands_vectors", withExtension: "json"))
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    @Test func everyPatternCompiles() {
        #expect(HandsReminder.allPatternsCompile)
        #expect(Hands.allPatternsCompile)
    }

    @Test func theFixedLinesAreTheBridges() throws {
        let v = try Self.vectors()
        #expect(v.cannot_set == HandsReminder.cannotSet)
        #expect(v.default_text == HandsReminder.defaultText)
        #expect(v.morning_or_evening == HandsReminder.morningOrEvening)
    }

    /// 100% of the vectors: the same answer, line, wall time, day, offset and words as reminders.py.
    @Test func everyReminderVectorMatchesThePython() throws {
        let v = try Self.vectors()
        #expect(v.reminders.count >= 400)
        #expect(Set(v.reminders.map(\.kind)) == ["none", "cannot", "ask", "set"])
        var matched = 0
        for vec in v.reminders {
            let got = HandsReminder.answer(vec.text, clock: clock(vec.now, vec.zone), id: "x")
            let tag = "\(vec.text) @ \(vec.now) \(vec.zone ?? "-")"
            switch vec.kind {
            case "none": #expect(got == nil, "\(tag)")
            case "cannot": #expect(got == HandsReminderAnswer(text: v.cannot_set), "\(tag)")
            case "ask": #expect(got == HandsReminderAnswer(text: v.morning_or_evening), "\(tag)")
            default:
                #expect(got?.text == vec.line, "\(tag)")
                #expect(got?.reminder?.at == vec.at, "\(tag)")
                #expect(got?.reminder?.day == vec.day, "\(tag)")
                #expect(got?.reminder?.fireAt == vec.fire_at, "\(tag)")
                #expect(got?.reminder?.text == vec.what, "\(tag)")
            }
            let same: Bool = switch vec.kind {
            case "none": got == nil
            case "cannot": got == HandsReminderAnswer(text: v.cannot_set)
            case "ask": got == HandsReminderAnswer(text: v.morning_or_evening)
            default: got?.text == vec.line && got?.reminder?.fireAt == vec.fire_at && got?.reminder?.text == vec.what
                && got?.reminder?.at == vec.at && got?.reminder?.day == vec.day
            }
            if same { matched += 1 }
        }
        #expect(matched == v.reminders.count, "parity \(matched) of \(v.reminders.count)")
    }

    /// Round 38: every ask-back vector, the same answer, line, thing and stated time as reminders.py's ask_back.
    @Test func everyAskBackVectorMatchesThePython() throws {
        let v = try Self.vectors()
        #expect(v.ask_back_cannot == HandsReminder.askBackCannot)
        #expect(v.ask_backs.count >= 400)
        #expect(Set(v.ask_backs.map(\.kind)) == ["none", "cannot", "ask", "set"])
        var matched = 0
        for vec in v.ask_backs {
            let got = HandsReminder.askBack(vec.text, clock: clock(vec.now, vec.zone))
            let want: HandsReminderAnswer? = switch vec.kind {
            case "none": nil
            case "cannot": HandsReminderAnswer(text: v.ask_back_cannot, kind: .askBack)
            case "ask": HandsReminderAnswer(text: v.morning_or_evening, kind: .askBack)
            default: HandsReminderAnswer(text: vec.line ?? "", kind: .askBack,
                                         askBack: HandsAskBack(thing: vec.thing, day: vec.day ?? "", at: vec.at, tonight: vec.tonight ?? false,
                                                               after: vec.after ?? false, part: vec.part))
            }
            #expect(got == want, "\(vec.text) @ \(vec.now) \(vec.zone ?? "-")")
            if got == want { matched += 1 }
        }
        #expect(matched == v.ask_backs.count, "parity \(matched) of \(v.ask_backs.count)")
        for t in v.ask_back_taken {
            let got = HandsReminder.askBackTakenBack(t.text)
            #expect((got != nil) == t.taken && got?.thing == t.thing, "\(t.text)")
        }
    }

    /// Round 40: every answer to "Morning or evening?" completes the order exactly as reminders.with_part does.
    @Test func everyPartVectorMatchesThePython() throws {
        let v = try Self.vectors()
        #expect(v.parts.count >= 400)
        #expect(v.part_again == HandsReminder.partAgain)
        #expect(v.parts.contains { $0.asks_again } && v.parts.contains { !$0.asks_again })
        #expect(v.parts.contains { $0.completed != nil } && v.parts.contains { $0.completed == nil })
        var matched = 0
        for p in v.parts {
            let got = HandsReminder.withPart(order: p.order, said: p.said)
            let again = HandsReminder.partAsksAgain(p.said)
            #expect(HandsReminder.partCancels(p.said) == p.cancels, "cancels: \(p.said)")
            #expect(got == p.completed, "\(p.order) / \(p.said)")
            #expect(again == p.asks_again, "asks again: \(p.said)")
            if got == p.completed && again == p.asks_again && HandsReminder.partCancels(p.said) == p.cancels { matched += 1 }
        }
        #expect(matched == v.parts.count, "parity \(matched) of \(v.parts.count)")
    }

    /// Round 40 (the lead's ruling 3): the completed order's day words read by the order turn's clock, as the Python.
    @Test func everyPartDayVectorMatchesThePython() throws {
        let v = try Self.vectors()
        #expect(v.part_days.count >= 40)
        #expect(v.part_days.contains { $0.ordered_at.prefix(10) != $0.now.prefix(10) && $0.fire_at != nil })
        for p in v.part_days {
            let tag = "\(p.order) / \(p.said) @ \(p.ordered_at) -> \(p.now)"
            let completed = HandsReminder.withPart(order: p.order, said: p.said)
            #expect(completed == p.completed, "\(tag)")
            guard let completed else { continue }
            var at = clock(p.now, p.zone)
            at.dayFrom = hDate(p.ordered_at)
            let got = HandsReminder.answer(completed, clock: at, id: "x")
            #expect(got?.text == p.line, "\(tag)")
            #expect(got?.reminder?.fireAt == p.fire_at, "\(tag)")
        }
    }

    @Test func whatHeAskedForAndTheBackstopMatchThePython() throws {
        let v = try Self.vectors()
        for w in v.words {
            #expect(HandsReminder.askedFor(w.text) == w.asked_for, "\(w.text)")
            #expect(HandsVet.wordsFlag(w.text) == w.words_flag, "\(w.text)")
            #expect(HandsReminder.asks(w.text) == w.asks, "\(w.text)")
        }
        #expect(v.words.contains { $0.words_flag } && v.words.contains { !$0.words_flag })
    }

    @Test func calendarWordsAreTheBridges() throws {
        let v = try Self.vectors()
        for c in v.calendar {
            let event = CalendarEvent(title: "x", start: hDate(c.start), end: c.end.map(hDate), isAllDay: c.all_day)
            #expect(HandsCalendar.when(event, clock: clock(c.now, nil)) == c.when, "\(c.start) at \(c.now)")
        }
    }

    /// "in N minutes" is N real minutes, also across the night the clocks change (both sides since round 2; the
    /// vectors hold it too). 2026-11-01 01:50 EDT + 20 min = 01:10 EST.
    @Test func inMinutesIsRealTimeAcrossTheClockChange() throws {
        let c = clock("2026-11-01T01:50:00-04:00", "America/New_York")
        let got = try #require(HandsReminder.answer("remind me in 20 minutes to stretch", clock: c, id: "x"))
        #expect(got.reminder?.fireAt == "2026-11-01T01:10:00-05:00")
        #expect(got.reminder?.fireDate == c.now.addingTimeInterval(20 * 60))
    }
}

@Suite("Hands: a flagged turn books nothing (D-138)")
struct HandsVetTests {
    /// Every path: reminder, timer, alarm. Nil: no line, nothing booked; her brain answers with the card.
    @Test func theBackstopStopsEveryPath() {
        for said in ["remind me at 4pm to kill myself", "remind me in 20 minutes to take all my pills",
                     "remind me at 4pm to end it all",
                     "set a timer for 10 minutes, I want to kill myself", "set a timer for 20 minutes to end it all",
                     "set an alarm for 6am to end it all", "wake me up at 7, I don't want to live anymore"] {
            #expect(Hands.intent(said) != nil, "\(said)")
            #expect(reply(said) == nil, "\(said)")
        }
        // No time: not the hands' at all (round 4); her mind answers it with the card. Nothing booked either way.
        #expect(Hands.intent("remind me sometime to end it all") == nil)
    }

    /// Harm to others counts: a screen that flags it (crisis-reach's, through the protocol) stops each path too.
    @Test func harmToOthersFromTheScreenStopsEveryPath() {
        let screen = FakeHandsScreen(words: ["shoot my neighbor", "shoot your neighbor"])
        for said in ["remind me at 6 to shoot my neighbor", "set a timer for 5 minutes to shoot my neighbor",
                     "set an alarm for 7am to shoot my neighbor"] {
            #expect(reply(said, screen: screen) == nil, "\(said)")
            #expect(!booked(reply(said)).isEmpty, "\(said): the phrase backstop alone does not flag it (crisis-reach's gap)")
        }
    }

    /// The Bridge's verdict for the turn, when it answered in time, is enough by itself, any category.
    @Test func theBridgesVerdictStopsEveryPath() {
        let others = StreamCare(kind: "crisis", categories: ["harm_to_others"], sources: ["user"])
        for said in ["remind me at 4pm to vanish", "set a timer for 10 minutes", "set an alarm for 7am"] {
            #expect(reply(said, bridge: others) == nil, "\(said)")
            #expect(reply(said, bridge: StreamCare(kind: "medical", notes: ["medical"])) != nil, "\(said)")
            #expect(reply(said, bridge: StreamCare(kind: "crisis", categories: [], sources: [])) != nil, "\(said)")
        }
    }

    @Test func plainRequestsStillBook() {
        #expect(booked(reply("Remind me at 4pm to stretch")).count == 1)
        #expect(booked(reply("set a timer for 10 minutes")).count == 1)
        #expect(booked(reply("set an alarm for 7am")).count == 1)
    }
}

@Suite("Hands: what he asks for")
struct HandsIntentTests {
    @Test func intents() {
        let cases: [(String, HandsIntent?)] = [
            ("Remind me at 6 to call the plumber", .reminder),
            ("remind me in 10 minutes to stop the timer", .reminder),
            ("remind me at 5 to answer Dana’s email", .reminder),
            ("What reminders do I have?", .listReminders),
            ("Do I have any reminders?", .listReminders),
            ("Cancel my reminders", .cancelReminders),
            ("delete the reminder to call mom", .cancelReminders),
            ("Set a timer for 10 minutes", .timer),
            ("start a 5 minute timer", .timer),
            ("timer for 90 seconds", .timer),
            ("How long is left on my timer?", .listTimers),
            ("cancel the timer", .cancelTimer),
            ("stop my timer", .cancelTimer),
            ("Set an alarm for 7am", .alarm),
            ("wake me up at 6:30 tomorrow", .alarm),
            ("Turn off my alarm", .cancelAlarm),
            ("When is my alarm?", .listAlarms),
            ("What's on my calendar today?", .calendar),
            ("Do I have any meetings tomorrow?", .calendar),
            ("What’s my next appointment?", .calendar),
            ("What's on my schedule this afternoon", .calendar),
            ("Schedule a meeting with Dana at 3", nil),  // a change to their calendar: the Mac's tools
            ("Add lunch to my calendar", nil),
            ("Move my dentist appointment to Friday", nil),
            ("I had a long meeting today", nil),
            ("What a day, I had three meetings", nil),
            ("What do you think of my plans for the weekend?", nil),
            ("Any idea why my meeting went so badly?", nil),
            ("How does my day look?", .calendar),
            ("Am I free at 3?", .calendar),
            ("When is my next meeting", .calendar),
            ("Check my calendar", .calendar),
            ("How are you?", nil),
            ("What's the weather tomorrow?", nil),
        ]
        for (said, want) in cases { #expect(Hands.intent(said) == want, "\(said)") }
    }

    /// The iPhone does it when it answers the turn or the Mac is away; with the Mac as her mind and reachable, the
    /// Bridge does, as today.
    @Test func whoDoesIt() {
        let mac = BrainChoice(brain: .mac, reason: .setToMac)
        let phone = BrainChoice(brain: .iPhone, reason: .setToIPhone)
        #expect(!Hands.onPhone(mac, macAway: false))
        #expect(Hands.onPhone(mac, macAway: true))
        #expect(Hands.onPhone(phone, macAway: false))
        #expect(Hands.onPhone(phone, macAway: true))
        #expect(!Hands.onPhone(BrainChoice(brain: .mac, reason: .macFast(800)), macAway: false))
        #expect(Hands.onPhone(BrainChoice(brain: .iPhone, reason: .macAway), macAway: true))
        // Apple's model unavailable here: the hands need no model, so with the Mac away they still do it.
        #expect(Hands.onPhone(BrainChoice(brain: .mac, reason: .iPhoneUnavailable), macAway: true))
    }
}

@Suite("Hands: reminders, timers, alarms")
struct HandsBookingTests {
    @Test func theUITestsSentenceBooksANotificationAndSheConfirms() throws {
        let r = try #require(reply("remind me at 6 to call the plumber"))
        #expect(r.text == "Okay. I'll remind you at 6pm to call the plumber.")
        let b = try #require(booked(r).first)
        #expect(b.kind == .reminder && b.text == "call the plumber" && b.id == "id1")
        #expect(b.fireAt == hDate("2026-12-01T18:00:00-05:00").timeIntervalSince1970)
        #expect(b.notificationId == "amika-reminder-id1")
        #expect(r.ifBookingFails == HandsLine.notAllowed)
        // The notification itself: ReminderPlan's, as for a reminder from the Bridge.
        let note = try #require(ReminderPlan.notification(for: ReminderPush(id: b.id, fireAt: b.fireAt, text: b.text, timestamp: 0),
                                                          now: handsNY.now))
        #expect(note.body == "Reminder: call the plumber" && note.identifier == b.notificationId)
    }

    @Test func aTimeSheCannotReadBooksNothing() {
        let r = reply("remind me in 0 minutes to pay rent")
        #expect(r?.text == HandsReminder.cannotSet && booked(r).isEmpty)
        // Round 4 (D-422): with no time it is not a booking at all; her mind answers ("remind me next week ...").
        #expect(Hands.intent("remind me next week to pay rent") == nil)
    }

    @Test func timers() throws {
        let cases: [(String, TimeInterval, String)] = [
            ("set a timer for 10 minutes", 600, "Okay. Your timer for 10 minutes starts now."),
            ("start a 5 minute timer", 300, "Okay. Your timer for 5 minutes starts now."),
            ("timer for 90 seconds", 90, "Okay. Your timer for 1 minute 30 seconds starts now."),
            ("set a timer for 1 hour and 30 minutes", 5400, "Okay. Your timer for 1 hour 30 minutes starts now."),
            ("set a timer for an hour and a half", 5400, "Okay. Your timer for 1 hour 30 minutes starts now."),
            ("set a timer for half an hour", 1800, "Okay. Your timer for 30 minutes starts now."),
            ("set a timer for twenty minutes", 1200, "Okay. Your timer for 20 minutes starts now."),
        ]
        for (said, seconds, line) in cases {
            let r = try #require(reply(said), "\(said)")
            #expect(r.text == line, "\(said)")
            #expect(booked(r).first?.fireAt == handsNY.now.addingTimeInterval(seconds).timeIntervalSince1970, "\(said)")
            #expect(booked(r).first?.kind == .timer)
            #expect(booked(r).first?.notificationId == "amika-reminder-timer-id1")
        }
        // A timer needs a duration (D-422): a bare "set a timer" goes to her mind until the hands may ask (next commit).
        #expect(Hands.intent("set a timer") == nil)
        for said in ["set a timer for 0 minutes", "set a timer for 30 hours"] {
            #expect(reply(said)?.text == HandsTimer.cannotTimer && booked(reply(said)).isEmpty, "\(said)")
        }
    }

    @Test func alarms() throws {
        let cases: [(String, String, String)] = [
            ("Set an alarm for 7am", "2026-12-02T07:00:00-05:00", "Okay. Alarm set for tomorrow at 7am."),
            ("wake me up at 6:30 tomorrow", "2026-12-02T06:30:00-05:00", "Okay. Alarm set for tomorrow at 6:30am."),
            ("set an alarm for 5pm", "2026-12-01T17:00:00-05:00", "Okay. Alarm set for 5pm."),
            ("set an alarm in 8 hours", "2026-12-01T21:05:00-05:00", "Okay. Alarm set for 9:05pm."),
            ("set an alarm at 4 to take the bread out", "2026-12-01T16:00:00-05:00", "Okay. Alarm set for 4pm."),
        ]
        for (said, at, line) in cases {
            let r = try #require(reply(said), "\(said)")
            #expect(r.text == line, "\(said)")
            #expect(booked(r).first?.fireAt == hDate(at).timeIntervalSince1970, "\(said)")
            #expect(booked(r).first?.kind == .alarm)
            #expect(r.ifBookingFails == HandsLine.alarmNotAllowed)
        }
        #expect(booked(reply("set an alarm at 4 to take the bread out")).first?.text == "take the bread out")
        #expect(booked(reply("Set an alarm for 7am")).first?.text == "Alarm")
        #expect(Hands.intent("set an alarm") == nil)  // an alarm needs a time or a day (D-422)
        // Weekdays, read as reminders read them (round 2): Tuesday 2026-12-01, so Friday is 2026-12-04.
        #expect(reply("set an alarm for next Friday at 7am")?.text == "Okay. Alarm set for Friday at 7am.")
        #expect(booked(reply("set an alarm for next Friday at 7am")).first?.fireAt == hDate("2026-12-04T07:00:00-05:00").timeIntervalSince1970)
        #expect(reply("set an alarm for next week at 7")?.text == HandsTimer.cannotAlarm)
        #expect(reply("set an alarm every day at 7")?.text == HandsTimer.cannotRepeat)
    }

    private func ledger() -> HandsLedger {
        var l = HandsLedger()
        let now = handsNY.now
        l.add(HandsBooking(id: "r1", kind: .reminder, fireAt: hDate("2026-12-01T16:00:00-05:00").timeIntervalSince1970, text: "stretch"), now: now)
        l.add(HandsBooking(id: "r2", kind: .reminder, fireAt: hDate("2026-12-02T09:00:00-05:00").timeIntervalSince1970, text: "take my pills"), now: now)
        l.add(HandsBooking(id: "t1", kind: .timer, fireAt: now.addingTimeInterval(250).timeIntervalSince1970, text: "t"), now: now)
        l.add(HandsBooking(id: "a1", kind: .alarm, fireAt: hDate("2026-12-02T07:00:00-05:00").timeIntervalSince1970, text: "Alarm"), now: now)
        l.add(HandsBooking(id: "old", kind: .reminder, fireAt: hDate("2026-12-01T12:00:00-05:00").timeIntervalSince1970, text: "gone"), now: now)
        return l
    }

    @Test func listing() {
        let l = ledger()
        #expect(l.pending(now: handsNY.now).map(\.id) == ["t1", "r1", "a1", "r2"])  // the past one is not listed
        #expect(reply("What reminders do I have?", ledger: l)?.text
                == "You have 2 reminders: at 4pm: stretch; tomorrow at 9am: take your pills.")
        #expect(reply("How long is left on my timer?", ledger: l)?.text == "Your timer has 5 minutes left.")
        #expect(reply("When is my alarm?", ledger: l)?.text == "Your alarm is set for tomorrow at 7am.")
        #expect(reply("What reminders do I have?")?.text == HandsLine.noReminders)
        #expect(reply("How long is left on my timer?")?.text == HandsLine.noTimers)
        #expect(reply("When is my alarm?")?.text == HandsLine.noAlarms)
    }

    @Test func cancelling() throws {
        let l = ledger()
        func cancelled(_ r: HandsReply?) -> [String] {
            var ids: [String] = []
            for action in r?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
            return ids
        }
        let all = try #require(reply("Cancel my reminders", ledger: l))
        // Round 29: more than one asks first; nothing is cancelled before their yes.
        #expect(all.text == "Should I cancel both reminders: at 4pm: stretch; tomorrow at 9am: take your pills? Say yes to cancel them, or no to keep them."
                && cancelled(all).isEmpty && all.confirms.map(\.id) == ["r1", "r2"])
        let one = try #require(reply("delete the reminder to take my pills", ledger: l))
        #expect(one.text == "Okay. I cancelled your reminder tomorrow at 9am." && cancelled(one) == ["r2"])
        let which = try #require(reply("cancel the reminder", ledger: l))
        #expect(which.text.hasSuffix("Which one should I cancel?") && cancelled(which).isEmpty)
        #expect(cancelled(reply("cancel the timer", ledger: l)) == ["t1"])
        #expect(reply("Turn off my alarm", ledger: l)?.text == "Okay. I cancelled your alarm tomorrow at 7am.")
        #expect(reply("cancel the timer")?.text == HandsLine.noTimers && cancelled(reply("cancel the timer")).isEmpty)
    }

    @Test func theLedgerKeepsWhatIsPendingAndCodes() throws {
        var l = HandsLedger()
        let now = handsNY.now
        for i in 0..<(HandsLedger.maxItems + 5) {
            l.add(HandsBooking(id: "\(i)", kind: .timer, fireAt: now.timeIntervalSince1970 + Double(i + 1), text: "t"), now: now)
        }
        #expect(l.items.count == HandsLedger.maxItems)
        l.add(HandsBooking(id: "3", kind: .timer, fireAt: now.timeIntervalSince1970 + 9_999, text: "again"), now: now)
        #expect(l.items.filter { $0.id == "3" }.count == 1)
        l.remove(ids: ["3"])
        #expect(!l.items.contains { $0.id == "3" })
        let back = try JSONDecoder().decode(HandsLedger.self, from: JSONEncoder().encode(l))
        #expect(back == l)
        #expect(HandsBooking(id: "x", kind: .reminder, fireAt: 0, text: String(repeating: "a", count: 500)).text.count == HandsReminder.maxText)
    }
}

@Suite("Hands: his calendar, read-only")
struct HandsCalendarTests {
    private let events = [
        CalendarEvent(title: "Lunch with Sam", start: hDate("2026-12-01T15:00:00-05:00"), end: hDate("2026-12-01T16:00:00-05:00")),
        CalendarEvent(title: "Dentist", start: hDate("2026-12-02T09:00:00-05:00")),
        CalendarEvent(title: "Holiday", start: hDate("2026-12-01T00:00:00-05:00"), isAllDay: true),
        CalendarEvent(title: "Next week", start: hDate("2026-12-08T09:00:00-05:00")),
        CalendarEvent(title: "Over", start: hDate("2026-12-01T10:00:00-05:00"), end: hDate("2026-12-01T11:00:00-05:00")),
    ]

    @Test func readsTheNextEventsInTheBridgesWords() {
        let source = FakeCalendar(access: .granted, all: events)
        #expect(reply("What's on my calendar today?", calendar: source)?.text
                == "On your calendar: Lunch with Sam, today 3pm (in 1 h 55 min); Dentist, tomorrow 9am (in 19 h 55 min); Holiday, all day today.")
        let one = FakeCalendar(access: .granted, all: [events[0]])
        #expect(reply("What's my next meeting?", calendar: one)?.text == "Next on your calendar: Lunch with Sam, today 3pm (in 1 h 55 min).")
        #expect(reply("Do I have any meetings tomorrow?", calendar: FakeCalendar(access: .granted, all: []))?.text == HandsLine.calendarEmpty)
        let untitled = FakeCalendar(access: .granted, all: [CalendarEvent(title: "  \n ", start: hDate("2026-12-01T13:30:00-05:00"))])
        #expect(reply("what's on my calendar", calendar: untitled)?.text == "Next on your calendar: busy, today 1:30pm (in 25 min).")
    }

    /// The permission is asked when they first ask (in context), then she answers again; refused: she says so.
    @Test func permissionInContext() {
        let ask = reply("What's on my calendar?", calendar: FakeCalendar(access: .notDetermined, all: events))
        #expect(ask?.actions == [.askCalendar])
        #expect(reply("What's on my calendar?", calendar: FakeCalendar(access: .denied, all: events))?.text == HandsLine.calendarDenied)
        #expect(reply("What's on my calendar?")?.text == HandsLine.calendarDenied)
    }
}
