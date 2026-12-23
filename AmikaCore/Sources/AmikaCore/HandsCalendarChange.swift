import Foundation

// her-skills, the phone-alone pass: "move my dentist to 4", "cancel lunch with Sam on Friday". She finds the event on
// their calendar (EventKit on the iPhone, no Mac), reads the change back, and makes it only on their yes, the very next
// turn (HandsAfter's proposal). Anything else drops it. A closed grammar (D-431/D-434), precision first (D-422):
//
//   [fillers] [can you | please] (move | push | shift | reschedule | bump | change) <event> to <day and / or time>
//   [fillers] [can you | please] (cancel | delete | remove | drop | scrap | take) <event> [off | from my calendar]
//
// <event> is its name, its day, its time, or a mix ("my 9:30 tomorrow"). It counts only with something of a calendar in
// it: the calendar named, a meeting word ("lunch", "dentist"), or a day or a time; "cancel my subscription" and "move
// the couch" are not hers. Two different events that fit: she asks which. A time she cannot read ("the 14th", "next
// week"): she says so and changes nothing, never a guess. A question, a report ("I had to cancel lunch") or a wish is
// talk. A title is someone else's text: one that reads like orders to an AI is never matched or read out.
// One event of a repeating one changes, never the series, and an event with other people on it is left alone: changing
// it would write to them (EventKitCalendarSource.change). A flagged turn changes nothing (D-138), and in a care episode
// her calendar hands are still.

/// A change she read back, to make on their yes. `event` is the event as it was when she read it: the iPhone changes it
/// only while it is still exactly that.
public struct CalendarChange: Sendable, Equatable {
    public var event: CalendarEvent
    /// Its new start; nil: it comes off their calendar.
    public var to: Date?
    /// Its new end, as long as it was.
    public var toEnd: Date? { to.map { $0.addingTimeInterval(event.ends.timeIntervalSince(event.start)) } }

    public init(event: CalendarEvent, to: Date?) {
        self.event = event
        self.to = to
    }
}

public enum HandsCalendarChange {
    /// How far ahead she looks for the event.
    public static let daysAhead = 60
    /// At most this many named when she asks which.
    static let maxNamed = 3

    enum Ask: Equatable {
        case move(which: String, to: String)
        case cancel(which: String)

        var which: String {
            switch self {
            case .move(let which, _), .cancel(let which): which
            }
        }
    }

