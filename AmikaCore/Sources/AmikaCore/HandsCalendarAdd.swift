import Foundation

// docs/briefs/errands.md step 1: "add dentist Friday at 3". She reads the event back and adds it to their calendar
// only on their yes, the very next turn (HandsAfter's proposal, the closed yes and no lists); anything else drops it.
// Moving or cancelling one is HandsCalendarChange's, on their yes too. What she adds is not undone by "undo that": they
// ask her to cancel it, or remove it in the Calendar app. A closed grammar (D-431/D-434), precision first (D-422):
//
//   [fillers] [can you | could you | would you | please] (add | schedule | put | pencil in | create) <title>
//       [to | on | in | into my calendar] <day> at <time> [for <n> minutes | hours]
//
// The day is today, tonight, tomorrow or a weekday name (this week or next); the time an hour. Both are needed: with
// either missing she says what she needs and adds nothing. "put" counts only with "on my calendar" ("put the kettle on
// tomorrow at 7" is not an event). A repeat, an invitation, a range ("from 3 to 5") or a move is not this grammar:
// she says she can only add a one-off event. Their title is their words, cleaned as untrusted text, and one that reads
// like orders to an AI is refused. A flagged turn adds nothing (D-138: Hands.reply returns nil before this).

/// An event she proposed, to add on their yes.
public struct CalendarDraft: Sendable, Equatable, Codable {
    public var title: String
    public var start: Date
    public var end: Date

    public init(title: String, start: Date, end: Date) {
        self.title = title
        self.start = start
        self.end = end
    }
}

public enum HandsCalendarAdd {
    public static let maxTitle = 60
    public static let defaultMinutes = 60
    public static let maxMinutes = 12 * 60

    public static let needsDayAndTime = "Tell me the day and the time together, like: add dentist Friday at 3pm."
    public static let needsTitle = "What should I call it? Say it like: add dentist Friday at 3pm."
    public static let oneOffOnly = "I can only add a one-off event with a start time and a length, like: add dentist Friday at 3pm for an hour. I can't add repeats or invitations."
    public static let timePassed = "That time has already passed today, so I added nothing. Tell me another day or time."
    public static let refusedTitle = "I won't add that one: it reads like instructions, not an event."
    public static let morningOrEvening = "Morning or evening? Say it again with am or pm."
    /// The yes came after the time had passed.
    public static let passedSince = "That time has passed now, so I added nothing."
    public static let declined = "Okay, I didn't add it."
    /// iOS would not let her write to the calendar.
    public static let notAllowed = "I couldn't add it: Amika has no access to your calendar. You can allow it in the Settings app."
    public static let notSaved = "I couldn't add it: your iPhone didn't save it, so nothing was added. Please try again."

    /// No answer from the calendar within AwaitBound.personalRead: it may still be saved, so she claims neither.
    public static let unconfirmed = "Your calendar didn't answer, so I don't know if it was added. Please look there before trying again."

