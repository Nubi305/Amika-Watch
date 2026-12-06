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
        #"\b(seconds?|secs?|minutes?|mins?|hours?|hrs?)\s+timers?\b"#,
        #"^\W*timers?\b"#,
        HandsReminder.num.replacingOccurrences(of: "|half an)", with: "|half an|half a)") + #"\s*(?:-\s*)?(seconds?|secs?|minutes?|mins?|hours?|hrs?)\b(\s+and\s+a\s+half)?"#,
        #"\b(set|make|put|create|add|need|want|start)\b[^.?!]*\balarms?\b|\bwake me(?: up)?\b|\balarms?\s+(for|at)\b"#,
        #"\b(how long|how much time|time left|left on|is (?:my|the|an?) (?:timer|alarm)|when (?:is|does|will)|what time)\b"#,
        #"\b(all|every|everything|both)\b"#,
        #"\b(weekend|next (?:week|month|year)|in (?:a|\d+) (?:days?|weeks?|months?)|every (?:day|morning|night|week|weekday|weekend|monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?|each (?:day|morning|night|week)|weekdays|weekends|daily|nightly|repeat(?:ing|s)?|recurring)\b"#,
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
        let booking = HandsBooking(id: id, kind: .timer, fireAt: clock.now.addingTimeInterval(seconds).timeIntervalSince1970,
                                   text: "Your \(spokenDuration(seconds)) timer is done.")
        return HandsReply(text: "Okay. Your timer for \(spokenDuration(seconds)) starts now.", actions: [.book(booking)],
                          ifBookingFails: HandsLine.notAllowed)
    }

    static func alarm(_ text: String, clock: HandsClock, id: String) -> HandsReply {
        // A day she cannot book ("next week at 7", "every day at 7"): not tonight's 7pm instead. Weekdays she can.
        guard !otherDay.matches(text) else { return HandsReply(text: cannotAlarm) }
        let (moment, rest) = HandsReminder.when(HandsReminder.clockWords(text), clock)
        guard let moment, moment > clock.now, moment.timeIntervalSince(clock.now) <= HandsReminder.maxAhead else {
            return HandsReply(text: cannotAlarm)
        }
        let what = HandsReminder.what(rest).what
        let label = what == HandsReminder.defaultText || setAlarm.matches(what) ? "Alarm" : String(what.prefix(60))
        let booking = HandsBooking(id: id, kind: .alarm, fireAt: moment.timeIntervalSince1970, text: label)
        return HandsReply(text: "Okay. Alarm set for \(spokenWhen(moment, clock: clock).replacingOccurrences(of: #"^(?:at|on) "#, with: "", options: .regularExpression)).",
                          actions: [.book(booking)], ifBookingFails: HandsLine.alarmNotAllowed)
    }

    /// One booking as she says it in a list.
    static func item(_ b: HandsBooking, clock: HandsClock) -> String {
        let at = Date(timeIntervalSince1970: b.fireAt)
        switch b.kind {
        case .reminder:
            let what = b.text == HandsReminder.defaultText ? "" : ": \(HandsReminder.you(b.text))"
            return spokenWhen(at, clock: clock) + what
        case .timer: return "\(spokenDuration(max(1, (at.timeIntervalSince(clock.now) / 60).rounded(.up) * 60))) left"
        case .alarm: return spokenWhen(at, clock: clock)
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
            case .timer: return "Your timer has \(items[0])."
            case .alarm: return "Your alarm is set for \(items[0].replacingOccurrences(of: #"^(?:at|on) "#, with: "", options: .regularExpression))."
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

    /// Cancel: all of them when he says so (or names them in the plural, or there is only one); else the one whose
    /// words he names ("cancel the reminder to call mom"); else she lists them and asks which.
    static func cancel(_ text: String, kind: HandsBooking.Kind, pending: [HandsBooking], clock: HandsClock) -> HandsReply {
        guard !pending.isEmpty else { return HandsReply(text: none(kind)) }
        if asksAbout(text) && !Hands.cancel.matches(text) { return HandsReply(text: list(pending, clock: clock)) }
        let plural = HandsPattern(#"\b\#(kind.rawValue)s\b"#).matches(text)
        // An alarm or reminder named by its time (round 5): "turn off my 7am alarm", "cancel the alarm at 6:30". The one
        // at that time, or none: never another one because it is the only one.
        // A bare "6:30" or "7am" before the noun is the time too: "turn the 6:30 alarm off".
        let timed = HandsReminder.clockWords(text).replacingOccurrences(
            of: #"(?<!\bat )\b(\d{1,2}(?::\d{2})\s*(?:[ap]\.?m\b)?|\d{1,2}\s*[ap]\.?m\b)"#, with: "at $1", options: .regularExpression)
        if kind != .timer, !all.matches(text), !plural, HandsReminder.hasTime(timed),
           let moment = HandsReminder.when(timed, clock).0 {
            let wanted = clock.hourMinute(moment)
            // "the alarm at six thirty" with no am or pm is either 6:30.
            let halfDay = !HandsPattern(#"\d\s*[ap]\.?m\b|\b(?:morning|afternoon|evening|tonight|noon|midnight)\b"#).matches(timed)
            let atThatTime = pending.filter {
                let booked = clock.hourMinute(Date(timeIntervalSince1970: $0.fireAt))
                return booked == wanted || (halfDay && booked.minute == wanted.minute && booked.hour % 12 == wanted.hour % 12)
            }
            if atThatTime.isEmpty {
                return HandsReply(text: "You have no \(noun(kind, 1)) at \(HandsReminder.spoken(hour: wanted.hour, minute: wanted.minute)). "
                                  + "You have \(pending.count) \(noun(kind, pending.count)): \(joined(pending.map { item($0, clock: clock) })).")
            }
            if atThatTime.count == 1 { return cancelled(atThatTime, kind: kind, clock: clock) }
        }
        let chosen: [HandsBooking]
        if pending.count == 1 || all.matches(text) || plural {
            chosen = pending
        } else {
            let named = HandsReminder.askedFor(text).lowercased()
            let matches = named == HandsReminder.defaultText ? [] : pending.filter { $0.text.lowercased().contains(named) || named.contains($0.text.lowercased()) }
            guard matches.count == 1 else {
                return HandsReply(text: "You have \(pending.count) \(noun(kind, pending.count)): \(joined(pending.map { item($0, clock: clock) })). Which one should I cancel?")
            }
            chosen = matches
        }
        return cancelled(chosen, kind: kind, clock: clock)
    }

    static func cancelled(_ chosen: [HandsBooking], kind: HandsBooking.Kind, clock: HandsClock) -> HandsReply {
        let line: String
        if chosen.count == 1 {
            let at = Date(timeIntervalSince1970: chosen[0].fireAt)
            switch kind {
            case .reminder: line = "Okay. I cancelled your reminder \(spokenWhen(at, clock: clock))."
            case .timer: line = "Okay. I cancelled your timer."
            case .alarm: line = "Okay. I cancelled your alarm \(spokenWhen(at, clock: clock))."
            }
        } else {
            line = "Okay. I cancelled all \(chosen.count) of your \(noun(kind, chosen.count))."
        }
        return HandsReply(text: line, actions: [.cancel(chosen)])
    }
}
