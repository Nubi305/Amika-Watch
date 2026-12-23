import Foundation

// Her knowledge of your day (docs/CONTEXT.md; D-36 calendar, D-37 weather, D-38 home). Plain logic shared by the
// iPhone (EventKit, location, Settings rows), the Watch (the next-event complication) and the tests. EventKit itself is
// behind `CalendarEventSource`, so the rules run on Linux with an injected store.

// MARK: - calendar

/// One calendar event, as the iPhone reads it from EventKit (synced calendars, read-only).
public struct CalendarEvent: Sendable, Equatable, Codable {
    public var title: String
    public var start: Date
    public var end: Date?
    public var location: String?
    public var isAllDay: Bool

    public init(title: String, start: Date, end: Date? = nil, location: String? = nil, isAllDay: Bool = false) {
        // review-67: words written to hurt the reader never get past here (AimedWords)
        self.title = AimedWords.title(title)
        self.start = start
        self.end = end
        self.location = location.flatMap { AimedWords.found(in: $0) ? nil : $0 }
        self.isAllDay = isAllDay
    }

    /// When it is over. An event without an end lasts an hour (all day: a day), the Bridge's rule too.
    public var ends: Date { end ?? start.addingTimeInterval(isAllDay ? 86_400 : 3600) }
}

public enum CalendarAccess: String, Sendable, Equatable {
    case notDetermined, granted, denied
}

/// EventKit behind a protocol: the iPhone wraps EKEventStore, the tests inject events.
public protocol CalendarEventSource: Sendable {
    var access: CalendarAccess { get }
    /// Events overlapping [start, end), declined ones already left out.
    func events(from start: Date, to end: Date) -> [CalendarEvent]
}

public enum CalendarContext {
    /// At most this many events leave the iPhone (D-36: "the next 1-3 events").
    public static let limit = 3
    /// How far ahead "next" reaches (the Bridge uses the same).
    public static let horizon: TimeInterval = 24 * 3600

    /// The next events: not over yet, starting within the horizon, at most `limit`. Timed events first (earliest first),
    /// then all-day ones: a birthday or holiday starts at midnight and would otherwise hide the 3pm meeting all day
    /// (review B3). The Bridge ranks them the same way.
    public static func next(_ events: [CalendarEvent], now: Date, limit: Int = limit) -> [CalendarEvent] {
        events.filter { $0.ends > now && $0.start.timeIntervalSince(now) <= horizon }
            .sorted { $0.isAllDay == $1.isAllDay ? $0.start < $1.start : !$0.isAllDay }
            .prefix(max(0, limit)).map { $0 }
    }

    /// What to do on a refresh (app launch, return to the foreground, calendar changed, background refresh).
    public enum Plan: Sendable, Equatable {
        /// Calendar is off: send nothing, and clear the Watch's line.
        case off
        /// On, but the user has not answered the permission prompt yet: ask (only now, after they turned it on).
        case askPermission
        /// On, permission refused in iOS Settings: send nothing; the row says how to allow it.
        case denied
        /// Send these to the Bridge and the Watch.
        case send([CalendarEvent])
    }

    public static func plan(settings: AmikaSettings, source: CalendarEventSource, now: Date) -> Plan {
        guard settings.calendarContext else { return .off }
        switch source.access {
        case .notDetermined: return .askPermission
        case .denied: return .denied
        case .granted: return .send(next(source.events(from: now, to: now.addingTimeInterval(horizon)), now: now))
        }
    }

    /// The POST /calendar-context body: times in ISO 8601 with the iPhone's UTC offset, so the Bridge says "3pm".
    public static func request(_ events: [CalendarEvent], timeZone: TimeZone) -> CalendarContextRequest {
        CalendarContextRequest(events: events.prefix(limit).map { CalendarContextEvent($0, timeZone: timeZone) })
    }
}

public struct CalendarContextEvent: Codable, Sendable, Equatable {
    public static let maxTitle = 200
    public var title: String
    public var start: String
    public var end: String?
    public var location: String?
    public var allDay: Bool

    enum CodingKeys: String, CodingKey {
        case title, start, end, location, allDay = "all_day"
    }

