import Foundation

// Habits (docs/research/REPO_SWEEP_2026-12.md idea #8, the habits part; ideas from Miru and MochiBot, rebuilt here,
// R-017). They name a habit ("new habit: drink water at 9am", "help me make a habit of walking 20 minutes at 7pm"),
// and she checks in at that time every day in fixed words with no model call. One tap Done, on the notification, the
// Watch or Home. A streak and the week's progress show on the Watch and on Home. A missed day is never scolded: the
// streak restarts quietly, and no line ever names a missed day. Each check-in passes the one proactive gate as kind
// .habit: asked for (they named it), so not counted in the day's 2, and at the time they set even inside quiet hours;
// held by care, a snooze and the check-in window after a flagged turn (R-2200) like every line she says first.

public struct Habit: Sendable, Equatable, Codable, Identifiable {
    public var id: String
    /// Their words for it, cut to `Habits.nameLimit` ("drink water").
    public var name: String
    public var hour: Int
    public var minute: Int
    public var createdAt: Date
    /// The local days it was done ("2027-03-01"), oldest first, at most `Habits.daysKept`.
    public var done: [String]
    /// The turn that named it: a late crisis flag on that turn drops it (D-67001, crisis-late).
    public var turnId: String?

    public init(id: String, name: String, hour: Int, minute: Int, createdAt: Date, done: [String] = [], turnId: String? = nil) {
        (self.id, self.name, self.hour, self.minute, self.createdAt) = (id, name, hour, minute, createdAt)
        (self.done, self.turnId) = (done, turnId)
    }
}

/// A check-in to book: one per habit and day.
public struct HabitNudge: Sendable, Equatable {
    /// "amika-habit-<id>-<day>".
    public var identifier: String
    public var habitId: String
    public var day: String
    public var fireAt: Date
    public var text: String
}

/// What the Watch and Home show for one habit.
public struct HabitProgress: Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var time: String
    public var doneToday: Bool
    /// Days in a row up to today (today counts once done; an open today does not break it).
    public var streak: Int
    /// The last seven days, oldest first, today last.
    public var week: [Bool]

    public init(id: String, name: String, time: String, doneToday: Bool, streak: Int, week: [Bool]) {
        (self.id, self.name, self.time, self.doneToday, self.streak, self.week) = (id, name, time, doneToday, streak, week)
    }

    public var weekCount: Int { week.filter { $0 }.count }
    /// "3 days in a row" / "Done today" / "" (never a word about a missed day).
    public var streakText: String { streak >= 2 ? "\(streak) days in a row" : doneToday ? "Done today" : "" }
    /// "4 of 7 this week".
    public var weekText: String { "\(weekCount) of 7 this week" }
}

public enum Habits {
    public static let prefix = "amika-habit-"
    public static let maxHabits = 8
    public static let nameLimit = 40
    public static let daysKept = 400
    /// Booked for today and tomorrow (each return to the front and each Done books on).
    public static let daysAhead = 2
    public static let defaultHour = 9

    // MARK: - Naming one

    public struct Order: Sendable, Equatable {
        public var name: String
        public var hour: Int
        public var minute: Int
        /// The time was said (else `defaultHour`).
        public var timed: Bool
        /// Public: the Home card's Add sheet builds one (Compile 50592534808: the memberwise init is internal).
        public init(name: String, hour: Int, minute: Int, timed: Bool) {
            self.name = name; self.hour = hour; self.minute = minute; self.timed = timed
        }
    }

