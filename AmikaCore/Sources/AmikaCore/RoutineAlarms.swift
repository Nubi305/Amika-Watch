import Foundation

// routines step 3 (docs/briefs/routines.md): alarms she sets for a routine. On a routine they confirm she offers once
// ("Want me to set a 7:15 alarm on weekdays?"). Only on their yes does she book: one weekly AlarmKit alarm for each day
// the routine runs (review-66 MUST 3), so it rings with the app closed; when AlarmKit has no room, a time-sensitive
// notification stands in and she says so. Each pass (planAlarms) books what is missing and takes back what is no longer
// wanted (paused, forgotten, stopped, another time). "Stop the 7:15 alarms" ends them. A flagged turn, a care episode and
// the check-in window after a flagged turn get no offer and approve nothing.
//
// Taking one back can fail: the phone may refuse. Then it stays in `leaving`, every pass asks again, and she says it may
// still ring; it leaves the book only once it is gone (review-66's re-check, MUST A).
//
// A day off ("I'm off tomorrow"): a weekly alarm cannot miss one week, so that weekday's is taken back and once-only
// alarms stand in for the `weeksAhead` weeks after it. The first pass after the quiet day books the weekly one again. If
// the app is not opened in all that time, the last of them comes with a notification that says so, so the weekday never
// goes quiet without a word (the re-check's SHOULD 1). The stand-ins stay booked until the weekly one is.
//
// Not measured: an alarm ringing on a phone.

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
/// weekday is withdrawn and a few of these stand in for the weeks after, until the first pass after the skipped day books
/// the weekly one again.
public struct RoutineAlarmSpec: Sendable, Equatable, Hashable, Codable {
    public var routineId: String
    /// 1 Sunday ... 7 Saturday.
    public var weekday: Int
    public var hour: Int
    public var minute: Int
    /// nil: every week. A local day ("2027-03-09"): that day only.
    public var once: String?
    /// True: not an alarm but the word that this is the last one booked ahead (RoutineAlarms.lastLine), a notification with
    /// the last once-only alarm. nil in a book written before it.
    public var last: Bool?

    public init(routineId: String, weekday: Int, hour: Int, minute: Int, once: String? = nil, last: Bool? = nil) {
        (self.routineId, self.weekday, self.hour, self.minute, self.once) = (routineId, weekday, hour, minute, once)
        self.last = last
    }

    public var isLastWord: Bool { last == true }

    /// The weekly alarm this one stands in for.
    var weekly: RoutineAlarmSpec { RoutineAlarmSpec(routineId: routineId, weekday: weekday, hour: hour, minute: minute) }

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
    /// True: the phone did not say in time whether it took it, so it is only ever cancelled, never counted as set.
    public var unsure: Bool?

    public init(id: String, spec: RoutineAlarmSpec, way: RoutineAlarmWay, unsure: Bool? = nil) {
        (self.id, self.spec, self.way, self.unsure) = (id, spec, way, unsure)
    }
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

    /// How many weeks of once-only alarms stand in after a day off, before the last one says it is the last.
    public static let weeksAhead = 4
    /// The notification with the last of them. Nothing of theirs in it: it may show on the Lock Screen.
    public static let lastLine = "This is the last alarm I could set ahead. Open Amika once and I'll set the rest."