    public init(title: String, start: String, end: String?, location: String?, allDay: Bool) {
        self.title = title
        self.start = start
        self.end = end
        self.location = location
        self.allDay = allDay
    }

    init(_ event: CalendarEvent, timeZone: TimeZone) {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        iso.timeZone = timeZone
        let location = event.location?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.init(title: String(event.title.prefix(Self.maxTitle)), start: iso.string(from: event.start),
                  end: event.end.map(iso.string(from:)),
                  location: (location?.isEmpty ?? true) ? nil : String(location!.prefix(Self.maxTitle)), allDay: event.isAllDay)
    }

    /// Always sends every key (null when absent), like the Bridge's own model.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(title, forKey: .title)
        try c.encode(start, forKey: .start)
        try c.encode(end, forKey: .end)
        try c.encode(location, forKey: .location)
        try c.encode(allDay, forKey: .allDay)
    }
}

public struct CalendarContextRequest: Codable, Sendable, Equatable {
    public var events: [CalendarContextEvent]
    public init(events: [CalendarContextEvent]) { self.events = events }
}

/// POST /calendar-context answer. 409 `calendar_off`: the Bridge has Calendar off; POST /settings again.
public struct CalendarContextResponse: Codable, Sendable, Equatable {
    public var ok: Bool
    public var stored: Int
    public var error: String

    public var bridgeHasCalendarOff: Bool { error == "calendar_off" }
}

// MARK: - the next-event line (complication, Smart Stack)

public enum NextEventText {
    public static let maxTitle = 22

    /// "Next: 3pm Lunch with Sarah", "Now: Lunch with Sarah", "Tomorrow 9:30am Dentist", "Today: Mom's birthday".
    /// `inHerWords`: inside a line of hers the title is quoted only when it is an everyday plan (OutsideWords).
    public static func line(_ event: CalendarEvent, now: Date, calendar: Calendar, clock: HourClock, inHerWords: Bool = false,
                            care: CareSubjects = .none) -> String {
        let title = inHerWords ? OutsideWords.event(event.title, care: care) : short(event.title)
        if event.isAllDay {
            return "\(calendar.isDate(event.start, inSameDayAs: now) || event.start < now ? "Today" : "Tomorrow"): \(title)"
        }
        if event.start <= now { return "Now: \(title)" }
        let time = TimeText.spoken(event.start, calendar: calendar, clock: clock)
        return calendar.isDate(event.start, inSameDayAs: now) ? "Next: \(time) \(title)" : "Tomorrow \(time) \(title)"
    }

    /// VoiceOver: whole words, the full title.
    public static func spoken(_ event: CalendarEvent, now: Date, calendar: Calendar, clock: HourClock) -> String {
        let title = event.title.isEmpty ? "Busy" : event.title
        if event.isAllDay { return "All day: \(title)" }
        if event.start <= now {
            return "Now: \(title), until \(TimeText.spoken(event.ends, calendar: calendar, clock: clock))"
        }
        let day = calendar.isDate(event.start, inSameDayAs: now) ? "" : "tomorrow "
        return "Next event \(day)at \(TimeText.spoken(event.start, calendar: calendar, clock: clock)): \(title)"
    }

