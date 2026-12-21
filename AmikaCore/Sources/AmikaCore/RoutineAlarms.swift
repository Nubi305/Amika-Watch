import Foundation

// routines step 3 (docs/briefs/routines.md): alarms she sets for a routine. On a routine they confirm she offers once
// ("Want me to set a 7:15 alarm on weekdays?"). Only on their yes does she book: one alarm per day the routine runs,
// today and tomorrow, booked through her hands as any alarm (PhoneHands: AlarmKit, her list, a late flag on the yes
// turn cancels them). Each pass books what is next and withdraws what is no longer planned (paused, forgotten,
// stopped, skipped). "Stop the 7:15 alarms" ends them; "I'm off tomorrow" skips tomorrow's once and says so. A flagged
// turn, a care episode and the check-in window after a flagged turn get no offer and approve nothing.
//
// One-shot alarms a day or two ahead, not an AlarmKit repeating schedule: the same booking path every alarm of hers
// takes (and its tests), each one carries the turn that approved it, and a skip is one booking withdrawn. Not
// measured: an alarm ringing on a phone.

/// The alarm they approved for a routine.
public struct RoutineAlarm: Sendable, Equatable, Codable {
    public var hour: Int
    public var minute: Int
    /// The turn of their yes: a late crisis flag on it takes the alarm back (D-67001).
    public var turnId: String?
    /// Local days ("2027-03-02") it does not ring: "I'm off tomorrow". Old ones are dropped by each pass.
    public var skips: [String]

    public init(hour: Int, minute: Int, turnId: String?, skips: [String] = []) {
        (self.hour, self.minute, self.turnId, self.skips) = (hour, minute, turnId, skips)
    }
}

/// One routine alarm booked through her hands.
public struct RoutineAlarmBooked: Sendable, Equatable, Codable {
    /// The hands booking's id (a UUID: AlarmKit's).
    public var id: String
    public var routineId: String
    public var day: String
    public var fireAt: Date
}

/// An alarm to book on this pass.
public struct RoutineAlarmOrder: Sendable, Equatable {
    public var routineId: String
    public var day: String
    public var fireAt: Date
    /// The approving turn, stamped on the booking (a late flag on it cancels it).
    public var turnId: String?
    /// What the alarm is called in her list: the routine's name.
    public var name: String

    /// As a hands booking (kind alarm, its label "Alarm" on the Lock Screen as every alarm of hers).
    public func booking(id: String) -> HandsBooking {
        HandsBooking(id: id, kind: .alarm, fireAt: fireAt.timeIntervalSince1970, text: "Alarm", name: name, turnId: turnId)
    }
}

public enum RoutineAlarms {
    /// Booked for today and tomorrow; each pass books on.
    public static let daysAhead = 2

    /// "Want me to set a 7:15 alarm on weekdays?"
    public static func offerLine(_ r: Routine, hour: Int, minute: Int) -> String {
        "Want me to set a \(RoutineTold.clock(hour, minute)) alarm \(on(r.days))?"
    }

    static func on(_ days: [Int]) -> String {
        let text = Routines.daysText(days)
        return text == "every day" ? "every day" : "on \(text)"
    }

    public static func setLine(_ r: Routine, _ a: RoutineAlarm) -> String {
        let t = RoutineTold.clock(a.hour, a.minute)
        return "Okay. A \(t) alarm \(on(r.days)). Say \"stop the \(t) alarms\" to end them."
    }

    public static let noAlarmLine = "Okay, no alarm."

    public static func stoppedLine(_ a: RoutineAlarm) -> String {
        "Okay. I stopped the \(RoutineTold.clock(a.hour, a.minute)) alarms."
    }

    /// Her lines are fixed English, whatever the phone's locale: 1 = Sunday.
    static let weekdayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    public static func skippedLine(_ a: RoutineAlarm, next: String?) -> String {
        let t = RoutineTold.clock(a.hour, a.minute)
        guard let next else { return "Okay, no \(t) alarm tomorrow." }
        return "Okay, no \(t) alarm tomorrow. It rings again \(next)."
    }

