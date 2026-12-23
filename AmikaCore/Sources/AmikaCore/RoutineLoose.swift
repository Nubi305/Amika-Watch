import Foundation

// routines, the lead's option A (D-27841): the second reader. RoutineTold reads a telling only when every clause is in
// RoutineKind's table. When one is not, this reads what the days, the times and the things done are, in plainer rules, and
// her mind is asked once whether every clause is an ordinary thing (RoutineAsk). Nothing read here is ever said or kept
// without that answer and then the person's yes. It refuses what RoutineTold refuses: an order, a question, a plan, the
// past, a "don't", someone else's, two routines in one breath.

public enum RoutineLoose {
    /// The clauses a telling is cut into, as they said them, for her mind to place.
    public struct Heard: Sendable, Equatable {
        public var parsed: RoutineTold.Parsed
        /// Their own words, made one line.
        public var said: String
    }

    static let maxWords = 60

    static func read(_ text: String) -> Heard? {
        let said = text.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard said.count <= 300, said.split(separator: " ").count <= maxWords, !RoutineHarm.found(said), !RoutineHarm.hinted(said) else { return nil }
        var s = ownSentences(RoutineTold.written(tidied(said)).lowercased())
        guard Habits.order(s) == nil, !RoutinePlain.tag.sub(s, "").contains("?") else { return nil }
        s = RoutineTold.leadIn.sub(RoutinePlain.tag.sub(s, ""), "")
        s = PyRe(#"\b(sleep|asleep|in\s+bed|lie\s+in|lie-in)\s+(?:till|until|til)\s+(\d{1,2})(?::(\d\d))?(?!\d|\s*(?:am|pm))"#).sub(RoutinePlain.clock(plain(s))) {
            let h = Int($0.group(2) ?? "") ?? 0
            return "get up at \(h):\($0.group(3) ?? "00")\((5...11).contains(h) ? "am" : "pm")"
        }
        s = PyRe(#"\b(?:at\s+)?(?:12\s+)?(?:noon|midday)\b"#).sub(s, "at 12pm")
        s = PyRe(#"\b(?:at\s+)?midnight\b"#).sub(s, "at 12am")
        s = PyRe(#"\b(\d{1,2})(?::(\d{2}))?\s*(a|p)\.\s?m\.?"#).sub(s) { "\($0.group(1) ?? "")" + ($0.group(2).map { ":\($0)" } ?? "") + ($0.group(3) ?? "") + "m" }
        s = PyRe(#"\b(?:from|till|until|by)\s+(?=at\s+\d)"#).sub(s, "")
        if once.found(s) || RoutineChange.moved.found(s) || RoutineTold.notEvery.found(s) { return nil }

        // the days, all of them one set: "Mondays I swim at 7, Thursdays I row at 6" is two routines
        var sets: [Set<Int>] = [], context: RoutineTold.Context = .none, named = false
        if let m = RoutineTold.named.search(s) {
            named = true
            if let w = m.group(1) {
                sets = [Set(RoutineTold.namedDays(w))]
                context = RoutineTold.evening.found(w) ? .evening : RoutineTold.morning.found(w) ? .morning : .none
            }
            s = s.u16(0, m.start()) + " , " + s.u16(m.end())
        }
        for pattern in [RoutineTold.recurring, dayList] {
            while let m = pattern.search(s) {
                let (d, c) = RoutineTold.days(m.group(0) ?? "")
                if named, let w = sets.first, w.count == 7 { sets = [] }
                sets.append(Set(d.isEmpty ? Routines.everyDay : d))
                if c != .none { context = c }
                s = s.u16(0, m.start()) + (m.start() == 0 ? " , " : " ") + s.u16(m.end())
            }
            if !sets.isEmpty { break }
        }
        guard let days = sets.max(by: { $0.count < $1.count }), sets.allSatisfy({ $0.isSubset(of: days) }), !days.isEmpty else { return nil }
        if RoutineTold.afterWork.found(s), context == .none { context = .evening }

        // "5:45 milk the goats, 7:00 kids' breakfast": a morning's list
        if context == .none, morningList.found(s) { context = .morning }

        // the things done: a clause with a time of its own, or one she knows
        var steps: [RoutineStep] = [], waiting: (Int, Int)?, last: Int?, blank: Int?, someone = false, timed = false
        for piece in cut.split(s).map({ $0.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters)) }) where !piece.isEmpty {
            var seg = piece, time: (Int, Int)?, duration: Int?
            if let m = RoutineTold.lasting.search(seg) {
                duration = RoutineTold.minutes(m.group(1) ?? "", m.group(2) ?? "")
                seg = seg.u16(0, m.start()) + " " + seg.u16(m.end())
            }
            var part: RoutineTold.Context = .none
            if let m = RoutineTold.partOfDay.search(seg) {
                part = PyRe(#"evening|night|afternoon"#).found(m.group(0) ?? "") ? .evening : .morning
                seg = seg.u16(0, m.start()) + " " + seg.u16(m.end())
            }
            if let m = RoutineTold.timeAt.search(seg) ?? RoutineTold.timeBare.search(seg) {
                guard let h = Int(m.group(1) ?? ""), h < 24, let mm = Int(m.group(2) ?? "0"), mm < 60 else { return nil }
                let half = (m.group(3) ?? m.group(4) ?? "").replacingOccurrences(of: ".", with: "")
                var hour = h
                seg = seg.u16(0, m.start()) + " " + seg.u16(m.end())
                if half == "pm" || (half.isEmpty && part == .evening), h < 12 { hour = h + 12 }
                if half == "am", h == 12 { hour = 0 }
                if half.isEmpty, part == .none, h <= 12, !((m.group(1) ?? "").hasPrefix("0") && m.group(2) != nil) {
                    hour = RoutineTold.hour(h, context: wakes.found(seg) ? .morning : context, label: lead.sub(seg.trimmingCharacters(in: .whitespaces), ""), after: last)
                }
                time = (hour, mm)
            }
            // someone else's, a thing that happens, or a "don't": left out, and with a time of its own it says whose telling this is
            seg = seg.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
            let theirs = !others.found(seg) && !others.found(piece)
            if time == nil, timed, let h = Int(seg.trimmingCharacters(in: .whitespaces)), (1...12).contains(h) { (time, seg) = ((h, 0), "") }  // "at 7 and 7"
            guard theirs, !negated.found(seg), !itIs.found(piece) else {
                if time != nil, steps.isEmpty { someone = true }
                continue
            }
            // after someone else's hour, only what they say of themselves is theirs
            if someone, !mine.found(seg) { continue }
            someone = false
            let label = Self.label(seg)
            let again = timed
            timed = false
            if label.isEmpty {
                // "Tuesday 8pm, archery": the time comes first
                if let time {
                    if again, let before = steps.last {  // "at 8am and 8pm": the same thing twice
                        var second = before
                        second.id = "step-\(steps.count + 1)"
                        (second.hour, second.minute) = (time.0 == before.hour && time.1 == before.minute ? (time.0 + 12) % 24 : time.0, time.1)
                        steps.append(second)
                    } else if let b = blank, steps[b].hour == nil { (steps[b].hour, steps[b].minute, blank, last) = (time.0, time.1, nil, time.0) } else { waiting = time }
                }
                continue
            }
            if time == nil, let w = waiting { (time, waiting) = (w, nil) }
            guard time != nil || RoutineKind.of(label) != nil else {
                if steps.isEmpty, blank == nil, !remark.found(seg) {  // "choir, 7:30": what the time is for
                    steps.append(RoutineStep(id: "step-1", label: RoutineTold.short(label), duration: duration))
                    blank = 0
                }
                continue
            }
            if waiting == nil, remark.found(piece) { continue }
            if let time { (last, timed) = (time.0, true) }
            steps.append(RoutineStep(id: "step-\(steps.count + 1)", label: RoutineTold.short(label), hour: time?.0, minute: time?.1, duration: duration))
        }
        guard !steps.isEmpty, steps.count <= Routines.maxSteps, let start = steps.first(where: \.timed)?.hour,
              !steps.contains(where: { $0.label.count < 2 || RoutineTold.notAThing.found($0.label) }) else { return nil }
        let name = steps.count == 1 ? RoutineTold.oneName(steps[0].label) : Routines.name(startHour: start)
        return Heard(parsed: .init(name: String(name.prefix(Routines.nameLimit)), days: Routines.cleanDays(Array(days)), steps: steps), said: said)
    }

    static let wakes = PyRe(#"^\s*(?:i'm\s+|i\s+)?up\b|\b(?:wakes?|wake\s+up|get\s+up|gets\s+me\s+up|alarm|breakfast)\b"#)
    static let itIs = PyRe(#"^\d[\d:]*\s+it\s+is$"#)
    static let morningList = PyRe(#"\b(?:breakfast|school\s+run|nursery\s+drop)\b"#)
    static let mine = PyRe(#"^\s*(?:i|i'm|we|we're|my|mine)\b"#)
    /// "wknds", "D&D", "tuesdays an thursdays", "I don't get up until 7": the same words, spelled out.
    static func tidied(_ t: String) -> String {
        var s = PyRe(#"\bwk(?:nd|end)s?\b"#, [.i]).sub(t, "weekends")
        s = PyRe(#"\bwk\s?days?\b"#, [.i]).sub(s, "weekdays")
        s = PyRe(#"(\w)&(\w)"#).sub(s) { "\($0.group(1) ?? "")-and-\($0.group(2) ?? "")" }
        s = PyRe(#"(day'?s?)\s*,?\s+(?:an|n|&|and)\s+(?=\w+day)"#, [.i]).sub(s) { "\($0.group(1) ?? "") and " }
        s = PyRe(#"\bni(?:te)(s?)\b"#, [.i]).sub(s) { "night\($0.group(1) ?? "")" }
        s = PyRe(#"\bi\s+(?:don't|dont)\s+(get\s+up|start|eat|go\s+to\s+bed)\s+(?:till|until|til)\b"#, [.i]).sub(s) { "I \($0.group(1) ?? "") at" }
        return PyRe(#"\b(?:till|until|til)\s+"# + RoutineTold.dayName + #"(?:\s+(?:morning|night|evening))?\b"#, [.i]).sub(s, "")
    }
    /// A later sentence about one time ("last week one of them fell asleep on my shoe") says nothing of the routine.
    static func ownSentences(_ s: String) -> String {
        let parts = PyRe(#"[.;!]+\s+"#).split(s)
        guard parts.count > 1, let first = parts.first, !once.found(first) else { return s }
        return parts.filter { !oneTime.found($0) }.joined(separator: ". ")
    }
    static let oneTime = PyRe(#"\blast\s+(?:night|week|weekend|month|year)\b|\byesterday\b|\bonce\s+(?:he|she|it|they|we|i)\b"#)

    /// Emoji, brackets and quotes say nothing here.
    static func plain(_ s: String) -> String {
        String(String.UnicodeScalarView(PyRe(#"\s*[()\[\]]\s*"#).sub(s, " , ").replacingOccurrences(of: "&", with: " and ").unicodeScalars.map { u in
            "()[]\"“”*_#".unicodeScalars.contains(u) || (u.value > 0x24F && !(0x2010...0x2015).contains(u.value)) ? " " : u
        }))
    }
    /// One time only, a plan, the past, an order or a wish, anywhere in it.
    static let once = PyRe(#"\b(?:remind|tomorrow(?!'s)|tonight|yesterday|today|this\s+(?:morning|evening|afternoon|week|weekend|month|time|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|next\s+(?:week|month|year|time|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|last\s+(?:night|week|weekend|month|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|used\s+to|i\s+(?:was|were|did|went|had|will|might|may|would|want|wish|hope|need|should|plan|must)|i'll|i'd|we'll|we'd|going\s+to|gonna|hoping|planning|thinking\s+of|starting|instead|cancel\w*|no\s+longer|any\s?more|if\s+only|supposed\s+to|gave\s+up|given\s+up|giving\s+up|tried|stopped|imagine|ought|hate|wishes|once\s+upon|in\s+(?:the|a|my)\s+(?:book|film|movie|novel|story|show|dream)|said|(?:he|she|who|everyone)\s+says|told\s+me|people\s+say|set\s+(?:an|my|the)\s+(?:[\w:]+\s+)?alarm|yeah,?\s+(?:sure|right)|oh,?\s+sure|obviously|might\s+fly|can\s+you\s+believe|i\s+can\s+hear|keep\s+saying|doctors?\s+says?|meeting|interview|rush\s+hour|is\s+when|back\s+(?:when|in\s+the|at\s+(?:uni|school|college))|\d\s*(?:am|pm)?\s+now\b|we\s+ate|worst\s+part|or\s+so\s+the|not\s+really|waking\s+up|my\s+brain|appointment|dentist|haircut|flight|has\s+(?:just|moved))\b"#)
    /// "Thursday it's pub quiz at 8", "Sat 4pm", "on Saturday and Sunday": days with no "every", in the present.
    static let dayList = PyRe(#"\b(?:on\s+|every\s+|each\s+)?(?<!the )"# + RoutineTold.dayName + #"s?"# + RoutineTold.part + #"(?:\s*,?\s*(?:and|/|n|an|\+|or)?\s*(?:on\s+)?"# + RoutineTold.dayName + #"s?"# + RoutineTold.part + #"\b)*(?!\w)"#)
    static let cut = PyRe(#"\s*(?:[,;!]|:\s|\s[-–—]+\s|[–—]|\.(?=\s|$)|\.{2,})\s*(?:and\s+|then\s+|so\s+|but\s+)*|\s+(?:and\s+)?then\s+|\s+(?:and|but|so|because|cos|cause|while|which|whilst|although|though|unless|before\s+(?=\w+(?:'s)?\s+\w+)|if|when|till\s+(?!\d)|until\s+(?!\d))\s+"#)
    /// Someone else does it.
    static let others = PyRe(#"^(?:(?:my|our|the|a|his|her|their)\s+(?!(?:insulin|inhaler|tablets?|pills?|meds?|medicine|medication|drops|injections?|jabs?|vitamins?|alarm)\b)(?:\w+\s+)?(?:son|daughter|husband|wife|partner|brother|sister|mum|mom|mam|ma|mama|mummy|mommy|dad|da|daddy|pa|papa|nana|granny|grandad|grandma|grandpa|grandparents|parents|auntie|aunt|uncle|cousin|stepmum|stepmom|stepdad|carers?|foster\s+\w+|boss|friend|mate|neighbou?r|nan|gran|kids?|cat|dog|baby|coach|teacher|nurse|carer|flatmates?|teenagers?|others|roommates?|housemates?|boyfriend|girlfriend|neighbou?rs|drummer|guy|lads|girls|boys|children|grandson|granddaughter|\w+\s+(?:leaves?|opens?|closes?|goes|comes|runs|drops|starts?\s+(?!at\b|\d)\w+ing|turns?\s+up|kills?|hurts?|aches?|seizes|is\s+late|sells))|(?:the|her|his|their)\s+\w+(?:\s+\w+){0,2}\s+(?:who|gets?|rings?|goes|leaves|comes|opens|climbs|drilling|start\w*\s+\w+ing)|\w+\s+people|(?!i\b|we\b|my\b)[\w']+(?:\s+(?!i\b|we\b)[\w']+){0,2}\s+(?:comes|leaves|runs|opens|closes|is\s+(?:late|open)|are\s+(?:late|open))|(?:the\s+)?\w+'s\s+open|\w+\s+turns\s+up|he|she|they|it|you|nobody|everyone|everybody|someone|there(?:'s)?|that(?:'s)?|this)\b(?!\s+(?:and\s+(?:i|me)|is\s+at\s*$))"#)
    static let negated = PyRe(#"\b(?:never|not|\w+n't|dont|do\s+not|cannot|no)\b"#)
    static let remark = PyRe(#"^(?:it|he|she|they|you|that|this|there|not|no|yes|i'm\s+(?:told|not)|who|what|why|honestly|love|worth|which|is\s+(?:honestly|why|the|a|so|not))\b|'(?:s|re)\s+(?:the|my|a|so|very|great|brilliant)\b"#)

    static let lead = PyRe(#"^(?:(?:and|then|so|but|also|just|usually|normally|always|mostly|generally|it's|its|is|are|it\s+is|there's|i\s+have|i've\s+got|i've|we've\s+got|we've|we\s+have|i\s+do|we\s+do|i\s+go\s+to|we\s+go\s+to|go\s+to|got|have\s+got|have|i'm\s+at|we're\s+at|i'm\s+in|i'm|i\s+am|we're|we\s+are|me\s+and\s+(?:my\s+|the\s+)?\w+|my\s+\w+\s+and\s+(?:i|me)|i|we|be|to|the|my|a|an|some|on|at|for|with|by|from|till|until|about|around|get\s+to)\s+)+"#)
    static let trail = PyRe(#"(?:\s+(?:at|around|about|by|until|till|from|on|for|to|in|is|are|and|with|of|the|my|a|every|each|always|usually|starts?|begins?|sharp|start|most|prompt|ish))+$"#)

    static func label(_ seg: String) -> String {
        let bare = seg.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
        if RoutineTold.wake.found(RoutineTold.filler.sub(trail.sub(bare, ""), "")) || PyRe(#"^(?:i'm\s+|i\s+am\s+)?(?:up|awake)$|^(?:(?:i|my)\s+)?(?:alarm|wake\b.*|get\s+up)$"#).found(trail.sub(bare, "")) { return "get up" }
        var l = " " + bare + " "
        l = trail.sub(l.trimmingCharacters(in: .whitespaces), "")
        l = lead.sub(l + " ", "").trimmingCharacters(in: .whitespaces)
        l = l.replacingOccurrences(of: "-and-", with: "&")
        return PyRe(#"^(?:i|we|it|the|my|a|is|are|start|end|sharp|on|at|to|in)$"#).found(l) ? "" : l
    }
}
