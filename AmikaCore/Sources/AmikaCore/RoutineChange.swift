import Foundation

// routines, the week-sim round: a routine she knows changes, or one day of it is off. "I'm switching the gym to Tuesday
// and Thursday evenings at 7." is read back ("Gym on Tue and Thu at 7pm instead of Mon, Wed and Fri at 6:30. Keep it?")
// and kept only on their yes, as a routine they tell her is; an alarm at the old time ends then, and she says so.
// "Tuesday's gym is off this week." takes that one day out: no what's-next, no nudge and no alarm for it that day, and
// the routine stays. Rules only, no model call; both need a routine she already keeps, else the turn is her mind's.
// The flagged turn, care and the late flag are the door's (RoutineDoor): nothing changes on one, and a late flag on the
// turn that said a day off puts the day back.

/// "The call is on Saturdays at 5pm now", and she keeps no such thing: the new days and time, waiting on which one.
public struct RoutineWhich: Sendable, Equatable, Codable {
    public var days: [Int]?
    public var hour: Int?
    public var minute: Int?
    public var askedAt: Date?
}

/// A step off on one local day.
public struct RoutineOff: Sendable, Equatable, Codable {
    public var routineId: String
    public var stepId: String
    /// "2027-03-09".
    public var day: String
    /// The turn that said so (D-67001).
    public var turnId: String?
}

public enum RoutineChange {
    public enum Read: Sendable, Equatable {
        /// The routine as it would be, and as it is.
        case to(Routine, was: Routine)
        /// A step of a routine of several on other days, or (no step) such a routine at another time: she can't do it here,
        /// and says where they can.
        case inside(Routine, RoutineStep?)
        /// review-66's re-check (MUST B): something of theirs is at another time now, and it is none she can name: she asks
        /// which one, and never keeps it as a new routine.
        case which(RoutineWhich)
    }

    /// One day of one step.
    public struct DayOff: Sendable, Equatable {
        public var routine: Routine
        public var step: RoutineStep
        public var day: Date
    }

    // MARK: - Fixed lines

    /// "Gym on Tue and Thu at 7pm instead of Mon, Wed and Fri at 6:30. Keep it?"
    public static func readBack(_ r: Routine, was old: Routine) -> String {
        guard r.single else { return RoutineTold.readBack(r) }
        let days = Routines.daysText(old.days)
        let at = old.start.map { "at \(RoutineTold.clock($0.hour, $0.minute))" } ?? ""
        let was = r.days == old.days ? at : r.start.map { $0 == (old.start ?? (-1, -1)) } == true ? days : "\(days) \(at)"
        return "\(RoutineTold.oneText(r)) instead of \(was). Keep it?"
    }

    public static func insideLine(_ r: Routine, _ s: RoutineStep?) -> String {
        guard let s else { return "You can change \(r.spoken) on the memory screen." }
        return "\(s.spoken.prefix(1).uppercased() + s.spoken.dropFirst()) is part of \(r.spoken). You can change it on the memory screen."
    }

    /// "Okay, no gym on Tuesday. Its alarm skips it too."
    public static func offLine(_ off: DayOff, now: Date, calendar cal: Calendar) -> String {
        off.routine.without(off.step, dayText(off.day, now: now, calendar: cal)) + alarmToo(off.routine, off.step, on: off.day, now: now, calendar: cal)
    }

