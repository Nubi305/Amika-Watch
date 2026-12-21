import Foundation

// routines step 4 (docs/briefs/routines.md): what's next. She knows where they are in today's routine from the clock
// (signals later): "what's next?" gets the next step in fixed words, and one nudge per routine and day comes before the
// step that needs it ("Run in 20 minutes."), through the one proactive gate as kind .routine: counted in the day's
// budget, held by quiet hours, a care episode and the check-in window after a flagged turn, never said twice. On the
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
        return book.routines.filter(\.active).flatMap { r in
            r.schedule(on: day, calendar: cal).map { (r, $0.step, $0.at) }
        }.sorted { $0.at < $1.at }
    }

    /// Her answer to "what's next?", or nil when they keep no active routine (her mind answers then).
    public static func answer(_ book: RoutineBook, now: Date, calendar cal: Calendar) -> String? {
        guard book.routines.contains(where: \.active) else { return nil }
        let steps = today(book, now: now, calendar: cal)
        guard !steps.isEmpty else { return "No routine today." }
        guard let next = steps.first(where: { $0.at > now }) else { return "That's everything in your routines for today." }
        let at = RoutineTold.clock(cal.component(.hour, from: next.at), cal.component(.minute, from: next.at))
        let mins = Int((next.at.timeIntervalSince(now) / 60).rounded(.up))
        let when = mins <= 60 ? "at \(at), in \(mins) minute\(mins == 1 ? "" : "s")" : "at \(at)"
        // the step they are on: the last one begun in the same routine
        if let now = steps.last(where: { $0.at <= now && $0.routine.id == next.routine.id }) {
            return "You're on \(now.step.label). Next: \(next.step.label) \(when)."
        }
        return "Next in your \(next.routine.name.lowercased()): \(next.step.label) \(when)."
    }

    // MARK: - The nudge

    /// "Run in 20 minutes."
    public static func line(_ step: RoutineStep) -> String {
        (step.label.prefix(1).uppercased() + step.label.dropFirst()) + " in \(lead) minutes."
    }

    /// One nudge per active routine and day, today and tomorrow, after `now`: before the first step after the start
    /// that begins at least `lead` minutes after it (so it never comes before the routine's alarm). None for a routine
    /// with no such step.
    public static func nudges(_ book: RoutineBook, now: Date, calendar cal: Calendar) -> [RoutineNudge] {
        var out: [RoutineNudge] = []
        let today = cal.startOfDay(for: now)
        for r in book.routines where r.active {
            for ahead in 0..<RoutineAlarms.daysAhead {
                guard let day = cal.date(byAdding: .day, value: ahead, to: today) else { continue }
                let plan = r.schedule(on: day, calendar: cal)
                guard let start = plan.first?.at,
                      let target = plan.dropFirst().first(where: { $0.at.timeIntervalSince(start) > TimeInterval(lead * 60) }) else { continue }
                let at = target.at.addingTimeInterval(-TimeInterval(lead * 60))
                guard at > now else { continue }
                let key = Habits.dayKey(day, calendar: cal)
                out.append(RoutineNudge(identifier: "\(prefix)\(r.id)-\(key)", routineId: r.id, day: key, fireAt: at,
                                        text: line(target.step)))
            }
        }
        return out
    }
}

extension RoutineBook {
    /// This pass: the nudges to put to the gate (not booked yet), and the booked ones no longer planned (paused,
    /// forgotten, a step moved), to withdraw. What rang is forgotten.
    public mutating func planNudges(now: Date, calendar cal: Calendar) -> (book: [RoutineNudge], withdraw: [String]) {
        nudgesBooked = nudgesBooked.filter { $0.value > now }
        let planned = RoutineNext.nudges(self, now: now, calendar: cal)
        let want = Dictionary(planned.map { ($0.identifier, $0.fireAt) }, uniquingKeysWith: { a, _ in a })
        let stale = nudgesBooked.filter { want[$0.key] == nil }.map(\.key).sorted()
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
    /// A routine's nudge for the gate: hers, unprompted (counted in the day's budget), held in care and the quiet
    /// window; one per routine and day (its own topic).
    public static func routine(_ nudge: RoutineNudge) -> ProactiveItem {
        ProactiveItem(id: nudge.identifier, kind: .routine, topic: "routine-" + nudge.routineId + "-" + nudge.day,
                      text: nudge.text, at: nudge.fireAt, need: .normal)
    }
}
