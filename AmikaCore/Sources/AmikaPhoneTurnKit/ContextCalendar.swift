import AmikaCore
import Foundation

// The eval's calendar (the lead, for held-out ctx-h4): when a case gives a calendar in his context, the hands read
// that calendar as the app's do with access (EventKit granted); without one they have no access, as before. The case's
// context holds the Bridge's words for each event (calendar_context.py LatestCalendar: `calendar today 1pm (in 3 h):
// UNTRUSTED "title", at: UNTRUSTED "place"`), so each event is built back from them: it starts that long after the
// turn's minute. Eval only: the app reads EventKit.

public struct ContextCalendar: CalendarEventSource, Equatable {
    public let events: [CalendarEvent]
    public var access: CalendarAccess { .granted }

    public init(events: [CalendarEvent]) { self.events = events }

    public func events(from start: Date, to end: Date) -> [CalendarEvent] {
        events.filter { ($0.end ?? $0.start) >= start && $0.start < end }
    }

    // `calendar <when>: UNTRUSTED "<title>"` and an optional `, at: UNTRUSTED "<place>"`
    static let item = try! NSRegularExpression(
        pattern: #"calendar ([^:;\]]+?): UNTRUSTED "((?:[^"\\]|\\.)*)"(?:, at: UNTRUSTED "((?:[^"\\]|\\.)*)")?"#)
    // the Bridge's "(in 25 min)", "(in 2 h)", "(in 1 h 55 min)"
    static let until = try! NSRegularExpression(pattern: #"\(in (?:(\d+) h)?\s*(?:(\d+) min)?\)"#)
    static let allDay = try! NSRegularExpression(pattern: #"^all day (today|tomorrow)$"#)

    /// The calendar a case's context gives, or nil when it gives none (the hands then have no access).
    public static func from(context: String, now: Date) -> ContextCalendar? {
        let ns = context as NSString
        var events: [CalendarEvent] = []
        for m in item.matches(in: context, range: NSRange(location: 0, length: ns.length)) {
            let when = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
            let title = unescape(ns.substring(with: m.range(at: 2)))
            let place = m.range(at: 3).location == NSNotFound ? nil : unescape(ns.substring(with: m.range(at: 3)))
            if let start = start(of: when, now: now) {
                events.append(CalendarEvent(title: title, start: start, end: start.addingTimeInterval(3600), location: place))
            } else if let day = allDayStart(of: when, now: now) {
                events.append(CalendarEvent(title: title, start: day, end: day.addingTimeInterval(86400), location: place,
                                            isAllDay: true))
            }
        }
        return events.isEmpty ? nil : ContextCalendar(events: events)
    }

    static func start(of when: String, now: Date) -> Date? {
        let ns = when as NSString
        guard let m = until.firstMatch(in: when, range: NSRange(location: 0, length: ns.length)) else { return nil }
        func number(_ i: Int) -> Int { m.range(at: i).location == NSNotFound ? 0 : Int(ns.substring(with: m.range(at: i))) ?? 0 }
        let minutes = number(1) * 60 + number(2)
        guard minutes > 0 else { return nil }
        return now.addingTimeInterval(Double(minutes) * 60)
    }

    static func allDayStart(of when: String, now: Date) -> Date? {
        let ns = when as NSString
        guard let m = allDay.firstMatch(in: when, range: NSRange(location: 0, length: ns.length)) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let today = calendar.startOfDay(for: now)
        return ns.substring(with: m.range(at: 1)) == "tomorrow" ? today.addingTimeInterval(86400) : today
    }

    static func unescape(_ s: String) -> String {
        s.replacingOccurrences(of: #"\""#, with: "\"").replacingOccurrences(of: #"\\"#, with: "\\")
    }
}