    static func short(_ title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Busy" }
        return trimmed.count <= maxTitle ? trimmed : String(trimmed.prefix(maxTitle - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

public struct NextEventEntry: Sendable, Equatable {
    public var date: Date
    /// nil: nothing in the next 24 hours (the face says "No more events").
    public var line: String?
    public var spoken: String
    public var isSample: Bool

    public init(date: Date, line: String?, spoken: String, isSample: Bool = false) {
        self.date = date
        self.line = line
        self.spoken = spoken
        self.isSample = isSample
    }
}

extension ComplicationTimeline {
    public static let noEvents = "No more events"

    /// The next-event complication's timeline: an entry now, at every event's start and end within 24 hours, and at
    /// each top of the hour (so "Tomorrow" turns into "Next" at midnight), reloading at the next top of the hour like the
    /// digest timeline (spec 17.7). Extends the lead's ComplicationTimeline; uses its hour list.
    public static func nextEvent(now: Date, events: [CalendarEvent], calendar: Calendar,
                                 clock: HourClock) -> (entries: [NextEventEntry], reloadAfter: Date) {
        let hours = HourlySchedule.hoursAhead(after: now, count: hoursAhead, calendar: calendar)
        let end = now.addingTimeInterval(CalendarContext.horizon)
        var dates = Set([now] + hours)
        for event in events {
            for moment in [event.start, event.ends] where moment > now && moment < end { dates.insert(moment) }
        }
        let entries = dates.sorted().map { date in nextEventEntry(at: date, events: events, calendar: calendar, clock: clock) }
        return (entries, hours.first ?? now.addingTimeInterval(3600))
    }

    public static func nextEventEntry(at date: Date, events: [CalendarEvent], calendar: Calendar,
                                      clock: HourClock) -> NextEventEntry {
        guard var event = CalendarContext.next(events, now: date, limit: 1).first else {
            return NextEventEntry(date: date, line: nil, spoken: noEvents)
        }
        event.title = OutsideWords.glance(event.title)  // the Watch face: anyone near can read it, and VoiceOver says it aloud
        return NextEventEntry(date: date, line: NextEventText.line(event, now: date, calendar: calendar, clock: clock),
                              spoken: NextEventText.spoken(event, now: date, calendar: calendar, clock: clock))
    }

    /// The widget gallery's sample.
    public static func nextEventPlaceholder(now: Date) -> NextEventEntry {
        NextEventEntry(date: now, line: "Next: 3pm Lunch with Sarah", spoken: "Next event at 3pm: Lunch with Sarah", isSample: true)
    }
}

// MARK: - Watch: the iPhone sends the next events for the complication

/// `calendar_push` (iPhone -> Watch, sendMessage or transferUserInfo through sendOrQueue; the newest timestamp wins). Titles and times only,
/// no locations. An empty list clears the Watch's line (Calendar turned off, permission removed, Delete All).
public struct CalendarPush: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var events: [CalendarEvent]

    public init(id: String, timestamp: TimeInterval, events: [CalendarEvent]) {
        self.id = id
        self.timestamp = timestamp
        self.events = Array(events.prefix(CalendarContext.limit)).map {
            CalendarEvent(title: String($0.title.prefix(CalendarContextEvent.maxTitle)), start: $0.start, end: $0.end,
                          location: nil, isAllDay: $0.isAllDay)
        }
    }

    public var dictionary: [String: Any] {
        WCMessage.calendarPush(self).dictionary()
    }

    /// Whether the Watch stores this push (Shared/DayStore.swift). `storedAt`: the timestamp of the push it holds, 0
    /// for none. `wipedAt`: when the Delete All it last carried out was asked for (`DeleteAll.handledAtKey`), nil for
    /// never. The newest push wins, and one made before that Delete All is dropped: it may still have been in
    /// transfer (transferUserInfo queues) when the Watch wiped, and the wipe removed the stored timestamp, so "newest
    /// wins" alone would put the event titles back. All three are the iPhone's clock.
    public func isAccepted(storedAt: TimeInterval, wipedAt: TimeInterval?) -> Bool {
        timestamp >= storedAt && !DeleteAll.isFromBeforeWipe(timestamp, wipedAt: wipedAt)
    }

    var fields: [String: Any] {
        ["id": id, "timestamp": timestamp, "events": events.map { event -> [String: Any] in
            var d: [String: Any] = ["title": event.title, "start": event.start.timeIntervalSince1970, "all_day": event.isAllDay]
            if let end = event.end { d["end"] = end.timeIntervalSince1970 }
            return d
        }]
    }

    init?(_ d: [String: Any]) {
        let r = Reader(d)
        guard let list = d["events"] as? [[String: Any]] else { return nil }
        let events: [CalendarEvent] = list.compactMap { e in
            let er = Reader(e)
            guard let start = er.double("start") else { return nil }
            return CalendarEvent(title: er.string("title") ?? "", start: Date(timeIntervalSince1970: start),
                                 end: er.double("end").map(Date.init(timeIntervalSince1970:)), isAllDay: er.bool("all_day") ?? false)
        }
        self.init(id: r.string("id") ?? "", timestamp: r.double("timestamp") ?? 0, events: events)
    }
}

/// The App Group keys the Watch keeps the next events under (Shared/DayStore.swift). Not in `DeleteAll.keptKeys`: the
/// Watch's Delete All sweeps the group with `DeleteAll.keysToRemove`.
public enum DayContextKeys {
    public static let events = "amika.day.events"
    public static let eventsAt = "amika.day.events.at"
}

/// What the iPhone's relay (AmikaPhone/Services/DayContextRelay.swift) asks after every `await` before it keeps or
/// sends anything: is the switch still on, and has no Delete All happened since this step started? A refresh under
/// way when a switch goes off, or when everything is deleted, then leaves nothing behind, even when the switch is
/// turned on again before the old answer arrives.
public struct DayContextGate: Sendable, Equatable {
    public private(set) var epoch = 0

    public init() {}

    /// Delete All: nothing started before this is kept.
    public mutating func wipe() { epoch += 1 }

    public func keeps(switchOn: Bool?, since started: Int) -> Bool {
        switchOn == true && started == epoch
    }
}

// MARK: - weather

/// POST /weather-location. Rounded here to two decimals (about 1 km) before it leaves the iPhone; the Bridge rounds again.
public struct WeatherLocationRequest: Codable, Sendable, Equatable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = Self.round2(min(max(latitude, -90), 90))
        self.longitude = Self.round2(min(max(longitude, -180), 180))
    }

    static func round2(_ value: Double) -> Double { (value * 100).rounded() / 100 }
}

/// GET /weather, and inside the POST /weather-location answer.
public struct WeatherResponse: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var summary: String
    public var temperature: Double?
    public var unit: String
    public var updatedAt: String?
    /// "" | weather_off | no_location | weather_unavailable
    public var error: String
    public var attribution: String