    // MARK: - Their words

    static let stop = PyRe(#"^\s*(?:please\s+)?(?:stop|cancel|turn\s+off|switch\s+off|delete|remove|end|no\s+more)\s+(?:the\s+|my\s+|all\s+(?:the\s+|my\s+)?)?(?:(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?\s+|(\w+)\s+(?:routine\s+)?)?alarms?\s*(?:please)?[.!]*\s*$"#, [.i])
    static let off = PyRe(#"^\s*(?:i'm|i\s+am|i've\s+got|i\s+have|it's|its)\s+(?:a\s+day\s+)?off\s+tomorrow\b|^\s*(?:i\s+)?(?:don't|do\s+not)\s+(?:need|want)\s+(?:an?\s+|the\s+|my\s+)?(?:\S+\s+)?alarm\s+tomorrow\b|^\s*(?:no|skip)\s+(?:the\s+|my\s+)?(?:\S+\s+)?alarm\s+tomorrow\b|^\s*skip\s+tomorrow'?s?\s+alarm\b|^\s*(?:i'm|i\s+am)\s+sleeping\s+in\s+tomorrow\b"#, [.i])

    /// The routines whose alarm "stop the … alarms" names: by its time or the routine's first word; "stop my
    /// routine alarms" names them all. Empty: the words are not a routine alarm stop.
    public static func stopping(_ text: String, in routines: [Routine]) -> [String] {
        let t = text.replacingOccurrences(of: "’", with: "'")
        guard let m = stop.search(t) else { return [] }
        let armed = routines.filter { $0.alarm != nil }
        if let hs = m.group(1), var h = Int(hs) {
            let mm = Int(m.group(2) ?? "") ?? 0
            let ampm = (m.group(3) ?? "").lowercased().replacingOccurrences(of: ".", with: "")
            if ampm == "pm", h < 12 { h += 12 }
            if ampm == "am", h == 12 { h = 0 }
            return armed.filter { r in
                guard let a = r.alarm, a.minute == mm else { return false }
                return a.hour == h || (ampm.isEmpty && a.hour == h + 12)
            }.map(\.id)
        }
        if let word = m.group(4)?.lowercased(), word != "routine" {
            return armed.filter { $0.name.lowercased().hasPrefix(word) }.map(\.id)
        }
        // "stop my routine alarms": all of them; a bare "stop my alarms" is her hands' (every alarm), not this door's
        return m.group(4)?.lowercased() == "routine" ? armed.map(\.id) : []
    }

    public static func off(_ text: String) -> Bool { off.found(text.replacingOccurrences(of: "’", with: "'")) }
}

extension RoutineBook {
    /// Right after a routine is kept: the offer, once, when it has a start time, no alarm and was never offered.
    /// Returns the offer's line, and waits one turn on their yes.
    public mutating func offerAlarm(_ routineId: String) -> String? {
        guard let i = routines.firstIndex(where: { $0.id == routineId }), routines[i].active, routines[i].alarm == nil,
              !routines[i].alarmOffered, let start = routines[i].start else { return nil }
        routines[i].alarmOffered = true
        alarmOffer = routineId
        return RoutineAlarms.offerLine(routines[i], hour: start.hour, minute: start.minute)
    }

    /// Their answer to the offer: yes books (from the next plan), as turn `turnId`'s.
    public mutating func answerOffer(_ yes: Bool, turnId: String?) -> String? {
        guard let id = alarmOffer else { return nil }
        alarmOffer = nil
        guard yes else { return RoutineAlarms.noAlarmLine }
        guard let i = routines.firstIndex(where: { $0.id == id }), let start = routines[i].start else { return nil }
        let a = RoutineAlarm(hour: start.hour, minute: start.minute, turnId: turnId)
        routines[i].alarm = a
        return RoutineAlarms.setLine(routines[i], a)
    }

    public mutating func dropOffer() { alarmOffer = nil }

    /// "Stop the 7:15 alarms": they end (the next plan withdraws what is booked). Her line, or nil when nothing matched.
    public mutating func stopAlarms(_ ids: [String]) -> String? {
        var stopped: RoutineAlarm?
        for i in routines.indices where ids.contains(routines[i].id) {
            stopped = stopped ?? routines[i].alarm
            routines[i].alarm = nil
        }
        return stopped.map(RoutineAlarms.stoppedLine)
    }

    /// "I'm off tomorrow": every routine alarm that would ring tomorrow skips it once. Her line, or nil when none would.
    public mutating func skipTomorrow(now: Date, calendar cal: Calendar) -> String? {
        guard let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) else { return nil }
        let key = Habits.dayKey(tomorrow, calendar: cal)
        var first: (RoutineAlarm, Routine)?
        for i in routines.indices {
            guard routines[i].active, var a = routines[i].alarm, routines[i].runs(on: tomorrow, calendar: cal) else { continue }
            if !a.skips.contains(key) { a.skips.append(key) }
            routines[i].alarm = a
            if first == nil { first = (a, routines[i]) }
        }
        guard let (a, r) = first else { return nil }
        var next: String?
        for ahead in 2...8 {
            guard let d = cal.date(byAdding: .day, value: ahead, to: cal.startOfDay(for: now)) else { break }
            if r.runs(on: d, calendar: cal) {
                next = ahead == 2 ? "the day after" : RoutineAlarms.weekdayNames[cal.component(.weekday, from: d) - 1]
                break
            }
        }
        return RoutineAlarms.skippedLine(a, next: next)
    }

    /// This pass: the alarms to book (today and tomorrow, after `now`, not skipped, routines active), and the booked
    /// ones no longer planned, to withdraw. Old skips are dropped.
    public mutating func planAlarms(now: Date, calendar cal: Calendar) -> (book: [RoutineAlarmOrder], withdraw: [String]) {
        alarmsBooked.removeAll { $0.fireAt <= now }
        let today = cal.startOfDay(for: now)
        let todayKey = Habits.dayKey(today, calendar: cal)
        var orders: [RoutineAlarmOrder] = []
        for i in routines.indices {
            guard var a = routines[i].alarm else { continue }
            a.skips.removeAll { $0 < todayKey }
            routines[i].alarm = a
            guard routines[i].active else { continue }
            for ahead in 0..<RoutineAlarms.daysAhead {
                guard let day = cal.date(byAdding: .day, value: ahead, to: today), routines[i].runs(on: day, calendar: cal),
                      let at = cal.date(bySettingHour: a.hour, minute: a.minute, second: 0, of: day), at > now else { continue }
                let key = Habits.dayKey(day, calendar: cal)
                guard !a.skips.contains(key) else { continue }
                orders.append(RoutineAlarmOrder(routineId: routines[i].id, day: key, fireAt: at, turnId: a.turnId,
                                                name: routines[i].name))
            }
        }
        let planned = Set(orders.map { "\($0.routineId)|\($0.day)|\($0.fireAt.timeIntervalSince1970)" })
        let stale = alarmsBooked.filter { !planned.contains("\($0.routineId)|\($0.day)|\($0.fireAt.timeIntervalSince1970)") }
        alarmsBooked.removeAll { b in stale.contains(b) }
        let have = Set(alarmsBooked.map { "\($0.routineId)|\($0.day)" })
        return (orders.filter { !have.contains("\($0.routineId)|\($0.day)") }, stale.map(\.id))
    }

    /// Her hands took it.
    public mutating func alarmBooked(_ order: RoutineAlarmOrder, id: String) {
        alarmsBooked.removeAll { $0.routineId == order.routineId && $0.day == order.day }
        alarmsBooked.append(RoutineAlarmBooked(id: id, routineId: order.routineId, day: order.day, fireAt: order.fireAt))
    }

    /// Delete All or a care pass: forget what was booked (the hands' own wipe cancels them).
    public mutating func forgetBooked() { alarmsBooked = [] }
}