    /// review-66's re-check, MUST A: she asked the phone to cancel these and it refused.
    public static func stillSetLine(_ kept: [RoutineAlarmBooked]) -> String {
        if kept.contains(where: { $0.spec.routineId.isEmpty }) {
            return "Your iPhone wouldn't let me cancel an alarm I set before you deleted everything, so it may still ring. I'll try again each time you open Amika."
        }
        let times = Array(Set(kept.map { [$0.spec.hour, $0.spec.minute] })).sorted { ($0[0], $0[1]) < ($1[0], $1[1]) }
            .map { RoutineTold.clock($0[0], $0[1]) }
        let what = times.count == 1 ? "the \(times[0]) alarm" : "the \(times.dropLast().joined(separator: ", ")) and \(times.last ?? "") alarms"
        return "Your iPhone wouldn't let me cancel \(what) yet, so it may still ring. I'll try again each time you open Amika."
    }
    /// The memory screen's row for the same thing.
    public static func stillSetNote(_ kept: [RoutineAlarmBooked]) -> String? {
        let real = kept.filter { !$0.spec.isLastWord && $0.unsure != true }
        return real.isEmpty ? nil : stillSetLine(real)
    }
    /// Delete All, when the phone kept some: only their ids stay, to cancel them.
    public static func notWipedLine(_ count: Int) -> String {
        "Your iPhone refused to cancel \(count == 1 ? "one of your routine alarms" : "\(count) of your routine alarms"), so "
            + "\(count == 1 ? "it" : "they") may still ring. I kept nothing but what I need to cancel \(count == 1 ? "it" : "them"), and I'll try again each time you open Amika."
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

    /// "I'm off tomorrow." and no more: in a care episode what follows it may be why, and that is not hers to pass over.
    static func offOnly(_ text: String) -> Bool {
        let s = RoutineChange.plain(text)
        return off.search(s).map { PyRe(#"^[\s.!]*$"#).found(s.u16($0.end())) } ?? false
    }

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

extension Routine {
    /// Whether its alarm rings for this step: the only one, or the one at the alarm's time.
    func alarmIsFor(_ s: RoutineStep) -> Bool {
        guard let a = alarm else { return false }
        return single || (s.hour == a.hour && (s.minute ?? 0) == a.minute)
    }
}

extension RoutineBook {
    /// Right after a routine is kept: the offer, once, when it has a start time, no alarm and was never offered.
    /// Returns the offer's line, and waits one turn on their yes.
    public mutating func offerAlarm(_ routineId: String, now: Date? = nil) -> String? {
        guard let i = routines.firstIndex(where: { $0.id == routineId }), routines[i].active, routines[i].alarm == nil,
              !routines[i].alarmOffered, routines[i].known, let start = routines[i].start else { return nil }
        routines[i].alarmOffered = true
        alarmOffer = routineId
        alarmOfferedAt = now
        return RoutineAlarms.offerLine(routines[i], hour: start.hour, minute: start.minute)
    }

    /// Their answer to the offer: yes books (from the next plan), as turn `turnId`'s.
    public mutating func answerOffer(_ yes: Bool, turnId: String?, now: Date? = nil) -> String? {
        guard let id = alarmOffer else { return nil }
        alarmOffer = nil
        guard yes else { return RoutineAlarms.noAlarmLine }
        guard let i = routines.firstIndex(where: { $0.id == id }), let start = routines[i].start else { return nil }
        // review-66 SHOULD 2 and the re-check's SHOULD 4: a "sure" much later sets nothing, and she asks again, so they
        // never think an alarm is set that is not
        if let now, let at = alarmOfferedAt, now.timeIntervalSince(at) > RoutineAlarms.answerWindow {
            (alarmOffer, alarmOfferedAt) = (id, now)
            return RoutineAlarms.offerLine(routines[i], hour: start.hour, minute: start.minute)
        }
        let a = RoutineAlarm(hour: start.hour, minute: start.minute, turnId: turnId)
        routines[i].alarm = a
        return RoutineAlarms.setLine(routines[i], a)
    }

    public mutating func dropOffer() { alarmOffer = nil }

    /// review-66 SHOULD 5: the memory screen's alarm row: on at the routine's start (or the time they pick), off.
    public mutating func setAlarm(_ routineId: String, hour: Int?, minute: Int?) {
        guard let i = routines.firstIndex(where: { $0.id == routineId }) else { return }
        guard let hour, let minute, (0...23).contains(hour), (0...59).contains(minute) else { routines[i].alarm = nil; return }
        guard routines[i].known else { return }  // a step she cannot place: she never rings for it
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

    /// Whether a routine's alarm keeps quiet on that day: they skipped it, everything of it is off, or the step it rings for is.
    func alarmQuiet(_ r: Routine, day: String) -> Bool {
        guard let a = r.alarm else { return true }
        if a.skips.contains(day) || wholeOff(r, day: day) { return true }
        return r.steps.contains { r.alarmIsFor($0) && isOff(r, $0, day: day) }
    }

    /// review-66 MUST 3: the alarms each routine wants (weekly on each day it runs, or once-only ones after a skipped day),
    /// what to book, and what to ask the phone to cancel: everything in `leaving`, those a pass before could not cancel
    /// too. Nothing is forgotten here: `alarmGone` does that once the phone let go (the re-check's MUST A). Old skips are
    /// dropped. A routine whose wanted alarms are all booked is no longer in trouble.
    public mutating func planAlarms(now: Date, calendar cal: Calendar) -> (book: [RoutineAlarmSpec], withdraw: [RoutineAlarmBooked]) {
        let today = cal.startOfDay(for: now)
        let todayKey = Habits.dayKey(today, calendar: cal)
        off.removeAll { $0.day < todayKey }
        if let l = letGo, l.at.map({ now.timeIntervalSince($0) > 24 * 3600 }) ?? true { letGo = nil }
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
                let weekly = RoutineAlarmSpec(routineId: routines[i].id, weekday: weekday, hour: a.hour, minute: a.minute)
                guard alarmQuiet(routines[i], day: Habits.dayKey(next, calendar: cal)) else { wanted.append(weekly); continue }
                let weeks = (1...RoutineAlarms.weeksAhead).compactMap { cal.date(byAdding: .day, value: 7 * $0, to: next) }
                    .map { Habits.dayKey($0, calendar: cal) }.filter { !alarmQuiet(routines[i], day: $0) }
                for day in weeks {
                    var once = weekly
                    once.once = day
                    wanted.append(once)
                    if day == weeks.last {
                        once.last = true
                        wanted.append(once)
                    }
                }
            }
        }
        let want = Set(wanted)
        // still set though she asked for it to go, and wanted again: it is booked as it stands
        for kept in leaving where kept.unsure != true && want.contains(kept.spec) && !alarmsBooked.contains(where: { $0.spec == kept.spec }) {
            alarmsBooked.append(kept)
            leaving.removeAll { $0.id == kept.id }
        }
        let have = Set(alarmsBooked.map(\.spec))
        // once-only alarms stay until the weekly one they stand in for is booked, so a refused booking never leaves the day quiet
        let stale = alarmsBooked.filter { b in !want.contains(b.spec) && !(b.spec.once != nil && want.contains(b.spec.weekly) && !have.contains(b.spec.weekly)) }
        alarmsBooked.removeAll { b in stale.contains { $0.id == b.id } }
        leaving += stale
        let book = wanted.filter { !have.contains($0) }
        let pending = Set(book.filter { !$0.isLastWord }.map(\.routineId))
        alarmTrouble.removeAll { !pending.contains($0) }
        return (book, leaving)
    }

    /// The phone let go of it (or it is no longer there).
    public mutating func alarmGone(_ id: String) { leaving.removeAll { $0.id == id } }

    /// The phone did not say in time whether it took it: each pass makes sure it is gone.
    public mutating func alarmUnsure(_ spec: RoutineAlarmSpec, id: String) {
        leaving.append(RoutineAlarmBooked(id: id, spec: spec, way: .alarm, unsure: true))
    }

    /// No room for the weekly alarm: a once-only one it takes over from, the furthest away, that can make the room.
    public mutating func makeRoom(for spec: RoutineAlarmSpec) -> RoutineAlarmBooked? {
        guard spec.once == nil,
              let out = alarmsBooked.filter({ $0.way == .alarm && $0.spec.once != nil && $0.spec.weekly == spec })
                  .max(by: { ($0.spec.once ?? "") < ($1.spec.once ?? "") }) else { return nil }
        alarmsBooked.removeAll { $0.id == out.id }
        leaving.append(out)
        return out
    }

    /// The re-check's MUST A: her line for a turn whose alarms the phone would not all cancel. `before` is the book as the
    /// turn found it: an alarm already stuck then is said again only when they ask to stop it.
    public func said(_ line: String, before: RoutineBook) -> String {
        let old = Set(before.leaving.map(\.id))
        let kept = leaving.filter { !old.contains($0.id) && !$0.spec.isLastWord && $0.unsure != true }
        return kept.isEmpty ? line : RoutineAlarms.stillSetLine(kept)
    }

    /// "Stop the 7:15 alarms", when they are stopped already and the phone would not let go of them.
    func stuck(_ text: String) -> String? {
        guard let m = RoutineAlarms.stop.search(RoutineChange.plain(text)), let h = Int(m.group(1) ?? "") else { return nil }
        let mm = Int(m.group(2) ?? "") ?? 0
        let kept = leaving.filter { !$0.spec.isLastWord && $0.unsure != true && $0.spec.hour % 12 == h % 12 && $0.spec.minute == mm }
        return kept.isEmpty ? nil : RoutineAlarms.stillSetLine(kept)
    }

    /// Delete All, for the alarms the phone refused to cancel: only their ids are kept (no time, no day, no routine), so
    /// later passes can cancel them. Kept twice is kept once.
    public mutating func keepAfterDeleteAll(_ kept: [RoutineAlarmBooked]) {
        for k in kept where !leaving.contains(where: { $0.id == k.id }) {
            leaving.append(RoutineAlarmBooked(id: k.id, spec: RoutineAlarmSpec(routineId: "", weekday: 1, hour: 0, minute: 0), way: k.way))
        }
    }

    /// "Bring her memory": the book from the file takes this one's place, but what rings on this phone is what this book
    /// booked. All of it goes to `leaving`: the next pass keeps what the new book wants too, and cancels the rest. The
    /// file's own bookings may be another phone's, so they are only ever cancelled, never counted as set.
    public func replaced(by file: RoutineBook) -> RoutineBook {
        var b = file
        let here = leaving + alarmsBooked
        let theirs = (file.leaving + file.alarmsBooked).filter { f in !here.contains { $0.id == f.id } }
        b.leaving = here + theirs.map { RoutineAlarmBooked(id: $0.id, spec: $0.spec, way: $0.way, unsure: true) }
        (b.alarmsBooked, b.alarmTrouble, b.nudgesBooked) = ([], [], nudgesBooked)
        return b
    }

    /// The phone took it (as an alarm, or as the notification that stands in for one).
    public mutating func alarmBooked(_ spec: RoutineAlarmSpec, id: String, way: RoutineAlarmWay) {
        alarmsBooked.removeAll { $0.spec == spec }
        alarmsBooked.append(RoutineAlarmBooked(id: id, spec: spec, way: way))
    }

    /// review-66 MUST 3: a booking the phone refused on a later pass: the routine row says so until one books.
    public mutating func alarmFailed(_ spec: RoutineAlarmSpec) {
        guard !spec.isLastWord else { return }
        if !alarmTrouble.contains(spec.routineId) { alarmTrouble.append(spec.routineId) }
    }

    /// Whether any of a routine's alarms stands in as a notification.
    public func alarmIsNotification(_ routineId: String) -> Bool {
        alarmsBooked.contains { $0.spec.routineId == routineId && $0.way == .notification && !$0.spec.isLastWord }
    }
}
