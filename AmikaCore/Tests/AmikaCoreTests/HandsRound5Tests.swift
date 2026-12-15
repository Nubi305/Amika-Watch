import Foundation
import Testing
@testable import AmikaCore

// D-422 round 5: the time said before the order ("In ten minutes, remind me ..."), and turning an alarm or a timer off
// ("turn the gym alarm off", "switch off my 6:30 alarm"). What the hands cannot do (stop a ringing alarm, snooze,
// pause a timer, add time, an alarm in the Clock app) stays talk here. Made-up lines written for this file.

private let r5Now = Date(timeIntervalSince1970: 1_796_148_300)  // 2026-12-01 13:05 in New York (a Tuesday)
private let r5Clock = HandsClock(now: r5Now, timeZone: TimeZone(identifier: "America/New_York")!)

private func r5Reply(_ text: String, ledger: HandsLedger = HandsLedger()) -> HandsReply? {
    guard let intent = Hands.intent(text) else { return nil }
    return Hands.reply(to: text, intent: intent, clock: r5Clock, ledger: ledger, id: "r5")
}

private func r5Booked(_ r: HandsReply?) -> [HandsBooking] {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { b } else { nil } }
}

/// What the order picks: cancelled now, or (round 29: more than one) what she asks them to confirm (HandsRound29Tests:
/// nothing is cancelled before their yes).
private func r5Cancelled(_ r: HandsReply?) -> [String] {
    var ids: [String] = []
    for action in r?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    return ids + (r?.confirms.map(\.id) ?? [])
}

private func at(_ hour: Int, _ minute: Int = 0, daysAhead: Int = 0) -> TimeInterval {
    r5Clock.wall(daysAhead: daysAhead, hour: hour, minute: minute)!.timeIntervalSince1970
}

private let fillers = ["hey", "ok", "okay", "so", "um", "uh", "well", "alright", "amika", "please", "honestly", "oh"]

private func punctuated(_ s: String) -> [String] {
    var out: [String] = []
    let t = s.trimmingCharacters(in: .whitespaces)
    let capital = t.prefix(1).uppercased() + t.dropFirst()
    let ends = t.last.map { ".!?".contains($0) } ?? false
    out.append(ends ? capital : capital + ".")
    // a comma after a leading filler
    let words = t.split(separator: " ").map(String.init)
    if let first = words.first, fillers.contains(first.lowercased().trimmingCharacters(in: .punctuationCharacters)), words.count > 1,
       !first.hasSuffix(",") {
        out.append(([first + ","] + words.dropFirst()).joined(separator: " ") + (ends ? "" : "."))
    }
    // a comma before the order when a time comes first
    if let r = t.range(of: #"^(?i)(in \w+ (?:minutes?|hours?)|at \w+(?::\d\d)?(?: ?[ap]m)?|tomorrow(?: at \w+)?|tonight)\s+"#,
                       options: .regularExpression) {
        out.append(String(t[r]).trimmingCharacters(in: .whitespaces) + ", " + t[r.upperBound...] + (ends ? "" : "."))
    }
    return out
}

