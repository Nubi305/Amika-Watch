import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/remind-me.md item 2: their morning, in one line. Made-up days on a fixed clock (R-024, D-009).

private let ny = TimeZone(identifier: "America/New_York")!
private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
private let ring = at("2026-12-03T08:10:00-05:00")
private let morning = "Good morning. It's 8:10."

private func event(_ title: String, _ iso: String, allDay: Bool = false) -> CalendarEvent {
    CalendarEvent(title: title, start: at(iso), isAllDay: allDay)
}

private func reminder(_ id: String, _ iso: String) -> HandsBooking {
    HandsBooking(id: id, kind: .reminder, fireAt: at(iso).timeIntervalSince1970, text: "made-up \(id)")
}

private func words(_ s: String) -> Int { s.split(whereSeparator: { $0.isWhitespace }).count }

struct MorningDayTests {
    @Test func anEmptyDayAddsNothing() {
        #expect(MorningDay.line(morning, facts: MorningDayFacts(), ring: ring, timeZone: ny, careEpisode: false) == morning)
        let quiet = MorningDayFacts(events: [], reminders: [], weather: MorningWeather(code: 1, minC: 4, maxC: 12, rainChance: 10), remember: [])
        #expect(MorningDay.line(morning, facts: quiet, ring: ring, timeZone: ny, careEpisode: false) == morning)
    }

    @Test func aBusyDayNamesTheFirstTwoAndCountsTheRest() {
        let facts = MorningDayFacts(events: [
            event("Made-up book club", "2026-12-03T19:00:00-05:00"),
            event("Dentist", "2026-12-03T15:00:00-05:00"),
            event("Standup", "2026-12-03T09:30:00-05:00"),
            event("Gym", "2026-12-03T18:00:00-05:00"),
            event("Tomorrow's thing", "2026-12-04T09:00:00-05:00"),  // not today
        ], reminders: [reminder("r1", "2026-12-03T12:00:00-05:00"), reminder("r2", "2026-12-03T17:00:00-05:00"),
                       reminder("r3", "2026-12-04T09:00:00-05:00"), reminder("r0", "2026-12-03T07:00:00-05:00")])
        let line = MorningDay.line(morning, facts: facts, ring: ring, timeZone: ny, careEpisode: false)
        #expect(line == "Good morning. It's 8:10. Today: \"Standup\" at 9:30 and \"Dentist\" at 3, and 2 more. 2 reminders today.")
        #expect(words(line) < 30)
    }