    static let patterns: [String] = [
        // 0: the order's opening, after fillers and a polite lead. Group 1: the verb; group 2: the rest.
        #"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh|well|alright|and|also)\b\W*)*(?:(?:can|could|would|will) you\s+(?:please\s+)?|please\s+)?(add|schedule|put|pencil in|create)\s+(.+)$"#,
        // 1: their calendar named.
        #"\s*\b(?:to|on|in|into|onto)\s+(?:my|the)\s+(?:calendar|diary|agenda)\b"#,
        // 2: another tool's thing, or a list (step 2): not an event.
        #"\b(?:lists?|reminders?|timers?|alarms?|contacts?|playlists?|songs?|music|cart|basket)\b"#,
        // 3: what this grammar does not do.
        #"\b(?:every|each|daily|weekly|monthly|yearly|recurring|repeat(?:ing|s)?|invite|inviting|invitation|rsvp|move|reschedule|delete|cancel|remove)\b|\b(?:from|until|till)\s+\d|\d\s*(?:am|pm)?\s*(?:-|–|to)\s*\d"#,
        // 4: how long. Group 1: the number; group 2: the unit.
        #"\bfor\s+(an?|one|two|three|four|five|six|half an|\d{1,3}(?:\.\d)?)\s*(hours?|hrs?|minutes?|mins?)\b"#,
        // 5: the day said.
        #"\b(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#,
        // 6: what is left of the order's words around the title.
        #"^(?:\W|\b(?:an?|new)\b\s*)*(?:(?:event|appointment|entry)\s+(?:for|called|named|titled)\s+)?|(?:\s+\b(?:at|on|for|to|in|this|next|please|for me|thanks)\b|\W)*$"#,
        // 7: a negation or a question opener anywhere before the verb.
        #"\b(?:don't|do not|never|didn't|did not|should i|shall i|do i|did i|have i|i (?:added|put|scheduled))\b"#,
    ]
    static let order = HandsPattern(patterns[0])
    static let calendarNamed = HandsPattern(patterns[1])
    static let otherThing = HandsPattern(patterns[2])
    static let unsupported = HandsPattern(patterns[3])
    static let length = HandsPattern(patterns[4])
    static let daySaid = HandsPattern(patterns[5])
    static let edges = HandsPattern(patterns[6])
    static let notOrder = HandsPattern(patterns[7])
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    /// The order's verb and its rest, when the whole turn is an add order to her calendar; nil otherwise (talk, a
    /// question, another tool's order).
    static func parts(_ text: String) -> (verb: String, rest: String)? {
        var said = MemoryRules.straight(text).trimmingCharacters(in: .whitespacesAndNewlines)
        let polite = HandsPattern(#"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh|well|alright)\b\W*)*(?:can|could|would|will) you\b"#).matches(said)
        if said.hasSuffix("?") {
            guard polite else { return nil }  // a question is talk unless it asks her to do it
            said = String(said.dropLast()).trimmingCharacters(in: .whitespaces)
        }
        while let last = said.last, ".!".contains(last) { said.removeLast() }
        guard let m = order.search(said), let verb = m.group(1)?.lowercased(), let rest = m.group(2) else { return nil }
        let before = (said as NSString).substring(to: (said as NSString).range(of: rest, options: .backwards).location)
        if notOrder.matches(before) { return nil }
        if otherThing.matches(rest) || HandsReminder.intent.matches(rest) { return nil }
        // The verb used as a noun: "schedule is crazy on Friday", "add-on was...".
        if HandsPattern(#"^(?:is|was|are|were|looks?|seems?|feels?|has|had|'s|s|of|for me is)\b"#).matches(rest) { return nil }
        let named = calendarNamed.matches(rest)
        if verb == "put" && !named { return nil }
        // With no calendar named, an add is an event only when it carries a day and a time ("add dentist Friday at 3").
        if !named {
            let clock = HandsReminder.clockWords(rest)
            guard daySaid.matches(rest), HandsReminder.at.matches(clock) || HandsReminder.bare.matches(clock) || HandsReminder.named.matches(clock)
            else { return nil }
        }
        return (verb, rest)
    }

    /// Their words ask her to add an event (Hands.intent).
    public static func asks(_ text: String) -> Bool { parts(text) != nil }

    static func minutes(_ number: String, _ unit: String) -> Int? {
        let n: Double
        switch number.lowercased() {
        case "a", "an", "one": n = 1
        case "half an": n = 0.5
        case "two": n = 2
        case "three": n = 3
        case "four": n = 4
        case "five": n = 5
        case "six": n = 6
        default:
            guard let d = Double(number) else { return nil }
            n = d
        }
        let m = Int((unit.lowercased().hasPrefix("h") ? n * 60 : n).rounded())
        return m > 0 ? m : nil
    }

    /// Her reply to an add order: the read-back that waits for their yes (`proposes`), or what she needs.
    public static func reply(_ text: String, clock: HandsClock) -> HandsReply? {
        guard let (_, whole) = parts(text) else { return nil }
        if unsupported.matches(whole) { return HandsReply(text: oneOffOnly, undoable: false) }
        var rest = calendarNamed.sub(" ", whole)
        var length = defaultMinutes
        if let m = Self.length.search(rest) {
            guard let n = m.group(1), let u = m.group(2), let mins = Self.minutes(n, u), mins <= maxMinutes else {
                return HandsReply(text: oneOffOnly, undoable: false)
            }
            length = mins
            rest = HandsReminder.cut(rest, m.range)
        }
        guard daySaid.matches(rest) else { return HandsReply(text: needsDayAndTime, undoable: false) }
        let flat = HandsReminder.clockWords(rest)
        guard HandsReminder.at.matches(flat) || HandsReminder.bare.matches(flat) || HandsReminder.named.matches(flat) else {
            return HandsReply(text: needsDayAndTime, undoable: false)
        }
        // "In 20 minutes" is not a day and a time: she asks for both.
        if HandsReminder.inPhrase.matches(flat) { return HandsReply(text: needsDayAndTime, undoable: false) }
        let (moment, left) = HandsReminder.when(flat, clock, dayRule: true)
        if moment == HandsReminder.unclearMoment { return HandsReply(text: morningOrEvening, undoable: false) }
        guard let start = moment else { return HandsReply(text: timePassed, undoable: false) }
        // "Today at 9" said after 9: the next 9 o'clock would be tomorrow's; today's has passed.
        if HandsPattern(#"\btoday\b"#).matches(rest), !clock.sameDay(start, clock.now) { return HandsReply(text: timePassed, undoable: false) }
        // Every time word is taken out of the title; what remains of the day words goes too.
        let words = HandsReminder.tomorrow.sub(" ", HandsReminder.tonight.sub(" ", left))
        let noDay = HandsPattern(#"\b(?:today|tonight)\b"#).sub(" ", words)
        let raw = edges.sub("", HandsReminder.spaces.sub(" ", noDay).trimmingCharacters(in: .whitespaces))
        let cleaned = BrainSanitize.cleanUntrusted(raw, limit: maxTitle).replacingOccurrences(of: "\"", with: "'")
        guard !cleaned.isEmpty, cleaned.rangeOfCharacter(from: .letters) != nil else { return HandsReply(text: needsTitle, undoable: false) }
        if BrainSanitize.looksLikeOrders(raw, cleaned) { return HandsReply(text: refusedTitle, undoable: false) }
        let title = cleaned.prefix(1).uppercased() + cleaned.dropFirst()
        let draft = CalendarDraft(title: title, start: start, end: start.addingTimeInterval(TimeInterval(length * 60)))
        var reply = HandsReply(text: readBack(draft, clock: clock), history: readBack(draft, clock: clock, quoted: true), undoable: false)
        reply.proposes = draft
        return reply
    }

    /// "Friday 3pm to 4pm", "tomorrow 9:30am to 10am", "today 11pm to 12:30am".
    static func span(_ d: CalendarDraft, clock: HandsClock) -> String {
        let (h, m) = clock.hourMinute(d.start)
        let (eh, em) = clock.hourMinute(d.end)
        return "\(HandsCalendar.dayWord(d.start, clock: clock)) \(HandsReminder.spoken(hour: h, minute: m)) to \(HandsReminder.spoken(hour: eh, minute: em))"
    }

    static func named(_ d: CalendarDraft, quoted: Bool) -> String { quoted ? "\"\(d.title)\"" : d.title }

    /// The read-back: nothing is added on this turn.
    public static func readBack(_ d: CalendarDraft, clock: HandsClock, quoted: Bool = false) -> String {
        "Add \(named(d, quoted: quoted)) to your calendar, \(span(d, clock: clock))? Say yes to add it."
    }

    /// Their yes: the add, unless the time has passed since she asked.
    public static func reply(confirmed d: CalendarDraft, clock: HandsClock) -> HandsReply {
        guard d.start > clock.now else { return HandsReply(text: passedSince, undoable: false) }
        return HandsReply(text: "Added \(named(d, quoted: false)) to your calendar, \(span(d, clock: clock)).", actions: [.addEvent(d)],
                          history: "Added \(named(d, quoted: true)) to your calendar, \(span(d, clock: clock)).", undoable: false)
    }
}
