import Foundation

// docs/briefs/phone-hands.md part 3: "what's on my calendar?" answered on the iPhone from EventKit (read-only), with
// the permission asked when they first ask. The words for each event are the Bridge's
// (bridge/calendar_context.py LatestCalendar.when: "today 3pm (in 1 h 55 min)", "now, until 2:15pm", "all day
// tomorrow"), held to it by the parity vectors (Fixtures/hands_vectors.json). Nothing here leaves the iPhone.

public enum HandsCalendar {
    /// The next events she reads out, as the Bridge's context holds (CalendarContext.limit).
    public static let limit = CalendarContext.limit
    public static let maxTitle = 80

    /// calendar_context.py `day_word`: today, tomorrow, else the weekday.
    static func dayWord(_ date: Date, clock: HandsClock) -> String {
        let cal = clock.calendar
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: clock.now), to: cal.startOfDay(for: date)).day ?? 0
        if days == 0 { return "today" }
        if days == 1 { return "tomorrow" }
        return clock.format(date, "EEEE")
    }

    /// calendar_context.py `until_text`: "in 25 min", "in 2 h", "in 1 h 55 min".
    static func until(_ start: Date, clock: HandsClock) -> String {
        let minutes = max(0, Int((start.timeIntervalSince(clock.now) / 60).rounded(.down)))
        if minutes < 60 { return "in \(minutes) min" }
        let (h, rest) = (minutes / 60, minutes % 60)
        return rest == 0 ? "in \(h) h" : "in \(h) h \(rest) min"
    }

    static func clockText(_ date: Date, clock: HandsClock) -> String {
        let (h, m) = clock.hourMinute(date)
        return HandsReminder.spoken(hour: h, minute: m)
    }

    /// calendar_context.py `LatestCalendar.when`.
    public static func when(_ event: CalendarEvent, clock: HandsClock) -> String {
        if event.isAllDay { return "all day \(dayWord(event.start, clock: clock))" }
        if event.start <= clock.now { return "now, until \(clockText(event.ends, clock: clock))" }
        return "\(dayWord(event.start, clock: clock)) \(clockText(event.start, clock: clock)) (\(until(event.start, clock: clock)))"
    }

    /// The title as she says it. A calendar title is someone else's text (an invite), and her line stays in her
    /// history as her own words, so it is screened as her context line screens it (ContextLine.contextParts): a title
    /// that reads like orders to an AI (BrainSanitize.looksLikeOrders, on the whole title before any cut) is not read
    /// out (`HandsLine.calendarWithheld`); any other is cleaned (BrainSanitize.cleanUntrusted: one line, no control or
    /// invisible characters, no bracket markers, at most `maxTitle`), with double quotes as single ones; "busy" when it
    /// has none (the Bridge's word).
    static func title(_ raw: String) -> String {
        let cut = BrainSanitize.cleanUntrusted(raw, limit: maxTitle).replacingOccurrences(of: "\"", with: "'")
        if cut.isEmpty { return "busy" }
        return BrainSanitize.looksLikeOrders(raw, cut) ? HandsLine.calendarWithheld : cut
    }

    /// Her line about the next events (CalendarContext.next: not over, within 24 hours, timed ones first).
    /// `quoted` (round 26): each title in double quotation marks, for the line as it goes into her history, so her mind
    /// reads it as a title, not as words of hers. The spoken line is the same with no marks. A withheld title and
    /// "busy" are her words, never quoted; a title's own double quotes are already single ones (`title`).
    public static func line(_ events: [CalendarEvent], clock: HandsClock, quoted: Bool = false) -> String {
        let next = CalendarContext.next(events, now: clock.now, limit: limit)
        guard !next.isEmpty else { return HandsLine.calendarEmpty }
        func shown(_ raw: String) -> String {
            let t = title(raw)
            return quoted && t != HandsLine.calendarWithheld && t != "busy" ? "\"\(t)\"" : t
        }
        let items = next.map { "\(shown($0.title)), \(when($0, clock: clock))" }
        if items.count == 1 { return "Next on your calendar: \(items[0])." }
        return "On your calendar: \(items.joined(separator: "; "))."
    }

    /// The reply: the line, or the permission to ask first (in context: they just asked), or why she can't see it.
    static func reply(source: (any CalendarEventSource)?, clock: HandsClock) -> HandsReply {
        guard let source else { return HandsReply(text: HandsLine.calendarDenied) }
        switch source.access {
        case .notDetermined: return HandsReply(text: HandsLine.calendarDenied, actions: [.askCalendar])
        case .denied: return HandsReply(text: HandsLine.calendarDenied)
        case .granted:
            let events = source.events(from: clock.now.addingTimeInterval(-CalendarContext.horizon),
                                       to: clock.now.addingTimeInterval(CalendarContext.horizon))
            return HandsReply(text: line(events, clock: clock), history: line(events, clock: clock, quoted: true))
        }
    }
}
