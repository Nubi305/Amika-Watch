import Foundation

// docs/briefs/real-tasks.md step 2, the changes round: "move my alarm to 7:30", "change the pills reminder to 10pm",
// "change the pasta timer to 12 minutes". A change is a booking of the new one and a cancel of the old: the old one is
// cancelled only once the system took the new one (PhoneHands, `HandsReply.moves`), and each is said done only on the
// system's answer (D-26826). A closed grammar, as the hands' others (D-431/D-434): the whole utterance is one form.

/// What a change asks: which one of their alarms, timers or reminders, and to when.
public struct HandsChangeAsk: Sendable, Equatable {
    public var kind: HandsBooking.Kind
    /// The words that pick it ("the pills", "my 6am", "work"), as they said them; empty for "my alarm".
    public var which: String
    /// The new time ("7:30", "Friday at 6:15am") or, for a timer, the new length ("12 minutes", "an hour").
    public var to: String
}

public enum HandsChange {
    static let lead = #"^\W*(?:(?:hey|ok|okay|so|actually|amika|please|oh|um|wait)\b\W*)*(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let kinds = #"(reminder|alarm|timer)"#
    static let patterns: [String] = [
        // 0: "move the Dana reminder to 11am", "push my 6am alarm to 6:30", "change the pasta timer to 12 minutes".
        lead + #"(?:move|change|push|shift|reschedule|switch|bump|make)(?!\s+(?:off|on|over)\b)\s+(?:my|the|that|this)?\s*(.{0,30}?)\s*"# + kinds
            + #"(?:\s+(?:back|forward|up|out))?\s+(?:to|for|until|till)\s+(.{1,40}?)(?:\s+instead)?(?:\s+please)?\W*$"#,
        // 1: "actually make that timer an hour", "make the alarm 7:30 instead".
        lead + #"(?:make|change)\s+(?:my|the|that|this)\s+(.{0,30}?)\s*"# + kinds + #"\s+(an? \w+|\d.{0,30}?|half an hour)(?:\s+instead)?(?:\s+please)?\W*$"#,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool {
        patterns.allSatisfy(HandsPattern.compiles) && clockAt.regex != nil && dayWord.regex != nil
    }

