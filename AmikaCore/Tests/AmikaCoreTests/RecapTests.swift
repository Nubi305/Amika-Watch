import Foundation
import Testing
@testable import AmikaCore

// Fixed clocks only (R-024); every name and number is made up (D-009).
@Suite("her evening and weekly recap")
struct RecapTests {
    let ny = TimeZone(identifier: "America/New_York")!
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = ny; return c }

    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    var everything: RecapInputs {
        RecapInputs(
            calendar: .read([CalendarEvent(title: "the dentist", start: at(2027, 4, 2, 9, 0)),
                             CalendarEvent(title: "book club", start: at(2027, 4, 2, 19, 0))]),
            reminders: .read([RecapReminder(text: "water the made-up fern", done: true),
                              RecapReminder(text: "call Sam", done: false)]),
            health: .read([RecapHealthNumber(.steps, 8214, source: "iPhone"),
                           RecapHealthNumber(.sleepMinutes, 430, source: "Apple Watch")]),
            weather: .read(MorningWeather(code: 3, minC: 4, maxC: 12)))
    }

    @Test func theEveningRecapSaysEachSectionThatIsOn() throws {
        let r = try #require(Recap.build(.evening, at: at(2027, 4, 1, 20, 30), on: { _ in true }, inputs: everything, calendar: cal))
        #expect(r.text.hasPrefix("Your day, wrapped up."))
        #expect(r.text.contains("Tomorrow: \"the dentist\" at 9 and \"book club\" at 7."))
        #expect(r.text.contains("You got 1 done today; 1 still waits: \"call Sam\"."))
        #expect(r.text.contains("8,214 steps today (iPhone) and 7 h 10 min asleep last night (Apple Watch)."))
        #expect(r.text.contains("Tomorrow: 4 to 12 degrees."))
        #expect(r.said == [.calendar, .reminders, .health, .weather])
        #expect(r.text.count <= Recap.maxChars)
    }

    @Test func aSectionSwitchedOffSaysNothing() throws {
        let r = try #require(Recap.build(.evening, at: at(2027, 4, 1, 20, 30), on: { $0 != .health }, inputs: everything, calendar: cal))
        #expect(!r.text.contains("steps"))
        #expect(!r.said.contains(.health))
    }

    @Test func theHealthSummaryIsOffUntilTurnedOn() {
        #expect(!RecapSection.health.enabled(nil))
        #expect(RecapSection.health.enabled(true))
        #expect(RecapSection.calendar.enabled(nil) && RecapSection.reminders.enabled(nil) && RecapSection.weather.enabled(nil))
    }

    @Test func oneFailedSourceNeverBlocksTheRest() throws {
        var inputs = everything
        inputs.calendar = .failed
        inputs.weather = .failed
        let r = try #require(Recap.build(.evening, at: at(2027, 4, 1, 20, 30), on: { _ in true }, inputs: inputs, calendar: cal))
        #expect(r.failed == [.calendar, .weather])
        #expect(r.said == [.reminders, .health])
        #expect(!r.text.contains("dentist"))
    }

    @Test func nothingToSayIsNoRecap() {
        let empty = RecapInputs(calendar: .read([]), reminders: .read([]), health: .failed, weather: .off)
        #expect(Recap.build(.evening, at: at(2027, 4, 1, 20, 30), on: { _ in true }, inputs: empty, calendar: cal) == nil)
    }

    @Test func everyHealthNumberCarriesItsSource() {
        #expect(Recap.health([RecapHealthNumber(.steps, 900, source: "")], kind: .evening) == nil)  // no source: not said
        #expect(Recap.health([RecapHealthNumber(.steps, 61000, source: "iPhone")], kind: .weekly)
                == "61,000 steps a day on average (iPhone).")
    }

    @Test func theWeeklyRecapLooksAheadAWeek() throws {
        let sunday = at(2027, 4, 4, 18, 0)
        let inputs = RecapInputs(calendar: .read([CalendarEvent(title: "the dentist", start: at(2027, 4, 6, 9, 30)),
                                                  CalendarEvent(title: "book club", start: at(2027, 4, 8, 19, 0))]),
                                 reminders: .read([RecapReminder(text: "a", done: true), RecapReminder(text: "b", done: true)]),
                                 weather: .read(MorningWeather(code: 61, minC: 4, maxC: 12)))
        let r = try #require(Recap.build(.weekly, at: sunday, on: { _ in true }, inputs: inputs, calendar: cal))
        #expect(r.text.hasPrefix("Your week, wrapped up."))
        #expect(r.text.contains("You got 2 reminders done this week."))
        #expect(r.text.contains("Next week: 2 events, the first \"the dentist\" on Tuesday at 9:30."))
        #expect(!r.said.contains(.weather))  // the weekly recap has no weather
    }

    @Test func theRingsAreOnTheLocalWallClock() throws {
        let thursday = at(2027, 4, 1, 21, 0)
        #expect(try #require(Recap.next(.evening, after: thursday, calendar: cal)) == at(2027, 4, 2, 20, 30))
        #expect(try #require(Recap.next(.weekly, after: thursday, calendar: cal)) == at(2027, 4, 4, 18, 0))
        // across the spring clock change, still 20:30 on the wall clock
        #expect(try #require(Recap.next(.evening, after: at(2027, 3, 14, 1, 0), calendar: cal)) == at(2027, 3, 14, 20, 30))
    }

    @Test func aRecapGoesThroughTheGateAsPassive() {
        let ring = at(2027, 4, 1, 20, 30)
        let item = ProactiveItem.recap(.evening, text: "Your day, wrapped up.", at: ring)
        #expect(item.kind == .recap)
        #expect(item.need == .low)
        #expect(item.recurring)
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal)
        let verdict = gate.check(item, ledger: ProactiveLedger(), now: ring.addingTimeInterval(-3600), careEpisode: false)
        #expect(verdict.passes)
        guard case .pass(_, let level, _) = verdict.decision else { return }
        #expect(level == .passive)
        // in a care episode it is held, with its reason
        let held = gate.check(item, ledger: ProactiveLedger(), now: ring.addingTimeInterval(-3600), careEpisode: true)
        #expect(held.reason == .careEpisode)
    }
}

