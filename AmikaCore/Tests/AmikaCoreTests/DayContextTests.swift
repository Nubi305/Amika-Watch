import Foundation
import Testing
@testable import AmikaCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Her knowledge of your day (docs/CONTEXT.md): calendar rules with an injected EventKit store, the next-event line and
// complication timeline, weather rounding, Home status, the settings switches and the Bridge contract fixtures.

private let dayZone = TimeZone(identifier: "America/New_York")!
private var dayCalendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = dayZone
    return c
}

/// 2026-12-01 at hh:mm in New York.
private func at(_ hour: Int, _ minute: Int = 0, day: Int = 1) -> Date {
    dayCalendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

/// An injected EventKit store.
struct FakeCalendarStore: CalendarEventSource {
    var access: CalendarAccess
    var all: [CalendarEvent]

    func events(from start: Date, to end: Date) -> [CalendarEvent] {
        all.filter { $0.ends > start && $0.start < end }
    }
}

private let lunch = CalendarEvent(title: "Lunch with Sarah", start: at(16), end: at(17), location: "Cafe Luna")
private let dentist = CalendarEvent(title: "Dentist", start: at(9, 30, day: 2), end: at(10, day: 2))
private let birthday = CalendarEvent(title: "Mom's birthday", start: at(0, day: 2), isAllDay: true)
private let past = CalendarEvent(title: "Standup", start: at(9), end: at(9, 15))
private let nextWeek = CalendarEvent(title: "Trip", start: at(9, day: 8))

@Suite("Calendar context (D-36)")
struct CalendarContextTests {
    @Test func offByDefaultAndAsksPermissionOnlyOnceTurnedOn() {
        var settings = AmikaSettings()
        #expect(!settings.calendarContext && !settings.weatherContext && !settings.homeContext)
        let undecided = FakeCalendarStore(access: .notDetermined, all: [lunch])
        #expect(CalendarContext.plan(settings: settings, source: undecided, now: at(15)) == .off)
        settings.calendarContext = true
        #expect(CalendarContext.plan(settings: settings, source: undecided, now: at(15)) == .askPermission)
        #expect(CalendarContext.plan(settings: settings, source: FakeCalendarStore(access: .denied, all: [lunch]),
                                     now: at(15)) == .denied)
    }

    @Test func sendsTheNextThreeWithinADay() {
        var settings = AmikaSettings()
        settings.calendarContext = true
        let extra = CalendarEvent(title: "Gym", start: at(18))
        let store = FakeCalendarStore(access: .granted, all: [nextWeek, dentist, past, birthday, lunch, extra])
        #expect(CalendarContext.plan(settings: settings, source: store, now: at(15)) == .send([lunch, extra, dentist]))  // timed first
        // An event on now stays until it ends.
        #expect(CalendarContext.next([lunch], now: at(16, 30)) == [lunch])
        #expect(CalendarContext.next([lunch], now: at(17)) == [])
        // A timed event sorts before an all-day one starting at the same moment.
        let midnight = CalendarEvent(title: "Flight", start: at(0, day: 2), end: at(1, day: 2))
        #expect(CalendarContext.next([birthday, midnight], now: at(15)) == [midnight, birthday])
    }

    /// Review B3: an all-day event (birthday, holiday, vacation) starts at midnight and must not hide the 3pm meeting.
    @Test func allDayEventsComeAfterTimedOnes() {
        let today = CalendarEvent(title: "Sam's birthday", start: at(0), isAllDay: true)
        let holiday = CalendarEvent(title: "Holiday", start: at(0), isAllDay: true)
        let vacation = CalendarEvent(title: "Vacation", start: at(0), end: at(0, day: 5), isAllDay: true)
        let meeting = CalendarEvent(title: "Lunch", start: at(15), end: at(16))
        #expect(CalendarContext.next([vacation, today, holiday, meeting], now: at(10)) == [meeting, vacation, today])
        // The complication: the meeting while it is ahead or on, the all-day event once it is over.
        let cal = dayCalendar
        #expect(ComplicationTimeline.nextEventEntry(at: at(10), events: [today, meeting], calendar: cal, clock: .twelve).line
                == "Next: 3pm Lunch")
        #expect(ComplicationTimeline.nextEventEntry(at: at(15, 30), events: [today, meeting], calendar: cal, clock: .twelve).line
                == "Now: Lunch")
        #expect(ComplicationTimeline.nextEventEntry(at: at(17), events: [today, meeting], calendar: cal, clock: .twelve).line
                == "Today: Sam's birthday")
        // Only all-day events: they still show.
        #expect(CalendarContext.next([today], now: at(10)) == [today])
    }

    @Test func requestCarriesTheOffsetAndOmitsNothing() throws {
        let request = CalendarContext.request([lunch, birthday], timeZone: dayZone)
        #expect(request.events[0] == CalendarContextEvent(title: "Lunch with Sarah", start: "2026-12-01T16:00:00-05:00",
                                                          end: "2026-12-01T17:00:00-05:00", location: "Cafe Luna", allDay: false))
        #expect(request.events[1].end == nil && request.events[1].location == nil && request.events[1].allDay)
        let blank = CalendarContext.request([CalendarEvent(title: "x", start: at(16), location: "   ")], timeZone: dayZone)
        #expect(blank.events[0].location == nil)
        let long = CalendarContext.request([CalendarEvent(title: String(repeating: "a", count: 500), start: at(16))], timeZone: dayZone)
        #expect(long.events[0].title.count == CalendarContextEvent.maxTitle)
        // The same JSON the Bridge's contract test sends and accepts.
        let fixtureData = try fixture("calendar_context_request.json")
        let decoded = try JSONDecoder().decode(CalendarContextRequest.self, from: fixtureData)
        #expect(decoded == CalendarContext.request([lunch, CalendarEvent(title: "Mom's birthday", start: at(0, day: 2),
                                                                         isAllDay: true)], timeZone: dayZone))
        #expect(try jsonObject(try JSONEncoder().encode(decoded)) == jsonObject(fixtureData))
    }

    @Test func decodesTheBridgesAnswers() throws {
        let ok = try JSONDecoder().decode(CalendarContextResponse.self, from: try fixture("calendar_context_response.json"))
        #expect(ok.ok && ok.stored == 2 && !ok.bridgeHasCalendarOff)
        let off = try JSONDecoder().decode(CalendarContextResponse.self, from: try fixture("calendar_context_off.json"))
        #expect(!off.ok && off.bridgeHasCalendarOff)
    }
}