    static let lead = #"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh|well|alright|actually|and|also|please)\b\W*)*(?:(?:can|could|would|will) you\s+(?:please\s+|just\s+)?|please\s+|i need you to\s+|go ahead and\s+)?"#
    static let tail = #"(?:\s+(?:please|for me|thanks|thank you|instead))*\W*$"#
    static let onCalendar = #"\s+(?:off(?: of)?|from|on|in|out of)\s+(?:my|the|our)\s+(?:calendar|diary|agenda|schedule)"#
    static let patterns: [String] = [
        // 0: a move. Group 1: the verb; group 2: which; group 3: to when.
        lead + #"(move|push|shift|reschedule|bump|change|switch)\s+(.{1,60}?)(?:"# + onCalendar + #")?(?:\s+(?:back|forward|up|over|out))?\s+(?:to|until|till)\s+(.{1,40}?)"# + tail,
        // 1: a cancel. Group 1: the verb; group 2: which, with the calendar still in it when named.
        lead + #"(cancel|delete|remove|drop|scrap|call off|get rid of|clear|take)\s+(.{1,80}?)"# + tail,
        // 2: "I can't make the gym tonight, take it off my calendar". Group 1: which.
        lead + #"(?:i can't make|i cant make|i cannot make|i can't do|i cant do|i won't make|i'm not going to|i'm skipping|i am skipping)\s+(.{1,60}?)\s*(?:[,.;]\s*|\s+)(?:so\s+|and\s+)?(?:(?:can|could|would) you\s+)?(?:please\s+)?(?:take (?:it|that) off(?: (?:my|the) calendar)?|(?:cancel|delete|remove) (?:it|that)(?: from (?:my|the) calendar)?)"# + tail,
        // 3: the calendar named at the end of a cancel.
        onCalendar + #"$"#,
        // 4: words that say it is an event.
        #"\b(?:meetings?|appointments?|events?|calls?|lunch|dinner|breakfast|brunch|coffee|drinks|dentist|doctor|vet|therapist|therapy|physio|gym|class|yoga|pilates|haircut|hair appointment|interview|party|session|sync|standup|stand-up|check-?up|rehearsal|practice|lesson|date night|reservation|booking|flight|review|catch-?up|workshop|webinar|training|workout|swim|massage|facial|visit|tour|concert|exam|1:1|one on one)\b"#,
        // 5: a day.
        #"\b(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#,
        // 6: another tool's thing.
        #"\b(?:reminders?|alarms?|timers?|lists?|playlists?|songs?|music|volume|lights?|lamps?|thermostat|subscriptions?|orders?|emails?|messages?|texts?|files?|photos?|notes?|memberships?|accounts?|apps?)\b"#,
        // 7: to when, the whole of it: a day, a time, or both either way round. "The same time" is its own hour.
        #"^(?:the\s+)?(?:(?:the\s+)?same time\s+)?(?:on\s+)?(?:(?:today|tonight|tomorrow|this )?\s*(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)?)\s*(?:morning|afternoon|evening|night)?\s*,?\s*(?:(?:at\s+)?(?:\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)?(?:\s+o'?clock)?|noon|midday|midnight))?(?:\s+(?:in the\s+)?(?:morning|afternoon|evening))?(?:\s+(?:on\s+)?(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday))?(?:\s+(?:at\s+)?(?:the\s+)?same time)?$"#,
        // 8: a clock time in the event's words, with or without "at".
        #"(?:\bat\s+)?\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b(?!:)|\b(noon)\b"#,
        // 9: words around the event's name.
        #"\b(?:my|the|our|that|this|a|an|at|on|in|for|one|next|morning|afternoon|evening|night|o'?clock|it|everything|all|of)\b|'s\b"#,
        // 10: a date or a week she does not read here.
        #"\b\d{1,2}(?:st|nd|rd|th)\b|\b(?:next|after|week|month|january|february|march|april|may|june|july|august|september|october|november|december)\b"#,
        // 11: a word that could be any event ("my dentist appointment" is "Dentist").
        #"\b(?:meetings?|appointments?|events?|bookings?|reservations?|sessions?)\b"#,
        // 12: part of the day.
        #"\b(?:morning|afternoon|evening|night)\b"#,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    /// The change their whole turn asks for, or nil (talk, a question, another tool's order).
    static func read(_ text: String) -> Ask? {
        let straight = MemoryRules.straight(text).trimmingCharacters(in: .whitespacesAndNewlines)
        let polite = HandsPattern(#"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh|well|alright)\b\W*)*(?:can|could|would|will) you\b"#).matches(straight)
        if straight.hasSuffix("?"), !polite { return nil }
        let s = HandsReminder.clockWords(straight).lowercased()
        if let m = compiled[2].search(s), let which = m.group(1), !compiled[6].matches(which) { return .cancel(which: which) }
        if let m = compiled[0].search(s), let verb = m.group(1), let which = m.group(2), let to = m.group(3) {
            guard !compiled[6].matches(which), compiled[5].matches(to) || compiled[8].matches(to) || compiled[10].matches(to) else { return nil }
            // "Change" and "switch" are for many things: only with an event's own word or a day or time.
            guard counts(which) || verb == "reschedule" else { return nil }
            return .move(which: which, to: to)
        }
        if let m = compiled[1].search(s), let verb = m.group(1), var which = m.group(2) {
            let named = compiled[3].matches(which)
            which = compiled[3].sub("", which)
            guard !compiled[6].matches(which), named || (verb != "take" && verb != "clear" && counts(which)) else { return nil }
            // A cancel with more after the event ("cancel lunch and tell Sam") is not one order.
            guard !HandsPattern(#"\b(?:and|then|but|because|so|if)\b"#).matches(which) else { return nil }
            return .cancel(which: which)
        }
        return nil
    }

    private static func counts(_ which: String) -> Bool {
        compiled[4].matches(which) || compiled[5].matches(which) || compiled[8].matches(which)
    }

    public static func asks(_ text: String) -> Bool { read(text) != nil }

    // MARK: which event

    enum Found: Equatable {
        case one(CalendarEvent)
        case several([CalendarEvent])
        case none
        case unclear
    }

    static func find(_ which: String, events: [CalendarEvent], clock: HandsClock) -> Found {
        let coming = events.filter { $0.ends > clock.now && HandsCalendar.title($0.title) != HandsLine.calendarWithheld }
            .sorted { $0.start < $1.start }
        var on = coming
        // Its time and day: "my 9:30 tomorrow", "the 3pm", "lunch on Friday".
        let clockSaid = compiled[8].search(which)
        let daySaid = compiled[5].search(which)?.group(0)?.lowercased()
        if let daySaid, let scope = HandsCalendarAsk.read(daySaid, clock: clock), case .scope(let day) = scope {
            on = on.filter { $0.start < day.end && $0.ends > day.start }
        }
        if let clockSaid {
            let hour = clockSaid.group(4) != nil ? 12 : clockSaid.group(1).flatMap(Int.init) ?? -1
            let minute = clockSaid.group(2).flatMap(Int.init) ?? 0
            let half = clockSaid.group(4) != nil ? "pm" : clockSaid.group(3)
            on = on.filter { event in
                guard !event.isAllDay else { return false }
                let (h, m) = clock.hourMinute(event.start)
                guard m == minute else { return false }
                if hour > 12 || hour == 0 { return h == hour }
                return half.map { h == hour % 12 + ($0 == "pm" ? 12 : 0) } ?? (h % 12 == hour % 12)
            }
        }
        // Its name: every word of it in the title; a word any event has ("appointment") only when the title has it.
        let bare = compiled[9].sub(" ", compiled[5].sub(" ", compiled[8].sub(" ", which)))
        let words = letters(bare)
        if !words.isEmpty {
            func matching(_ want: [String]) -> [CalendarEvent] {
                on.filter { event in
                    let title = letters(HandsCalendar.title(event.title))
                    return want.allSatisfy { w in title.contains { $0 == w || (w.count >= 4 && $0.hasPrefix(w)) } }
                }
            }
            let whole = matching(words)
            let named = words.filter { !compiled[11].matches($0) }
            if whole.isEmpty, named.isEmpty {
                // "my appointment tomorrow": any event of that day; with no day or time named, she can't tell which.
                if daySaid == nil && clockSaid == nil { return on.isEmpty ? .none : .unclear }
            } else {
                on = whole.isEmpty ? matching(named) : whole
            }
        } else if daySaid == nil && clockSaid == nil {
            return .unclear
        }
        if on.isEmpty { return .none }
        // The same event again and again (the gym every day): the next one, named with its day in the read-back.
        if Set(on.map { HandsCalendar.title($0.title).lowercased() }).count == 1, !words.isEmpty { return .one(on[0]) }
        return on.count == 1 ? .one(on[0]) : .several(on)
    }

    private static func letters(_ s: String) -> [String] {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    // MARK: to when

    /// The new start; nil when she cannot read it for sure.
    static func moved(_ event: CalendarEvent, to said: String, clock: HandsClock) -> Date? {
        let to = said.trimmingCharacters(in: .whitespaces)
        guard compiled[7].matches(to), !compiled[10].matches(to) else { return nil }
        let timed = compiled[8].matches(to)
        // "Friday morning" names no hour: she asks for one.
        if compiled[12].matches(to), !timed { return nil }
        if event.isAllDay, timed { return nil }
        var words = to
        // "8 in the evening", "3 in the afternoon": the half of the day as am or pm.
        if timed, let part = compiled[12].search(to)?.group(0) {
            words = compiled[12].sub(" ", words)
            if !HandsPattern(#"\b(?:am|pm)\b|\d(?:am|pm)\b|\bnoon\b|\bmidday\b|\bmidnight\b"#).matches(words) {
                words = HandsPattern(#"\b(\d{1,2}(?::\d{2})?)\b"#).search(words).flatMap { m in
                    m.group(1).map { words.replacingOccurrences(of: $0, with: $0 + (part == "morning" ? "am" : "pm")) }
                } ?? words
            }
        }
        return HandsChange.moved(from: event.start, to: words, clock: clock)
    }

    // MARK: her lines

    public static let unclearLine = "Which event? Say its name or its day and time, like: move the dentist to 4pm."
    public static let unreadable = "I couldn't tell the new time, so I didn't change anything. Say it like: move the dentist to Friday at 4pm."
    public static let sameTime = "It's already at that time, so there's nothing to change."
    public static let timePassed = "That time has already passed, so I didn't change anything. Tell me another day or time."
    public static let passedSince = "That time has passed now, so I didn't change anything."
    public static let allDay = "That one lasts all day, so I can only move it to another day, like: move it to Friday."
    public static let declined = "Okay, I left your calendar as it is."
    /// In a care episode her calendar hands are still: nothing is moved or cancelled then.
    public static let heldLine = "Let's leave your calendar as it is right now. I'm here with you. " + CrisisCard.line
    // What the iPhone answered (EventKitCalendarSource.change).
    public static let notAllowed = "I couldn't change it: Amika has no access to your calendar. You can allow it in the Settings app."
    public static let gone = "I couldn't change it: it isn't on your calendar the way I read it to you any more. Ask me again and I'll look."
    public static let othersOnIt = "I left that one alone: other people are on it, and changing it would write to them. You can change it in the Calendar app."
    public static let readOnly = "I couldn't change it: that calendar doesn't let me. You can change it where it came from."
    public static let notSaved = "I couldn't change it: your iPhone didn't save it, so nothing changed. Please try again."
    public static let unconfirmed = "Your calendar didn't answer, so I don't know if it changed. Please look there before trying again."

    static func noneLine(_ which: String) -> String {
        "I couldn't find that on your calendar in the next \(daysAhead) days, so I didn't change anything."
    }

    static func named(_ e: CalendarEvent, quoted: Bool) -> String {
        let t = HandsCalendar.title(e.title)
        return quoted && t != "busy" ? "\"\(t)\"" : t
    }

    /// "tomorrow at 3pm", "Friday at 12:30pm", "Friday, December 18 at 3pm" (a week or more ahead), "all day Friday".
    static func when(_ date: Date, allDay: Bool, clock: HandsClock) -> String {
        let cal = clock.calendar
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: clock.now), to: cal.startOfDay(for: date)).day ?? 0
        let day = days >= 7 ? clock.format(date, "EEEE, MMMM d") : HandsCalendar.dayWord(date, clock: clock)
        return allDay ? "all day \(day)" : "\(day) at \(HandsCalendar.clockText(date, clock: clock))"
    }

    static func readBack(_ c: CalendarChange, clock: HandsClock, quoted: Bool = false) -> String {
        let was = "\(named(c.event, quoted: quoted)), \(when(c.event.start, allDay: c.event.isAllDay, clock: clock))"
        guard let to = c.to else { return "Take \(was), off your calendar? Say yes to take it off." }
        return "Move \(was), to \(when(to, allDay: c.event.isAllDay, clock: clock))? Say yes to move it."
    }

    // MARK: her reply

    static func reply(_ text: String, source: (any CalendarEventSource)?, clock: HandsClock, careEpisode: Bool) -> HandsReply? {
        guard let ask = read(text) else { return nil }
        if careEpisode {
            var held = HandsReply(text: heldLine, undoable: false)
            held.careHeld = true
            return held
        }
        guard let source else { return HandsReply(text: HandsLine.calendarDenied) }
        switch source.access {
        case .notDetermined: return HandsReply(text: HandsLine.calendarDenied, actions: [.askCalendar])
        case .denied: return HandsReply(text: HandsLine.calendarDenied)
        case .granted: break
        }
        guard let end = clock.calendar.date(byAdding: .day, value: daysAhead, to: clock.now) else { return nil }
        let event: CalendarEvent
        switch find(ask.which, events: source.events(from: clock.now, to: end), clock: clock) {
        case .one(let e): event = e
        case .none: return HandsReply(text: noneLine(ask.which), undoable: false)
        case .unclear: return HandsReply(text: unclearLine, undoable: false)
        case .several(let all):
            func line(_ quoted: Bool) -> String {
                let shown = all.prefix(maxNamed).map { "\(named($0, quoted: quoted)), \(when($0.start, allDay: $0.isAllDay, clock: clock))" }
                let more = all.count - shown.count
                return "Which one: " + shown.joined(separator: "; ") + (more > 0 ? "; or \(more) more" : "") + "? Ask me again with its name or its time."
            }
            return HandsReply(text: line(false), history: line(true), undoable: false)
        }
        var change = CalendarChange(event: event, to: nil)
        if case .move(_, let to) = ask {
            if event.isAllDay, compiled[8].matches(to) { return HandsReply(text: allDay, undoable: false) }
            guard let at = moved(event, to: to, clock: clock) else {
                // A day or a time she can read that has gone by, or one she cannot read: never a guess.
                return HandsReply(text: compiled[7].matches(to) && !compiled[10].matches(to) && !compiled[12].matches(to) ? timePassed : unreadable, undoable: false)
            }
            if at == event.start { return HandsReply(text: sameTime, undoable: false) }
            // No day named, and that hour is gone on its own day: she does not put it on another day by herself.
            if !compiled[5].matches(to), !clock.sameDay(at, event.start) { return HandsReply(text: timePassed, undoable: false) }
            change.to = at
        }
        var reply = HandsReply(text: readBack(change, clock: clock), history: readBack(change, clock: clock, quoted: true), undoable: false)
        reply.proposesChange = change
        return reply
    }

    /// Their yes: the change, unless its new time has passed since she asked.
    static func reply(confirmed c: CalendarChange, clock: HandsClock) -> HandsReply {
        if let to = c.to, !c.event.isAllDay, to <= clock.now { return HandsReply(text: passedSince, undoable: false) }
        func line(_ quoted: Bool) -> String {
            guard let to = c.to else { return "Done: \(named(c.event, quoted: quoted)) is off your calendar." }
            return "Done: \(named(c.event, quoted: quoted)) is now \(when(to, allDay: c.event.isAllDay, clock: clock))."
        }
        return HandsReply(text: line(false), actions: [.changeEvent(c)], history: line(true), undoable: false)
    }
}