    static let clockAt = HandsPattern(#"\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?(?!\s*(?:minutes?|mins?|hours?|hrs?|seconds?|secs?)\b)|\b(noon|midday|midnight)\b"#)
    static let dayWord = HandsPattern(#"\b(today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#)
    static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    /// The change their whole turn asks for, or nil.
    public static func read(_ text: String) -> HandsChangeAsk? {
        let s = SpokenForms.canon(MemoryRules.straight(text)).lowercased().trimmingCharacters(in: .whitespaces)
        for p in compiled {
            guard let m = p.search(s), let k = m.group(2), let kind = HandsBooking.Kind(rawValue: k),
                  let to = m.group(3)?.trimmingCharacters(in: .whitespaces), !to.isEmpty else { continue }
            let which = (m.group(1) ?? "").trimmingCharacters(in: .whitespaces)
            // A timer changes its length; an alarm or a reminder its time or day.
            if kind == .timer ? HandsTimer.seconds(in: to) == nil : !(clockAt.matches(to) || dayWord.matches(to)) { continue }
            // "my alarm for tomorrow" names the alarm: "for / until" moves one only to a clock time ("bump the alarm for 7").
            if kind != .timer, s.range(of: #"\b"# + k + #"\s+(?:for|until|till)\s"#, options: .regularExpression) != nil,
               !clockAt.matches(to) { continue }
            return HandsChangeAsk(kind: kind, which: which, to: to)
        }
        return nil
    }

    public static func intent(_ text: String) -> HandsIntent? {
        switch read(text)?.kind {
        case .reminder?: .cancelReminders
        case .alarm?: .cancelAlarm
        case .timer?: .cancelTimer
        case nil: nil
        }
    }

    // MARK: which one

    static func picks(_ ask: HandsChangeAsk, among pending: [HandsBooking], clock: HandsClock) -> [HandsBooking] {
        let words = ask.which.split(separator: " ").map(String.init).filter { !["the", "my", "that", "this", "one"].contains($0) }
        if words.isEmpty { return pending }
        let said = words.joined(separator: " ")
        // "my 6am alarm", "the 8am one": by its time.
        if let m = clockAt.search(said), let h = m.group(1).flatMap(Int.init), h <= 12 {
            let minute = m.group(2).flatMap(Int.init) ?? 0
            let pm = m.group(3).map { $0.hasPrefix("p") }
            return pending.filter { b in
                let c = clock.calendar.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: b.fireAt))
                guard c.minute == minute, let hour = c.hour else { return false }
                return pm.map { hour == h % 12 + ($0 ? 12 : 0) } ?? (hour % 12 == h % 12)
            }
        }
        // "the pills reminder", "my work alarm", "the pasta timer": by its name or its words.
        return pending.filter { b in
            let hay = ((b.name ?? "") + " " + b.text).lowercased()
            return words.allSatisfy { hay.range(of: #"\b"# + NSRegularExpression.escapedPattern(for: $0), options: .regularExpression) != nil }
        }
    }

    // MARK: to when

    /// The new time of an alarm or a reminder: on its own day unless they name another; with no am or pm, the one
    /// nearer its old time ("7:30" for a 7am alarm is 7:30am). nil when none can be read or it has passed.
    static func moved(_ old: HandsBooking, to: String, clock: HandsClock) -> Date? {
        moved(from: Date(timeIntervalSince1970: old.fireAt), to: to, clock: clock)
    }
    static func moved(from was: Date, to: String, clock: HandsClock) -> Date? {
        let cal = clock.calendar
        var day = cal.startOfDay(for: was)
        let named = dayWord.search(to)?.group(1)
        if let named {
            let today = cal.startOfDay(for: clock.now)
            switch named {
            case "today", "tonight": day = today
            case "tomorrow": day = cal.date(byAdding: .day, value: 1, to: today) ?? today
            default:
                let target = weekdays.firstIndex(of: named) ?? 0
                let now = cal.component(.weekday, from: clock.now) - 1
                day = cal.date(byAdding: .day, value: (target - now + 7) % 7, to: today) ?? today
            }
        }
        let wasAt = cal.dateComponents([.hour, .minute], from: was)
        var hour = wasAt.hour ?? 9, minute = wasAt.minute ?? 0
        if let m = clockAt.search(to) {
            if let word = m.group(4) {
                hour = word == "midnight" ? 0 : 12
                minute = 0
            } else if let h = m.group(1).flatMap(Int.init), h <= 23 {
                minute = m.group(2).flatMap(Int.init) ?? 0
                guard minute < 60 else { return nil }
                if let half = m.group(3) {
                    guard h >= 1 && h <= 12 else { return nil }
                    hour = h % 12 + (half.hasPrefix("p") ? 12 : 0)
                } else if h > 12 {
                    hour = h
                } else if named == "tonight" {
                    hour = h % 12 + 12
                } else {
                    // nearer the old time: 7:30 for a 7am alarm is the morning, 10 for a 9pm reminder the evening
                    let old = (wasAt.hour ?? 0) * 60 + (wasAt.minute ?? 0)
                    let am = (h % 12) * 60 + minute, pm = am + 12 * 60
                    hour = abs(am - old) <= abs(pm - old) ? h % 12 : h % 12 + 12
                }
            } else { return nil }
        } else if named == nil { return nil }
        guard var at = cal.date(bySettingHour: hour, minute: minute, second: 0, of: day) else { return nil }
        if at <= clock.now {
            // its own day has gone by that hour: the next one; a day they named that has passed is not booked
            guard named == nil, let next = cal.date(byAdding: .day, value: 1, to: at) else { return nil }
            at = next
        }
        return at
    }

    // MARK: her reply

    public static func whichLine(_ kind: HandsBooking.Kind) -> String {
        "Which \(kind.rawValue) should I move? Tell me its time or its name."
    }
    public static func noneLine(_ kind: HandsBooking.Kind) -> String {
        "I couldn't find that \(kind.rawValue) to move."
    }
    public static let unreadable = "I couldn't tell the new time, so I didn't change anything. Say it like 7:30am or Friday at 9."
    /// PhoneHands: the new one was not set, so the old one was not cancelled: it is still set.
    public static func keptLine(_ failed: String, kept: HandsBooking, clock: HandsClock) -> String {
        "\(failed) Your \(kept.kind.rawValue) \(HandsTimer.item(kept, clock: clock)) is still set."
    }

    static func reply(_ ask: HandsChangeAsk, pending: [HandsBooking], clock: HandsClock, id: String) -> HandsReply {
        let found = picks(ask, among: pending, clock: clock)
        guard let old = found.first else { return HandsReply(text: noneLine(ask.kind)) }
        guard found.count == 1 else { return HandsReply(text: whichLine(ask.kind)) }
        var new: HandsBooking
        let line: String
        if ask.kind == .timer {
            guard let seconds = HandsTimer.seconds(in: ask.to), seconds >= 1, seconds <= HandsTimer.maxTimer else {
                return HandsReply(text: HandsTimer.cannotTimer)
            }
            new = HandsBooking(id: id, kind: .timer, fireAt: clock.now.addingTimeInterval(seconds).timeIntervalSince1970,
                               text: old.name.map { "Your \($0) timer is done." } ?? "Your \(HandsTimer.spokenDuration(seconds)) timer is done.",
                               name: old.name, lasts: seconds)
            line = "Okay. Your \(old.name.map { "\($0) timer" } ?? "timer") is now \(HandsTimer.spokenDuration(seconds)), starting now."
        } else {
            guard let at = moved(old, to: ask.to, clock: clock) else { return HandsReply(text: unreadable) }
            new = HandsBooking(id: id, kind: old.kind, fireAt: at.timeIntervalSince1970, text: old.text, name: old.name)
            line = "Okay. I moved your \(old.kind.rawValue) to \(HandsTimer.spokenWhen(at, clock: clock))."
        }
        // The new one first: PhoneHands cancels the old one only once the system took the new one.
        var reply = HandsReply(text: line, actions: [.book(new), .cancel([old])], ifBookingFails: HandsLine.notAllowed)
        reply.moves = true
        return reply
    }
}
