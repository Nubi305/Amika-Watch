import Foundation

// routines step 2 (docs/briefs/routines.md): a routine they tell her ("weekdays I'm up at 7:15, shower, then run").
// Rules first, no model call: she drafts it, reads it back in fixed words and keeps it only on their yes
// (RoutineBook.propose / confirm). RoutinePlain makes their words plain first and RoutineClause says whose clause it is. Her mind is never asked to keep one. The rules were tuned on the made-up tune set
// in Fixtures/routines_told.json and scored once on its held-out set (RoutineToldTests). A turn the crisis screen
// flagged keeps nothing (the caller does not ask), and a late flag on the turn drops what it kept (RoutineBook.dropTurn).
//
// What counts as a routine: something they do again and again (weekdays, every morning, on Tuesdays, "my evening
// routine is"), and a clock time for at least one step. One step alone ("I go to the gym Mondays at 6:30") counts only
// when they say they do it on days they name (`doing`): never a feeling or a thing that happens. Not a routine: an
// order (an alarm, a reminder, a habit), a question, one day ("tomorrow", "this morning", "on Monday"), the past
// ("yesterday", "I used to"), a wish, someone else's ("my sister runs every morning").

public enum RoutineTold {
    /// A routine read from their words, not yet kept.
    public struct Parsed: Sendable, Equatable {
        public var name: String
        public var days: [Int]
        public var steps: [RoutineStep]

        /// As a draft for the book (unconfirmed, told).
        public func routine(id: String, now: Date, turnId: String?) -> Routine {
            Routine(id: id, name: name, days: days, steps: steps, source: .told, confirmed: false, createdAt: now, turnId: turnId)
        }
    }

    // MARK: - Fixed lines

    /// "Your morning routine, weekdays: get up at 7:15, shower, then run. Keep it?"
    public static func readBack(_ r: Routine) -> String {
        guard !r.single else { return "\(oneText(r)). Keep it?" }
        return "Your \(r.name.lowercased()), \(Routines.daysText(r.days)): \(stepsText(r.steps)). Keep it?"
    }

    public static func keptLine(_ r: Routine) -> String {
        r.single ? "Kept. \(oneText(r))." : "Kept. I know your \(r.name.lowercased()) now."
    }

    /// "Gym on Mon, Wed and Fri at 6:30", "Vitamins every day at 8am".
    static func oneText(_ r: Routine) -> String {
        let s = r.spoken
        return s.prefix(1).uppercased() + s.dropFirst() + " " + RoutineAlarms.on(r.days)
            + (r.start.map { " at \(clock($0.hour, $0.minute))" } ?? "")
    }
    public static let droppedLine = "Okay, I won't keep it."
    public static let fullLine = "You have \(Routines.maxRoutines) routines already. Forget one on the memory screen first."

    /// "get up at 7:15, shower, then run".
    public static func stepsText(_ steps: [RoutineStep]) -> String {
        let parts = steps.map { s -> String in
            guard let h = s.hour else { return s.spoken }
            return "\(s.spoken) at \(clock(h, s.minute ?? 0))"
        }
        guard parts.count > 1 else { return parts.first ?? "" }
        return parts.dropLast().joined(separator: ", ") + ", then " + (parts.last ?? "")
    }

    /// "7:15", "6pm", "10:30pm": short, as people say it.
    public static func clock(_ hour: Int, _ minute: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let mm = minute == 0 ? "" : ":" + (minute < 10 ? "0\(minute)" : "\(minute)")
        return "\(h12)\(mm)" + (hour < 12 ? (minute == 0 ? "am" : "") : "pm")
    }

    /// Their answer to her read-back: true yes, false no, nil anything else (the draft goes, the turn is theirs).
    public static func answer(_ text: String) -> Bool? {
        let said = Soul.normalise(text)
        if Soul.yes.contains(said) || keepYes.contains(said) { return true }
        if Soul.no.contains(said) || keepNo.contains(said) { return false }
        return nil
    }
    static let keepYes: Set<String> = ["keep it", "yes keep it", "yes please keep it", "sure", "please do", "that's right",
                                       "thats right", "correct", "right", "perfect", "sounds good", "yup", "yes that's right"]
    static let keepNo: Set<String> = ["don't keep it", "dont keep it", "no don't", "not quite", "that's wrong", "thats wrong",
                                      "wrong", "forget it"]

    // MARK: - Reading one