@Suite("her morning line, on their waking")
struct MorningTriggerTests {
    let ny = TimeZone(identifier: "America/New_York")!
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = ny; return c }
    func at(_ h: Int, _ m: Int, day: Int = 1) -> Date { cal.date(from: DateComponents(year: 2027, month: 4, day: day, hour: h, minute: m))! }

    @Test func theSleepDataArrivingMovesItEarlier() {
        let fixed = at(8, 0)
        let moved = MorningTrigger.moved(fixed: fixed, by: .sleepEnded(at(6, 40)), now: at(6, 45), calendar: cal)
        #expect(moved == at(6, 51))  // 10 min after the sleep ended, a minute to book
    }

    @Test func aWakeOrFocusTriggerMovesItToNow() {
        #expect(MorningTrigger.moved(fixed: at(8, 0), by: .woke(at(7, 0)), now: at(7, 0), calendar: cal) == at(7, 1))
    }

    @Test func aWakeInTheNightOrAfterTheFixedTimeLeavesIt() {
        #expect(MorningTrigger.moved(fixed: at(8, 0), by: .sleepEnded(at(2, 30)), now: at(2, 35), calendar: cal) == nil)
        #expect(MorningTrigger.moved(fixed: at(8, 0), by: .woke(at(8, 30)), now: at(8, 30), calendar: cal) == nil)
        #expect(MorningTrigger.moved(fixed: at(8, 0), by: .woke(at(7, 59, day: 1)), now: at(7, 59, day: 1), calendar: cal) == nil)
        // yesterday's sleep data does not move today's morning
        #expect(MorningTrigger.moved(fixed: at(8, 0, day: 2), by: .sleepEnded(at(6, 0)), now: at(6, 15), calendar: cal) == nil)
    }

    @Test("Up with no morning booked: one is made, and not twice, off, in care, after an ask for space, or past noon")
    func upUnbooked() {
        func slot(_ now: Date, _ ledger: SpeaksFirstLedger = SpeaksFirstLedger(), on: Bool = true, mac: Bool = false,
                  space: Bool = false) -> SpeaksFirstSlot? {
            var settings = AmikaSettings()
            settings.momentMorning = on
            return MorningTrigger.unbooked(now: now, calendar: cal, settings: settings, ledger: ledger, macCounts: mac, spaceAsked: space)
        }
        let made = slot(at(7, 0))
        #expect(made?.fireDate == at(7, 1) && made?.kind == .morning)
        #expect(made?.identifier == SpeaksFirstPlan.identifier(.morning, on: at(7, 0), calendar: cal))
        #expect(slot(at(3, 0)) == nil && slot(at(12, 0)) == nil && slot(at(11, 59)) != nil)
        #expect(slot(at(7, 0), on: false) == nil)
        #expect(slot(at(7, 0), mac: true) == nil)
        #expect(slot(at(7, 0), space: true) == nil)
        var had = SpeaksFirstLedger()
        had.book(SpeaksFirstBooking(identifier: made?.identifier ?? "", kind: .morning, fireDate: at(6, 0), hers: true), now: at(5, 0))
        #expect(slot(at(7, 0), had) == nil)
        var quieted = SpeaksFirstLedger()
        quieted.spaceAskedAt = at(6, 0)
        #expect(slot(at(7, 0), quieted) == nil)
        var care = SpeaksFirstLedger()
        care.turnEnded(.flagged, at: at(6, 0))
        #expect(slot(at(7, 0), care) == nil)
        // the episode, not only the hold: a clear turn after the flag changes nothing
        care.turnEnded(.clear, at: at(6, 10))
        #expect(!care.careHold && slot(at(7, 0), care) == nil)
        // a hard moment's check-in is that morning's word (R-27805)
        var checked = SpeaksFirstLedger()
        checked.book(SpeaksFirstBooking(identifier: "c", kind: .checkIn, fireDate: at(6, 30), hers: false), now: at(5, 0))
        #expect(slot(at(7, 0), checked) == nil)
    }

    @Test("What it makes still passes the gate: held by the day's budget, a care episode and quiet hours")
    func upThroughTheGate() throws {
        let slot = try #require(MorningTrigger.unbooked(now: at(7, 0), calendar: cal, settings: AmikaSettings(), ledger: SpeaksFirstLedger(),
                                                        macCounts: false, spaceAsked: false))
        let item = ProactiveItem.speaksFirst(slot, text: "Good morning. Today: Dentist at 3.")
        func verdict(quietTo hour: Int, spent: Int = 0, care: Bool = false) -> ProactiveVerdict.Decision {
            var ledger = ProactiveLedger()
            for i in 0..<spent {
                ledger.record(ProactiveItem(id: "x\(i)", kind: .followUp, topic: "t\(i)", text: "made up \(i)", at: at(1, i)), now: at(1, 0))
            }
            let gate = ProactiveGate(quiet: QuietHours(enabled: true, start: ClockTime(hour: 23, minute: 0), end: ClockTime(hour: hour, minute: 0)), calendar: cal)
            return gate.settle(item, ledger: ledger, now: at(7, 0), careEpisode: care, latest: at(12, 0)).decision
        }
        #expect(verdict(quietTo: 6) == .pass(at: at(7, 1), interruption: .active, voice: true))
        #expect(verdict(quietTo: 8) == .pass(at: at(8, 0), interruption: .active, voice: true))
        #expect(verdict(quietTo: 6, spent: ProactiveGate.dailyBudget) == .skip(.budget))
        #expect(verdict(quietTo: 6, care: true) == .skip(.careEpisode))
    }

    @Test("A moved line rings at its new time for Chat; one filed stays")
    func movedInTheLedger() {
        var ledger = SpeaksFirstLedger()
        ledger.book(SpeaksFirstBooking(identifier: "m", kind: .morning, fireDate: at(8, 0), hers: true), now: at(5, 0))
        #expect(ledger.rung(at: at(7, 5)).isEmpty)
        let did = ledger.moved("m", to: at(7, 1))
        #expect(did && ledger.rung(at: at(7, 5)).map(\.identifier) == ["m"])
        ledger.filed("m")
        let again = ledger.moved("m", to: at(9, 0)), unknown = ledger.moved("none", to: at(9, 0))
        #expect(!again && !unknown)
    }

    @Test("Only a morning alarm gets I'm up")
    func wakes() {
        #expect(MorningTrigger.wakes(at: at(6, 30), calendar: cal) && !MorningTrigger.wakes(at: at(14, 0), calendar: cal) && !MorningTrigger.wakes(at: at(2, 0), calendar: cal))
    }
}