    static let ask = PyRe(#"^\s*(?:(?:please|ok(?:ay)?|hey amika|amika)[\s,]+)*(?:(?:a\s+)?new\s+habit|add\s+(?:a\s+)?(?:new\s+)?habit|start\s+(?:a\s+)?(?:new\s+)?habit|track\s+(?:a\s+)?(?:new\s+)?habit|(?:help\s+me\s+|i\s+want\s+to\s+|i'd\s+like\s+to\s+|let's\s+)?(?:make|build|start|form)\s+(?:a\s+)?habit\s+(?:of|to))\s*(?::|-|,|to|of|called)?\s+(.+?)\s*[.!]*\s*$"#, [.i])
    static let atTime = PyRe(#"(?:\s*,)?\s+(?:(?:every|each)\s+(?:day|morning|evening|night)\s+|daily\s+)?at\s+(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?(?:\s+(?:every\s+day|each\s+day|daily))?$"#, [.i])
    static let everyDay = PyRe(#"(?:\s*,)?\s+(?:every\s+day|each\s+day|daily)$"#, [.i])

    /// A habit they name, or nil (a reminder, a question or anything else is not one).
    public static func order(_ text: String) -> Order? {
        guard !text.contains("?"), let m = ask.search(text), var rest = m.group(1) else { return nil }
        var hour = defaultHour, minute = 0, timed = false
        if let t = atTime.search(rest), let h = Int(t.group(1) ?? "") {
            let mm = Int(t.group(2) ?? "") ?? 0
            let ampm = (t.group(3) ?? "").lowercased().replacingOccurrences(of: ".", with: "")
            var hh = h
            if ampm.isEmpty, h > 23 { return nil }
            if !ampm.isEmpty, !(1...12).contains(h) { return nil }
            if ampm == "pm", hh < 12 { hh += 12 }
            if ampm == "am", hh == 12 { hh = 0 }
            guard (0...23).contains(hh), (0...59).contains(mm) else { return nil }
            (hour, minute, timed) = (hh, mm, true)
            rest = rest.u16(0, t.start())
        } else if let e = everyDay.search(rest) {
            rest = rest.u16(0, e.start())
        }
        let name = rest.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ",.;:-\"“”")))
        guard !name.isEmpty, name.count <= 80 else { return nil }
        return Order(name: String(name.prefix(nameLimit)), hour: hour, minute: minute, timed: timed)
    }

    /// "9:00 AM", "7:30 PM".
    public static func time(_ hour: Int, _ minute: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return "\(h12):" + (minute < 10 ? "0\(minute)" : "\(minute)") + (hour < 12 ? " AM" : " PM")
    }

    /// Her fixed line when they name one.
    public static func addedLine(_ habit: Habit, timed: Bool) -> String {
        let when = time(habit.hour, habit.minute)
        let head = timed ? "Okay. Every day at \(when) I'll check in" : "Okay. I'll check in every day at \(when)"
        return "\(head) about \(habit.name). Tap Done when it's done. You can change the time on Home."
    }
    public static let tooManyLine = "You have \(maxHabits) habits already. Remove one on Home first."
    public static func alreadyLine(_ name: String) -> String { "You already have that one: \(name)." }

    /// The check-in, fixed words with no model call. It never mentions a day missed.
    public static func checkIn(_ habit: Habit) -> String { "Time for \(habit.name). Tap Done when it's done." }

    // MARK: - Streaks and the week

    public static func dayKey(_ date: Date, calendar: Calendar) -> String { HourlyMute.dayKey(date, calendar: calendar) }

    public static func progress(_ habit: Habit, now: Date, calendar cal: Calendar) -> HabitProgress {
        let done = Set(habit.done)
        let today = cal.startOfDay(for: now)
        func key(_ back: Int) -> String {
            dayKey(cal.date(byAdding: .day, value: -back, to: today) ?? today, calendar: cal)
        }
        let doneToday = done.contains(key(0))
        // an open today does not break it: count back from today if done, else from yesterday
        var streak = 0
        var back = doneToday ? 0 : 1
        while done.contains(key(back)) { streak += 1; back += 1 }
        let week = (0..<7).reversed().map { done.contains(key($0)) }
        return HabitProgress(id: habit.id, name: habit.name, time: time(habit.hour, habit.minute), doneToday: doneToday,
                             streak: streak, week: week)
    }
}

/// Their habits on this phone, and the check-ins booked from them.
public struct HabitsBook: Sendable, Equatable, Codable {
    public struct Booked: Sendable, Equatable, Codable {
        public var id: String
        public var habitId: String
        public var day: String
        /// When iOS rings it (the gate's time).
        public var fireAt: Date
        /// The habit's time for that day (a retime withdraws and books it again).
        public var ring: Date
    }

    public private(set) var habits: [Habit] = []
    public private(set) var booked: [Booked] = []

    public init() {}

    public enum Added: Sendable, Equatable { case added(Habit), already(Habit), full }

    /// They named one. The same name again changes its time instead of adding a second.
    public mutating func add(_ order: Habits.Order, id: String, now: Date, turnId: String?) -> Added {
        let same = order.name.lowercased()
        if let i = habits.firstIndex(where: { $0.name.lowercased() == same }) {
            guard order.timed, habits[i].hour != order.hour || habits[i].minute != order.minute else { return .already(habits[i]) }
            habits[i].hour = order.hour
            habits[i].minute = order.minute
            return .added(habits[i])
        }
        guard habits.count < Habits.maxHabits else { return .full }
        let habit = Habit(id: id, name: order.name, hour: order.hour, minute: order.minute, createdAt: now, turnId: turnId)
        habits.append(habit)
        return .added(habit)
    }

