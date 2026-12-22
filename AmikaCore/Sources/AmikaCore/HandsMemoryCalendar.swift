import Foundation

// docs/briefs/her-sense.md part 1: a calendar question she cannot answer from the calendar, answered from what they
// told her. A question about one thing ("when is my dentist appointment?") takes their newest words on it; a question
// about a day or a week lists the dated things they told her for it. Nothing they called off, finished or moved away
// from is ever given: when their newest words say it is over, she says those.

extension HandsMemory {
    /// "at 10am", "at 7:30 pm", "at 10".
    static let clockSaid = HandsPattern(#"\bat\s+(\d{1,2})(?:[:.](\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?(?=\W|$)(?!\s*(?:percent|%))"#)
    /// A thing said to be over.
    static let finished = HandsPattern(#"\b(?:is|are|was|were|it's|that's|all|got|i'm|im|finally|i've|have|just|he's|she's|they're)\s+(?:\w+\s+)?(?:done|over|finished|behind me|sorted|completed|submitted|signed off)\b|\b(?:done with|finished|handed in|turned in|wrapped up|went (?:well|great|fine|okay|ok|badly|alright)|no longer (?:have|need|going)|don't (?:have|need) to)\b|^\s*(?:\w+\s+){1,3}done\b"#)
    /// A thing called off.
    static let settledOff = HandsPattern(#"\b(?:cancell?ed|cancell?ing|called (?:it )?off|scrapped|not happening|isn't happening|won't happen|is off|it's off|fell through|postponed|not going|can't make it|bailed)\b"#)
    static let sharesWeek = HandsPattern(#"\b(this|next|the rest of (?:the|this)) week\b|\bweek\b"#)

    /// Words of a calendar question that name nothing of theirs.
    static let calendarWords = MemoryRules.stems("calendar schedule agenda diary plans plan planned event events appointment appointments meeting meetings anything something thing things left coming going happening free busy booked available day days week weeks weekend month today tonight tomorrow morning afternoon evening night monday tuesday wednesday thursday friday saturday sunday when what whats time do have got is are my any on in at the this next rest show tell check look see read list up for me know please amika noon midday hour hours whole all")
    /// Of those, a word that still names a kind of thing when it is all they said ("when is my appointment?").
    static let genericThings = MemoryRules.stems("appointment appointments meeting meetings event events")

    /// What they told her that answers a calendar question, or nil when they told her nothing of it.
    func calendarAnswer(_ text: String, clock: HandsClock) -> String? {
        let words = MemoryRules.stems(HandsReminder.clockWords(MemoryRules.straight(text)).replacingOccurrences(of: #"\d+"#, with: " ", options: .regularExpression))
        let subject = words.subtracting(Self.calendarWords).filter { $0.contains(where: \.isLetter) }
        if !subject.isEmpty { return thingAnswer(subject, clock: clock) }
        if let generic = Optional(words.intersection(Self.genericThings)), !generic.isEmpty, Self.oneThing.matches(text) {
            return thingAnswer(generic, clock: clock)
        }
        return dayAnswer(text, clock: clock)
    }

    static let oneThing = HandsPattern(#"\b(?:when(?:'s|s)?|what time(?:'s)?)\b.*\bmy\b"#)

    // MARK: one thing

    private func thingAnswer(_ subject: Set<String>, clock: HandsClock) -> String? {
        let about = rows.filter { subject.isSubset(of: MemoryRules.stems($0.text)) }
        guard let newest = about.last else { return nil }
        // Their newest words close it ("The dentist is done."): those are the answer, never the day it had.
        if let closed = about.last(where: { Self.closes($0.text) }) {
            if !about.contains(where: { $0.at > closed.at && Self.day($0) != nil }) { return quote(closed, clock: clock) }
        }
        guard let dated = about.last(where: { Self.day($0) != nil }), let day = Self.day(dated) else { return quote(newest, clock: clock) }
        // The hour from the newest row that gives one, no older than their last move of it.
        let since = about.last { SpeaksFirstGate.found(SpeaksFirstOpening.moved, $0.text) }?.at ?? -.infinity
        let hour = about.last { $0.at >= since && Self.day($0) == day && Self.hour($0.text) != nil }.flatMap { Self.hour($0.text) }
        // "by Thursday" is a day it is due, not a day it is on: her line keeps their words.
        guard !Self.due.matches(dated.text), let said = Self.dayPhrase(day, clock: clock) else { return quote(dated, clock: clock) }
        return "You told me " + (said.past ? "it was " : "") + said.words + (hour.map { " " + $0 } ?? "") + "."
    }

    static let due = HandsPattern(#"\b(?:by|until|till|before|after|since)\s+(?:the\s+)?(?:end|monday|tuesday|wednesday|thursday|friday|saturday|sunday|tomorrow|tonight|next|this|noon|\d)"#)

    static func closes(_ text: String) -> Bool { let t = MemoryRules.straight(text); return finished.matches(t) || settledOff.matches(t) }

    static func day(_ row: Row) -> MemoryDay? { row.eventOn.flatMap { $0.isEmpty ? nil : MemoryDay.fromISO($0) } }

    /// "at 10am", as they said it; nil when they gave no clock time.
    static func hour(_ text: String) -> String? {
        guard let m = clockSaid.search(HandsReminder.clockWords(MemoryRules.straight(text))), let h = m.group(1).flatMap({ Int($0) }), h <= 23 else { return nil }
        let minutes = m.group(2).map { ":" + $0 } ?? ""
        let half = (m.group(3) ?? "").lowercased().replacingOccurrences(of: ".", with: "")
        return "at \(h)\(minutes)\(half)"
    }

    static func dayPhrase(_ day: MemoryDay, clock: HandsClock) -> (words: String, past: Bool)? {
        let today = SpeaksFirstOpening.iso(clock.now.timeIntervalSince1970, clock.calendar)
        guard let from = MemoryDay.fromISO(today), let name = SpeaksFirstOpening.weekday(day.iso) else { return nil }
        let date = "\(day.monthName.prefix(1).uppercased() + day.monthName.dropFirst()) \(day.day)"
        switch day.ordinal - from.ordinal {
        case 0: return ("today", false)
        case 1: return ("tomorrow", false)
        case 2...6: return (name, false)
        case -1: return ("yesterday", true)
        case -6 ... -2: return ("on \(name)", true)
        case 7...: return ("\(name), \(date)", false)
        default: return ("on \(name), \(date)", true)
        }
    }

    // MARK: a day, or a week

    /// The dated things they told her for the span asked about, their own words, the soonest day first.
    private func dayAnswer(_ text: String, clock: HandsClock) -> String? {
        guard let span = Self.span(text, clock: clock) else { return nil }
        let names = Set(people.flatMap { MemoryRules.stems($0.name) }).union(named.keys.flatMap { MemoryRules.stems($0) })
        func topic(_ t: String) -> Set<String> { MemoryRules.topic(t).subtracting(Self.genericThings).subtracting(["move", "cancel", "change", "today", "want"]) }
        func thing(_ t: String) -> Set<String> { topic(t).subtracting(names) }
        var kept: [Row] = []
        for (i, row) in rows.enumerated() {
            guard let day = Self.day(row), span.contains(day.iso), !Self.finished.matches(MemoryRules.straight(row.text)) else { continue }
            let later = rows[(i + 1)...]
            // Called off since, by the thing or by the person it was with; or finished since; or said again later (the
            // newest words on it stand, whatever day they give).
            if later.contains(where: { Self.settledOff.matches(MemoryRules.straight($0.text)) && !topic($0.text).isDisjoint(with: topic(row.text)) }) { continue }
            if later.contains(where: { Self.finished.matches(MemoryRules.straight($0.text)) && !thing($0.text).isDisjoint(with: thing(row.text)) }) { continue }
            if later.contains(where: { Self.day($0) != nil && !thing($0.text).isDisjoint(with: thing(row.text)) }) { continue }
            kept.append(row)
        }
        guard !kept.isEmpty else { return nil }
        let order = kept.enumerated().sorted { ($0.element.eventOn ?? "", $0.offset) < ($1.element.eventOn ?? "", $1.offset) }.map(\.element)
        return order.prefix(Self.mostListed).enumerated().map { i, row in quote(row, clock: clock, again: i > 0) }.joined(separator: " ")
    }

    /// At most this many of their rows in one answer.
    static let mostListed = 3

    /// The ISO days the question asks about: the day it names, the rest of the week, the next one, or today and tomorrow.
    static func span(_ text: String, clock: HandsClock) -> ClosedRange<String>? {
        func iso(_ d: Date) -> String { SpeaksFirstOpening.iso(d.timeIntervalSince1970, clock.calendar) }
        guard let today = MemoryDay.fromISO(iso(clock.now)) else { return nil }
        let toSunday = (7 - today.ordinal % 7) % 7  // ordinal 1 was a Monday
        if case .scope(let scope)? = HandsCalendarAsk.read(text, clock: clock) {
            return iso(scope.start)...max(iso(scope.start), iso(scope.end.addingTimeInterval(-1)))
        }
        if let m = sharesWeek.search(text) {
            if m.group(1)?.lowercased() == "next" { return today.adding(days: toSunday + 1).iso...today.adding(days: toSunday + 7).iso }
            return today.iso...today.adding(days: toSunday == 0 ? 7 : toSunday).iso  // on a Sunday, the one coming
        }
        return today.iso...today.adding(days: 1).iso
    }

    // MARK: the hands' replies

    /// A calendar reply with what they told her first. `reply`: what the calendar gave. A calendar she cannot read, or
    /// one that holds nothing for what they asked, gets their own words before it; any other stands as it is.
    func withCalendar(_ reply: HandsReply, text: String, clock: HandsClock) -> HandsReply {
        let denied = reply.text == HandsLine.calendarDenied
        let nothing = reply.text == HandsLine.calendarEmpty || reply.text.hasPrefix(HandsCalendarAsk.nothingLead)
        guard denied || nothing, let known = calendarAnswer(text, clock: clock) else { return reply }
        var out = reply
        out.text = known + " " + (denied ? HandsLine.calendarUnchecked : reply.text)
        out.history = nil
        return out
    }
}
