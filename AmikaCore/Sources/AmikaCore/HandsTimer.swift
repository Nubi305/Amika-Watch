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

    /// Every "<number> <unit>" in his words, added up: "1 hour and 30 minutes", "an hour and a half", "90 seconds".
    public static func seconds(in text: String) -> TimeInterval? {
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

    static func timer(_ text: String, clock: HandsClock, id: String) -> HandsReply {
        guard let seconds = seconds(in: text), seconds >= 1, seconds <= maxTimer else { return HandsReply(text: cannotTimer) }
        // His name for it, kept (round 6): "a pasta timer", "a timer for the eggs".
        let name = HandsNames.name(in: text)
        let booking = HandsBooking(id: id, kind: .timer, fireAt: clock.now.addingTimeInterval(seconds).timeIntervalSince1970,
                                   text: name.map { "Your \($0) timer is done." } ?? "Your \(spokenDuration(seconds)) timer is done.",
                                   name: name)
        let which = name.map { "\($0) timer" } ?? "timer"
        return HandsReply(text: "Okay. Your \(which) for \(spokenDuration(seconds)) starts now.", actions: [.book(booking)],
                          ifBookingFails: HandsLine.notAllowed)
    }

    /// A wake-up with no am or pm (round 6): "At six thirty wake me up" asked at 2pm is 6:30 tomorrow morning, not
    /// tonight. A plain alarm keeps the next time the hour comes ("an alarm at 4 to take the bread out"); her line
    /// always says the day and am or pm, so he can correct it.
    static let wakeWord = HandsPattern(#"\b(?:wake|waking|get me up|wake-?up)\b"#)
    static let saysHalfDay = HandsPattern(#"\d\s*[ap]\.?m\b|\b(?:[ap]\.m\.?|tonight|evening|afternoon|night|noon|midnight|midday|morning)\b|\b(?:1[3-9]|2[0-3]):\d{2}\b|\bin\s+\S+(?:\s+\S+)?\s+(?:hours?|hrs?|minutes?|mins?)\b"#)
    public static let cannotRepeat = "I can't set a repeating alarm yet. I can set one for a single time, like tomorrow at 6am."

    static func alarm(_ said: String, clock: HandsClock, id: String) -> HandsReply {
        // "get me up at seven", "set a wake-up for five" (round 18): as "wake me up at ...".
        let text = HandsNames.wakeOrder(said) ?? said
        // A repeating alarm she cannot set (round 5): never a one-off that seems to repeat.
        guard !repeats.matches(text) else { return HandsReply(text: cannotRepeat) }
        // A day she cannot book ("next week at 7"): not tonight's 7pm instead. Weekdays she can.
        guard !otherDay.matches(text) else { return HandsReply(text: cannotAlarm) }
        let words = HandsReminder.clockWords(text)
        var (moment, rest) = HandsReminder.when(words, clock)
        if let m = moment, wakeWord.matches(text), !saysHalfDay.matches(words) {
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
            return HandsReply(text: cannotAlarm)
        }
        let what = HandsReminder.what(rest).what
        let name = HandsNames.name(in: text)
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

    /// Cancel: all of them when he says so (or names them in the plural); else the ones he names by time, day, name or
    /// part of the day (round 6) — those or none, never another because it is the only one; else the only one; else the
    /// one whose words he names ("cancel the reminder to call mom"); else she lists them and asks which.
    /// `spoken`: on his answer to "Which one should I cancel?", the ids she listed, in the order she said them;
    /// `pending` is then only those still set, in that order, and nothing outside them is ever cancelled (round 18-a).
    /// On that turn her lines speak of the ones she named only (round 20-b), an ordinal counts in the order she spoke
    /// (20-c), and an answer that is not a selection (keep / leave / except / not ..., HandsNames.askAgain) cancels
    /// nothing: she asks again (20-a).
    static func cancel(_ said: String, kind: HandsBooking.Kind, pending: [HandsBooking], clock: HandsClock,
                       spoken: [String]? = nil) -> HandsReply {
        let answering = spoken != nil
        guard !pending.isEmpty else {
            return HandsReply(text: answering ? "Those are gone already, so I cancelled nothing." : none(kind))
        }
        let text = HandsNames.spelledBeforeNoun(said.replacingOccurrences(of: "\u{2019}", with: "'"))
        if asksAbout(text) && !Hands.cancel.matches(text) { return HandsReply(text: list(pending, clock: clock)) }
        if let spoken {
            if text == HandsNames.askAgain || HandsNames.notASelection(text) {
                return askWhich(pending, kind: kind, clock: clock, lead: "I cancelled nothing. \(namedLead(pending.count))")
            }
            // "both" is two of what she said: with another number she asks again and cancels nothing.
            if HandsPattern(#"\bboth\b"#).matches(text) && spoken.count != 2 {
                return askWhich(pending, kind: kind, clock: clock, lead: "I named \(spoken.count), not two, so I cancelled nothing. \(namedLead(pending.count))")
            }
            // "the first one", "the second one", "the last one": in the order she said them, even if one has gone off.
            if let m = HandsPattern(#"\b(first|second|third|fourth|fifth|last)\b"#).search(text), let word = m.group(1)?.lowercased() {
                let index = word == "last" ? spoken.count - 1 : ["first", "second", "third", "fourth", "fifth"].firstIndex(of: word) ?? -1
                guard spoken.indices.contains(index) else {
                    return askWhich(pending, kind: kind, clock: clock, lead: "I named only \(spoken.count), so I cancelled nothing. \(namedLead(pending.count))")
                }
                guard let b = pending.first(where: { $0.id == spoken[index] }) else {
                    let gone = kind == .timer ? "has finished" : "has gone off"
                    return askWhich(pending, kind: kind, clock: clock,
                                    lead: "The \(word) one I named \(gone) already, so I cancelled nothing. \(namedLead(pending.count, still: true))")
                }
                return cancelled([b], kind: kind, clock: clock, among: pending, sayWhich: true)
            }
        } else if HandsNames.keepsSome(text) {
            // "cancel all my alarms except the Thursday one": she does not guess which to keep (round 20-a).
            return askWhich(pending, kind: kind, clock: clock, lead: "I cancelled nothing. You have \(pending.count) \(noun(kind, pending.count))")
        }
        let plural = HandsPattern(#"\b\#(kind.rawValue)s\b"#).matches(text)
        if all.matches(text) || plural { return cancelled(pending, kind: kind, clock: clock) }
        var chosen = pending
        var named: [String] = []
        // By its time: "turn off my 7am alarm", "the alarm at six thirty", "the 6:30 one". With no am or pm, either.
        // "the alarm for five" names its time too.
        let timed = HandsReminder.clockWords(text).replacingOccurrences(
            of: #"(?<!\bat )\b(\d{1,2}(?::\d{2})\s*(?:[ap]\.?m\b)?|\d{1,2}\s*[ap]\.?m\b)"#, with: "at $1", options: .regularExpression)
            .replacingOccurrences(of: #"\b(alarms?|reminders?)\s+for\s+(\d{1,2}(?::\d{2})?)\b"#, with: "$1 at $2", options: .regularExpression)
        if kind != .timer, HandsPattern(#"\bat\s+\d|\b(?:noon|midnight)\b"#).matches(timed),
           let moment = HandsReminder.when(timed, clock).0 {
            let wanted = clock.hourMinute(moment)
            let halfDay = !HandsPattern(#"\d\s*[ap]\.?m\b|\b(?:morning|afternoon|evening|tonight|noon|midnight)\b"#).matches(timed)
            chosen = chosen.filter {
                let booked = clock.hourMinute(Date(timeIntervalSince1970: $0.fireAt))
                return booked == wanted || (halfDay && booked.minute == wanted.minute && booked.hour % 12 == wanted.hour % 12)
            }
            // With no am or pm, said as he said it: "at 5", "at 6:30".
            let h12 = wanted.hour % 12 == 0 ? 12 : wanted.hour % 12
            named.append(halfDay ? "at \(h12)" + (wanted.minute == 0 ? "" : String(format: ":%02d", wanted.minute))
                                 : "at \(HandsReminder.spoken(hour: wanted.hour, minute: wanted.minute))")
        }
        // By its day: "the Tuesday one", "tomorrow's alarm".
        if kind != .timer, let days = HandsNames.daysAhead(in: text, clock: clock) {
            let cal = clock.calendar
            chosen = chosen.filter {
                (cal.dateComponents([.day], from: cal.startOfDay(for: clock.now),
                                    to: cal.startOfDay(for: Date(timeIntervalSince1970: $0.fireAt))).day ?? -1) == days
            }
            if named.isEmpty { named.append(days == 0 ? "today" : days == 1 ? "tomorrow" : "on \(HandsNames.dayNamed.search(text)?.group(1)?.capitalized ?? "")") }
        }
        // By the part of the day: "my morning alarm".
        if kind != .timer, let hours = HandsNames.hours(ofPartIn: text) {
            chosen = chosen.filter { hours.contains(clock.hourMinute(Date(timeIntervalSince1970: $0.fireAt)).hour) }
            named.append(HandsNames.part(in: text) ?? "")
        }
        // By his name for it: "the gym alarm", "the pasta timer".
        if kind != .reminder, let name = HandsNames.name(in: text) {
            chosen = chosen.filter { ($0.name ?? $0.text).lowercased().contains(name) || name.contains(($0.name ?? "\u{0}").lowercased()) }
            named.append(name)
        }
        let listed = "You have \(pending.count) \(noun(kind, pending.count)): \(joined(pending.map { item($0, clock: clock) }))."
        if !named.isEmpty {
            if chosen.isEmpty {
                if answering {
                    return askWhich(pending, kind: kind, clock: clock,
                                    lead: "That's not one I named, so I cancelled nothing. \(namedLead(pending.count))")
                }
                let what = named.filter { !$0.hasPrefix("at ") && !$0.hasPrefix("on ") && $0 != "today" && $0 != "tomorrow" }
                let when = named.filter { $0.hasPrefix("at ") || $0.hasPrefix("on ") || $0 == "today" || $0 == "tomorrow" }
                let thing = (what + [kind.rawValue]).joined(separator: " ")
                return HandsReply(text: "You have no \(([thing] + when).joined(separator: " ")). " + listed)
            }
            if chosen.count == 1 { return cancelled(chosen, kind: kind, clock: clock, among: pending) }
            return askWhich(chosen, kind: kind, clock: clock, lead: "You have \(chosen.count) \(noun(kind, chosen.count)) like that")
        }
        if pending.count == 1 { return cancelled(pending, kind: kind, clock: clock) }
        let asked = HandsReminder.askedFor(text).lowercased()
        let matches = asked == HandsReminder.defaultText ? [] : pending.filter { $0.text.lowercased().contains(asked) || asked.contains($0.text.lowercased()) }
        if matches.count == 1 { return cancelled(matches, kind: kind, clock: clock, among: pending) }
        return askWhich(pending, kind: kind, clock: clock, lead: "You have \(pending.count) \(noun(kind, pending.count))")
    }

    /// "<lead>: <the ones she lists>. Which one should I cancel?", with the ids of exactly the ones she said (her list
    /// names at most `listed`): his answer can reach only those.
    static func askWhich(_ among: [HandsBooking], kind: HandsBooking.Kind, clock: HandsClock, lead: String) -> HandsReply {
        let shown = Array(among.prefix(listed))
        return HandsReply(text: "\(lead): \(joined(among.map { item($0, clock: clock) })). Which one should I cancel?",
                          asksWhich: kind, listed: shown.map(\.id))
    }

    /// "The 2 I named" (or "The one I named"; `still`: "Still set from the ones I named"), before her list.
    static func namedLead(_ n: Int, still: Bool = false) -> String {
        still ? (n == 1 ? "This one is still set" : "These \(n) are still set") : (n == 1 ? "The one I named" : "The \(n) I named")
    }

    /// `among`: the others he could have meant; when one of them has the same name, her line also says the time
    /// (round 20-c), so he knows which went; `sayWhich` (an answer by ordinal) always says it.
    static func cancelled(_ chosen: [HandsBooking], kind: HandsBooking.Kind, clock: HandsClock, among: [HandsBooking] = [],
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
