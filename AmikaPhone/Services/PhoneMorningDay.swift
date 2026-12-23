// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/remind-me.md item 2: the facts her morning line may add (AmikaCore MorningDay builds the words). Read
// only from what is on, and never asking iOS for anything (AGENT.md: a tool that is off contributes nothing):
//   - the calendar: Settings' Calendar switch on, AGENT.md lets her read it without asking (calendar.read: run), and
//     iOS already allows it. No prompt here.
//   - reminders: what she booked herself (the hands' ledger).
//   - the weather: Settings' Weather switch on and location already allowed; one Open-Meteo ask in °C (the location
//     rounded to about 1 km, HandsWeather.url), given up after PhoneWeather.timeout.
// List items they asked to be reminded of: no list keeps that mark yet, so none are read (not built).
import CoreLocation
import Foundation
import AmikaCore

@MainActor
enum PhoneMorningDay {
    private static let calendar = EventKitCalendarSource()
    private static var locator: LocationOnce?
    private static let session = URLSession(configuration: .ephemeral)

    /// Whether she may read the calendar now: their switch, AGENT.md and iOS all allow it (never a prompt).
    static func calendarOn(_ settings: AmikaSettings) -> Bool {
        settings.calendarContext && AgentHands.readsCalendar(.calendar, policy: PhoneSoul.policy()) && calendar.access == .granted
    }

    /// The facts for the morning that rings at `ring`, read now (PhoneTomorrow keeps them). `weather` false: no network.
    static func facts(ring: Date, settings: AmikaSettings, weather asksWeather: Bool = true) async -> MorningDayFacts {
        var facts = MorningDayFacts()
        var cal = Calendar.current
        cal.timeZone = .current
        let start = cal.startOfDay(for: ring)
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        if calendarOn(settings) {
            facts.events = await calendar.read(from: start, to: end)  // no answer in time: not read, never "nothing on"
        }
        let policy = PhoneSoul.policy()
        if policy.gate("reminders") == .run { facts.reminders = PhoneHands.shared.ledger.items }
        if asksWeather, settings.weatherContext, policy.gate("weather") == .run { facts.weather = await weather(on: ring) }
        return facts
    }

    /// research idea #7: the recap's calendar section, read the same way (never a prompt): off when it may not read.
    static func events(from start: Date, to end: Date) async -> RecapRead<[CalendarEvent]> {
        guard AgentHands.readsCalendar(.calendar, policy: PhoneSoul.policy()), calendar.access == .granted else { return .off }
        return await calendar.read(from: start, to: end).map { .read($0) } ?? .failed
    }

    /// The day's weather in °C, or nil: location not already allowed, no fix, no answer in time.
    static func weather(on day: Date) async -> MorningWeather? {
        switch CLLocationManager().authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: break
        default: return nil  // never a prompt from her morning line
        }
        let finder = locator ?? LocationOnce()
        locator = finder
        guard let fix = await finder.fix(),
              let url = HandsWeather.url(latitude: fix.0, longitude: fix.1, fahrenheit: false) else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: PhoneWeather.timeout)
        request.httpShouldHandleCookies = false
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return MorningDay.weather(forecast: data, day: f.string(from: day))
    }
}
