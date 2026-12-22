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

/// review-66 MUST 3: one alarm a routine wants on this phone. Weekly on one weekday at its time (AlarmKit's weekly
/// repeat, so it rings with the app closed), or once on one day: after "I'm off tomorrow" the weekly alarm of that
/// weekday is withdrawn and this one stands in for the next week's, until the first pass after the skipped day books the
/// weekly one again. A routine's alarm is one of these per day it runs (at most 7).
public struct RoutineAlarmSpec: Sendable, Equatable, Hashable, Codable {
    public var routineId: String
    /// 1 Sunday ... 7 Saturday.
    public var weekday: Int
    public var hour: Int
    public var minute: Int
    /// nil: every week. A local day ("2027-03-09"): that day only.
    public var once: String?

    public init(routineId: String, weekday: Int, hour: Int, minute: Int, once: String? = nil) {
        (self.routineId, self.weekday, self.hour, self.minute, self.once) = (routineId, weekday, hour, minute, once)
    }

    /// When a once-only alarm rings; nil for a weekly one.
    public func onceAt(calendar cal: Calendar) -> Date? {
        guard let once else { return nil }
        let p = once.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: hour, minute: minute))
    }
}

/// How a routine alarm is booked: an AlarmKit alarm, or (AlarmKit's cap reached on this phone) a time-sensitive
/// notification at the same time, which she says.
public enum RoutineAlarmWay: String, Sendable, Codable { case alarm, notification }

/// One routine alarm booked, by the id the phone booked it under.
public struct RoutineAlarmBooked: Sendable, Equatable, Codable {
    /// AlarmKit's alarm id (a UUID), or the notification's identifier.
    public var id: String
    public var spec: RoutineAlarmSpec
    public var way: RoutineAlarmWay

    public init(id: String, spec: RoutineAlarmSpec, way: RoutineAlarmWay) { (self.id, self.spec, self.way) = (id, spec, way) }
}

public enum RoutineAlarms {
    /// The nudges (RoutineNext) are planned for today and tomorrow; each pass books on.
    public static let daysAhead = 2
    /// review-66 SHOULD 2: her offer and her questions wait this long for their answer; later, "sure" keeps nothing.
    public static let answerWindow: TimeInterval = 10 * 60
    /// The notification that stands in for an alarm the phone would not take: its identifier's start (under
    /// RoutineNext.prefix, so Delete All's sweep takes it too).
    public static let notificationPrefix = "amika-routine-alarm-"

    /// "Want me to set a 7:15 alarm on weekdays?"
    public static func offerLine(_ r: Routine, hour: Int, minute: Int) -> String {
        "Want me to set \(a(hour)) \(RoutineTold.clock(hour, minute)) alarm \(on(r.days))?"
    }

    /// "a 7:15", "an 8am", "an 11pm".
    static func a(_ hour: Int) -> String { hour % 12 == 8 || hour % 12 == 11 ? "an" : "a" }

    static func on(_ days: [Int]) -> String {
        let text = Routines.daysText(days)
        return text == "every day" ? "every day" : "on \(text)"
    }

    public static func setLine(_ r: Routine, _ a: RoutineAlarm) -> String {
        let t = RoutineTold.clock(a.hour, a.minute)
        return "Okay. \(Self.a(a.hour).capitalized) \(t) alarm \(on(r.days)). Say \"stop the \(t) alarms\" to end them."
    }

    /// review-66 MUST 2: the phone took no more alarms, so a time-sensitive notification stands in; said as it is.
    public static func notificationLine(_ r: Routine, _ a: RoutineAlarm) -> String {
        let t = RoutineTold.clock(a.hour, a.minute)
        return "This phone has no room for more alarms, so I set \(Self.a(a.hour)) \(t) notification \(on(r.days)) instead. "
            + "It won't ring through silent mode. Say \"stop the \(t) alarms\" to end them."
    }

    /// review-66 SHOULD 3: "stop the 7:15 alarms" when one rings at 7:15am and another at 7:15pm.
    public static func whichLine(_ hour: Int, _ minute: Int) -> String {
        let t = RoutineTold.clock(hour % 12, minute).replacingOccurrences(of: "am", with: "")
        return "Which ones: the \(t)am or the \(t)pm alarms?"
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
            let named = armed.filter { r in
                guard let a = r.alarm, a.minute == mm else { return false }
                return a.hour == h || (ampm.isEmpty && h < 12 && a.hour == h + 12)
            }
            // review-66 SHOULD 3: "7:15" with alarms at both 7:15am and 7:15pm names neither: she asks which
            if ampm.isEmpty, Set(named.compactMap { $0.alarm?.hour }).count > 1 { return [] }
            return named.map(\.id)
        }
        if let word = m.group(4)?.lowercased(), word != "routine" {
            return armed.filter { $0.name.lowercased().split(separator: " ").contains(Substring(word)) }.map(\.id)
        }
        // "stop my routine alarms": all of them; a bare "stop my alarms" is her hands' (every alarm), not this door's
        return m.group(4)?.lowercased() == "routine" ? armed.map(\.id) : []
    }

    public static func off(_ text: String) -> Bool { off.found(text.replacingOccurrences(of: "’", with: "'")) }

    /// "Stop the 7:15 alarms" when alarms ring at both 7:15am and 7:15pm: the time to ask about, else nil.
    public static func ambiguous(_ text: String, in routines: [Routine]) -> (hour: Int, minute: Int)? {
        let t = text.replacingOccurrences(of: "’", with: "'")
        guard let m = stop.search(t), m.group(3) == nil, let h = Int(m.group(1) ?? ""), h < 12 else { return nil }
        let mm = Int(m.group(2) ?? "") ?? 0
        let hours = Set(routines.compactMap { $0.alarm }.filter { $0.minute == mm && ($0.hour == h || $0.hour == h + 12) }.map(\.hour))
        return hours.count > 1 ? (h, mm) : nil
    }
}