@Suite("Next-event line and complication")
struct NextEventTests {
    let cal = dayCalendar

    @Test func lines() {
        #expect(NextEventText.line(lunch, now: at(15), calendar: cal, clock: .twelve) == "Next: 4pm Lunch with Sarah")
        #expect(NextEventText.line(lunch, now: at(15), calendar: cal, clock: .twentyFour) == "Next: 16:00 Lunch with Sarah")
        #expect(NextEventText.line(lunch, now: at(16, 10), calendar: cal, clock: .twelve) == "Now: Lunch with Sarah")
        #expect(NextEventText.line(dentist, now: at(15), calendar: cal, clock: .twelve) == "Tomorrow 9:30am Dentist")
        #expect(NextEventText.line(birthday, now: at(15), calendar: cal, clock: .twelve) == "Tomorrow: Mom's birthday")
        #expect(NextEventText.line(birthday, now: at(8, day: 2), calendar: cal, clock: .twelve) == "Today: Mom's birthday")
        let long = CalendarEvent(title: "Quarterly planning with the whole team", start: at(16))
        #expect(NextEventText.line(long, now: at(15), calendar: cal, clock: .twelve) == "Next: 4pm Quarterly planning wi…")
        #expect(NextEventText.line(CalendarEvent(title: " ", start: at(16)), now: at(15), calendar: cal, clock: .twelve) == "Next: 4pm Busy")
        #expect(NextEventText.spoken(lunch, now: at(15), calendar: cal, clock: .twelve) == "Next event at 4pm: Lunch with Sarah")
        #expect(NextEventText.spoken(lunch, now: at(16, 5), calendar: cal, clock: .twelve) == "Now: Lunch with Sarah, until 5pm")
    }