    /// "today", "tomorrow", "on Friday".
    static func dayText(_ day: Date, now: Date, calendar cal: Calendar) -> String {
        let ahead = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: day).day ?? 0
        return ahead == 0 ? "today" : ahead == 1 ? "tomorrow" : "on \(RoutineAlarms.weekdayNames[cal.component(.weekday, from: day) - 1])"
    }

    /// " Its alarm skips it too.", when it has one still to ring that day.
    static func alarmToo(_ r: Routine, _ s: RoutineStep, on day: Date, now: Date, calendar cal: Calendar) -> String {
        guard r.alarmIsFor(s), let a = r.alarm, let at = cal.date(bySettingHour: a.hour, minute: a.minute, second: 0, of: day), at > now else { return "" }
        return " Its alarm skips it too."
    }

    // MARK: - Reading a change

    /// "I'm switching the gym to …", "I moved piano to …", "move the gym to …" (an order: still read back).
    static let moved = PyRe(#"^(?:(?:i'm|i\s+am|we're|we\s+are|i've|i\s+have|we've|i|we)\s+(?:just\s+)?(?:switch(?:ing|ed)|mov(?:ing|ed)|chang(?:ing|ed)|shift(?:ing|ed))|(?:let's\s+)?(?:switch|move|change|shift))\s+(.{2,40}?)\s+(?:over\s+)?to\s+(.+)$"#)
    /// "Piano is on Sundays now", "the gym is at 8 from now on", "I go to the gym on Tuesdays at 7 now".
    static let nowOn = PyRe(#"^(.{2,40}?)\s+(?:is|are)\s+(.+?)\s*,?\s+(?:now|from\s+now\s+on)$"#)
    /// "Yoga moved to Fridays at 6", "book club has moved to Wednesdays at 7 now".
    static let itMoved = PyRe(#"^(.{2,40}?)(?:'s|\s+(?:has|have|is|are))?\s+(?:been\s+|just\s+|now\s+)*(?:moved|moving|switched|changed|shifted)\s+to\s+(.+?)(?:\s*,?\s+(?:now|from\s+now\s+on))?$"#)
    /// "Now the gym is at 8".
    static let nowIs = PyRe(#"^(?:now|from\s+now\s+on)\s*,?\s+(.{2,40}?)\s+(?:is|are)\s+(.+)$"#)
    static let oneself = PyRe(#"^(?:i|we|he|she|they|you|it|that|this|there)(?:'\w+)?(?:\s+(?:have|has|am|are))?$"#)

    /// A thing at its new days or time: its words and where it went. Never a new routine (RoutineTold.refuses).
    static func restated(_ s: String) -> (what: String, to: String)? {
        let end = PyRe(#"[.!,\s]+$"#).sub(s, "")
        guard let m = nowOn.search(end) ?? itMoved.search(end) ?? nowIs.search(end) else { return nil }
        let what = m.group(1) ?? "", to = m.group(2) ?? ""
        guard !oneself.found(what), when(to, label: "", old: nil) != nil else { return nil }
        return (what, to)
    }

    static let doNow = PyRe(#"^((?:i|we)\s+.+?)\s*,?\s+(?:now|from\s+now\s+on)$"#)
    /// "can you move the gym to …?" asks her to.
    static let polite = PyRe(#"^(?:please|(?:can|could|will|would)\s+you(?:\s+please)?)\s+(?=(?:switch|move|change|shift)\b)"#, [.i])
    static let article = PyRe(#"^(?:the|my|our)\s+"#)

    /// Only a routine she keeps, named as she keeps it, and nothing else in the sentence but its days and time: a "not", an
    /// "if", a "tomorrow" or a "this week" leaves words over, so it is no change.
    public static func read(_ text: String, book: RoutineBook) -> Read? {
        var all = plain(text)
        if let m = polite.search(all) { all = PyRe(#"(?:,?\s*please)?[?.!\s]*$"#, [.i]).sub(all.u16(m.end()), "") }
        guard !all.contains("?"), all.count <= 300, !RoutineHarm.found(all) else { return nil }
        for raw in RoutineTold.sentence.split(all) {
            let s = clean(raw)
            guard !s.isEmpty else { continue }
            var what: String, to: String
            if let m = moved.search(s) { (what, to) = (m.group(1) ?? "", m.group(2) ?? "") }
            else if let m = restated(s) { (what, to) = m }
            else if let m = doNow.search(s), let p = RoutineTold.parseOne(m.group(1) ?? ""), p.steps.count == 1 {
                guard let (r, step) = find(p.steps[0].label, in: book) else {
                    // "I phone my aunt on Saturdays at 5 now", when she keeps a call to their aunt: which one? Nothing of
                    // theirs in it: it is new to her
                    guard book.routines.contains(where: { r in r.active && !words(p.steps[0].label).isDisjoint(with: words(r.name)) }) else { continue }
                    return .which(RoutineWhich(days: p.days, hour: p.steps[0].hour, minute: p.steps[0].minute))
                }
                return changed(r, step, days: p.days, time: p.steps[0].hour.map { ($0, p.steps[0].minute ?? 0) })
            } else { continue }
            guard let (r, step) = find(what, in: book) else {
                // (what they call it is none of hers: only a real new day or time is worth the question)
                guard book.routines.contains(where: \.active), RoutineTold.recurring.found(to + " ,"),
                      !RoutineTold.someoneElse.found(what), RoutineClause.read(what) == .bare,
                      let (days, time) = when(to, label: "", old: nil) else { continue }
                return .which(RoutineWhich(days: days, hour: time?.0, minute: time?.1))
            }
            guard let (days, time) = when(to, label: step?.label ?? "", old: r.start?.hour) else { continue }
            return changed(r, step, days: days, time: time)
        }
        return nil
    }

    /// The days and the time in "Tuesday and Thursday evenings at 7"; nil when it holds neither, or anything else.
    static func when(_ words: String, label: String, old: Int?) -> (days: [Int]?, time: (Int, Int)?)? {
        var s = words, days: [Int] = [], context: RoutineTold.Context = .none
        // the days may end the words here ("to Tuesday and Thursday"): a stop lets the list of names be read as one
        s = PyRe(#"^(?:on\s+)?"#).sub(s, "") + " ,"
        while let m = RoutineTold.recurring.search(s) ?? RoutineTold.oneDay.search(s) {
            let (d, c) = RoutineTold.days(m.group(0) ?? "")
            days += d
            if c != .none { context = c }
            s = s.u16(0, m.start()) + " " + s.u16(m.end())
        }
        if let m = RoutineTold.partOfDay.search(s) ?? PyRe(#"\b(?:mornings?|evenings?|nights?|afternoons?)\b"#).search(s) {
            context = PyRe("morning").found(m.group(0) ?? "") ? .morning : .evening
            s = s.u16(0, m.start()) + " " + s.u16(m.end())
        }
        var time: (Int, Int)?
        if let m = RoutineTold.timeAt.search(s) ?? RoutineTold.timeBare.search(s) ?? bareHour.search(s) {
            guard var h = Int(m.group(1) ?? ""), (0...23).contains(h) else { return nil }
            let mm = Int(m.group(2) ?? "") ?? 0
            guard (0...59).contains(mm) else { return nil }
            let ampm = (m.group(3) ?? "").replacingOccurrences(of: ".", with: "")
            if ampm == "pm", h < 12 { h += 12 }
            if ampm == "am", h == 12 { h = 0 }
            if ampm.isEmpty, h <= 12 {
                // "I moved the gym to 7:15": the same half of the day as before, unless they say
                h = context == .none && old != nil ? ((old ?? 0) >= 12 && h < 12 ? h + 12 : h)
                    : context == .evening && h < 12 ? h + 12 : RoutineTold.hour(h, context: context, label: label, after: nil)
            }
            time = (h, mm)
            s = s.u16(0, m.start()) + " " + s.u16(m.end())
        }
        // anything left is not a time of the week ("a cheaper one", "Denver in June")
        let left = PyRe(#"\b(?:and|at|on|in|the|instead|now|from|then)\b|[^a-z0-9]"#).sub(s, "")
        guard left.isEmpty, !days.isEmpty || time != nil else { return nil }
        return (days.isEmpty ? nil : Routines.cleanDays(days), time)
    }
    static let bareHour = PyRe(#"^\s*(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?\s*,"#)

    /// The routine, or the step of one, that `what` names.
    static func find(_ what: String, in book: RoutineBook) -> (Routine, RoutineStep?)? {
        let w = named(what)
        guard !w.isEmpty else { return nil }
        for r in book.routines where r.active {
            if named(r.name) == w { return (r, r.single ? r.steps.first : nil) }
            if let s = r.steps.first(where: { named($0.label) == w }) { return (r, s) }
        }
        // "the call to my aunt" is "call my aunt": the same words that carry it, and only one thing has them
        let said = words(what)
        guard said.count > 1 else { return nil }
        let same = book.routines.filter { $0.active && $0.single && words($0.name) == said }
        return same.count == 1 ? (same[0], same[0].steps.first) : nil
    }

    /// The words that carry a name: "the call to my aunt" is call, aunt.
    static func words(_ s: String) -> Set<String> {
        let small: Set<String> = ["the", "my", "our", "a", "an", "to", "with", "at", "in", "on", "of", "for", "and", "time", "session"]
        return Set(PyRe(#"[a-z0-9]+"#).findall(s.lowercased())).subtracting(small)
    }

    /// "Which one changed: gym or piano?", or "Do you mean gym?" when she keeps one.
    public static func whichLine(_ book: RoutineBook) -> String {
        let known = book.routines.filter(\.active).prefix(4).map { $0.single ? $0.spoken : $0.name.lowercased() }
        guard known.count > 1 else { return "Do you mean \(known.first ?? "")?" }
        return "Which one changed: " + known.dropLast().joined(separator: ", ") + " or " + (known.last ?? "") + "?"
    }

    /// Their answer to it, "the gym": the change, or nil when it names none she keeps.
    public static func named(_ text: String, to which: RoutineWhich, book: RoutineBook) -> Read? {
        let s = PyRe(#"^(?:it's|it\s+is|i\s+mean(?:t)?|that's)\s+"#).sub(clean(plain(text)), "")
        let one = book.routines.filter(\.active)
        let yes = one.count == 1 && RoutineTold.answer(text) == true ? one.first.map { ($0, $0.single ? $0.steps.first : nil) } : nil
        guard let (r, step) = yes ?? find(s, in: book) else { return nil }
        return changed(r, step, days: which.days, time: which.hour.map { ($0, which.minute ?? 0) })
    }

    /// Words for comparing: "the gym", "go to the gym" and "Gym" are one.
    static func named(_ words: String) -> String {
        let l = RoutineTold.goTo.sub(article.sub(words.lowercased().trimmingCharacters(in: .whitespaces), ""), "")
        return PyRe(#"\s+(?:times?|days?|sessions?)$"#).sub(article.sub(RoutineTold.oneName(l).lowercased(), ""), "")
    }

    static func changed(_ r: Routine, _ step: RoutineStep?, days: [Int]?, time: (Int, Int)?) -> Read? {
        var new = r
        if r.single || step == nil {
            if let days { new.days = days }
            if let time {
                // a whole routine moves by its first timed step only when that is all the time it has
                let timed = new.steps.indices.filter { new.steps[$0].timed }
                guard timed.count == 1 else { return .inside(r, nil) }
                (new.steps[timed[0]].hour, new.steps[timed[0]].minute) = time
            }
        } else if let step, let i = new.steps.firstIndex(where: { $0.id == step.id }) {
            guard days == nil || days == r.days, let time else { return .inside(r, step) }
            (new.steps[i].hour, new.steps[i].minute) = time
        }
        guard new != r else { return nil }
        // an alarm they approved was for the old time: it ends on their yes, and she offers the new one
        if r.alarm != nil { new.alarmOffered = false }
        new.alarm = nil
        return .to(new, was: r)
    }

    // MARK: - One day off

    static let day = #"(today|tonight|tomorrow|"# + RoutineTold.dayName + #")"#
    /// Why, after the words: "…, I've got a late meeting".
    static let because = #"(?:\s*,\s*(?:i've\s+got|i\s+have|i'm\s+(?:at|in|away|out)|there's|because\s+of)\b[^.?!]{0,60})?"#
    static let offs = [
        PyRe(#"^(?:on\s+)?"# + day + #"'s\s+(.{2,40}?)\s+(?:is|was)\s+(?:off|cancel+ed|not\s+happening)(?:\s+this\s+week)?"# + because + "$"),
        PyRe(#"^(.{2,40}?)(?:\s+is|'s|\s+was)\s+(?:off|cancel+ed|not\s+happening)\s+(?:on\s+|this\s+)?"# + day + because + "$"),
        PyRe(#"^(?:i'm|i\s+am|i'll|i\s+will|i)?\s*(?:skip(?:ping)?|missing|(?<=ll\s)miss|not\s+doing|not\s+going\s+to|can't\s+(?:make|do|get\s+to)|(?:can't|won't)\s+make\s+it\s+to)\s+(.{2,40}?)\s+(?:on\s+|this\s+)?"# + day + #"(?:\s+this\s+week)?"# + because + "$"),
        PyRe(#"^(?:there's\s+|there\s+is\s+)?no\s+(.{2,40}?)\s+(?:on\s+|this\s+)?"# + day + #"(?:\s+this\s+week)?"# + because + "$"),
        // review-66's second re-check: "I can't call my aunt on Sunday", "not calling my aunt on Sunday"
        PyRe(#"^(?:i'm\s+|i\s+am\s+|i\s+)?(?:can't|cannot|can\s+not|won't(?:\s+be(?:\s+able\s+to)?)?|will\s+not(?:\s+be)?|not(?:\s+able\s+to|\s+gonna)?|unable\s+to)\s+(.{2,40}?)\s+(?:on\s+|this\s+)?"# + day + #"(?:\s+this\s+week)?"# + because + "$"),
    ]
    /// Which of them says they are not doing it, in a verb.
    static let cannot = offs.count - 1

    /// "Tuesday's gym is off this week": the step and its next such day, when it runs then.
    /// The patterns end at the last word, so a question ("no gym on Friday?") is none.
    public static func dayOff(_ text: String, book: RoutineBook, now: Date, calendar cal: Calendar) -> DayOff? {
        said(text, book: book, now: now, calendar: cal).flatMap { $0.routine.runs(on: $0.day, calendar: cal) ? $0 : nil }
    }

    /// "Skipping the gym tomorrow" when it is not on tomorrow: "Gym isn't on tomorrow anyway." (the re-check's SHOULD 5:
    /// answered, not left to her mind, which does not know their days).
    public static func notOnLine(_ text: String, book: RoutineBook, now: Date, calendar cal: Calendar) -> String? {
        guard let off = said(text, book: book, now: now, calendar: cal), !off.routine.runs(on: off.day, calendar: cal) else { return nil }
        let what = off.routine.spoken(off.step)
        return "\(what.prefix(1).uppercased() + what.dropFirst()) isn't on \(dayText(off.day, now: now, calendar: cal)) anyway."
    }

    /// The step their words take off, and the day, whether or not it runs then.
    static func said(_ text: String, book: RoutineBook, now: Date, calendar cal: Calendar) -> DayOff? {
        let all = plain(text)
        guard all.count <= 200 else { return nil }
        let s = clean(all)
        for (n, re) in offs.enumerated() {
            guard let m = re.search(s) else { continue }
            let what = (n == 0 ? m.group(2) : m.group(1)) ?? "", when = (n == 0 ? m.group(1) : m.group(2)) ?? ""
            guard let (r, found) = found(what, n: n, in: book), let step = found ?? r.steps.first,
                  let day = date(when, now: now, calendar: cal),
                  found != nil || r.steps.count == 1 else { continue }
            return DayOff(routine: r, step: step, day: day)
        }
        return nil
    }

    /// The one it names; "calling my aunt" is "call my aunt" where they say they are not doing it.
    private static func found(_ what: String, n: Int, in book: RoutineBook) -> (Routine, RoutineStep?)? {
        if let it = find(what, in: book) { return it }
        guard n == cannot, let m = PyRe(#"^(\w{2,}?)ing\b"#).search(what), let stem = m.group(1) else { return nil }
        var roots = [stem, stem + "e"]
        if let last = stem.last, stem.dropLast().last == last { roots.append(String(stem.dropLast())) }
        return roots.lazy.compactMap { find($0 + what.u16(m.end()), in: book) }.first
    }

    static func date(_ word: String, now: Date, calendar cal: Calendar) -> Date? {
        let today = cal.startOfDay(for: now)
        switch word {
        case "today", "tonight": return today
        case "tomorrow": return cal.date(byAdding: .day, value: 1, to: today)
        default:
            guard let weekday = RoutineTold.days(word).0.first else { return nil }
            return (0..<7).lazy.compactMap { cal.date(byAdding: .day, value: $0, to: today) }
                .first { cal.component(.weekday, from: $0) == weekday }
        }
    }

    static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func clean(_ s: String) -> String {
        RoutineTold.leadIn.sub(s.lowercased(), "").trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".!,")))
    }
}

extension RoutineBook {
    /// The step is off on `day`.
    public mutating func dayOff(_ r: Routine, _ s: RoutineStep, day: String, turnId: String?) {
        guard !isOff(r, s, day: day) else { return }
        off.append(RoutineOff(routineId: r.id, stepId: s.id, day: day, turnId: turnId))
    }

    public func isOff(_ r: Routine, _ s: RoutineStep, day: String) -> Bool {
        off.contains { $0.routineId == r.id && $0.stepId == s.id && $0.day == day }
    }

    /// Everything of it is off that day: its alarm skips the day.
    func wholeOff(_ r: Routine, day: String) -> Bool { !r.steps.isEmpty && r.steps.allSatisfy { isOff(r, $0, day: day) } }
}
