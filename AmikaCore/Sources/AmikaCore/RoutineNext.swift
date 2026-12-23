import Foundation

// routines step 4 (docs/briefs/routines.md): what's next. She knows where they are in today's routine from the clock
// (signals later): "what's next?" gets the next step in fixed words, and one nudge per routine and day comes before the
// step that needs it ("Run in 20 minutes."), through the one proactive gate as kind .routine: theirs, so not
// counted in the day's budget; held by quiet hours, a care episode and the check-in window after a flagged turn, never
// moved to a later time, never said twice. On the
// Watch it comes as the iPhone notification's mirror (a tap on the wrist when the Watch is worn and the iPhone locked;
// not measured). No model call; made-up routines in the tests, never the real date or hour (R-024).

/// A nudge to pass the gate.
public struct RoutineNudge: Sendable, Equatable {
    /// "amika-routine-<routine id>-<day>".
    public var identifier: String
    public var routineId: String
    public var day: String
    public var fireAt: Date
    public var text: String
}

public enum RoutineNext {
    public static let prefix = "amika-routine-"
    /// How long before its step a nudge comes.
    public static let lead = 20

    // MARK: - "What's next?"

    static let asks = PyRe(#"^\s*(?:(?:ok(?:ay)?|so|and|hey\s+amika|amika)[\s,]+)*(?:what(?:'s|\s+is|s)\s+(?:next|left)|what\s+(?:do\s+i\s+do|comes|should\s+i\s+do|have\s+i\s+got)\s+next|what's\s+my\s+next\s+step)(?:\s+(?:today|now|for\s+me|in\s+my\s+(?:\w+\s+)?routine))*\s*[?.!]*\s*$"#, [.i])

    public static func asks(_ text: String) -> Bool { asks.found(text.replacingOccurrences(of: "’", with: "'")) }

    /// The steps of today's active routines, in time order, each with its routine.
    static func today(_ book: RoutineBook, now: Date, calendar cal: Calendar) -> [(routine: Routine, step: RoutineStep, at: Date)] {
        let day = cal.startOfDay(for: now)
        let key = Habits.dayKey(day, calendar: cal)
        return book.routines.filter { $0.active && $0.known }.flatMap { r in
            r.schedule(on: day, calendar: cal).filter { !book.isOff(r, $0.step, day: key) }.map { (r, $0.step, $0.at) }
        }.sorted { $0.at < $1.at }
    }

    /// Her answer to "what's next?", or nil when they keep no active routine she can place (her mind answers then): one
    /// typed or kept some other way, with a step of no kind she knows, is never read out unasked (RoutineKind).
    public static func answer(_ book: RoutineBook, now: Date, calendar cal: Calendar) -> String? {
        guard book.routines.contains(where: { $0.active && $0.known }) else { return nil }
        let steps = today(book, now: now, calendar: cal)
        guard !steps.isEmpty else { return "No routine today." }
        guard let next = steps.first(where: { $0.at > now }) else { return "That's everything in your routines for today." }
        let at = RoutineTold.clock(cal.component(.hour, from: next.at), cal.component(.minute, from: next.at))
        let mins = Int((next.at.timeIntervalSince(now) / 60).rounded(.up))
        let when = mins <= 60 ? "at \(at), in \(mins) minute\(mins == 1 ? "" : "s")" : "at \(at)"
        // the step they are on: the last one begun in the same routine
        if let now = steps.last(where: { $0.at <= now && $0.routine.id == next.routine.id }) {
            return "You're on \(now.routine.spoken(now.step)). Next: \(next.step.spoken) \(when)."
        }
        if next.routine.single { return "Next: \(next.routine.spoken) \(when)." }
        return "Next in \(next.routine.spoken): \(next.step.spoken) \(when)."
    }

    static let asksWhen = PyRe(#"^\s*(?:when|what\s+(?:time|days?))(?:'s|\s+(?:do|is|are))\s+(?:(?:i|we)\s+)?(.{2,40}?)\s*[?.!]*\s*$"#, [.i])

    /// "When do I go to the gym?" for one thing she keeps: "Gym on Tue and Thu at 7pm." Anything else is her mind's. A
    /// turn the routine door answers is not in her memory, so her mind could not say.
    public static func when(_ text: String, book: RoutineBook) -> String? {
        guard let what = asksWhen.search(RoutineChange.plain(text))?.group(1), let (r, _) = RoutineChange.find(what, in: book),
              r.single, r.known else { return nil }
        return RoutineTold.oneText(r) + "."
    }

    // MARK: - The nudge

    /// "Run in 20 minutes."
    public static func line(_ step: RoutineStep, of r: Routine) -> String {
        let what = r.spoken(step)
        return (what.prefix(1).uppercased() + what.dropFirst()) + " in \(lead) minutes."
    }

    /// One nudge per active routine and day, today and tomorrow, after `now`: before the first step after the start
    /// that begins at least `lead` minutes after it (so it never comes before the routine's alarm). None for a routine
    /// with no such step. One thing alone ("gym at 7") gets it before the thing itself, unless its alarm rings then.
    public static func nudges(_ book: RoutineBook, now: Date, calendar cal: Calendar) -> [RoutineNudge] {
        var out: [RoutineNudge] = []
        let today = cal.startOfDay(for: now)
        for r in book.routines where r.active && r.known {
            for ahead in 0..<RoutineAlarms.daysAhead {
                guard let day = cal.date(byAdding: .day, value: ahead, to: today) else { continue }
                let key = Habits.dayKey(day, calendar: cal)
                let whole = r.schedule(on: day, calendar: cal)
                let plan = whole.filter { !book.isOff(r, $0.step, day: key) }
                guard let start = whole.first?.at,
                      let target = r.single ? (r.alarm == nil ? plan.first : nil)
                          : plan.first(where: { $0.at.timeIntervalSince(start) > TimeInterval(lead * 60) }) else { continue }
                let at = target.at.addingTimeInterval(-TimeInterval(lead * 60))
                guard at > now else { continue }
                out.append(RoutineNudge(identifier: "\(prefix)\(r.id)-\(key)", routineId: r.id, day: key, fireAt: at,
                                        text: line(target.step, of: r)))
            }
        }
        return out
    }
}

extension RoutineNext {
    /// Why a routine they keep gets no nudge, said when they keep it and on the memory screen (the re-check's SHOULD 3):
    /// it would fall in their quiet hours, or no step comes late enough after the start. Nil when it gets one, or when its
    /// alarm rings for the one thing it is.
    public static func noNudgeLine(_ r: Routine, quiet: QuietHours, calendar cal: Calendar) -> String? {
        if !r.known { return "I don't set an alarm or send a nudge for this one." }
        guard !(r.single && r.alarm != nil), let day = (0..<7).lazy.compactMap({ cal.date(byAdding: .day, value: $0, to: Date(timeIntervalSince1970: 0)) })
            .first(where: { r.runs(on: $0, calendar: cal) }) else { return nil }
        let plan = r.schedule(on: cal.startOfDay(for: day), calendar: cal)
        guard let start = plan.first?.at else { return nil }
        guard let target = r.single ? plan.first : plan.first(where: { $0.at.timeIntervalSince(start) > TimeInterval(lead * 60) }) else {
            return "Its steps come too soon after the start for a nudge, so I won't send one."
        }
        guard quiet.contains(target.at.addingTimeInterval(-TimeInterval(lead * 60)), calendar: cal) else { return nil }
        return "A nudge before it would fall in your quiet hours, so I won't send one."
    }
}

extension RoutineBook {
    /// This pass: the nudges to put to the gate (not booked yet), and the booked ones no longer planned (paused,
    /// forgotten, a step moved), to withdraw. What rang is forgotten.
    public mutating func planNudges(now: Date, calendar cal: Calendar) -> (book: [RoutineNudge], withdraw: [String]) {
        nudgesBooked = nudgesBooked.filter { $0.value > now }
        let planned = RoutineNext.nudges(self, now: now, calendar: cal)
        let want = Dictionary(planned.map { ($0.identifier, $0.fireAt) }, uniquingKeysWith: { a, _ in a })
        let stale = nudgesBooked.filter { want[$0.key] != $0.value }.map(\.key).sorted()
        for id in stale { nudgesBooked[id] = nil }
        return (planned.filter { nudgesBooked[$0.identifier] == nil }, stale)
    }

    /// The gate let it through, at `at`.
    public mutating func nudgeBooked(_ nudge: RoutineNudge, at: Date) { nudgesBooked[nudge.identifier] = at }

    /// A care episode began: every nudge not yet rung is withdrawn (a pass after it books them again).
    public mutating func nudgesInCare(now: Date) -> [String] {
        let ids = nudgesBooked.filter { $0.value > now }.map(\.key).sorted()
        nudgesBooked = [:]
        return ids
    }
}

extension ProactiveItem {
    /// A routine's nudge for the gate: for a routine they said yes to (not counted), held in care and the quiet
    /// window; one per routine and day (its own topic).
    public static func routine(_ nudge: RoutineNudge) -> ProactiveItem {
        ProactiveItem(id: nudge.identifier, kind: .routine, topic: "routine-" + nudge.routineId + "-" + nudge.day,
                      text: nudge.text, at: nudge.fireAt, need: .normal)
    }
}