    /// Home's time change.
    public mutating func retime(_ id: String, hour: Int, minute: Int) {
        guard let i = habits.firstIndex(where: { $0.id == id }), (0...23).contains(hour), (0...59).contains(minute) else { return }
        habits[i].hour = hour
        habits[i].minute = minute
    }

    /// Removed (Home): its check-ins booked are returned, to withdraw.
    public mutating func remove(_ id: String) -> [String] {
        habits.removeAll { $0.id == id }
        return unbook { $0.habitId == id }
    }

    /// A late crisis flag on the turn that named it (D-67001): it goes, with its check-ins.
    public mutating func dropTurn(_ turnId: String) -> [String] {
        let ids = Set(habits.filter { $0.turnId == turnId }.map(\.id))
        guard !ids.isEmpty else { return [] }
        habits.removeAll { ids.contains($0.id) }
        return unbook { ids.contains($0.habitId) }
    }

    /// Done, from the notification, the Watch or Home, for the local day of `at`: that day's check-in is withdrawn if
    /// it has not rung. Done twice is done once.
    public mutating func done(_ id: String, at: Date, calendar cal: Calendar) -> [String] {
        guard let i = habits.firstIndex(where: { $0.id == id }) else { return [] }
        let day = Habits.dayKey(at, calendar: cal)
        if !habits[i].done.contains(day) {
            habits[i].done.append(day)
            habits[i].done.sort()
            if habits[i].done.count > Habits.daysKept { habits[i].done.removeFirst(habits[i].done.count - Habits.daysKept) }
        }
        return unbook { $0.habitId == id && $0.day == day && $0.fireAt > at }
    }

    /// Undone (Home): a tap on Done by mistake.
    public mutating func undo(_ id: String, at: Date, calendar cal: Calendar) {
        guard let i = habits.firstIndex(where: { $0.id == id }) else { return }
        let day = Habits.dayKey(at, calendar: cal)
        habits[i].done.removeAll { $0 == day }
    }

    /// A care episode began: every check-in not yet rung is withdrawn (a pass after it books them again).
    public mutating func inCare(now: Date) -> [String] { unbook { $0.fireAt > now } }

    /// This pass: check-ins for today and tomorrow, after `now`, on days not done, not booked yet; and the booked ones
    /// no longer planned (removed, retimed, done) to withdraw.
    public mutating func plan(now: Date, calendar cal: Calendar) -> (book: [HabitNudge], withdraw: [String]) {
        booked.removeAll { $0.fireAt <= now }
        var nudges: [HabitNudge] = []
        let today = cal.startOfDay(for: now)
        for habit in habits {
            for ahead in 0..<Habits.daysAhead {
                guard let day = cal.date(byAdding: .day, value: ahead, to: today),
                      let at = cal.date(bySettingHour: habit.hour, minute: habit.minute, second: 0, of: day), at > now else { continue }
                let key = Habits.dayKey(day, calendar: cal)
                guard !habit.done.contains(key) else { continue }
                nudges.append(HabitNudge(identifier: "\(Habits.prefix)\(habit.id)-\(key)", habitId: habit.id, day: key,
                                         fireAt: at, text: Habits.checkIn(habit)))
            }
        }
        let planned = Dictionary(nudges.map { ($0.identifier, $0.fireAt) }, uniquingKeysWith: { a, _ in a })
        let withdraw = unbook { planned[$0.id] != $0.ring }
        let have = Set(booked.map(\.id))
        return (nudges.filter { !have.contains($0.identifier) }, withdraw)
    }

    /// iOS took it (at the gate's time).
    public mutating func booked(_ nudge: HabitNudge, at: Date) {
        booked.removeAll { $0.id == nudge.identifier }
        booked.append(Booked(id: nudge.identifier, habitId: nudge.habitId, day: nudge.day, fireAt: at, ring: nudge.fireAt))
    }

    public func progress(now: Date, calendar cal: Calendar) -> [HabitProgress] {
        habits.map { Habits.progress($0, now: now, calendar: cal) }
    }

    private mutating func unbook(_ match: (Booked) -> Bool) -> [String] {
        let ids = booked.filter(match).map(\.id)
        booked.removeAll(where: match)
        return ids
    }
}

extension ProactiveItem {
    /// A habit's check-in for the gate: asked for (not counted), at the time they set (quiet hours do not move
    /// it), held in care.
    public static func habit(_ nudge: HabitNudge) -> ProactiveItem {
        ProactiveItem(id: nudge.identifier, kind: .habit, topic: "habit-" + nudge.habitId + "-" + nudge.day,
                      text: nudge.text, at: nudge.fireAt, need: .normal)
    }
}