    @Test func timelineChangesAtEventsAndHours() {
        let built = ComplicationTimeline.nextEvent(now: at(15, 20), events: [lunch, dentist], calendar: cal, clock: .twelve)
        #expect(built.reloadAfter == at(16))
        let byDate = Dictionary(uniqueKeysWithValues: built.entries.map { ($0.date, $0.line) })
        #expect(byDate[at(15, 20)] == "Next: 4pm Lunch with Sarah")
        #expect(byDate[at(16)] == "Now: Lunch with Sarah")
        #expect(byDate[at(17)] == "Tomorrow 9:30am Dentist")
        #expect(byDate[at(0, day: 2)] == "Next: 9:30am Dentist")  // midnight: "Tomorrow" becomes "Next"
        #expect(byDate[at(9, 30, day: 2)] == "Now: Dentist")
        #expect(byDate[at(10, day: 2)] == .some(nil))  // nothing left: "No more events"
        #expect(built.entries.map(\.date) == built.entries.map(\.date).sorted())
        #expect(Set(built.entries.map(\.date)).count == built.entries.count)
        let empty = ComplicationTimeline.nextEventEntry(at: at(15), events: [], calendar: cal, clock: .twelve)
        #expect(empty.line == nil && empty.spoken == ComplicationTimeline.noEvents)
        #expect(ComplicationTimeline.nextEventPlaceholder(now: at(15)).isSample)
    }

    @Test func calendarPushRoundTripsWithoutLocations() throws {
        let push = CalendarPush(id: "c1", timestamp: 1000, events: [lunch, birthday, dentist, past])
        #expect(push.events.count == CalendarContext.limit && push.events.allSatisfy { $0.location == nil })
        let d = push.dictionary
        #expect(d["type"] as? String == "calendar_push" && d["protocol_version"] as? Int == wcProtocolVersion)
        let plist = try PropertyListSerialization.data(fromPropertyList: d, format: .binary, options: 0)
        let back = try #require(try PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any])
        guard case .calendarPush(let decoded)? = WCMessage(dictionary: back) else {
            Issue.record("not a calendar_push")
            return
        }
        #expect(decoded == push && decoded.events[0].title == "Lunch with Sarah" && decoded.events[1].isAllDay)
        #expect(WCMessage.calendarPush(push).fitsInSendMessage())
        let cleared = CalendarPush(id: "c2", timestamp: 1, events: [])
        guard case .calendarPush(let none)? = WCMessage(dictionary: cleared.dictionary) else {
            Issue.record("an empty list must still decode: it clears the Watch")
            return
        }
        #expect(none.events.isEmpty)
        #expect(WCMessage(dictionary: ["type": "calendar_push", "id": "x"]) == nil)
    }
}

@Suite("Weather (D-37) and home (D-38)")
struct WeatherAndHomeTests {
    @Test func locationIsRoundedToAboutAKilometre() throws {
        let request = WeatherLocationRequest(latitude: 40.712776, longitude: -74.005974)
        #expect(request.latitude == 40.71 && request.longitude == -74.01)
        let encoded = String(decoding: try JSONEncoder().encode(request), as: UTF8.self)
        #expect(!encoded.contains("712776") && !encoded.contains("005974"))
        #expect(WeatherLocationRequest(latitude: 95, longitude: -200) == WeatherLocationRequest(latitude: 90, longitude: -180))
        let fixtureRequest = try JSONDecoder().decode(WeatherLocationRequest.self, from: try fixture("weather_location_request.json"))
        #expect(fixtureRequest == request)
    }

    @Test func decodesWeather() throws {
        let posted = try JSONDecoder().decode(WeatherLocationResponse.self, from: try fixture("weather_location_response.json"))
        #expect(posted.ok && posted.stored && !posted.bridgeHasWeatherOff)
        let weather = try JSONDecoder().decode(WeatherResponse.self, from: try fixture("weather_response.json"))
        #expect(weather.enabled && weather.summary.contains("14C") && weather.temperature == 14.2 && weather.unit == "C")
        #expect(weather.attribution.contains("Open-Meteo") && weather.updatedAt != nil && weather.error.isEmpty)
        #expect(posted.weather == weather)
    }