    enum CodingKeys: String, CodingKey {
        case enabled, summary, temperature, unit, updatedAt = "updated_at", error, attribution
    }
}

public struct WeatherLocationResponse: Codable, Sendable, Equatable {
    public var ok: Bool
    public var stored: Bool
    public var error: String
    public var weather: WeatherResponse?

    public var bridgeHasWeatherOff: Bool { error == "weather_off" }
}

// MARK: - home (Home Assistant through OpenAmika)

/// GET /home: whether Home Assistant is set up in OpenAmika and connected, and how many of its actions wait for a Yes.
public struct HomeStatus: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var configured: Bool
    public var server: String?
    public var serverEnabled: Bool
    public var connected: Bool
    public var pendingApprovals: Int
    public var openamika: String

    enum CodingKeys: String, CodingKey {
        case enabled, configured, server, serverEnabled = "server_enabled", connected
        case pendingApprovals = "pending_approvals", openamika
    }

    /// The Settings row's status line.
    public var line: String {
        if openamika == "down" { return "Amika's Mac is not answering." }
        guard server != nil else {
            return configured ? "Add Home Assistant to OpenAmika's Tools, named home_assistant (docs/CONTEXT.md)."
                : "Not set up. Only if you run Home Assistant."
        }
        if !serverEnabled { return "Home Assistant is turned off in OpenAmika's Tools." }
        if !connected { return "OpenAmika can't reach Home Assistant." }
        return pendingApprovals > 0 ? "Connected · \(pendingApprovals) waiting for your Yes" : "Connected"
    }
}

// MARK: - what each switch sends (Settings rows; brief: "a one-line explanation of what leaves the device")

public enum DayContextCopy {
    public static let calendar = "Sends the title, time and place of your next 3 events (next 24 hours) to your Bridge."
    public static let weather = "Sends your location, rounded to about 1 km, to your Bridge, which asks Open-Meteo."
    public static let home = "Nothing leaves this iPhone. Device actions ask your Yes unless OpenAmika runs them on its own."
    public static let calendarDenied = "Calendar access is off for Amika in iOS Settings > Privacy > Calendars."
    public static let locationDenied = "Location is off for Amika in iOS Settings > Privacy > Location Services."
    /// The Home switch changes only what Amika is told; OpenAmika's Tools page is where her access is switched off.
    public static let homeOff = "Turning Home off here doesn't disconnect it: turn it off on OpenAmika's Tools page."
    public static let attribution = "Weather data by Open-Meteo.com (CC BY 4.0)"
}
