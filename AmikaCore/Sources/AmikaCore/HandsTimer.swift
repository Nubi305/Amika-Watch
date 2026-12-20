import Foundation

// docs/briefs/phone-hands.md part 2: timers and alarms on the iPhone (AlarmKit where iOS has it, else a notification:
// AmikaPhone/Services/PhoneHands.swift), and listing and cancelling what she booked. The times are read like the
// Bridge reads a reminder's (HandsReminder.when), so "at 7", "tomorrow at 6:30am" and "in 8 hours" mean the same.

public enum HandsTimer {
    public static let cannotTimer = "I can't set that timer yet. Tell me how long, like 10 minutes."
    public static let cannotAlarm = "I can't set that alarm yet. Tell me a time today or tomorrow, like 7am."
    /// A timer longer than a day is not a timer.
    public static let maxTimer: TimeInterval = 24 * 3600
    /// What a list says one by one; the rest are counted.
    public static let listed = 5

    static let patterns: [String] = [
        #"\b(set|start|put on|make|give me|run|begin)\b[^.?!]*\btimers?\b"#,
        #"\btimers?\s+(for|of|on)\b"#,
        #"\b(seconds?|secs?|minutes?|mins?|hours?|hrs?)\s+(?:[a-z][\w'-]*\s+){0,2}timers?\b"#,
        #"^\W*timers?\b"#,
        HandsReminder.num.replacingOccurrences(of: "|half an)", with: "|half an|half a)") + #"\s*(?:-\s*)?(seconds?|secs?|minutes?|mins?|hours?|hrs?)\b(\s+and\s+a\s+half)?"#,
        #"\b(set|make|put|create|add|need|want|start)\b[^.?!]*\balarms?\b|\bwake me(?: up)?\b|\balarms?\s+(for|at)\b"#,
        #"\b(how long|how much time|time left|left on|is (?:my|the|an?) (?:timer|alarm)|when (?:is|does|will)|what time)\b"#,
        #"\b(all|every|everything|both)\b"#,
        #"\b(weekend|next (?:week|month|year)|in (?:a|\d+) (?:days?|weeks?|months?)|every (?:day|morning|night|week|weekday|weekend|monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?|each (?:day|morning|night|week)|weekdays|weekends|daily|nightly|repeat(?:ing|s)?|recurring)\b"#,
        #"\b(?:every (?:day|morning|night|evening|week|weekday|weekend|monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?|each (?:day|morning|night|week)|(?:on )?weekdays|(?:on )?weekends|daily|nightly|repeat(?:ing|s)?|recurring)\b"#,
    ]
    static let setTimer = HandsPattern(patterns[0])
    static let timerFor = HandsPattern(patterns[1])
    static let unitTimer = HandsPattern(patterns[2])
    static let bareTimer = HandsPattern(patterns[3])
    static let duration = HandsPattern(patterns[4])
    static let setAlarm = HandsPattern(patterns[5])
    static let asksLeft = HandsPattern(patterns[6])
    static let all = HandsPattern(patterns[7])
    static let otherDay = HandsPattern(patterns[8])
    static let repeats = HandsPattern(patterns[9])

    static func asksForTimer(_ text: String) -> Bool {
        setTimer.matches(text) || timerFor.matches(text) || unitTimer.matches(text) || bareTimer.matches(text)
    }

    static func asksForAlarm(_ text: String) -> Bool { setAlarm.matches(text) }

    /// "How long is left on my timer?", "When is my alarm?": a question about what is set, not a new one.
    static func asksAbout(_ text: String) -> Bool { asksLeft.matches(text) }

