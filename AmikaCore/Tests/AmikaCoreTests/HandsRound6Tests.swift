import Foundation
import Testing
@testable import AmikaCore

// D-422 round 6 (from fable-review-app round 15): a clock time in words before the noun ("my eight a.m. alarm"); a
// wake-up with no am or pm is the morning; the name they give a timer or an alarm is kept, shown and cancelled by; their
// answer to "Which one should I cancel?"; a repeating alarm says she can't. Made-up lines written for this file.

private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)  // 2026-12-01 13:05, a Tuesday

private func clock(_ hour: Int, _ minute: Int = 0) -> HandsClock {
    HandsClock(now: tue.wall(daysAhead: 0, hour: hour, minute: minute)!, timeZone: tz)
}

private func reply(_ text: String, intent: HandsIntent? = nil, at c: HandsClock = tue, ledger: HandsLedger = HandsLedger()) -> HandsReply? {
    guard let intent = intent ?? Hands.intent(text) else { return nil }
    return Hands.reply(to: text, intent: intent, clock: c, ledger: ledger, id: "r6")
}

private func booked(_ r: HandsReply?) -> [HandsBooking] {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { b } else { nil } }
}

private func cancelled(_ r: HandsReply?) -> [String] {
    var ids: [String] = []
    for action in r?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    ids += r?.confirms.map(\.id) ?? []  // round 30b (33-6): more than one is named in her confirm, not cancelled yet
    return ids
}

private func alarm(_ id: String, daysAhead: Int, _ hour: Int, _ minute: Int = 0, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .alarm, fireAt: tue.wall(daysAhead: daysAhead, hour: hour, minute: minute)!.timeIntervalSince1970,
                 text: name ?? "Alarm", name: name)
}

private func ledger(_ items: [HandsBooking]) -> HandsLedger {
    var l = HandsLedger()
    for b in items { l.add(b, now: tue.now) }
    return l
}

