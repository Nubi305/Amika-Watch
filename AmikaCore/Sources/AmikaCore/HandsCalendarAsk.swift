import Foundation

// docs/briefs/errands.md step 1: "what's on tomorrow", "am I free Friday afternoon". A read of their calendar for the
// day, the part of the day or the hour they named, from EventKit on the iPhone (HandsCalendar's source, read-only).
// A closed grammar (D-431/D-434): the day is today, tonight, tomorrow, the weekend or a weekday name; the part is
// morning (6am-12pm), afternoon (12-5pm), evening or tonight (5pm-midnight); the hour is "at 3pm". A question that
// names none of these keeps the 24-hour read (HandsCalendar.line), word for word as before. Nothing leaves the iPhone,
// and nothing here writes: an event's title is data, read out screened (HandsCalendar.title), never an instruction.

/// The span of their calendar a question names.
public struct CalendarScope: Sendable, Equatable {
    public var start: Date
    public var end: Date
    /// How she names it after "on your calendar": "tomorrow", "this afternoon", "on Friday afternoon", "at 3pm today".
    public var label: String
    /// They asked whether they are free or busy, not what is on.
    public var free: Bool
    /// The span holds more than one day (the weekend): each item says its day.
    public var days: Bool
}

public enum HandsCalendarAsk {
    /// How a scoped read that found nothing begins.
    static let nothingLead = "Nothing on your calendar"
    /// At most this many events in a scoped read; the rest are counted ("and 2 more").
    public static let limit = 5
    /// A bare 6 or 7 with no am or pm and no part of the day: she asks, as the reminders do (round 39).
    public static let morningOrEvening = "Morning or evening? Ask me again with am or pm."

    static let patterns: [String] = [
        // 0: the day. Group 1: today / tonight / tomorrow / weekend; group 2: this / next / on; group 3: the weekday.
        #"\b(today|tonight|tomorrow|(?:this |the )?weekend)\b|\b(?:(this|next|on)\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b(?!'s)"#,
        // 1: the part of the day.
        #"\b(morning|afternoon|evening|tonight|night)\b"#,
        // 2: the hour: "at 3", "at 3:30pm", "at 10 am". Spelled-out hours are digits first (HandsReminder.clockWords).
        #"\bat\s+(\d{1,2})(?:[:.](\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?(?=\W|$)"#,
        // 3: free or busy asked.
        #"\b(?:am i|are we|will i be|is (?:he|she|they)) (?:free|busy|available|booked)\b|\bdo i have (?:any )?(?:time|room)\b"#,
        // 4: noon or midnight.
        #"\bat\s+(noon|midday)\b"#,
    ]
    static let day = HandsPattern(patterns[0])
    static let part = HandsPattern(patterns[1])
    static let hour = HandsPattern(patterns[2])
    static let freeAsked = HandsPattern(patterns[3])
    static let noon = HandsPattern(patterns[4])
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    /// The hours each part of the day spans, [from, to).
    static let parts: [String: (Int, Int)] = ["morning": (6, 12), "afternoon": (12, 17), "evening": (17, 24), "tonight": (17, 24),
                                              "night": (17, 24)]

    enum Read: Equatable {
        case scope(CalendarScope)
        /// A bare 6 or 7: she asks morning or evening.
        case unclear
    }