    public static func parse(_ text: String) -> Parsed? {
        var all = text.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        all = written(all)
        if RoutineHarm.found(all) { return nil }  // a feeling or a harm in any clause: none of it is drafted
        // a thing at its new time is a change, never a new routine; read before "my yoga is on …" becomes "I have yoga …"
        let told = sentence.split(all)
        let new = told.filter { RoutineChange.restated(RoutineChange.clean($0)) == nil }
        if new.count < told.count { all = new.joined(separator: ". ") }
        let names = RoutineKind.names(in: all)
        guard var p = read(RoutineKind.starts(RoutineKind.plainTimes(RoutineKind.mine(RoutineKind.permitting.sub(all, " ")))), names: names) else { return nil }
        guard RoutineKind.knowsAll(all) else { return nil }  // one clause she cannot place: none of it is drafted
        let small = PyRe(#"\bnights?\b"#, [.i]).found(all) && !PyRe(#"\d\s*p\.?m\b|\b1[3-5]:\d"#, [.i]).found(all)
        for i in p.steps.indices {
            // and what she would read back is a thing of a known kind, not a remark taken for one
            // ("every night at 2" is the small hours, however the clock was read)
            let hour = p.steps[i].hour.map { (13...15).contains($0) && small ? $0 - 12 : $0 }
            guard let kind = RoutineKind.of(p.steps[i].label, names: names), kind.fits(hour: hour, label: p.steps[i].label) else { return nil }
            // "open the curtains at 9, close them at 10, then bed": a day in bed (a nap, or an hour more, is not)
            if kind == .sleep, i > 0, p.steps[i].hour == nil, p.steps[i].duration == nil, let before = p.steps[i - 1].hour, (4..<17).contains(before),
               p.steps[i].label.contains("bed") || p.steps[i].label.contains("sleep") { return nil }
            p.steps[i].known = true
        }
        return p
    }

    /// "sat n sun", "Tue + Thu", "w my cousins", "Tuesday is laundry day": as it would be written out.
    static func written(_ text: String) -> String {
        var s = PyRe(#"(?<=[a-z,])\s+(?:n|'n'|'n|\+)\s+(?=[a-z])"#, [.i]).sub(text, " and ")
        s = PyRe(#"(?<=[a-z,])\s+w/?\s+(?=(?:my|the|a|our)\b)"#, [.i]).sub(s, " with ")
        return PyRe(#"^\s*("# + dayName + #")s?(?:'s|\s+(?:is|are))\s+(?:(?:the|my|a|our)\s+)?(\w+\s+(?:day|night))\b(?!\s*(?:off|out))\s*(?:,|so\b|and\b)?"#, [.i]).sub(s) { "every \($0.group(1) ?? "") " }
    }

    /// As much of a long label as fits, in whole words, with no "with", "in" or "the" left hanging.
    static func short(_ label: String) -> String {
        guard label.count > Routines.labelLimit else { return label }
        var words = String(label.prefix(Routines.labelLimit + 1)).split(separator: " ").dropLast()
        while let last = words.last, RoutineKind.prepositions.contains(String(last)) || RoutineKind.determiners.contains(String(last)) || last == "and" { words = words.dropLast() }
        return words.isEmpty ? String(label.prefix(Routines.labelLimit)) : words.joined(separator: " ")
    }

    /// The rules' own reading of words whose every clause is placed.
    static func read(_ text: String, names: Set<String>? = nil) -> Parsed? {
        var all = text
        all = RoutinePlain.topics(RoutinePlain.tag.sub(all.lowercased(), ""))
        guard !all.contains("?"), all.count <= 300, Habits.order(all) == nil else { return nil }
        // one sentence at a time ("… then toast. I don't work weekends"): a sentence that is not a routine of theirs
        // (a "don't", someone else's, a plan) is left out, and the first that is one is the routine
        let sentences = sentence.split(all)
        guard sentences.count > 1 else { return parseOne(all, names: names) }
        let kept = sentences.filter { !refuses(plainer($0)) }
        guard !kept.isEmpty else { return nil }
        for one in kept { if let p = parseOne(one, names: names) { return p } }
        return kept.count == sentences.count ? parseOne(all, names: names) : nil
    }

    /// Their words say it is not a routine of theirs: an order, one day, the past, a wish or plan, a "never", someone
    /// else's, "every other day", a change to something (RoutineChange reads it, when she keeps it).
    static func refuses(_ s: String) -> Bool {
        notOne.found(s) || someoneElse.found(s) || negated.found(s) || notYet.found(s) || notEvery.found(s)
            || RoutineChange.moved.found(s) || RoutineClause.past.found(s) || RoutineClause.unreal.found(s)
    }

    /// "I've got" is "I have", noon and midnight are times, and "without fail" is no step.
    static func plainer(_ s: String) -> String {
        var out = RoutinePlain.asides(RoutineClause.faithful.sub(leadIn.sub(RoutinePlain.clock(s.lowercased()), ""), ""))
        out = PyRe(#"\b(?:i|we)(?:'ve|\s+have)\s+got\b"#).sub(why.sub(out, ""), "i have")
        out = PyRe(#"\b(?:i|we)(?:'ve|\s+have)\s+been\s+(?=\w+ing\b)"#).sub(out, "i'm ")
        out = PyRe(#"\b(?:at\s+)?(?:12\s+)?noon\b"#).sub(out, "at 12pm")
        return PyRe(#"\b(?:at\s+)?midnight\b"#).sub(out, "at 12am")
    }

    /// `names`: the names in words RoutineKind has placed, every clause of them: then what is of no kind is a remark, and no step.
    static func parseOne(_ text: String, names: Set<String>? = nil) -> Parsed? {
        var s = plainer(text)
        if refuses(s) { return nil }

        // the routine's own name ("my evening routine is"), then the days
        var name: String?
        var nameWord: String?
        var hasName = false
        if let m = named.search(s) {
            hasName = true
            nameWord = m.group(1)
            name = nameWord.map { ($0.prefix(1).uppercased() + $0.dropFirst()) + " routine" } ?? nil
            s = s.u16(0, m.start()) + " , " + s.u16(m.end())
        }
        var days: [Int] = []
        var context: Context = nameWord.map { evening.found($0) ? .evening : morning.found($0) ? .morning : .none } ?? .none
        var found = hasName || habitual.found(s)
        var said = false  // the days were named
        var sets: [Set<Int>] = []
        var nights = false  // "every night"
        while let m = recurring.search(s) {
            let (d, c) = Self.days(m.group(0) ?? "")
            days += d
            if let have = sets.first(where: { !$0.isSubset(of: d) && !Set(d).isSubset(of: $0) }), !have.isEmpty { return nil }  // "Mondays I swim at 7, Thursdays I row at 6": two routines in one breath
            sets.append(Set(d))
            if c != .none { context = c }
            (found, said) = (true, true)
            if (m.group(0) ?? "").contains("night") { nights = true }
            s = s.u16(0, m.start()) + " , " + s.u16(m.end())
        }
        guard found else { return nil }
        // "Sunday lunch at 1 is always at my sister's": a day is said, and not which days it is done on
        if !said, nameWord == nil, oneDay.found(s) { return nil }
        if days.isEmpty { days = nameWord.map(namedDays) ?? Routines.everyDay }
        // "At 8 every morning I give my mum a call": the time said first is the first thing's
        if let m = timeFirst.search(s) {
            let rest = s.u16(m.end())
            let cut = split.search(rest)?.start() ?? (rest as NSString).length
            s = rest.u16(0, cut) + " " + (m.group(1) ?? "") + rest.u16(cut)
        }
        if afterWork.found(s) { context = context == .morning ? .morning : .evening }

        // the steps
        var steps: [RoutineStep] = []
        var lastHour: Int?
        var theyDo = false, times = 0
        var chat = false  // the last clause was said in passing, and what follows it may be too
        var another = false  // the last clause was someone else's: a bare one after it may be too
        let pieces = split.pieces(s)
        for (at, (raw, led)) in pieces.enumerated() {
            var seg = raw
            var hour: Int?, minute: Int?, duration: Int?, offset: Int?
            if let m = later.search(seg) {
                offset = minutes(m.group(1) ?? "", m.group(2) ?? "")
                seg = seg.u16(0, m.start()) + " " + seg.u16(m.end())
            }
            if let m = lasting.search(seg) {
                duration = minutes(m.group(1) ?? "", m.group(2) ?? "")
                seg = seg.u16(0, m.start()) + " " + seg.u16(m.end())
            }
            // "then it's a quick shower": a step
            if RoutineClause.itsA.found(seg), led.contains("then") {
                let rest = RoutineClause.itsA.sub(seg, "")
                if RoutineClause.starts(rest) { seg = rest }
            }
            // "at 6:30 in the morning": the part of the day says which 6:30, and is no step
            var part: Context = .none
            if timeAt.found(seg) || timeBare.found(seg), let m = partOfDay.search(seg) {
                part = evening.found(m.group(0) ?? "") || (m.group(0) ?? "").contains("afternoon") ? .evening : .morning
                seg = seg.u16(0, m.start()) + " " + seg.u16(m.end())
            }
            if let m = timeAt.search(seg) ?? timeBare.search(seg) {
                guard var h = Int(m.group(1) ?? ""), (0...23).contains(h) else { return nil }
                let mm = Int(m.group(2) ?? "") ?? 0
                guard (0...59).contains(mm) else { return nil }
                let ampm = (m.group(3) ?? m.group(4) ?? "").replacingOccurrences(of: ".", with: "")
                if ampm == "pm" || (ampm.isEmpty && part == .evening), h < 12 { h += 12 }
                if ampm == "am", h == 12 { h = 0 }
                // a time alone belongs to the step before, so that step's words say which half of the day
                let rest = seg.u16(0, m.start()) + " " + seg.u16(m.end())
                let about = Self.label(rest).isEmpty ? steps.last?.label ?? seg : seg
                // "06:15" is a 24-hour clock: as said
                let clock24 = (m.group(1) ?? "").hasPrefix("0") && m.group(2) != nil
                if ampm.isEmpty, part == .none, h <= 12, !clock24 { h = Self.hour(h, context: context, label: about, after: lastHour) }
                (hour, minute) = (h, mm)
                (lastHour, times) = (h, times + 1)
                seg = rest
            }
            var label = Self.label(seg)
            // "put the coffee on": the "on" is the verb's
            if names != nil, label.hasPrefix("put "), PyRe(#"\bon\s*$"#).found(seg), !label.hasSuffix(" on") { label += " on" }
            // "knitting group is on Tuesdays", "Kendo's on Fridays": the thing itself
            if names != nil, let m = PyRe(#"\s+(?:is|are|meets?|starts?|begins?)$|(?<=\w)'s$"#).search(label) {
                let thing = label.u16(0, m.start())
                if !(m.group(0) ?? "").hasPrefix("'") || RoutineKind.sports.contains(thing) || thing.split(separator: " ").last.map({ RoutineKind.classes.contains(String($0)) }) == true { label = thing }
            }
            // "my insulin at 7:30 and again before bed at 10:30": the same thing
            if hour != nil, again.found(seg), steps.last?.hour != nil { label = "" }
            // "choir, 7:30 at the church hall": where the thing before it is, with its time
            if hour != nil, led == ",", timeOpens.found(raw), whereIs.found(seg), let prev = steps.last, prev.hour == nil { label = "" }
            if !label.isEmpty {
                // review-66's re-check (MUST B): a step is something they do; anything with a time that is not refuses it all
                // (words RoutineKind has placed are theirs to do, as they stand)
                let placed = names.map { RoutineKind.of(seg, names: $0) != nil } ?? false
                let clause = placed && RoutineKind.acts(seg, names: names ?? []) ? .theirs : RoutineClause.read(seg)
                switch clause {
                case .no:
                    // "… and I'm still rubbish": how it goes, after what they do; a pain or a bad night refuses it all
                    if hour == nil, steps.contains(where: \.timed), !RoutineClause.trouble.found(seg) { continue }
                    return nil
                case .theirs where names.map { hour == nil && RoutineKind.of(seg, names: $0) == nil } ?? false: continue
                case .no where placed, .other where placed: break
                case .aside, .other:
                    if hour != nil { return nil }
                    another = clause == .other
                    continue
                case .bare:
                    if let names, hour == nil, !placed {
                        // "feed the cat and dog": the verb is the one before
                        if led == "and", var prev = steps.last, let verb = prev.label.split(separator: " ").first, RoutineKind.acts("\(verb) \(seg)", names: names) {
                            prev.label = String((prev.label + " and " + label).prefix(Routines.labelLimit))
                            steps[steps.count - 1] = prev
                        }
                        continue
                    }
                    // ", me and three friends", ", much to their delight": told in passing, not a step
                    if names == nil, hour == nil, !steps.isEmpty, RoutineClause.passing(seg, comma: led == ",") || (led == "," && steps.count == 1 && !wake.found(steps[0].label)
                        && at == pieces.count - 1 && label.contains(" ") && !RoutineClause.starts(seg)) || (chat && !RoutineClause.starts(seg)) {
                        chat = true
                        continue
                    }
                    // the first step, and any after someone else's clause, must start as a thing they do
                    if !placed, (steps.isEmpty && name == nil) || another, !RoutineClause.starts(seg) {
                        // "my alarm's brutal, I wake up at 5": left out, and what follows must say "I"
                        if hour != nil { return nil }
                        another = true
                        continue
                    }
                    if !placed, another, steps.isEmpty { return nil }
                    // "then question everything": not clearly something they do, so none of it is read back
                    if !steps.isEmpty, led != "and" || label.split(separator: " ").count > 2, !RoutineClause.known(seg) { return nil }
                    // "pick up fish and chips", "feed the cat and dog": one step
                    if led == "and", var prev = steps.last, hour == nil || prev.hour == nil, !RoutineClause.starts(seg), label.split(separator: " ").count <= 2,
                       RoutineClause.verb.found(prev.label), !RoutineClause.activity.found(prev.label), !wake.found(prev.label) {
                        prev.label = String((prev.label + " and " + label).prefix(Routines.labelLimit))
                        if let hour { (prev.hour, prev.minute) = (hour, minute) }
                        steps[steps.count - 1] = prev
                        continue
                    }
                case .theirs: break
                }
                (another, chat) = (false, false)
                // "I wake at 3 every night": a bad night, not a routine
                if nights, label == "get up" { return nil }
            }
            guard !label.isEmpty else {
                // a time or a length alone ("…, out by 8") belongs to the step before
                if let prev = steps.last, let had = prev.hour, let hour, led.contains("and") || led.contains("&"), hour > had {
                    // "my tablets at 8am and 8pm": the same thing twice
                    steps.append(RoutineStep(id: "step-\(steps.count + 1)", label: prev.label, hour: hour, minute: minute, duration: duration))
                } else if var prev = steps.popLast() {
                    if prev.hour == nil, let hour { (prev.hour, prev.minute) = (hour, minute) }
                    if prev.duration == nil { prev.duration = duration }
                    steps.append(prev)
                }
                continue
            }
            if steps.isEmpty { theyDo = names != nil || RoutineClause.read(seg) == .theirs || RoutineClause.named(label) }
            steps.append(RoutineStep(id: "step-\(steps.count + 1)", label: Self.short(label),
                                     hour: hour, minute: minute, offset: offset, duration: duration))
        }
        // "I sleep in, get up at 9:30": the getting up is it
        if steps.count > 1, steps[0].hour == nil, steps[1].label == "get up", PyRe(#"^(?:sleep|have\s+a\s+lie|lie\s+in)"#).found(steps[0].label) { steps.removeFirst() }
        guard !steps.isEmpty, steps.count <= Routines.maxSteps, steps.contains(where: \.timed) else { return nil }
        let start = steps.first(where: \.timed)?.hour
        // one thing alone: only on days they named, and only something they do
        if steps.count == 1, name == nil {
            guard said, theyDo, times == 1, !notAThing.found(steps[0].label) else { return nil }
            name = oneName(steps[0].label)
        }
        return Parsed(name: String((name ?? Routines.name(startHour: start)).prefix(Routines.nameLimit)),
                      days: Routines.cleanDays(days), steps: steps)
    }

    // MARK: - The rules

    enum Context { case none, morning, evening }

    static let leadIn = PyRe(#"^\s*(?:(?:hey\s+)?amika[\s,:]+|so[\s,]+|well[\s,]+|ok(?:ay)?[\s,]+|fyi[\s,:]+|(?:honestly|basically|anyway|actually|oh|yeah|yep|right|btw|by\s+the\s+way|just\s+so\s+you\s+know|for\s+me|these\s+days|nowadays|lately)[\s,]+)+"#)
    /// Orders, questions, one day, the past, wishes: never a routine.
    static let notOne = PyRe(#"(?:^|\b)(?:remind|set\s+(?:an?\s+)?(?:alarm|timer|reminder)|set\s+a|alarm\s+for|timer\s+for|new\s+habit|habit\s+of|ask\s+me|tell\s+me|can\s+you|could\s+you|will\s+you|would\s+you|please|what|when|how|should|yesterday|tomorrow(?!'s)|tonight|last\s+(?:night|week|weekend|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|this\s+(?:morning|evening|afternoon|week|weekend)|today|used\s+to|wish|want\s+to|need\s+to|trying\s+to|try\s+to|going\s+to|gonna|would\s+like|i'd\s+like|every\s+time|next\s+week)\b"#)
    /// Someone else's routine ("my sister runs every morning", "our neighbour mows"); "my … routine" is theirs.
    static let someoneElse = PyRe(#"^(?:(?:my|our)\s+(?!(?:\w+\s+){0,2}routine)\w+|he|she|they|his|her|their|the\s+kids)\b"#)
    /// Not done: "never", "don't", "no longer", "anymore".
    static let negated = PyRe(#"\b(?:never|not|\w+n't|dont|do\s+not|cannot|no\s+longer|anymore|any\s+more)\b"#)
    /// Not yet, or only if: a plan, a hope, a condition, an ought.
    static let notYet = PyRe(#"\b(?:next\s+(?:month|year|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|from\s+next|starting|i'll|i\s+will|we'll|we\s+will|will\s+be|plan\s+to|planning|hope\s+to|hoping|maybe|perhaps|if|unless|ought\s+to|must|might|could)\b"#)
    /// Not every day it names: "every other day", "every second Saturday", "every two days".
    static let notEvery = PyRe(#"\bevery\s+(?:other|second|third|two|three|few|couple)\b|\balternate\s+(?:days|mornings|evenings|nights)\b"#)
    /// Again and again without a day said: "I usually get up at 7, shower, then run" (every day).
    static let habitual = PyRe(#"\b(?:usually|normally|typically|generally|always|mostly)\b"#)
    /// Sentence ends: ". " or "! " before the next words.
    static let sentence = PyRe(#"(?<=[.!])\s+(?=[a-z])"#, [.i])
    static let named = PyRe(#"\bmy\s+(?:(morning|evening|night|nighttime|bedtime|weekend|weekday|workout|gym|work|school|daily|sunday|saturday)\s+)?routine\s*(?:is|:|goes|looks\s+like)?\s*:?"#)
    static let morning = PyRe(#"morning|weekday"#)
    static let evening = PyRe(#"evening|night|bedtime"#)
    static let afterWork = PyRe(#"\bafter\s+(?:work|school|dinner)\b"#)

    static let dayName = #"(?:sun(?:day)?|mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:rs?(?:day)?)?|fri(?:day)?|sat(?:urday)?)"#
    static let dayPlural = #"(?:sundays|mondays|tuesdays|wednesdays|thursdays|fridays|saturdays)"#
    static let part = #"(?:\s+(?:mornings?|evenings?|nights?|afternoons?))?"#
    /// Again and again: weekdays, weekends, every day, each morning, Mondays and Thursdays, Mon Wed Fri, every Sunday.
    static let recurring = PyRe(
        #"(?:\b(?:from\s+|on\s+)?"# + dayName + #"\s*(?:-|–|to|through|thru|till|until)\s*"# + dayName + #"\b"#
        + #"|\b(?:on\s+|at\s+)?(?:the\s+)?(?:week\s*days?|weekday|week\s*nights?|weekends?)"# + part + #"\b"#
        + #"|\b(?:every|each)\s+(?:single\s+)?(?:day|morning|evening|night|afternoon|weeknight|(?:(?:week|work|working|school)\s*day|"# + dayName + #"(?:\s*(?:,|and|&|/)\s*(?:every\s+)?"# + dayName + #"\b)*)"# + part + #")\b"#
        + #"|\b(?:on\s+)?(?:a|an)\s+"# + dayName + part + #"\b|\b(?:during|in)\s+the\s+week\b|\b(?:on\s+)?(?:work|working|school)\s*days\b|\b(?:seven|7)\s+days\s+a\s+week\b"#
        + #"|\bmost\s+(?:days|nights|mornings|evenings)\b|\bdaily\b|\bnightly\b"#
        + #"|\b(?:on\s+)?"# + dayPlural + #"(?:\s*(?:,|and|&)?\s*"# + dayPlural + #")*"# + part + #"\b"#
        + #"|\b(?:on\s+)?"# + dayName + #"\s+(?:mornings|evenings|nights|afternoons)\b"#
        + #"|\b(?:on\s+)?"# + dayName + #"(?:\s*(?:,|and|&|/)?\s*"# + dayName + #"){1,6}"# + part + #"\b(?=\s*(?:,|:|-|$|(?!or\b|to\b)[a-z0-9]))"#
        + #")\s*:?"#)

    /// One day named where a week's day is meant ("moving piano to Sunday").
    static let oneDay = PyRe(#"\b(?:on\s+)?"# + dayName + part + #"\b"#)

    /// "my Sunday routine", "my work routine": the days its name says.
    static func namedDays(_ word: String) -> [Int] {
        switch word {
        case "sunday": return [1]
        case "saturday": return [7]
        case "weekend": return Routines.weekend
        case "weekday", "work", "school": return Routines.weekdays
        default: return Routines.everyDay
        }
    }

    static func days(_ phrase: String) -> ([Int], Context) {
        let p = phrase.lowercased()
        let c: Context = PyRe(#"evening|night|afternoon"#).found(p) ? .evening : PyRe(#"morning"#).found(p) ? .morning : .none
        if PyRe(#"week\s*nights?"#).found(p) { return (Routines.weekdays, .evening) }
        if PyRe(#"the\s+week\b|(?:work|working|school)\s*days?"#).found(p) { return (Routines.weekdays, c) }
        if PyRe(#"days\s+a\s+week"#).found(p) { return (Routines.everyDay, c) }
        if PyRe(#"week\s*days?|weekday"#).found(p) { return (Routines.weekdays, c) }
        if PyRe(#"weekend"#).found(p) { return (Routines.weekend, c) }
        let names = [("sun", 1), ("mon", 2), ("tue", 3), ("wed", 4), ("thu", 5), ("fri", 6), ("sat", 7)]
        let words = PyRe(#"[a-z]+"#).findall(p)
        if PyRe(#"-|–|\bto\b|\bthrough\b|\bthru\b|\btill\b|\buntil\b"#).found(p) {  // "Mon to Fri": every day between
            let ends = words.compactMap { w in names.first { w.hasPrefix($0.0) }?.1 }
            if ends.count == 2, ends[0] <= ends[1] { return (Array(ends[0]...ends[1]), c) }
        }
        var out: [Int] = []
        for word in words {
            for (n, d) in names where word.hasPrefix(n) { out.append(d) }
        }
        return (out, c)
    }

    /// "then", "and", commas: one step each.
    static let split = PyRe(#"\s*(?:,|;|:\s|\s-\s|\.\s)\s*(?:and\s+)?(?:then\s+)?|\s+(?:and\s+)?then\s+|\s+and\s+|\s+&\s+|\s+after\s+that\s+|\s+followed\s+by\s+|\s+(?:so|but)\s+(?=(?:i|we)\b)"#)
    static let timeAt = PyRe(#"\b(?:at|around|about|by|until|till|til|from|@)\s+(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?(?![\d:])"#)
    static let timeBare = PyRe(#"(?<![\d:])(\d{1,2})(?::(\d{2})\s*(a\.?m\.?|p\.?m\.?)?|\s*(a\.?m\.?|p\.?m\.?))(?![\d:])"#)
    static let timeFirst = PyRe(#"^[\s,]*((?:at|around|about|by)\s+\d{1,2}(?::\d{2})?\s*(?:a\.?m\.?|p\.?m\.?)?|\d{1,2}(?::\d{2})?\s*(?:am|pm)|\d{1,2}:\d{2})\s*,[\s,]*(?=[a-z])"#)
    static let lasting = PyRe(#"(?:\bfor\s+)?(?:\b(?:a|an)\s+)?\b(\d{1,3}|an?|half\s+an)[\s-]*(minutes?|mins?|hours?|hrs?)\b(?:\s+long)?(?!\s+later)(?:\s+of\b)?"#)
    static let later = PyRe(#"\b(\d{1,3}|an?|half\s+an)\s*(minutes?|mins?|hours?|hrs?)\s+later\b|\bafter\s+(\d{1,3})\s*(minutes?|mins?)\b"#)

    static func minutes(_ n: String, _ unit: String) -> Int? {
        let count: Double
        switch n.trimmingCharacters(in: .whitespaces) {
        case "a", "an": count = 1
        case let h where h.hasPrefix("half"): count = 0.5
        default: guard let v = Double(n) else { return nil }; count = v
        }
        let mins = unit.hasPrefix("h") ? count * 60 : count
        return mins > 0 && mins <= 12 * 60 ? Int(mins) : nil
    }

    static let eveningStep = PyRe(#"\b(?:dinner|supper|ballet|chips|curry|takeaway|pub|wine|beers?|quiz|bingo|darts|poker|bowling|drinks|rehearsal|karaoke|salsa|bed|sleep|lights|movie|tv|episode|get\s+home|come\s+home|pills|meds|floss|choir|(?<!swim )(?<!breakfast )(?<!running )(?<!run )club|pizza|climbing|pilates|cook|cooking)\b"#)

    /// An hour said without am or pm: a morning routine keeps it, an evening one adds 12; 1 to 5 is the afternoon
    /// unless it is morning; a time earlier than the step before (and not by much) is the afternoon too.
    static func hour(_ h: Int, context: Context, label: String, after last: Int?) -> Int {
        if h == 12 { return 12 }
        var pm: Bool
        switch context {
        case .evening: pm = !(wakeWords.found(label) && h >= 4 && h <= 9)
        case .morning: pm = false
        case .none:
            if wakeWords.found(label) || PyRe(#"\b(?:early|fajr|dawn|sunrise)\b"#).found(label), !PyRe(#"^(?:finish|leave|close|knock\s+off|bed|early\s+night)\b"#).found(label) { pm = false }
            else if let last, last < 6, h > last || h == last { pm = false }  // up at 3am: 3:45 is the night still
            else { pm = eveningStep.found(label) ? h <= 11 : (1...5).contains(h) }
        }
        if !pm, let last, h < last, !(wake.found(label) && h > 3), h + 12 >= last, h + 12 <= 23 { pm = true }
        return pm ? h + 12 : h
    }

    static let partOfDay = PyRe(#"\bin\s+the\s+(?:morning|evening|afternoon)\b|\bat\s+night\b"#)
    /// "go to the gym" is "gym".
    static let ending = PyRe(#"^(?:start|begin|finish|end)\s+(?:the|my)\s+(?:day|week|morning|evening|night)\s+(?:by|with)\s+"#)
    static let again = PyRe(#"^\s*(?:and\s+|then\s+)?(?:once\s+more|again|another|the\s+same)\b(?:\s+(?:before|after|at|just|right|in)\s+[\w\s]+|\s+one)?\s*$"#)
    static let timeOpens = PyRe(#"^(?:at\s+)?\d{1,2}(?::\d{2})?\s*(?:am|pm)?\s+(?:at|in|down|over|on)\b"#)
    static let whereIs = PyRe(#"^\s*(?:at|in|down|over|on)\s+"#)
    static let goTo = PyRe(#"^(?:go|head|get)\s+to\s+(?:the\s+)?(?!(?:bed|sleep|work|school)\b)(?=\w)"#)

    /// Never one thing of theirs to keep: too much of something, nothing, or something done to themselves.
    static let notAThing = PyRe(#"\btoo\s+(?:many|much)\b|\b(?:nothing|it|this|that|myself|ourselves)\b"#)
    /// Their reason is no step: "… because he's sad".
    static let why = PyRe(#"\s*,?\s*\b(?:because|'cause|cos|so\s+that)\b.*$"#)

    /// One thing's name: "take my vitamins" is "Vitamins", "call my mum" stays "Call my mum".
    static func oneName(_ label: String) -> String {
        let l = PyRe(#"^(?:(?:take|do|have|play|eat|at|in)\s+(?:my|our)|(?:do|have|play|eat)(?:\s+(?:the|a|an|some))?|(?:at|in|off\s+to)\s+the)\s+(?=\w)"#).sub(label, "")
            .trimmingCharacters(in: .whitespaces)
        return l.prefix(1).uppercased() + l.dropFirst()
    }

    static let wakeWords = PyRe(#"\b(?:wake|woke|alarm|get\s+up|out\s+of\s+bed|i'm\s+up|we're\s+up|sleep\s+in|breakfast)\b|^(?:(?:i|we)\s+)?up\b"#)
    static let wake = PyRe(#"^(?:(?:i|we)(?:'m|\s+am)?\s+)?(?:usually\s+|always\s+|normally\s+)?(?:wake(?:\s+up)?|get\s+up|(?:get|roll|crawl|climb|stumble|fall|jump|drag\s+myself)\s+out\s+of\s+bed|out\s+of\s+bed|up|alarm(?:\s+goes\s+off)?|sleep\s+in|my\s+alarm(?:\s+goes\s+off)?|i'm\s+up|rise)$"#)
    static let filler = PyRe(#"^(?:(?:and|then|so|but|afterwards|later|next|finally|after\s+(?:work|school|that|breakfast|lunch|dinner)|in\s+the\s+(?:morning|evening))\s+)+|^(?:(?:i|we)(?:'m|'ll|\s+am|\s+will)?\s+)?(?:(?:usually|always|normally|typically|generally|mostly|often|just|also|first|like\s+to|tend\s+to|have\s+to)\s+)*"#)
    static let tail = PyRe(#"(?<!\blog)(?<!\bsign)(?<!\bclock)(?:\s+(?:at|around|about|by|until|till|from|on|for|am|pm|in\s+the\s+(?:morning|evening)|usually))+$"#)

    /// Their words for a step: their subject and filler off, a time's leftovers off, a wake-up named "get up".
    static func label(_ seg: String) -> String {
        var l = seg.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
        for _ in 0..<2 {
            l = filler.sub(l, "").trimmingCharacters(in: .whitespaces)
            l = tail.sub(l, "").trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
        }
        l = PyRe(#"\s{2,}"#).sub(l, " ")
        if wake.found(l) { return "get up" }
        l = goTo.sub(ending.sub(l, ""), "")
        if l == "a" || l == "the" || l == "i" { return "" }
        return l
    }
}

extension PyRe {
    /// The pieces, each with the words that led to it ("," or "and" or "then").
    func pieces(_ s: String) -> [(String, String)] {
        var out: [(String, String)] = [], last = 0, led = ""
        for m in finditer(s) where m.end() > m.start() {
            out.append((s.u16(last, m.start()), led))
            (last, led) = (m.end(), (m.group(0) ?? "").trimmingCharacters(in: .whitespaces))
        }
        out.append((s.u16(last), led))
        return out.map { ($0.0.trimmingCharacters(in: .whitespaces), $0.1) }.filter { !$0.0.isEmpty }
    }

    /// The pieces between this pattern's matches.
    func split(_ s: String) -> [String] {
        var out: [String] = [], last = 0
        for m in finditer(s) where m.end() > m.start() {
            out.append(s.u16(last, m.start()))
            last = m.end()
        }
        out.append(s.u16(last))
        return out.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

/// One turn through the routine door (steps 2 and 3), on the iPhone after the crisis screen: her fixed line, or nil
/// when the turn is not hers to answer here. A flagged turn (`flagged`: the turn's own verdict showed care) keeps
/// nothing, drafts nothing, approves no alarm and stops none, and drops a draft or an offer that waited; so does a turn
/// in a care episode or the check-in window after a flagged turn (`held`), and no routine line is said then. A flag that
/// starts no episode (`turnOnly`: only a model gave it, CareNotice.startsEpisode) holds its own turn and no other: nothing
/// is answered, and what waits for their yes waits for the next turn.
public enum RoutineDoor {
    public static func turn(_ text: String, flagged: Bool, turnOnly: Bool = false, held: Bool, book: inout RoutineBook, id: String, now: Date,
                            turnId: String?, calendar: Calendar = .current, quiet: QuietHours? = nil) -> String? {
        if flagged, turnOnly, !held { return nil }
        if flagged || held {
            book.dropDraft()
            book.dropOffer()
            book.dropAdapt()
            book.dropSuggestion()
            book.which = nil
            // review-66's second re-check: a stop is safe to honour, so a care episode does not leave an alarm ringing they
            // asked her to stop. The flagged turn itself still changes nothing.
            return flagged ? nil : eased(text, book: &book, now: now, turnId: turnId, calendar: calendar)
        }
        // review-66 SHOULD 2: a suggestion is answered only once it rang and within its window; a turn before it rang
        // leaves it waiting, a turn after the window drops it
        if let s = book.suggestion, s.askedAt.map({ now >= $0 }) ?? true {
            if s.open(at: now), let yes = RoutineTold.answer(text) {
                return book.answerSuggestion(yes, id: id, now: now, turnId: turnId)
            }
            book.dropSuggestion()  // asked once: not an answer (or too late), so nothing is kept
        }
        if book.adaptAsk != nil {
            if let yes = RoutineTold.answer(text), let said = book.answerAdapt(yes, now: now, turnId: turnId) { return said }
            book.dropAdapt()
        }
        if book.alarmOffer != nil {
            if let yes = RoutineTold.answer(text), let said = book.answerOffer(yes, turnId: turnId, now: now) { return said }
            book.dropOffer()  // not an answer (or too late): no alarm, and the turn is read as any other
        }
        if let which = book.which {
            book.which = nil  // asked once
            if which.askedAt.map({ now.timeIntervalSince($0) <= RoutineAlarms.answerWindow }) ?? false,
               let change = RoutineChange.named(text, to: which, book: book) {
                return changed(change, book: &book, now: now, turnId: turnId)
            }
        }
        if let draft = book.draft, book.draftIsOld(now), RoutineTold.answer(text) == true {
            // the re-check's SHOULD 4: a yes hours later may be a yes to something else, so she asks again and keeps nothing yet
            book.askedAgain(now)
            let old = book.replacing(draft).map { book.routines[$0] }
            return old.map { $0.id == draft.id ? RoutineChange.readBack(draft, was: $0) : RoutineTold.readBack(draft) } ?? RoutineTold.readBack(draft)
        }
        if book.draft != nil {
            switch RoutineTold.answer(text) {
            case true?:
                let before = book.draft.flatMap(book.replacing).map { book.routines[$0] }
                switch book.confirm(turnId: turnId) {
                case .kept(let r):
                    // what it replaces had an alarm: that one ends with it, and she says so
                    let ended = before?.alarm.map { " The \(RoutineTold.clock($0.hour, $0.minute)) alarm is off." } ?? ""
                    let none = quiet.flatMap { RoutineNext.noNudgeLine(r, quiet: $0, calendar: calendar) }.map { " " + $0 } ?? ""
                    return RoutineTold.keptLine(r) + ended + none + (book.offerAlarm(r.id, now: now).map { " " + $0 } ?? "")
                case .full: return RoutineTold.fullLine
                case .nothing: return nil
                }
            case false?:
                book.dropDraft()
                return RoutineTold.droppedLine
            case nil:
                book.dropDraft()  // not an answer: the draft goes, and the turn is read as any other
            }
        }
        if RoutineNext.asks(text), let said = RoutineNext.answer(book, now: now, calendar: calendar) { return said }
        if let said = RoutineNext.when(text, book: book) { return said }
        if let (r, s) = RoutineAdapt.skipped(text, book: book, now: now, calendar: calendar) {
            book.dayOff(r, s, day: Habits.dayKey(now, calendar: calendar), turnId: turnId)
            return book.skip(routineId: r.id, stepId: s.id, now: now, calendar: calendar)
                ?? RoutineAdapt.skippedLine(r, s) + RoutineChange.alarmToo(r, s, on: now, now: now, calendar: calendar)
        }
        if let said = stopped(text, book: &book) { return said }
        if RoutineAlarms.off(text), let said = book.skipTomorrow(now: now, calendar: calendar) { return said }
        if let off = RoutineChange.dayOff(text, book: book, now: now, calendar: calendar) {
            book.dayOff(off.routine, off.step, day: Habits.dayKey(off.day, calendar: calendar), turnId: turnId)
            return RoutineChange.offLine(off, now: now, calendar: calendar)
        }
        if let said = RoutineChange.notOnLine(text, book: book, now: now, calendar: calendar) { return said }
        if let change = RoutineChange.read(text, book: book) { return changed(change, book: &book, now: now, turnId: turnId) }
        guard let parsed = RoutineTold.parse(text) else { return nil }
        let draft = parsed.routine(id: id, now: now, turnId: turnId)
        // told again as she already knows it: nothing to ask, her mind answers
        if let i = book.replacing(draft), book.routines[i].active, book.routines[i].days == draft.days, book.routines[i].steps == draft.steps { return nil }
        book.propose(draft, now: now)
        return RoutineTold.readBack(draft)
    }

    /// "Stop the 7:15 alarms": stopped, or which of two; nil when the turn is no such stop.
    static func stopped(_ text: String, book: inout RoutineBook) -> String? {
        if let (h, m) = RoutineAlarms.ambiguous(text, in: book.routines) { return RoutineAlarms.whichLine(h, m) }
        let stopping = RoutineAlarms.stopping(text, in: book.routines)
        if !stopping.isEmpty, let said = book.stopAlarms(stopping) { return said }
        return book.stuck(text)  // stopped already, and the phone would not let go of it
    }

    /// In a care episode, what only takes an alarm away: a stop, "I'm off tomorrow", a day or today's step off (the lead's
    /// ruling: a day off is honoured as a stop is). Nothing else is answered, and nothing is asked back.
    static func eased(_ text: String, book: inout RoutineBook, now: Date, turnId: String?, calendar: Calendar) -> String? {
        if let said = stopped(text, book: &book) { return said }
        guard !RoutineHarm.found(text) else { return nil }
        if RoutineAlarms.offOnly(text), let said = book.skipTomorrow(now: now, calendar: calendar) { return said }
        if let (r, s) = RoutineAdapt.skipped(text, book: book, now: now, calendar: calendar) {
            book.dayOff(r, s, day: Habits.dayKey(now, calendar: calendar), turnId: turnId)
            return RoutineAdapt.skippedLine(r, s) + RoutineChange.alarmToo(r, s, on: now, now: now, calendar: calendar)
        }
        guard let off = RoutineChange.dayOff(text, book: book, now: now, calendar: calendar) else { return nil }
        book.dayOff(off.routine, off.step, day: Habits.dayKey(off.day, calendar: calendar), turnId: turnId)
        return RoutineChange.offLine(off, now: now, calendar: calendar)
    }

    static func changed(_ change: RoutineChange.Read, book: inout RoutineBook, now: Date, turnId: String?) -> String {
        switch change {
        case .to(let new, let old):
            var draft = new
            // the change's own turn, not the one that told the routine: a late flag on it takes back the change only
            (draft.turnId, draft.turns, draft.before) = (turnId, turnId.map { [$0] }, nil)
            book.propose(draft, now: now)
            return RoutineChange.readBack(new, was: old)
        case .inside(let r, let s): return RoutineChange.insideLine(r, s)
        case .which(var which):
            which.askedAt = now
            book.which = which
            return RoutineChange.whichLine(book)
        }
    }

    /// Whether this turn would take an alarm back (a stop, a skip of tomorrow's, a day off, or a
    /// yes to a change that ends one): such a turn waits for the turn's
    /// own full verdict first (LateFlag.waitsForVerdict's rule: a cancel cannot be undone, D-67002). `held`: a care episode,
    /// where a stop or a day off is all she does.
    public static func cancels(_ text: String, book: RoutineBook, now: Date, held: Bool = false, calendar: Calendar = .current) -> Bool {
        if held {
            var copy = book
            return eased(text, book: &copy, now: now, turnId: nil, calendar: calendar) != nil
        }
        // letting one thing go takes its alarm with it
        if let ask = book.adaptAsk, book.suggestion == nil, let r = book.routine(ask.routineId), r.single, r.alarm != nil,
           RoutineTold.answer(text) == true { return true }
        if book.alarmOffer != nil || book.adaptAsk != nil || book.suggestion != nil, RoutineTold.answer(text) != nil { return false }
        if let draft = book.draft, !book.draftIsOld(now), let yes = RoutineTold.answer(text) {
            return yes && book.replacing(draft).map { book.routines[$0].alarm != nil } ?? false  // a change ends the old alarm
        }
        // a day off, today's skip too ("I'm skipping the gym today")
        if let off = RoutineChange.dayOff(text, book: book, now: now, calendar: calendar), off.routine.alarmIsFor(off.step) { return true }
        if !RoutineAlarms.stopping(text, in: book.routines).isEmpty { return true }
        guard RoutineAlarms.off(text) else { return false }
        var copy = book
        return copy.skipTomorrow(now: now, calendar: calendar) != nil
    }
}