@Suite("Hands round 5: the time before the order; turning alarms and timers off (D-422)")
struct HandsRound5Tests {
    /// The time first, then the order: a reminder, an alarm or a timer books as if the time came after.
    @Test func theTimeBeforeTheOrder() throws {
        let cases: [(String, HandsBooking.Kind, TimeInterval, String?)] = [
            ("In fifteen minutes remind me to flip the pancakes", .reminder, r5Now.timeIntervalSince1970 + 900, "flip the pancakes"),
            ("At five remind me to pick up the dry cleaning", .reminder, at(17), "pick up the dry cleaning"),
            ("Tomorrow at eight, remind me about the plumber", .reminder, at(8, daysAhead: 1), nil),
            ("in 40 minutes, remind me to move the laundry", .reminder, r5Now.timeIntervalSince1970 + 2400, "move the laundry"),
            ("okay at 4pm remind me to call the bank", .reminder, at(16), "call the bank"),
            ("At seven, remind me.", .reminder, at(19), nil),
            ("At six thirty wake me up", .alarm, at(6, 30, daysAhead: 1), nil),  // a wake-up: the morning (round 6)
            ("tomorrow at 6, wake me up", .alarm, at(6, daysAhead: 1), nil),
            ("In twelve minutes set a timer", .timer, r5Now.timeIntervalSince1970 + 720, nil),
        ]
        for (said, kind, fireAt, what) in cases {
            let b = try #require(r5Booked(r5Reply(said)).first, "\(said)")
            #expect(b.kind == kind && b.fireAt == fireAt, "\(said)")
            if let what { #expect(b.text == what, "\(said)") }
        }
    }

    /// A time before words that order nothing is still talk.
    @Test func aTimeBeforeTalkIsTalk() {
        for talk in ["At six I remembered to feed the dog", "In ten minutes I have to leave, remind me why I agreed to this",
                     "at night remind me why I bother", "In a minute I'll remind myself", "At nine she always set an alarm",
                     "tomorrow at eight, I need you to just listen"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// "turn / switch / shut ... off": the alarm or the timer, with the particle after it.
    @Test func turningOffWithTheParticleAfter() {
        #expect(Hands.intent("turn the gym alarm off") == .cancelAlarm)
        #expect(Hands.intent("could you switch my wake-up alarm off please") == .cancelAlarm)
        #expect(Hands.intent("shut the timer off") == .cancelTimer)
        #expect(Hands.intent("switch off the timer") == .cancelTimer)
        for talk in ["turn the lights off", "I wanted to switch off from everything", "turn it off", "switch my brain off for a bit",
                     "turn the alarm in my head off, it never stops", "I can't shut the alarm in my chest off"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// An alarm named by its time: that one, or none (never another because it is the only one).
    @Test func cancelAnAlarmByItsTime() throws {
        var l = HandsLedger()
        l.add(HandsBooking(id: "a630", kind: .alarm, fireAt: at(6, 30, daysAhead: 1), text: ""), now: r5Now)
        l.add(HandsBooking(id: "a7", kind: .alarm, fireAt: at(7, daysAhead: 1), text: ""), now: r5Now)
        #expect(r5Cancelled(r5Reply("turn off my 7am alarm", ledger: l)) == ["a7"])
        #expect(r5Cancelled(r5Reply("switch off the alarm at six thirty", ledger: l)) == ["a630"])
        #expect(r5Cancelled(r5Reply("turn the 6:30 alarm off", ledger: l)) == ["a630"])
        let none = try #require(r5Reply("cancel my 8am alarm", ledger: l))
        #expect(r5Cancelled(none).isEmpty && none.text.hasPrefix("You have no alarm at 8am."), "\(none.text)")
        // One alarm, at another time: not cancelled.
        var one = HandsLedger()
        one.add(HandsBooking(id: "a7", kind: .alarm, fireAt: at(7, daysAhead: 1), text: ""), now: r5Now)
        #expect(r5Cancelled(r5Reply("turn off my 6am alarm", ledger: one)).isEmpty)
        #expect(r5Cancelled(r5Reply("turn off my alarm", ledger: one)) == ["a7"])
        #expect(r5Cancelled(r5Reply("turn off my alarm for tomorrow", ledger: one)) == ["a7"])
        // A time still picks one of two without "the" around it; with no time, she asks.
        #expect(r5Reply("turn off the alarm", ledger: l)?.text.hasSuffix("Which one should I cancel?") == true)
        #expect(r5Cancelled(r5Reply("turn off both alarms", ledger: l)) == ["a630", "a7"])
    }

    /// A repeating alarm gets the hands' plain "I can't set a repeating alarm yet", never a one-off that seems to repeat.
    @Test func aRepeatingAlarmIsNotBookedAsAOneOff() {
        for said in ["set an alarm every weekday at 6", "wake me up at 7 every day", "set a daily alarm for 6:30",
                     "set a repeating alarm for 7am", "wake me at 6 on weekdays"] {
            let r = r5Reply(said)
            #expect(r?.text == HandsTimer.cannotRepeat && r5Booked(r).isEmpty, "\(said)")
        }
    }

    /// What the hands cannot do on the iPhone stays talk: no stop for a ringing alarm, no snooze, no pause, no added
    /// time, no alarm in the Clock app, no repeating alarm.
    @Test func whatTheHandsCannotDo() {
        for said in ["snooze my alarm", "snooze it for ten minutes", "pause the timer", "add five minutes to the timer",
                     "set an alarm every weekday at 6", "resume my timer"] {
            #expect(Hands.intent(said) != .cancelAlarm && Hands.intent(said) != .cancelTimer, "\(said)")
        }
        for said in ["snooze my alarm", "pause the timer", "add five minutes to the timer", "resume my timer",
                     "start a timer every twenty minutes", "remind me every morning at 8 to stretch"] {
            #expect(Hands.intent(said) == nil, "\(said)")
        }
    }

    /// The fallback recogniser now writes punctuation (phone-turn): a capital, a final stop, a comma after a filler or
    /// after a time said first. No line of the held-out sets or the reviewer's earlier lines reads differently.
    @Test func punctuatedCopiesReadTheSame() {
        let s = HandsTalkSets.shared
        var copies = 0
        var lines: [String] = s.held_out_1.talk
        lines += s.held_out_2.talk
        lines += s.held_out_3.talk
        lines += s.reviewer.talk
        lines += s.reviewer_round_10.talk
        for set in [s.held_out_1, s.held_out_2, s.held_out_3] { lines += set.requests.map(\.text) }
        for line in lines {
            for p in punctuated(line) {
                copies += 1
                #expect(Hands.intent(p) == Hands.intent(line), "\(p)")
            }
        }
        #expect(copies > 200)
    }
}
