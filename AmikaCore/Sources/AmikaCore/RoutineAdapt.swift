import Foundation

// routines step 6 (docs/briefs/routines.md): she adapts. When they skip the same step three times ("skip the run
// today"), she asks once whether to change it: "Run hasn't fit lately. Want me to take it out of your morning
// routine?" (no count of what they missed, nothing about how they are). Yes takes the step out; no keeps it and the
// count starts again. Skips older than `window` days do not count, and her question waits RoutineAlarms.answerWindow
// for its answer. A snooze of a routine alarm is not seen (her alarms ring with Stop only): not counted.

public struct RoutineSkip: Sendable, Equatable, Codable {
    public var routineId: String
    public var stepId: String
    public var day: String
}

/// Her question, waiting one turn on their answer.
public struct RoutineAdaptAsk: Sendable, Equatable, Codable {
    public var routineId: String
    public var stepId: String
    /// When she asked (review-66 SHOULD 2); nil in a book written before this field.
    public var askedAt: Date?
}

public enum RoutineAdapt {
    public static let times = 3
    public static let window = 14

    static let skipToday = PyRe(#"^\s*(?:(?:ok(?:ay)?|so)[\s,]+)?(?:i'm\s+|i\s+am\s+|i'll\s+)?(skip(?:ping)?|not\s+doing|no)\s+(?:the\s+|my\s+)?(.{2,40}?)\s+(?:today|tonight)\s*[.!]*\s*$"#, [.i])

    /// "skip the run today": the step of an active routine running today whose label matches, or nil.
    public static func skipped(_ text: String, book: RoutineBook, now: Date, calendar cal: Calendar) -> (Routine, RoutineStep)? {
        guard let m = skipToday.search(text.replacingOccurrences(of: "’", with: "'")), let said = m.group(2)?.lowercased() else { return nil }
        // review-66 SHOULD 4: "no run today" names the step and nothing else ("no point in the run today" is not a skip)
        let exact = (m.group(1) ?? "").lowercased() == "no"
        let words = Set(said.split(separator: " ").map(String.init))
        for r in book.routines where r.active && r.runs(on: now, calendar: cal) {
            if r.single, let s = r.steps.first {  // one thing: its own words, not one word they share
                if RoutineChange.named(said) == RoutineChange.named(s.label) { return (r, s) }
                continue
            }
            for s in r.steps {
                let label = s.label.lowercased()
                if label == said || (!exact && label.split(separator: " ").contains(where: { words.contains(String($0)) && $0.count > 2 })) {
                    return (r, s)
                }
            }
        }
        return nil
    }

    public static func skippedLine(_ r: Routine, _ s: RoutineStep) -> String { r.without(s, "today") }

    public static func askLine(_ r: Routine, _ s: RoutineStep) -> String {
        // never a count of what they missed, and nothing about how they are (the memory sweep's do-not list: no guilt)
        "\(r.spoken(s).prefix(1).uppercased() + r.spoken(s).dropFirst()) hasn't fit lately. "
            + (r.single ? "Want me to let it go?" : "Want me to take it out of \(r.spoken)?")
    }

    public static func takenOutLine(_ r: Routine, _ s: RoutineStep) -> String {
        r.single ? "Okay. I let \(r.spoken) go." : "Okay. I took \(s.spoken) out of \(r.spoken)."
    }

    public static func keptLine(_ r: Routine, _ s: RoutineStep) -> String { "Okay, \(r.spoken(s)) stays." }
}

extension RoutineBook {
    /// A skip of a step on the local day of `now`; her question when it is the third within the window (once). One skip
    /// a day per step counts.
    public mutating func skip(routineId: String, stepId: String, now: Date, calendar cal: Calendar) -> String? {
        let day = Habits.dayKey(now, calendar: cal)
        let oldest = cal.date(byAdding: .day, value: -RoutineAdapt.window, to: cal.startOfDay(for: now)).map { Habits.dayKey($0, calendar: cal) } ?? day
        skips.removeAll { $0.day < oldest }
        if !skips.contains(RoutineSkip(routineId: routineId, stepId: stepId, day: day)) {
            skips.append(RoutineSkip(routineId: routineId, stepId: stepId, day: day))
        }
        guard skips.filter({ $0.routineId == routineId && $0.stepId == stepId }).count >= RoutineAdapt.times,
              let r = routine(routineId), let s = r.steps.first(where: { $0.id == stepId }) else { return nil }
        adaptAsk = RoutineAdaptAsk(routineId: routineId, stepId: stepId, askedAt: now)
        return RoutineAdapt.askLine(r, s)
    }

    /// Their answer to her question: yes takes the step out, no keeps it (the count starts again).
    public mutating func answerAdapt(_ yes: Bool, now: Date? = nil, turnId: String? = nil) -> String? {
        guard let ask = adaptAsk else { return nil }
        adaptAsk = nil
        if let now, let at = ask.askedAt, now.timeIntervalSince(at) > RoutineAlarms.answerWindow { return nil }
        skips.removeAll { $0.routineId == ask.routineId && $0.stepId == ask.stepId }
        guard let i = routines.firstIndex(where: { $0.id == ask.routineId }),
              let s = routines[i].steps.first(where: { $0.id == ask.stepId }) else { return nil }
        guard yes else { return RoutineAdapt.keptLine(routines[i], s) }
        if routines[i].single {  // one thing: yes lets the whole of it go
            let r = routines.remove(at: i)
            if let turnId { letGo = RoutineLetGo(routine: r, turnId: turnId, at: now) }
            return RoutineAdapt.takenOutLine(r, s)
        }
        // a routine is kept with one step at least: the last step is never taken out this way
        guard routines[i].steps.count > 1 else { return RoutineAdapt.keptLine(routines[i], s) }
        let was = routines[i]
        routines[i].steps.removeAll { $0.id == ask.stepId }
        touched(ask.routineId, turn: turnId, was: was)  // a late flag on this yes puts the step back
        return RoutineAdapt.takenOutLine(routines[i], s)
    }

    public mutating func dropAdapt() { adaptAsk = nil }
}
