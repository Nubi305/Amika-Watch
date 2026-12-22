import Foundation
import Testing
@testable import AmikaCore

/// her-morning step 4: her visit to the Lock Screen. Fixed clock (R-024), made-up text. Not measured: iOS starting it.
@Suite("She comes to the Lock Screen at the time they chose")
struct LockVisitTests {
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/New_York")!; return c }
    func at(_ h: Int, _ m: Int = 0, day: Int = 5) -> Date { cal.date(from: DateComponents(year: 2027, month: 4, day: day, hour: h, minute: m))! }

    @Test("The next one is today's when still ahead, else tomorrow's, and always within a day")
    func next() {
        #expect(LockVisit.next(minutes: 450, after: at(6), calendar: cal) == at(7, 30))
        #expect(LockVisit.next(minutes: 450, after: at(7, 30), calendar: cal) == at(7, 30, day: 6))
        #expect(LockVisit.next(minutes: 9_999, after: at(6), calendar: cal) == at(23, 59))
        #expect(LockVisit.latest(at(7, 30), calendar: cal) == at(11, 30) && LockVisit.latest(at(22), calendar: cal) == at(0, day: 6))
    }

    @Test("It passes the gate: counted, and held by the budget, a care episode, quiet hours and a snooze")
    func gate() {
        #expect(ProactiveKind.visit.counted && ProactiveKind.visit.heldInCare)
        func decide(_ hour: Int = 8, spent: Int = 0, care: Bool = false, quiet: Bool = true, snoozed: Bool = false) -> ProactiveVerdict.Decision {
            var ledger = ProactiveLedger()
            for i in 0..<spent {
                ledger.record(ProactiveItem(id: "x\(i)", kind: .followUp, topic: "t\(i)", text: "made up \(i)", at: at(1, i)), now: at(1))
            }
            if snoozed { ledger.snoozedUntil = at(20) }
            let hours = QuietHours(enabled: quiet, start: ClockTime(hour: 23, minute: 0), end: ClockTime(hour: 7, minute: 0))
            let when = at(hour)
            return ProactiveGate(quiet: hours, calendar: cal)
                .settle(LockVisit.item(at: when, text: "Good morning.", calendar: cal), ledger: ledger, now: at(1), careEpisode: care,
                        latest: LockVisit.latest(when, calendar: cal)).decision
        }
        #expect(decide() == .pass(at: at(8), interruption: .active, voice: true))
        #expect(decide(spent: ProactiveGate.dailyBudget) == .skip(.budget))
        #expect(decide(care: true) == .skip(.careEpisode))
        #expect(decide(5) == .pass(at: at(7), interruption: .active, voice: true))
        #expect(decide(5, quiet: false) == .pass(at: at(5), interruption: .active, voice: true))
        #expect(decide(snoozed: true) == .skip(.snoozed))
        var ledger = ProactiveLedger()
        ledger.record(LockVisit.item(at: at(8), text: "Good morning.", calendar: cal), now: at(1))
        #expect(ledger.spent(on: at(12), calendar: cal, now: at(1)) == 1)
    }

    @Test("A waiting one is scheduled anew when they change its time or their quiet hours cover it")
    func stands() {
        func hours(_ on: Bool = true, to hour: Int = 7) -> QuietHours {
            QuietHours(enabled: on, start: ClockTime(hour: 23, minute: 0), end: ClockTime(hour: hour, minute: 0))
        }
        #expect(LockVisit.stands(at(8), minutes: 480, quiet: hours(), calendar: cal))
        #expect(!LockVisit.stands(at(8), minutes: 510, quiet: hours(), calendar: cal))
        #expect(!LockVisit.stands(at(8), minutes: 480, quiet: hours(to: 9), calendar: cal))
        #expect(LockVisit.stands(at(7), minutes: 300, quiet: hours(), calendar: cal))
        #expect(!LockVisit.stands(at(9), minutes: 480, quiet: hours(), calendar: cal))
        #expect(!LockVisit.stands(at(7), minutes: 300, quiet: hours(false), calendar: cal))
    }

    @Test("Her words: the day, or only that it is ready when their words stay off the Lock Screen")
    func words() {
        let facts = MorningDayFacts(events: [CalendarEvent(title: "Dentist", start: at(15))])
        func say(_ hour: Int, hide: Bool = false) -> String { LockVisit.words(facts, at: at(hour), calendar: cal, hide: hide, fahrenheit: false) }
        #expect(say(8) == "Good morning. Today: \"Dentist\" at 3.")
        #expect(say(13) == "Hi. Today: \"Dentist\" at 3.")
        #expect(say(8, hide: true) == "Your day is ready." && !say(8, hide: true).contains("Dentist"))
    }

    @Test("Tonight's Focus holds a visit due soon, not tomorrow morning's")
    func focus() {
        for focus in [FocusVoice.nothing, .remindersOnly] {
            #expect(LockVisit.held(by: focus, start: at(8), now: at(7)))
            #expect(!LockVisit.held(by: focus, start: at(8, day: 6), now: at(23)))
        }
        #expect(!LockVisit.held(by: .all, start: at(8), now: at(7)))
    }

    @Test("A Focus takes back only the visit it holds, and its end plans the next")
    func focusInTheApp() throws {
        func read(_ path: String) throws -> String { try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8) }
        let gate = try read("AmikaPhone/Services/PhoneProactive.swift")
        #expect(gate.contains("PhoneLockVisit.dropHeld(by: newValue)") && !gate.contains("PhoneLockVisit.drop()"))
        #expect(gate.contains("await PhoneLockVisit.plan(settings: settings)"))
        let visit = try read("AmikaPhone/Services/PhoneLockVisit.swift")
        #expect(!visit.contains("focus.allows(.visit)"))
        #expect(visit.components(separatedBy: "LockVisit.held(by: PhoneProactive.focus, start: at").count == 3)
        // one greeting a morning: the pending morning line goes, in her book and in the gate's
        #expect(visit.contains("PhoneProactive.forget(lines)") && visit.contains("SpeaksFirstPhone.book.cancel(lines, now: now)"))
        // her words stay private on a locked screen, on the Dynamic Island too
        let widget = try read("AmikaWidgets/LockVisitLiveActivity.swift")
        #expect(widget.components(separatedBy: "Text(context.state.text)").count == widget.components(separatedBy: ".privacySensitive()").count)
    }
}