    @Test func homeStatusLines() throws {
        let status = try JSONDecoder().decode(HomeStatus.self, from: try fixture("home_status.json"))
        #expect(status.server == "home_assistant" && status.connected && status.pendingApprovals == 1)
        #expect(status.line == "Connected · 1 waiting for your Yes")
        var s = status
        s.pendingApprovals = 0
        #expect(s.line == "Connected")
        s.connected = false
        #expect(s.line == "OpenAmika can't reach Home Assistant.")
        s.serverEnabled = false
        #expect(s.line == "Home Assistant is turned off in OpenAmika's Tools.")
        s.server = nil
        #expect(s.line.hasPrefix("Not set up"))
        s.configured = true
        #expect(s.line.hasPrefix("Add Home Assistant"))
        s.openamika = "down"
        #expect(s.line == "Amika's Mac is not answering.")
    }

    @Test func everySwitchSaysWhatLeavesTheDevice() {
        for line in [DayContextCopy.calendar, DayContextCopy.weather, DayContextCopy.home] {
            #expect(!line.isEmpty && line.count <= 100 && !line.contains("\n"))
        }
        #expect(DayContextCopy.weather.contains("1 km") && DayContextCopy.home.contains("Yes"))
    }
}

@Suite("Day context settings sync")
struct DayContextSettingsTests {
    @Test func switchesTravelToTheWatchAndTheBridge() throws {
        var settings = AmikaSettings()
        settings.calendarContext = true
        settings.homeContext = true
        let wc = settings.wcDictionary()
        #expect(wc["calendar_context_enabled"] as? Bool == true && wc["weather_enabled"] as? Bool == false)
        #expect(wc["home_context_enabled"] as? Bool == true)
        let back = AmikaSettings(wc: wc)
        #expect(back.calendarContext && !back.weatherContext && back.homeContext)
        #expect(AmikaSettings(bridge: settings.bridgeSettings) == settings)
        let stored = try JSONDecoder().decode(SettingsResponse.self, from: try fixture("settings_response.json"))
        #expect(stored.settings.calendarContextEnabled && !stored.settings.weatherEnabled)
    }

    @Test func oldSavedSettingsDecodeWithEverythingOff() throws {
        var old = try jsonObject(try JSONEncoder().encode(AmikaSettings())) as! [String: Any]
        for key in ["calendarContext", "weatherContext", "homeContext"] { old.removeValue(forKey: key) }
        let decoded = try JSONDecoder().decode(AmikaSettings.self, from: try JSONSerialization.data(withJSONObject: old))
        #expect(!decoded.calendarContext && !decoded.weatherContext && !decoded.homeContext)
        let olderBridge = Data(#"{"quiet_hours_enabled": true}"#.utf8)
        let b = try JSONDecoder().decode(BridgeSettings.self, from: olderBridge)
        #expect(!b.calendarContextEnabled && !b.weatherEnabled && !b.homeContextEnabled)
    }
}

@Suite("BridgeClient: day context")
struct DayContextClientTests {
    let base = URL(string: "http://192.168.1.10:8000")!

    @Test func postsAndReads() async throws {
        let transport = FakeTransport([
            HTTPResponse(status: 200, body: try fixture("calendar_context_response.json")),
            HTTPResponse(status: 409, body: try fixture("calendar_context_off.json")),
            HTTPResponse(status: 200, body: try fixture("weather_location_response.json")),
            HTTPResponse(status: 200, body: try fixture("weather_response.json")),
            HTTPResponse(status: 200, body: try fixture("home_status.json")),
        ])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let request = CalendarContext.request([lunch], timeZone: dayZone)
        #expect(try await client.sendCalendarContext(request).stored == 2)
        #expect(try await client.sendCalendarContext(request).bridgeHasCalendarOff)
        #expect(try await client.sendWeatherLocation(WeatherLocationRequest(latitude: 40.7128, longitude: -74.006)).ok)
        #expect(try await client.weather().unit == "C")
        #expect(try await client.homeStatus().server == "home_assistant")
        let paths = transport.sent.map { "\($0.method) \($0.url.path)" }
        #expect(paths == ["POST /calendar-context", "POST /calendar-context", "POST /weather-location", "GET /weather", "GET /home"])
        let body = try #require(transport.sent[2].body)
        #expect(try jsonObject(body) == ["latitude": 40.71, "longitude": -74.01] as NSDictionary)
    }
}