    @Test func aRainyDaySaysSoAndANiceDayDoesNot() {
        let rain = MorningDayFacts(weather: MorningWeather(code: 63, minC: 6, maxC: 11))
        #expect(MorningDay.line(morning, facts: rain, ring: ring, timeZone: ny, careEpisode: false)
                == "Good morning. It's 8:10. Rain's likely, so take a coat.")
        let chance = MorningDayFacts(weather: MorningWeather(code: 3, minC: 6, maxC: 11, rainChance: 70))
        #expect(MorningDay.extras(after: morning, facts: chance, ring: ring, timeZone: ny, careEpisode: false) == "Rain's likely, so take a coat.")
        let fine = MorningDayFacts(weather: MorningWeather(code: 2, minC: 6, maxC: 31.9, rainChance: 40))
        #expect(MorningDay.extras(after: morning, facts: fine, ring: ring, timeZone: ny, careEpisode: false) == nil)
    }

    @Test func coldAndHotChangePlans() {
        #expect(MorningDay.weather(MorningWeather(code: 0, minC: -3, maxC: 2)) == "It drops below freezing.")
        #expect(MorningDay.weather(MorningWeather(code: 0, minC: 22, maxC: 34.4)) == "It gets hot, up to 34 degrees.")
        #expect(MorningDay.weather(MorningWeather(code: 73, minC: -5, maxC: -1)) == "Snow's likely, so wrap up.")
        #expect(MorningDay.weather(MorningWeather(code: 0, minC: 0, maxC: 32)) == nil)
    }

    @Test func aCareEpisodeAddsNothing() {
        let facts = MorningDayFacts(events: [event("Dentist", "2026-12-03T15:00:00-05:00")],
                                    weather: MorningWeather(code: 63, minC: 6, maxC: 11), remember: ["made-up milk"])
        #expect(MorningDay.line(morning, facts: facts, ring: ring, timeZone: ny, careEpisode: true) == morning)
    }

    @Test func listItemsAndAllDayEvents() {
        let facts = MorningDayFacts(events: [event("Made-up birthday", "2026-12-03T00:00:00-05:00", allDay: true)],
                                    remember: ["made-up milk", "bread", "eggs"])
        #expect(MorningDay.extras(after: morning, facts: facts, ring: ring, timeZone: ny, careEpisode: false)
                == "Today: \"Made-up birthday\". Don't forget \"made-up milk\" and \"bread\".")
    }

    @Test func itStaysUnderThirtyWordsWhateverTheDay() {
        let long = String(repeating: "word ", count: 20)
        let facts = MorningDayFacts(events: [event(long, "2026-12-03T09:00:00-05:00"), event(long, "2026-12-03T10:00:00-05:00"),
                                             event("x", "2026-12-03T11:00:00-05:00")],
                                    reminders: [reminder("r1", "2026-12-03T12:00:00-05:00")],
                                    weather: MorningWeather(code: 95, minC: -2, maxC: 35), remember: [long, long])
        let line = MorningDay.line(morning, facts: facts, ring: ring, timeZone: ny, careEpisode: false)
        #expect(words(line) < 30)
        #expect(line.hasPrefix(morning))
        // a morning line that already fills the budget gets nothing more
        let full = String(repeating: "w ", count: 29).trimmingCharacters(in: .whitespaces)
        #expect(MorningDay.line(full, facts: facts, ring: ring, timeZone: ny, careEpisode: false) == full)
    }
}

struct MorningDayForecastTests {
    /// A made-up Open-Meteo answer in °C: two days.
    static func forecast() -> Data {
        let hours = ["2026-12-03", "2026-12-04"].flatMap { d in (0..<24).map { "\(d)T\(String(format: "%02d", $0)):00" } }
        let doc: [String: Any] = [
            "current": ["time": "2026-12-03T07:00", "temperature_2m": 4.0, "weather_code": 3],
            "hourly": ["time": hours, "temperature_2m": hours.map { _ in 5.0 }, "weather_code": hours.map { _ in 3 },
                       "precipitation_probability": hours.map { _ in 20 }],
            "daily": ["time": ["2026-12-03", "2026-12-04"], "weather_code": [63, 1], "temperature_2m_max": [9.5, 33.2],
                      "temperature_2m_min": [3.1, 21], "precipitation_probability_max": [80, 0]],
        ]
        return try! JSONSerialization.data(withJSONObject: doc)
    }

    @Test func theDayIsReadFromTheForecast() throws {
        let rainy = try #require(MorningDay.weather(forecast: Self.forecast(), day: "2026-12-03"))
        #expect(rainy == MorningWeather(code: 63, minC: 3.1, maxC: 9.5, rainChance: 80))
        #expect(MorningDay.weather(rainy) == "Rain's likely, so take a coat.")
        let hot = try #require(MorningDay.weather(forecast: Self.forecast(), day: "2026-12-04"))
        #expect(MorningDay.weather(hot) == "It gets hot, up to 33 degrees.")
        #expect(MorningDay.weather(hot, fahrenheit: true) == "It gets hot, up to 92 degrees.")
        #expect(MorningDay.weather(forecast: Self.forecast(), day: "2026-12-09") == nil)
        #expect(MorningDay.weather(forecast: Data("{}".utf8), day: "2026-12-03") == nil)
    }
}
