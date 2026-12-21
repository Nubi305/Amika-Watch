import Foundation

// routines step 5 (docs/briefs/routines.md): routines she suggests from signals she already has. The one signal used
// here: when they first talk to her each day (her memory's turn times; nothing new is collected). When on most of the
// last two weeks' weekdays the first word came in the same morning hour, she asks once: "You've been up around 7 most
// weekdays. Want a morning routine?" Their yes keeps a one-step routine ("get up" at that time, weekdays, source
// suggested; they add steps on the memory screen; she offers no alarm for it, as AlarmKit is never for a routine she learned); no, or anything
// else, keeps nothing, and she does not ask again. She never acts on a suggestion until it is confirmed.
// Not here yet: HealthKit sleep and workouts, the calendar (each needs the person to turn it on first).

public struct RoutineSuggestion: Sendable, Equatable, Codable {
    public var hour: Int
    public var minute: Int
    public var days: [Int]
    /// When her question rang (review-66 SHOULD 2): their answer counts from then for `RoutineSuggest.answerWindow`;
    /// nil in a book written before this field.
    public var askedAt: Date?

    public init(hour: Int, minute: Int, days: [Int], askedAt: Date? = nil) {
        (self.hour, self.minute, self.days, self.askedAt) = (hour, minute, days, askedAt)
    }

    /// Whether a turn at `now` answers it: after it rang and within the window.
    public func open(at now: Date) -> Bool {
        guard let askedAt else { return true }
        return now >= askedAt && now.timeIntervalSince(askedAt) <= RoutineSuggest.answerWindow
    }
}

public enum RoutineSuggest {
    /// Her question is a notification, read when they see it: their answer counts for two hours after it rang.
    public static let answerWindow: TimeInterval = 2 * 3600
    /// Days looked back.
    public static let lookBack = 14
    /// Weekdays (of the last two weeks' ten) with a first word in the same morning hour.
    public static let weekdaysNeeded = 6
    /// The first words' spread, earliest to latest, at most this many minutes.
    public static let spread = 60
    static let morning = 5..<11

    /// The suggestion from the times of their turns (any order), or nil.
    public static func wake(turnTimes: [Date], now: Date, calendar cal: Calendar) -> RoutineSuggestion? {
        let today = cal.startOfDay(for: now)
        guard let from = cal.date(byAdding: .day, value: -lookBack, to: today) else { return nil }
        var first: [String: Int] = [:]  // day -> minutes after midnight of the first turn
        for t in turnTimes where t >= from && t < today {
            guard Routines.weekdays.contains(cal.component(.weekday, from: t)) else { continue }
            let c = cal.dateComponents([.hour, .minute], from: t)
            let mins = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let key = Habits.dayKey(t, calendar: cal)
            first[key] = min(first[key] ?? Int.max, mins)
        }
        let mornings = first.values.filter { morning.contains($0 / 60) }.sorted()
        guard mornings.count >= weekdaysNeeded else { return nil }
        // the tightest run of `weekdaysNeeded` first words
        var best: (spread: Int, mid: Int)?
        for i in 0...(mornings.count - weekdaysNeeded) {
            let run = mornings[i..<(i + weekdaysNeeded)]
            let s = (run.last ?? 0) - (run.first ?? 0)
            if s <= spread, best.map({ s < $0.spread }) ?? true { best = (s, run[run.startIndex + weekdaysNeeded / 2]) }
        }
        guard let mid = best?.mid else { return nil }
        let rounded = Int((Double(mid) / 15).rounded()) * 15
        return RoutineSuggestion(hour: rounded / 60, minute: rounded % 60, days: Routines.weekdays)
    }

    /// "You've been up around 7 most weekdays. Want a morning routine?"
    public static func line(_ s: RoutineSuggestion) -> String {
        let h12 = s.hour % 12 == 0 ? 12 : s.hour % 12
        let at = s.minute == 0 ? "\(h12)" : RoutineTold.clock(s.hour, s.minute)
        return "You've been up around \(at) most weekdays. Want a morning routine?"
    }

    public static func routine(_ s: RoutineSuggestion, id: String, now: Date, turnId: String?) -> Routine {
        Routine(id: id, name: "Morning routine", days: s.days,
                steps: [RoutineStep(id: "step-1", label: "get up", hour: s.hour, minute: s.minute)],
                source: .suggested, confirmed: false, createdAt: now, turnId: turnId)
    }

    public static func keptLine(_ r: Routine) -> String {
        "Kept. Add its steps on the memory screen whenever you like."
    }
    public static let noLine = "Okay. I won't ask again."
}

extension RoutineBook {
    /// Whether she may suggest the wake routine: never asked, and no morning routine kept.
    public var maySuggestWake: Bool {
        !suggestedWake && !routines.contains { ($0.start?.hour ?? 99) < 12 }
    }

    /// She asked (the line went out): asked once only; it waits for their answer.
    public mutating func suggested(_ s: RoutineSuggestion, at: Date? = nil) {
        suggestedWake = true
        var asked = s
        if let at { asked.askedAt = at }
        suggestion = asked
    }

    /// Their answer: yes keeps it confirmed, as turn `turnId`'s. No alarm is offered for it (the memory sweep's do-not
    /// list: AlarmKit overrides silent mode and Focus, so never for a routine she learned); its nudge goes through the gate.
    public mutating func answerSuggestion(_ yes: Bool, id: String, now: Date, turnId: String?) -> String? {
        guard let s = suggestion else { return nil }
        suggestion = nil
        guard yes else { return RoutineSuggest.noLine }
        propose(RoutineSuggest.routine(s, id: id, now: now, turnId: turnId))
        guard case .kept(let r) = confirm(turnId: turnId) else { return RoutineTold.fullLine }
        return RoutineSuggest.keptLine(r)  // no alarm offer: AlarmKit is loud by design, never for a learned routine
    }

    public mutating func dropSuggestion() { suggestion = nil }
}