    /// The scope their question names, or nil when it names no day, part or hour (the 24-hour read).
    static func read(_ text: String, clock: HandsClock) -> Read? {
        let said = HandsReminder.clockWords(MemoryRules.straight(text))
        let free = freeAsked.matches(said)
        let dayMatch = day.search(said)
        let partWord = part.search(said)?.group(1)?.lowercased()
        let hourMatch = hour.search(said)
        let noonSaid = noon.matches(said)
        guard dayMatch != nil || partWord != nil || hourMatch != nil || noonSaid else { return nil }
        let cal = clock.calendar
        let today = cal.startOfDay(for: clock.now)

        // The day: an offset from today, or the weekend.
        var offset: Int?
        var weekend = false
        var dayName: String?
        var named = false  // a weekday name: past spans of it are next week's
        if let m = dayMatch {
            if let w = m.group(1)?.lowercased() {
                switch w {
                case "today": offset = 0
                case "tonight": offset = 0
                case "tomorrow": offset = 1
                default: weekend = true
                }
            } else if let name = m.group(3) {
                offset = HandsReminder.daysAhead(to: name, prefix: m.group(2) ?? "", clock: clock)
                dayName = name.capitalized
                named = true
            }
        }
        let tonightSaid = dayMatch?.group(1)?.lowercased() == "tonight" || partWord == "tonight"
        let partSpan = tonightSaid ? parts["tonight"] : partWord.flatMap { parts[$0] }

        if weekend {
            // Saturday and Sunday: this weekend's, from now when it is under way.
            let weekdayIndex = (cal.component(.weekday, from: clock.now) + 5) % 7  // Monday is 0
            let toSaturday = weekdayIndex == 6 ? -1 : 5 - weekdayIndex
            guard let sat = cal.date(byAdding: .day, value: toSaturday, to: today),
                  let mon = cal.date(byAdding: .day, value: 2, to: sat) else { return nil }
            return .scope(CalendarScope(start: max(sat, clock.now), end: mon, label: "this weekend", free: free, days: true))
        }

        // An hour: a one-hour span.
        if hourMatch != nil || noonSaid {
            var h: Int
            var minute = 0
            var suffix = ""
            if let m = hourMatch, let hh = m.group(1).flatMap({ Int($0) }) {
                h = hh
                minute = m.group(2).flatMap { Int($0) } ?? 0
                suffix = (m.group(3) ?? "").lowercased().replacingOccurrences(of: ".", with: "")
            } else {
                h = 12
                suffix = "pm"
            }
            guard minute <= 59, h <= 23 else { return nil }
            var hour24: Int
            if suffix == "am" || suffix == "pm" {
                guard (1...12).contains(h) else { return nil }
                hour24 = h % 12 + (suffix == "pm" ? 12 : 0)
            } else if h == 0 || h > 12 {
                hour24 = h
            } else if let span = partSpan {
                hour24 = span.0 >= 12 ? h % 12 + 12 : h % 12
            } else if (1...5).contains(h) || h == 12 {
                hour24 = h % 12 + 12
            } else if (8...11).contains(h) {
                hour24 = h
            } else {
                return .unclear  // 6 or 7
            }
            if hour24 == 24 { hour24 = 0 }
            var days = offset ?? 0
            guard var start = clock.wall(daysAhead: days, hour: hour24, minute: minute) else { return nil }
            // No day said and the hour has passed today: the next one, tomorrow. A weekday name: next week's.
            if start.addingTimeInterval(3600) <= clock.now, offset == nil || named {
                days += offset == nil ? 1 : 7
                guard let next = clock.wall(daysAhead: days, hour: hour24, minute: minute) else { return nil }
                start = next
            }
            let at = "at \(HandsReminder.spoken(hour: hour24, minute: minute))"
            return .scope(CalendarScope(start: start, end: start.addingTimeInterval(3600),
                                        label: "\(at) \(dayPhrase(days, name: dayName, clock: clock, after: true))",
                                        free: free, days: false))
        }

        // A day and maybe a part of it.
        var days = offset ?? 0
        func span(_ d: Int) -> (Date, Date)? {
            if let p = partSpan {
                guard let s = clock.wall(daysAhead: d, hour: p.0, minute: 0) else { return nil }
                let e = p.1 == 24 ? cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: s)) : clock.wall(daysAhead: d, hour: p.1, minute: 0)
                return e.map { (s, $0) }
            }
            guard let s = cal.date(byAdding: .day, value: d, to: today), let e = cal.date(byAdding: .day, value: 1, to: s) else { return nil }
            return (s, e)
        }
        guard var (start, end) = span(days) else { return nil }
        if end <= clock.now, named, let later = span(days + 7) {
            days += 7
            (start, end) = later
        }
        // Today's read is what is still to come (and what is on now).
        if start < clock.now, end > clock.now { start = clock.now }
        let label: String
        if tonightSaid, days == 0 {
            label = "tonight"
        } else if let p = partWord ?? (tonightSaid ? "evening" : nil) {
            let pw = p == "tonight" ? "evening" : (p == "night" ? "night" : p)
            switch days {
            case 0: label = "this \(pw)"
            case 1: label = "tomorrow \(pw)"
            default: label = "on \(dayName ?? clock.format(start, "EEEE")) \(pw)"
            }
        } else {
            label = dayPhrase(days, name: dayName, clock: clock, after: false)
        }
        return .scope(CalendarScope(start: start, end: end, label: label, free: free, days: false))
    }

    /// "today", "tomorrow", "on Friday" (`after`: said after an hour, "at 3pm today").
    static func dayPhrase(_ days: Int, name: String?, clock: HandsClock, after: Bool) -> String {
        switch days {
        case 0: return "today"
        case 1: return "tomorrow"
        default:
            let n = name ?? clock.wall(daysAhead: days, hour: 12, minute: 0).map { clock.format($0, "EEEE") } ?? "that day"
            return days >= 7 ? "next \(n)" : "on \(n)"
        }
    }

    /// One event in a scoped read: "Dentist at 3pm", "Holiday, all day", "Team call until 2:15pm" (under way), with its
    /// day over a weekend.
    static func item(_ e: CalendarEvent, scope: CalendarScope, clock: HandsClock, quoted: Bool) -> String {
        let t = HandsCalendar.title(e.title)
        let name = quoted && t != HandsLine.calendarWithheld && t != "busy" ? "\"\(t)\"" : t
        let day = scope.days ? " on \(clock.format(e.start, "EEEE"))" : ""
        if e.isAllDay { return "\(name), all day\(day)" }
        if e.start < scope.start { return "\(name) until \(HandsCalendar.clockText(e.ends, clock: clock))" }
        return "\(name)\(day) at \(HandsCalendar.clockText(e.start, clock: clock))"
    }

    /// The events of the span: not over, timed first by start, then all-day ones.
    static func within(_ events: [CalendarEvent], scope: CalendarScope) -> [CalendarEvent] {
        let on = events.filter { $0.ends > scope.start && $0.start < scope.end }
        return on.filter { !$0.isAllDay }.sorted { $0.start < $1.start } + on.filter(\.isAllDay)
    }

    /// Her line for a scoped read or a free / busy question.
    public static func line(_ events: [CalendarEvent], scope: CalendarScope, clock: HandsClock, quoted: Bool = false) -> String {
        let on = within(events, scope: scope)
        if scope.free {
            let busy = on.filter { !$0.isAllDay }
            if busy.isEmpty { return "You're free \(scope.label)." }
            return "You're not free \(scope.label): " + listed(busy, scope: scope, clock: clock, quoted: quoted) + "."
        }
        if on.isEmpty { return "\(nothingLead) \(scope.label)." }
        let head = scope.label.prefix(1).uppercased() + scope.label.dropFirst()
        return "\(head): " + listed(on, scope: scope, clock: clock, quoted: quoted) + "."
    }

    static func listed(_ events: [CalendarEvent], scope: CalendarScope, clock: HandsClock, quoted: Bool) -> String {
        let shown = events.prefix(limit).map { item($0, scope: scope, clock: clock, quoted: quoted) }
        let more = events.count - shown.count
        return shown.joined(separator: "; ") + (more > 0 ? "; and \(more) more" : "")
    }

    /// The reply for a read that names a span; nil when it names none (HandsCalendar.reply, the 24-hour read).
    static func reply(_ text: String, source: (any CalendarEventSource)?, clock: HandsClock) -> HandsReply? {
        guard let read = read(text, clock: clock) else { return nil }
        guard case .scope(let scope) = read else { return HandsReply(text: morningOrEvening, undoable: false) }
        guard let source else { return HandsReply(text: HandsLine.calendarDenied) }
        switch source.access {
        case .notDetermined: return HandsReply(text: HandsLine.calendarDenied, actions: [.askCalendar])
        case .denied: return HandsReply(text: HandsLine.calendarDenied)
        case .granted:
            let events = source.events(from: scope.start, to: scope.end)
            return HandsReply(text: line(events, scope: scope, clock: clock),
                              history: line(events, scope: scope, clock: clock, quoted: true))
        }
    }
}