    /// Every "<number> <unit>" in their words, added up: "1 hour and 30 minutes", "an hour and a half", "90 seconds".
    public static func seconds(in said: String) -> TimeInterval? {
        let text = durationWords(said)
        let ns = text as NSString
        guard let regex = duration.regex else { return nil }
        var total: TimeInterval = 0
        var found = false
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let word = ns.substring(with: m.range(at: 1)).lowercased()
            let unit = ns.substring(with: m.range(at: 2)).lowercased()
            guard let amount = word == "half a" ? 0.5 : HandsReminder.number(word) else { continue }
            let scale: TimeInterval = unit.hasPrefix("h") ? 3600 : unit.hasPrefix("m") ? 60 : 1
            let half = m.range(at: 3).location != NSNotFound ? 0.5 : 0
            total += (amount + half) * scale
            found = true
        }
        return found ? total : nil
    }

    /// Review-48 re-check: a timer's length in the short forms ("1h30", "1h", "2 and a half hours", "1:30") as the
    /// words `duration` reads. "1:30" with no am or pm is hours and minutes, and her line says it back in words
    /// ("1 hour and 30 minutes"), so a minute and a half is easy to correct.
    static let shortHour = HandsPattern(#"\b(\d{1,2})\s*h(?:rs?)?\b(?!\s*\d)"#)
    static let halfUnit = HandsPattern(#"\b"# + HandsReminder.num + #"\s+and\s+a\s+half\s+(hours?|hrs?|minutes?|mins?)\b"#)
    static let colonLength = HandsPattern(#"(?<![:\d])\b(\d{1,2}):([0-5]\d)\b(?!\s*(?:a\.?m|p\.?m|o'?clock))"#)

    static func durationWords(_ said: String) -> String {
        var out = HandsReminder.rewrite(said, HandsReminder.shortHours) { m in "\(m.group(1)!) hours \(m.group(2)!) minutes" }
        out = HandsReminder.rewrite(out, shortHour) { m in "\(m.group(1)!) hours" }
        out = HandsReminder.rewrite(out, halfUnit) { m in "\(m.group(1)!) \(m.group(2)!) and a half" }
        out = HandsReminder.rewrite(out, colonLength) { m in "\(m.group(1)!) hours \(m.group(2)!) minutes" }
        return out
    }

    /// "10 minutes", "1 hour 30 minutes", "45 seconds".
    public static func spokenDuration(_ seconds: TimeInterval) -> String {
        let whole = Int(seconds.rounded())
        let h = whole / 3600, m = (whole % 3600) / 60, s = whole % 60
        func unit(_ n: Int, _ name: String) -> String { "\(n) \(name)\(n == 1 ? "" : "s")" }
        var parts: [String] = []
        if h > 0 { parts.append(unit(h, "hour")) }
        if m > 0 { parts.append(unit(m, "minute")) }
        if s > 0 && h == 0 { parts.append(unit(s, "second")) }
        return parts.isEmpty ? unit(0, "second") : parts.joined(separator: " ")
    }

    /// "at 4pm", "tomorrow at 9:30am", "on Thursday at 7am": the reminder's words.
    public static func spokenWhen(_ date: Date, clock: HandsClock) -> String {
        let (h, m) = clock.hourMinute(date)
        let at = "at \(HandsReminder.spoken(hour: h, minute: m))"
        let cal = clock.calendar
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: clock.now), to: cal.startOfDay(for: date)).day ?? 0
        switch days {
        case 0: return at
        case 1: return "tomorrow \(at)"
        default: return "on \(clock.format(date, "EEEE")) \(at)"
        }
    }

    /// A name they gave, and no other time or length left (round 24-a): she asks, never guesses.
    static func askTime(_ kind: HandsBooking.Kind, name: String) -> String {
        kind == .timer
            ? "I didn't start it: I took \"\(name)\" as the timer's name, so how long should it run? Say it with the time, like: a timer called \(name) for 10 minutes."
            : "I didn't set it: I took \"\(name)\" as the alarm's name, so what time should it go off? Say it with the time, like: an alarm called \(name) at 7am."
    }

    static func timer(_ said: String, clock: HandsClock, id: String) -> HandsReply {
        // A name they gave by "called" or in quotes is never the duration (round 24-a).
        let labelled = HandsNames.labelled(said)
        let text = labelled?.rest ?? said
        guard let seconds = seconds(in: text), seconds >= 1, seconds <= maxTimer else {
            if let labelled { return HandsReply(text: askTime(.timer, name: labelled.name)) }
            return HandsReply(text: cannotTimer)
        }
        // Their name for it, kept (round 6): "a pasta timer", "a timer for the eggs".
        let name = labelled?.name ?? HandsNames.name(in: text)
        let booking = HandsBooking(id: id, kind: .timer, fireAt: clock.now.addingTimeInterval(seconds).timeIntervalSince1970,
                                   text: name.map { "Your \($0) timer is done." } ?? "Your \(spokenDuration(seconds)) timer is done.",
                                   name: name, lasts: seconds)
        let which = name.map { "\($0) timer" } ?? "timer"
        return HandsReply(text: "Okay. Your \(which) for \(spokenDuration(seconds)) starts now.", actions: [.book(booking)],
                          ifBookingFails: HandsLine.notAllowed)
    }

    /// A wake-up with no am or pm (round 6): "At six thirty wake me up" asked at 2pm is 6:30 tomorrow morning, not
    /// tonight. A plain alarm keeps the next time the hour comes ("an alarm at 4 to take the bread out"); her line
    /// always says the day and am or pm, so they can correct it.
    static let wakeWord = HandsPattern(#"\b(?:wake|waking|get me up|wake-?up)\b"#)
    static let saysHalfDay = HandsPattern(#"\d\s*[ap]\.?m\b|\b(?:[ap]\.m\.?|tonight|evening|afternoon|night|noon|midnight|midday|morning)\b|\b(?:1[3-9]|2[0-3]):\d{2}\b|\bin\s+\S+(?:\s+\S+)?\s+(?:hours?|hrs?|minutes?|mins?)\b"#)
    public static let cannotRepeat = "I can't set a repeating alarm yet. I can set one for a single time, like tomorrow at 6am."

    static func alarm(_ said: String, clock: HandsClock, id: String) -> HandsReply {
        // A name they gave by "called" or in quotes is never the time or the day (round 24-a).
        let labelled = HandsNames.labelled(said)
        let unlabelled = labelled?.rest ?? said
        // "get me up at seven", "set a wake-up for five" (round 18): as "wake me up at ...".
        let text = HandsNames.wakeOrder(unlabelled) ?? unlabelled
        // A repeating alarm she cannot set (round 5): never a one-off that seems to repeat.
        guard !repeats.matches(text) else { return HandsReply(text: cannotRepeat) }
        // A day she cannot book ("next week at 7"): not tonight's 7pm instead. Weekdays she can.
        guard !otherDay.matches(text) else { return HandsReply(text: cannotAlarm) }
        let words = HandsReminder.clockWords(text)
        var (moment, rest) = HandsReminder.when(words, clock)
        // "at 5:30 in the morning": the morning, as a wake-up is (round 24-a's lines).
        let inTheMorning = HandsPattern(#"\b(?:in the|this|tomorrow|tmrw) morning\b"#).matches(words)
            && !HandsPattern(#"\d\s*p\.?m\b|\bp\.m\b|\b(?:tonight|evening|afternoon|night)\b"#).matches(words)
        if let m = moment, (wakeWord.matches(text) && !saysHalfDay.matches(words)) || inTheMorning {
            let (h, mi) = clock.hourMinute(m)
            if h >= 13 {
                let cal = clock.calendar
                let day = cal.dateComponents([.day], from: cal.startOfDay(for: clock.now), to: cal.startOfDay(for: m)).day ?? 0
                if let same = clock.wall(daysAhead: day, hour: h - 12, minute: mi) {
                    moment = same > clock.now ? same : clock.wall(daysAhead: day + 1, hour: h - 12, minute: mi)
                }
            }
        }
        guard let moment, moment > clock.now, moment.timeIntervalSince(clock.now) <= HandsReminder.maxAhead else {
            if let labelled, moment == nil { return HandsReply(text: askTime(.alarm, name: labelled.name)) }
            return HandsReply(text: cannotAlarm)
        }
        let what = HandsReminder.what(rest).what
        let name = labelled?.name ?? HandsNames.name(in: text)
        let label = name ?? (what == HandsReminder.defaultText || setAlarm.matches(what) ? "Alarm" : String(what.prefix(60)))
        let booking = HandsBooking(id: id, kind: .alarm, fireAt: moment.timeIntervalSince1970, text: label, name: name)
        let when = spokenWhen(moment, clock: clock).replacingOccurrences(of: #"^(?:at|on) "#, with: "", options: .regularExpression)
        let which = name.map { "Your \($0) alarm is" } ?? "Alarm"
        return HandsReply(text: "Okay. \(which) set for \(when).", actions: [.book(booking)], ifBookingFails: HandsLine.alarmNotAllowed)
    }

    /// One booking as she says it in a list.
    static func item(_ b: HandsBooking, clock: HandsClock) -> String {
        let at = Date(timeIntervalSince1970: b.fireAt)
        switch b.kind {
        case .reminder:
            let what = b.text == HandsReminder.defaultText ? "" : ": \(HandsReminder.you(b.text))"
            return spokenWhen(at, clock: clock) + what
        case .timer:
            let left = "\(spokenDuration(max(1, (at.timeIntervalSince(clock.now) / 60).rounded(.up) * 60))) left"
            return b.name.map { "\($0): \(left)" } ?? left
        case .alarm: return b.name.map { "\($0) \(spokenWhen(at, clock: clock))" } ?? spokenWhen(at, clock: clock)
        }
    }

    static func joined(_ items: [String]) -> String {
        let shown = items.prefix(listed).joined(separator: "; ")
        return items.count > listed ? "\(shown); and \(items.count - listed) more" : shown
    }

    static func noun(_ kind: HandsBooking.Kind, _ n: Int) -> String {
        n == 1 ? kind.rawValue : kind.rawValue + "s"
    }

    /// "You have 2 reminders: at 4pm: stretch; tomorrow at 9am: take your pills."
    public static func list(_ pending: [HandsBooking], clock: HandsClock) -> String {
        guard let kind = pending.first?.kind else { return HandsLine.noReminders }
        let items = pending.map { item($0, clock: clock) }
        if pending.count == 1 {
            switch kind {
            case .reminder: return "You have one reminder, \(items[0])."
            case .timer:
                guard let name = pending[0].name else { return "Your timer has \(items[0])." }
                return "Your \(name) timer has \(items[0].dropFirst(name.count + 2))."
            case .alarm:
                let when = spokenWhen(Date(timeIntervalSince1970: pending[0].fireAt), clock: clock)
                    .replacingOccurrences(of: #"^(?:at|on) "#, with: "", options: .regularExpression)
                return "Your \(pending[0].name.map { "\($0) " } ?? "")alarm is set for \(when)."
            }
        }
        return "You have \(pending.count) \(noun(kind, pending.count)): \(joined(items))."
    }

    static func none(_ kind: HandsBooking.Kind) -> String {
        switch kind {
        case .reminder: HandsLine.noReminders
        case .timer: HandsLine.noTimers
        case .alarm: HandsLine.noAlarms
        }
    }

    /// Cancel (D-434, round 22): she acts only when the WHOLE of what they said parses as one cancel order in a closed
    /// grammar (HandsCancelParse.order) with nothing left over; anything else cancels nothing, and she lists them and
    /// asks which. What the order names (a name, a time, a day, a part of the day, a reminder's words) picks exactly;
    /// a name by its words, never a part of one.
    /// `spoken`: on their answer to "Which one should I cancel?", the ids she listed, in the order she said them;
    /// `pending` is then only those still set, in that order, and nothing outside them is ever cancelled (round 18-a).
    /// That turn is read whole by HandsCancelParse.answer: a selection acts; what holds a selector and more makes her ask
    /// again (once, `mayAskAgain`); anything else is not their answer: nil, and the turn is her mind's.
    static func cancel(_ said: String, kind: HandsBooking.Kind, pending: [HandsBooking], clock: HandsClock,
                       spoken: HandsListed? = nil) -> HandsReply? {
        if let spoken { return answer(said, kind: kind, pending: pending, clock: clock, spoken: spoken) }
        guard !pending.isEmpty else { return HandsReply(text: none(kind)) }
        let text = HandsNames.spelledBeforeNoun(MemoryRules.straight(said))
        if asksAbout(text) && !Hands.cancel.matches(text) { return HandsReply(text: list(pending, clock: clock)) }
        let many = "You have \(pending.count) \(noun(kind, pending.count))"
        // Round 26 (D-431): only a whole order in the closed grammar lists and asks; anything else that mentions a
        // cancel (a report, a "maybe someday", a question in words we have no list for) is her mind's, and nothing waits.
        guard let p = HandsCancelParse.order(HandsCancelParse.words(said), kind: kind, known: pending, clock: clock) else {
            return nil
        }
        let listed = "\(many): \(joined(pending.map { item($0, clock: clock) }))."
        var what = p.unknown + p.names
        if let part = p.part, part.said != "tonight" { what.append(part.said) }
        var when: [String] = []
        if let t = p.time { when.append(t.spoken) }
        if let d = p.day { when.append(d.said) }
        let thing = ((what + [kind.rawValue]).joined(separator: " ") + (p.text.map { " \(p.textSaid) \($0)" } ?? ""))
        // A word before the noun that is no name of theirs: "the swimming alarm" (none like that).
        if !p.unknown.isEmpty { return HandsReply(text: "You have no \(([thing] + when).joined(separator: " ")). " + listed) }
        let chosen = p.filters ? pending.filter { p.keeps($0, clock: clock) } : pending
        if p.filters, chosen.isEmpty { return HandsReply(text: "You have no \(([thing] + when).joined(separator: " ")). " + listed) }
        // Round 29 (the lead): an order that takes more than one asks them first; their yes on the next turn cancels them.
        if p.all { return cancelled(chosen, kind: kind, clock: clock, among: pending) }
        if p.both {
            guard chosen.count == 2 else {
                return askWhich(chosen, kind: kind, clock: clock, lead: "I cancelled nothing. You have \(chosen.count) \(noun(kind, chosen.count))\(p.filters ? " like that" : "")")
            }
            return cancelled(chosen, kind: kind, clock: clock, among: pending)
        }
        if chosen.count == 1 { return cancelled(chosen, kind: kind, clock: clock, among: pending) }
        return askWhich(chosen, kind: kind, clock: clock,
                        lead: p.filters ? "You have \(chosen.count) \(noun(kind, chosen.count)) like that" : many)
    }

    /// Their answer to "Which one should I cancel?" (D-434 rule 2), or nil when it is not one.
    static func answer(_ said: String, kind: HandsBooking.Kind, pending: [HandsBooking], clock: HandsClock,
                       spoken: HandsListed) -> HandsReply? {
        var reading = HandsCancelParse.answer(said, kind: kind, spoken: spoken.ids, listed: pending, clock: clock)
        // Round 26: on the turn kept after an answer that picked nothing, only a whole selection or "never mind" acts.
        if spoken.onlyPick {
            switch reading {
            case .pick, .nothing: break
            default: return nil
            }
        }
        // An order to cancel this kind that is not a selection: not her mind's, she asks again (once).
        if case .notMine = reading, HandsCancelParse.cancels(said, kind: kind) { reading = .unclear }
        func again(_ lead: String) -> HandsReply {
            guard !pending.isEmpty else { return HandsReply(text: "\(lead) Those are gone already.") }
            guard spoken.mayAskAgain else {
                return HandsReply(text: "\(lead) \(namedLead(pending.count, still: pending.count < spoken.ids.count)): \(joined(pending.map { item($0, clock: clock) })).")
            }
            return askWhich(pending, kind: kind, clock: clock, lead: "\(lead) \(namedLead(pending.count, still: pending.count < spoken.ids.count))")
        }
        switch reading {
        case .notMine: return nil
        case .nothing: return HandsReply(text: "Okay, I cancelled nothing.")
        case .pick(let chosen): return cancelled(chosen, kind: kind, clock: clock, among: pending, sayWhich: true)
        case .gone(let ordinal):
            return again("The \(ordinal) one I named \(kind == .timer ? "has finished" : "has gone off") already, so I cancelled nothing.")
        case .notNamed: return again("That's not one I named, so I cancelled nothing.")
        case .again(let why): return again("\(why), so I cancelled nothing.")
        case .unclear: return again("I cancelled nothing.")
        }
    }

    /// Round 29: "Should I cancel both timers: …? Say yes to cancel them, or no to keep them." Nothing is cancelled yet.
    static func confirm(_ chosen: [HandsBooking], kind: HandsBooking.Kind, clock: HandsClock) -> HandsReply {
        let which = chosen.count == 2 ? "both \(noun(kind, 2))" : "all \(chosen.count) \(noun(kind, chosen.count))"
        return HandsReply(text: "Should I cancel \(which): \(joined(chosen.map { item($0, clock: clock) }))? Say yes to cancel them, or no to keep them.",
                          confirms: chosen)
    }

    /// "<lead>: <the ones she lists>. Which one should I cancel?", with the ids of exactly the ones she said (her list
    /// names at most `listed`): their answer can reach only those.
    static func askWhich(_ among: [HandsBooking], kind: HandsBooking.Kind, clock: HandsClock, lead: String) -> HandsReply {
        let shown = Array(among.prefix(listed))
        return HandsReply(text: "\(lead): \(joined(among.map { item($0, clock: clock) })). Which one should I cancel?",
                          asksWhich: kind, listed: shown.map(\.id))
    }

    /// "The 2 I named" (or "The one I named"; `still`: "Still set from the ones I named"), before her list.
    static func namedLead(_ n: Int, still: Bool = false) -> String {
        still ? (n == 1 ? "This one is still set" : "These \(n) are still set") : (n == 1 ? "The one I named" : "The \(n) I named")
    }

    /// The one gate for a cancel they asked for (round 30b, 33-6): more than one is never cancelled on this turn; she
    /// names each and asks first (`confirm`), whether they said "all", "both", or picked two after "Which one should I
    /// cancel?". Only their yes on the next turn reaches `cancelNow` with more than one (HandsAfter.reply(confirmed:)).
    static func cancelled(_ chosen: [HandsBooking], kind: HandsBooking.Kind, clock: HandsClock, among: [HandsBooking] = [],
                          sayWhich: Bool = false) -> HandsReply {
        chosen.count > 1 ? confirm(chosen, kind: kind, clock: clock)
                         : cancelNow(chosen, kind: kind, clock: clock, among: among, sayWhich: sayWhich)
    }

    /// `among`: the others they could have meant; when one of them has the same name, her line also says the time
    /// (round 20-c), so they know which went; `sayWhich` (an answer by ordinal) always says it.
    static func cancelNow(_ chosen: [HandsBooking], kind: HandsBooking.Kind, clock: HandsClock, among: [HandsBooking] = [],
                          sayWhich: Bool = false) -> HandsReply {
        let line: String
        if chosen.count == 1 {
            let at = Date(timeIntervalSince1970: chosen[0].fireAt)
            switch kind {
            case .reminder: line = "Okay. I cancelled your reminder \(spokenWhen(at, clock: clock))."
            case .timer:
                let twin = sayWhich || among.contains { $0.id != chosen[0].id && $0.name?.lowercased() == chosen[0].name?.lowercased() }
                let left = twin ? " with \(item(HandsBooking(id: "", kind: .timer, fireAt: chosen[0].fireAt, text: ""), clock: clock))" : ""
                line = "Okay. I cancelled your \(chosen[0].name.map { "\($0) " } ?? "")timer\(left)."
            case .alarm: line = "Okay. I cancelled your \(chosen[0].name.map { "\($0) " } ?? "")alarm \(spokenWhen(at, clock: clock))."
            }
        } else {
            // Each named: by its name, day and time (round 18-a).
            line = "Okay. I cancelled \(chosen.count) \(noun(kind, chosen.count)): \(joined(chosen.map { item($0, clock: clock) }))."
        }
        return HandsReply(text: line, actions: [.cancel(chosen)])
    }
}
