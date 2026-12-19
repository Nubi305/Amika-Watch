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
            calendar: .read([CalendarEvent(title: "the made-up dentist", start: at(2027, 4, 2, 9, 0)),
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
        #expect(r.text.contains("Tomorrow: the made-up dentist at 9 and book club at 7."))
        #expect(r.text.contains("You got 1 done today; 1 still waits: call Sam."))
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
        let inputs = RecapInputs(calendar: .read([CalendarEvent(title: "the made-up dentist", start: at(2027, 4, 6, 9, 30)),
                                                  CalendarEvent(title: "book club", start: at(2027, 4, 8, 19, 0))]),
                                 reminders: .read([RecapReminder(text: "a", done: true), RecapReminder(text: "b", done: true)]),
                                 weather: .read(MorningWeather(code: 61, minC: 4, maxC: 12)))
        let r = try #require(Recap.build(.weekly, at: sunday, on: { _ in true }, inputs: inputs, calendar: cal))
        #expect(r.text.hasPrefix("Your week, wrapped up."))
        #expect(r.text.contains("You got 2 reminders done this week."))
        #expect(r.text.contains("Next week: 2 events, the first the made-up dentist on Tuesday at 9:30."))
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
}
