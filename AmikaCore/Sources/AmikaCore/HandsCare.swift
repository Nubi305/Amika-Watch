import Foundation

/// What the hands say on a turn of a care episode (docs/CRISIS.md): the time and nothing else. A calendar title, a
/// reminder's words and a timer's name are not read out: a title is someone else's text, and their own words from another
/// day may hurt tonight. What the hands DO is unchanged.
public enum HandsCare {
    /// The lead, step 4: in the episode the weather and the calendar are read out only for a turn that is nothing but that
    /// ask. Every word of it must be one such an ask is made of; anything left over ("is it cold outside, I'm on the
    /// roof") and the hands leave the turn to her, whose care reply gives no plain answer either (CarePlain).
    static func bareAsk(_ text: String) -> Bool {
        let said = MemoryRules.straight(text).pyLower
        guard PyRe(#"^[\w\s',.:?!-]+$"#).found(said) else { return false }
        return PyRe(#"\w+"#).findall(said).allSatisfy { askWords.contains($0) || PyRe(#"^\d{1,2}(?:am|pm)?$"#).found($0) }
    }

    private static let askWords = Set("""
        hey hi hello ok okay amika please thanks thank you can could would tell me check show read do does did have i ve got what whats s is are am \
        how when which any anything something there the a an my to on in for at of and it be will going gonna gon na like look looking today tonight \
        tomorrow this next now right later morning afternoon evening night noon midnight day week weekend monday tuesday wednesday thursday friday \
        saturday sunday mondays am pm coming up planned plans calendar agenda schedule scheduled meeting meetings appointment appointments event \
        events first time free busy weather forecast temperature degrees rain raining rainy snow snowing cold warm hot sunny windy wind cloudy \
        outside out need umbrella coat jacket
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    static let cancelled = "Okay. That's cancelled."

    /// "Your reminder is set for 4 pm.", "Your timer is set for 10 minutes."
    static func set(_ b: HandsBooking, clock: HandsClock) -> String {
        if b.kind == .timer, let lasts = b.lasts { return "Your timer is set for \(HandsTimer.spokenDuration(lasts))." }
        return "Your \(b.kind.rawValue) is set for \(moment(Date(timeIntervalSince1970: b.fireAt), clock: clock))."
    }

    /// "at 4 pm", "tomorrow at 9:30 am" (HandsTimer.spokenWhen writes "4pm"; her plain answers say "4 pm", CarePlain).
    private static func when(_ date: Date, clock: HandsClock) -> String { spaced(HandsTimer.spokenWhen(date, clock: clock)) }
    private static func spaced(_ said: String) -> String { PyRe(#"(\d)([ap]m)\b"#).sub(said) { "\($0.group(1) ?? "") \($0.group(2) ?? "")" } }

    /// "4 pm", "tomorrow at 9 am", "Friday at 9 am".
    static func moment(_ date: Date, clock: HandsClock) -> String {
        let said = when(date, clock: clock)
        return said.hasPrefix("at ") || said.hasPrefix("on ") ? String(said.dropFirst(3)) : said
    }

    /// The Mac's reminder, set by its Bridge on a turn of the episode (StreamRelay, PhoneModel.careChecked); nil when
    /// its time is unreadable.
    public static func line(_ reminder: TalkReminder, now: Date, timeZone: TimeZone = .current) -> String? {
        reminder.fireDate.map { "Your reminder is set for \(moment($0, clock: HandsClock(now: now, timeZone: timeZone)))." }
    }

    /// `reply` as she says it in the episode: a booking or a cancel without its name or words; any other as it is.
    public static func plain(_ reply: HandsReply, clock: HandsClock) -> HandsReply {
        var booked: [HandsBooking] = [], cancels = false
        for action in reply.actions {
            switch action {
            case .book(let b): booked.append(b)
            case .cancel: cancels = true
            default: return reply
            }
        }
        guard cancels || !booked.isEmpty else { return reply }
        var out = reply
        out.text = booked.isEmpty ? cancelled : booked.map { set($0, clock: clock) }.joined(separator: " ")
        out.history = nil
        return out
    }

    /// What is set, by its time alone.
    static func list(_ pending: [HandsBooking], clock: HandsClock) -> HandsReply? {
        guard let kind = pending.first?.kind else { return nil }  // none set: the hands' own line
        let items = pending.map { b in
            kind == .timer ? HandsTimer.item(HandsBooking(id: b.id, kind: .timer, fireAt: b.fireAt, text: ""), clock: clock)
                : "one " + when(Date(timeIntervalSince1970: b.fireAt), clock: clock)
        }
        if kind == .timer { return HandsReply(text: items.count == 1 ? "Your timer has \(items[0])." : "You have \(items.count) timers: \(joined(items)).") }
        if items.count == 1 { return HandsReply(text: "You have \(kind == .alarm ? "an alarm" : "a reminder") set \(items[0].dropFirst(4)).") }
        return HandsReply(text: "You have \(items.count) \(kind.rawValue)s set: \(joined(items)).")
    }

    /// When something is on their calendar, never what: "You have something at 4 pm." nil: no event was read (the
    /// permission, an empty day), and the hands' own line stands.
    static func calendar(_ text: String, source: (any CalendarEventSource)?, clock: HandsClock) -> HandsReply? {
        guard let source, source.access == .granted else { return nil }
        let on: [CalendarEvent]
        if let read = HandsCalendarAsk.read(text, clock: clock) {
            guard case .scope(let scope) = read else { return nil }
            on = HandsCalendarAsk.within(source.events(from: scope.start, to: scope.end), scope: scope)
        } else {
            let span = CalendarContext.horizon
            on = CalendarContext.next(source.events(from: clock.now.addingTimeInterval(-span), to: clock.now.addingTimeInterval(span)),
                                      now: clock.now, limit: HandsCalendar.limit)
        }
        guard !on.isEmpty else { return nil }
        let shown = on.prefix(HandsCalendarAsk.limit).map { something($0, clock: clock) }
        let more = on.count > shown.count ? ["\(on.count - shown.count) more"] : []
        return HandsReply(text: "You have \(joined(shown + more)).")
    }

    private static func something(_ event: CalendarEvent, clock: HandsClock) -> String {
        if event.isAllDay { return "something \(HandsCalendar.dayWord(event.start, clock: clock)), all day" }
        if event.start <= clock.now { return "something on until \(spaced(HandsCalendar.clockText(event.ends, clock: clock)))" }
        return "something \(when(event.start, clock: clock))"
    }

    private static func joined(_ items: [String]) -> String {
        items.count < 2 ? items.joined() : items.dropLast().joined(separator: ", ") + ", and " + items[items.count - 1]
    }
}