@Suite("Hands round 6: times before the noun, wake-ups in the morning, names, which one (D-422)")
struct HandsRound6Tests {
    @Test func patternsCompile() { #expect(HandsNames.allPatternsCompile) }

    /// "my eight a.m. alarm", "the nine fifteen alarm", "the quarter to six alarm": that one, as with digits.
    @Test func aTimeInWordsBeforeTheNoun() {
        let l = ledger([alarm("a8", daysAhead: 1, 8), alarm("a915", daysAhead: 1, 9, 15), alarm("a545", daysAhead: 1, 5, 45)])
        #expect(HandsNames.spelledBeforeNoun("turn off my eight a.m. alarm") == "turn off my 8am alarm")
        #expect(HandsNames.spelledBeforeNoun("two alarms, the six one") == "two alarms, the 6:00 one")
        #expect(HandsNames.spelledBeforeNoun("I set two alarms") == "I set two alarms")
        for (said, id) in [("Turn off my eight a.m. alarm.", "a8"), ("switch off the nine fifteen alarm please", "a915"),
                           ("Cancel the quarter to six alarm.", "a545"), ("turn the eight o'clock alarm off", "a8")] {
            #expect(Hands.intent(said) == .cancelAlarm, "\(said)")
            #expect(cancelled(reply(said, ledger: l)) == [id], "\(said)")
        }
        // A run-on of being up, after "off".
        let one = ledger([alarm("a7", daysAhead: 1, 7)])
        #expect(cancelled(reply("turn the early alarm off, I'm up", ledger: one)) == ["a7"])
        #expect(cancelled(reply("switch my morning alarm off i'm awake", ledger: one)) == ["a7"])
        // "the alarm for nine" with none at nine: nothing, and she says so as they said it.
        let none = reply("Shut off the alarm for nine.", ledger: l)
        #expect(cancelled(none).isEmpty && none?.text.hasPrefix("You have no alarm at 9.") == true, "\(none?.text ?? "")")
    }

    /// A wake-up with no am or pm is the next time that hour comes in the morning; "tonight", "pm", "evening" or a
    /// 24-hour time say otherwise. A plain alarm keeps the next time the hour comes. Her line says the day and am / pm.
    @Test func aWakeUpIsTheMorning() throws {
        let cases: [(String, HandsClock, Int, Int, Int)] = [  // said, asked at, days ahead, hour, minute
            ("wake me at half past six", clock(14), 1, 6, 30),          // afternoon: tomorrow morning
            ("At five, wake me up.", clock(23, 30), 1, 5, 0),           // before midnight: tomorrow
            ("wake me up at 6", clock(3), 0, 6, 0),                     // after midnight: this morning
            ("wake me at eleven", clock(9), 0, 11, 0),                  // before noon: today
            ("wake me at eleven", clock(11, 30), 1, 11, 0),             // past it: tomorrow, still the morning
            ("wake me at 12:30", clock(10), 0, 12, 30),                 // twelve: as said
            ("wake me at 8 tonight", clock(14), 0, 20, 0),
            ("wake me up at 6pm", clock(14), 0, 18, 0),
            ("wake me at 18:15", clock(14), 0, 18, 15),
            ("set an alarm for 4 to take the bread out", clock(13, 5), 0, 16, 0),  // a plain alarm: unchanged
        ]
        for (said, c, days, hour, minute) in cases {
            let b = try #require(booked(reply(said, at: c)).first, "\(said)")
            #expect(b.fireAt == c.wall(daysAhead: days, hour: hour, minute: minute)!.timeIntervalSince1970, "\(said) at \(c.now)")
        }
        #expect(reply("wake me at half past six", at: clock(14))?.text == "Okay. Alarm set for tomorrow at 6:30am. " + HandsDid.alarmHome)
        #expect(reply("wake me at eleven", at: clock(9))?.text == "Okay. Alarm set for 11am. " + HandsDid.alarmHome)
    }

    /// Their name for a timer or an alarm is kept: in her line, in the list, and to cancel by.
    @Test func namesAreKept() throws {
        let pasta = booked(reply("Set a pasta timer for nine minutes.")).first
        #expect(pasta?.name == "pasta" && pasta?.text == "Your pasta timer is done.")
        #expect(reply("Set a pasta timer for nine minutes.")?.text == "Okay. Your pasta timer for 9 minutes starts now.")
        #expect(booked(reply("start a timer for the rice, fourteen minutes")).first?.name == "rice")
        #expect(booked(reply("set a timer for ten minutes")).first?.name == nil)
        #expect(booked(reply("set a 10 minute timer")).first?.name == nil)
        let yoga = booked(reply("set an alarm for yoga at 7am")).first
        #expect(yoga?.name == "yoga" && reply("set an alarm for yoga at 7am")?.text == "Okay. Your yoga alarm is set for tomorrow at 7am. " + HandsDid.alarmHome)
        #expect(booked(reply("set an alarm called piano lesson for 8pm")).first?.name == "piano lesson")
        #expect(booked(reply("set an alarm for 7am")).first?.name == nil)
        #expect(booked(reply("set my wake-up alarm for 7am")).first?.name == nil)
        #expect(booked(reply("set an alarm for tomorrow at 7")).first?.name == nil)

        var l = ledger([alarm("y", daysAhead: 1, 7, name: "yoga"), alarm("w", daysAhead: 1, 8)])
        l.add(HandsBooking(id: "rice", kind: .timer, fireAt: tue.now.timeIntervalSince1970 + 600, text: "Your rice timer is done.", name: "rice"), now: tue.now)
        l.add(HandsBooking(id: "t", kind: .timer, fireAt: tue.now.timeIntervalSince1970 + 120, text: "Your 2 minutes timer is done."), now: tue.now)
        #expect(reply("What alarms do I have?", ledger: l)?.text == "You have 2 alarms: yoga tomorrow at 7am; tomorrow at 8am.")
        #expect(reply("how long is left on my timers?", ledger: l)?.text == "You have 2 timers: 2 minutes left; rice: 10 minutes left.")
        #expect(cancelled(reply("turn the yoga alarm off", ledger: l)) == ["y"])
        #expect(reply("turn the yoga alarm off", ledger: l)?.text == "Okay. I cancelled your yoga alarm tomorrow at 7am.")
        #expect(cancelled(reply("cancel the rice timer", ledger: l)) == ["rice"])
        // A name that matches none cancels nothing, even with only one set.
        let none = reply("turn off the swimming alarm", ledger: l)
        #expect(cancelled(none).isEmpty && none?.text.hasPrefix("You have no swimming alarm.") == true, "\(none?.text ?? "")")
        let single = ledger([alarm("w", daysAhead: 1, 8)])
        #expect(cancelled(reply("turn off the swimming alarm", ledger: single)).isEmpty)
        #expect(cancelled(reply("turn off my alarm", ledger: single)) == ["w"])
    }

    /// "Which one should I cancel?" waits one turn for their answer: a day, a time, a name, "both"; anything else
    /// ("never mind") cancels nothing.
    @Test func hisAnswerToWhichOne() throws {
        // Thursday 7am, Friday 7am, Friday 6am "run".
        let l = ledger([alarm("thu", daysAhead: 2, 7), alarm("fri", daysAhead: 3, 7), alarm("run", daysAhead: 3, 6, name: "run")])
        func ask(then answer: String) -> HandsReply? {
            var slot = HandsSlot()
            slot.began()
            let first = slot.turn("turn off my alarm", now: tue.now)
            guard let first, let asked = reply(first.text, intent: first.intent, ledger: l), let kind = asked.asksWhich else { return nil }
            slot.askedWhich(kind, among: asked.listed, now: tue.now)
            slot.began()
            guard let next = slot.turn(answer, now: tue.now.addingTimeInterval(8)) else { return nil }
            return Hands.reply(to: next.text, intent: next.intent, clock: tue, ledger: l, id: "r6", among: next.among)
        }
        #expect(reply("turn off my alarm", ledger: l)?.asksWhich == .alarm)
        #expect(cancelled(ask(then: "The Thursday one.")) == ["thu"])
        #expect(cancelled(ask(then: "the run one")) == ["run"])
        #expect(cancelled(ask(then: "um, the one at 6")) == ["run"])
        #expect(cancelled(ask(then: "both")).isEmpty)  // three listed: "both" is not all of them (round 18-a)
        #expect(Set(cancelled(ask(then: "all of them please"))) == ["thu", "fri", "run"])
        #expect(ask(then: "the Friday one")?.text.hasSuffix("Which one should I cancel?") == true)  // two on Friday
        for answer in ["never mind", "neither", "actually leave them", "the Monday one", "how was your day"] {
            #expect(cancelled(ask(then: answer)).isEmpty, "\(answer)")
        }
        // The slot waits one turn only.
        var slot = HandsSlot()
        slot.askedWhich(.alarm, among: ["thu"], now: tue.now)
        slot.began()
        slot.began()
        #expect(slot.turn("the Thursday one", now: tue.now.addingTimeInterval(20)) == nil)
        // The app sets it from her reply (PhoneHands).
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let hands = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        #expect(hands.contains("if acted.failed == nil, let kind = reply.asksWhich { slot.askedWhich(kind, among: reply.listed, now: Date()) }"))
        #expect(hands.contains("id: id, among: among,"))
    }

    /// A repeating alarm: she says she can't, and books nothing.
    @Test func aRepeatingAlarmSaysSo() {
        for said in ["wake me at 6 every weekday", "set an alarm for 7 on weekdays", "set a daily alarm at 6:30am"] {
            let r = reply(said)
            #expect(r?.text == HandsTimer.cannotRepeat && booked(r).isEmpty, "\(said)")
        }
    }
}