extension RoutineBook {
    /// Right after a routine is kept: the offer, once, when it has a start time, no alarm and was never offered.
    /// Returns the offer's line, and waits one turn on their yes.
    public mutating func offerAlarm(_ routineId: String, now: Date? = nil) -> String? {
        guard let i = routines.firstIndex(where: { $0.id == routineId }), routines[i].active, routines[i].alarm == nil,
              !routines[i].alarmOffered, let start = routines[i].start else { return nil }
        routines[i].alarmOffered = true
        alarmOffer = routineId
        alarmOfferedAt = now
        return RoutineAlarms.offerLine(routines[i], hour: start.hour, minute: start.minute)
    }

    /// Their answer to the offer: yes books (from the next plan), as turn `turnId`'s.
    public mutating func answerOffer(_ yes: Bool, turnId: String?, now: Date? = nil) -> String? {
        guard let id = alarmOffer else { return nil }
        alarmOffer = nil
        // review-66 SHOULD 2: an offer left unanswered for long is not answered by a "sure" much later
        if let now, let at = alarmOfferedAt, now.timeIntervalSince(at) > RoutineAlarms.answerWindow { return nil }
        guard yes else { return RoutineAlarms.noAlarmLine }
        guard let i = routines.firstIndex(where: { $0.id == id }), let start = routines[i].start else { return nil }
        let a = RoutineAlarm(hour: start.hour, minute: start.minute, turnId: turnId)
        routines[i].alarm = a
        return RoutineAlarms.setLine(routines[i], a)
    }

    public mutating func dropOffer() { alarmOffer = nil }

    /// review-66 SHOULD 5: the memory screen's alarm row: on at the routine's start (or the time they pick), off.
    public mutating func setAlarm(_ routineId: String, hour: Int?, minute: Int?) {
        guard let i = routines.firstIndex(where: { $0.id == routineId }) else { return }
        guard let hour, let minute, (0...23).contains(hour), (0...59).contains(minute) else { routines[i].alarm = nil; return }
        routines[i].alarm = RoutineAlarm(hour: hour, minute: minute, turnId: nil, skips: routines[i].alarm?.skips ?? [])
        routines[i].alarmOffered = true
    }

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

    /// review-66 MUST 3: the alarms each routine wants (weekly on each day it runs, or once the week after a skipped
    /// day), what to book and what to withdraw. Old skips are dropped. A routine whose wanted alarms are all booked is
    /// no longer in trouble.
    public mutating func planAlarms(now: Date, calendar cal: Calendar) -> (book: [RoutineAlarmSpec], withdraw: [RoutineAlarmBooked]) {
        let today = cal.startOfDay(for: now)
        let todayKey = Habits.dayKey(today, calendar: cal)
        off.removeAll { $0.day < todayKey }
        var wanted: [RoutineAlarmSpec] = []
        for i in routines.indices {
            guard var a = routines[i].alarm else { continue }
            a.skips.removeAll { $0 < todayKey }
            routines[i].alarm = a
            guard routines[i].active else { continue }
            for weekday in routines[i].days {
                // the next time this weekday's alarm rings
                guard let next = (0...7).lazy.compactMap({ ahead -> Date? in
                    guard let day = cal.date(byAdding: .day, value: ahead, to: today),
                          cal.component(.weekday, from: day) == weekday,
                          let at = cal.date(bySettingHour: a.hour, minute: a.minute, second: 0, of: day), at > now else { return nil }
                    return day
                }).first else { continue }
                var spec = RoutineAlarmSpec(routineId: routines[i].id, weekday: weekday, hour: a.hour, minute: a.minute)
                if a.skips.contains(Habits.dayKey(next, calendar: cal)) || wholeOff(routines[i], day: Habits.dayKey(next, calendar: cal)),
                   let week = cal.date(byAdding: .day, value: 7, to: next) {
                    spec.once = Habits.dayKey(week, calendar: cal)
                }
                wanted.append(spec)
            }
        }
        let want = Set(wanted)
        let stale = alarmsBooked.filter { !want.contains($0.spec) }
        alarmsBooked.removeAll { !want.contains($0.spec) }
        let have = Set(alarmsBooked.map(\.spec))
        let book = wanted.filter { !have.contains($0) }
        let pending = Set(book.map(\.routineId))
        alarmTrouble.removeAll { !pending.contains($0) }
        return (book, stale)
    }

    /// The phone took it (as an alarm, or as the notification that stands in for one).
    public mutating func alarmBooked(_ spec: RoutineAlarmSpec, id: String, way: RoutineAlarmWay) {
        alarmsBooked.removeAll { $0.spec == spec }
        alarmsBooked.append(RoutineAlarmBooked(id: id, spec: spec, way: way))
    }

    /// review-66 MUST 3: a booking the phone refused on a later pass: the routine row says so until one books.
    public mutating func alarmFailed(_ routineId: String) {
        if !alarmTrouble.contains(routineId) { alarmTrouble.append(routineId) }
    }

    /// Whether any of a routine's alarms stands in as a notification.
    public func alarmIsNotification(_ routineId: String) -> Bool {
        alarmsBooked.contains { $0.spec.routineId == routineId && $0.way == .notification }
    }

    /// Delete All: what was booked is forgotten (the caller cancelled it first).
    public mutating func forgetBooked() { alarmsBooked = [] }
}
