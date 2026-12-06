import Foundation

// D-434 (round 22): a cancel acts only when the WHOLE utterance parses in a closed grammar with nothing left over.
// A word the grammar does not take means no cancel, whatever the word is: there is no list of "keep / except / not /
// but" to extend. Outside the slot the grammar is an order ([fillers] verb [all | every | both] [name | time | day]
// kind [time | day | name] [please]); on his answer to "Which one should I cancel?" it is a selection (an ordinal in
// the order she spoke, both / all, a name she listed by its words, a time or a day she listed, never mind). Strictness
// over reach: a missed cancel costs one more sentence, a wrong cancel costs a missed alarm.
enum HandsCancelParse {
    // MARK: words

    /// His words as the grammar reads them: apostrophes straight (MemoryRules.straight), lower case, spelled-out
    /// clock times as digits, "7 am" / "7 a.m." as "7am", no commas or full stops. "6:30" keeps its colon.
    static func words(_ said: String) -> [String] {
        var s = MemoryRules.straight(said).lowercased()
        s = HandsNames.spelledBeforeNoun(s)
        s = HandsReminder.clockWords(s)
        s = s.replacingOccurrences(of: #"\b([ap])\.\s?m\b\.?"#, with: "$1m", options: .regularExpression)
        s = s.replacingOccurrences(of: #"(\d)\s+([ap]m)\b"#, with: "$1$2", options: .regularExpression)
        s = s.replacingOccurrences(of: #"[,;!?\"“”()]|\.(?=\s|$)|:(?=\s|$)"#, with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\s[-–—]+\s"#, with: " ", options: .regularExpression)
        return s.split(separator: " ").map(String.init).filter { !$0.isEmpty }
    }

    /// A question is never an order or a selection (D-434 rule 4): it ends in a question mark (unless it opens as a
    /// polite order: "can you / could you / would you / will you ..."), or it opens with a question word.
    static func isQuestion(_ said: String) -> Bool {
        let t = MemoryRules.straight(said).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let lead = #"^\W*(?:(?:hey|hi|ok|okay|so|um|uh|oh|well|amika|and|but)\W+)*"#
        if t.range(of: lead + #"(?:what|what's|whats|which|when|when's|where|where's|why|how|how's|who|who's|whose|is|isn't|are|aren't|was|were|do|does|doesn't|did|didn't|have|has|should|shall)\b"#,
                   options: .regularExpression) != nil { return true }
        guard t.hasSuffix("?") else { return false }
        return t.range(of: lead + #"(?:please\W+)?(?:can|could|would|will) you\b"#, options: .regularExpression) == nil
    }

    static let fillers: Set<String> = ["hey", "hi", "ok", "okay", "so", "um", "uh", "umm", "uhh", "oh", "well", "yeah", "yes", "yep",
                                       "right", "hmm", "er", "alright", "amika", "now", "just", "also", "then", "and"]
    static let politeTail: [[String]] = [["please"], ["thanks"], ["thank", "you"], ["thx"], ["now"], ["too"], ["for", "me"],
                                         ["anymore"], ["then"]]
    static let ordinals = ["first", "second", "third", "fourth", "fifth"]
    static let numberWords = ["one", "two", "three", "four", "five"]
    static let parts: [String: ClosedRange<Int>] = ["morning": 0...11, "early": 0...11, "wake-up": 0...11, "wakeup": 0...11,
                                                    "afternoon": 12...17, "evening": 17...23, "night": 17...23, "nightly": 17...23,
                                                    "bedtime": 17...23]

    struct Cursor {
        let w: [String]
        var i = 0
        init(_ w: [String]) { self.w = w }
        var done: Bool { i >= w.count }
        var peek: String? { done ? nil : w[i] }
        var rest: [String] { done ? [] : Array(w[i...]) }
        mutating func take(_ seq: [String]) -> Bool {
            guard i + seq.count <= w.count, Array(w[i..<i + seq.count]) == seq else { return false }
            i += seq.count
            return true
        }
        mutating func takeOne(_ any: Set<String>) -> String? {
            guard let p = peek, any.contains(p) else { return nil }
            i += 1
            return p
        }
    }

    // MARK: what a phrase names

    struct Clock: Equatable {
        let hour: Int, minute: Int, halfDay: Bool
        func fits(_ h: Int, _ m: Int) -> Bool { (h == hour && m == minute) || (halfDay && m == minute && h % 12 == hour % 12) }
        /// As she says it: "at 5", "at 6:30" with no am or pm; "at 7am" otherwise.
        var spoken: String {
            guard halfDay else { return "at " + HandsReminder.spoken(hour: hour, minute: minute) }
            let h = hour % 12 == 0 ? 12 : hour % 12
            return "at \(h)" + (minute == 0 ? "" : String(format: ":%02d", minute))
        }
    }

    /// "7am", "6:30", "18:15", "noon": a clock time, or nil.
    static func clock(_ word: String) -> Clock? {
        if word == "noon" || word == "midday" { return Clock(hour: 12, minute: 0, halfDay: false) }
        if word == "midnight" { return Clock(hour: 0, minute: 0, halfDay: false) }
        guard let m = HandsPattern(#"^(\d{1,2})(?::(\d{2}))?(am|pm)?$"#).search(word), let h = m.group(1).flatMap({ Int($0) }) else { return nil }
        let minute = m.group(2).flatMap { Int($0) } ?? 0
        guard minute < 60 else { return nil }
        switch m.group(3) {
        case "am": return (1...12).contains(h) ? Clock(hour: h == 12 ? 0 : h, minute: minute, halfDay: false) : nil
        case "pm": return (1...12).contains(h) ? Clock(hour: h == 12 ? 12 : h + 12, minute: minute, halfDay: false) : nil
        default: return (0...23).contains(h) ? Clock(hour: h, minute: minute, halfDay: h <= 12 && h > 0) : nil
        }
    }

    /// A day word: days from today, and "tonight" also says the evening.
    static func day(_ word: String, clock: HandsClock) -> (days: Int, part: ClosedRange<Int>?, said: String)? {
        let w = word.hasSuffix("'s") ? String(word.dropLast(2)) : word
        switch w {
        case "today": return (0, nil, "today")
        case "tonight": return (0, 17...23, "tonight")
        case "tomorrow": return (1, nil, "tomorrow")
        default:
            guard let target = HandsNames.weekdays.firstIndex(of: w) else { return nil }
            let today = clock.calendar.component(.weekday, from: clock.now) - 1
            return ((target - today + 7) % 7, nil, "on " + w.capitalized)
        }
    }

    /// What his words name: all, both, a name she knows, a time, a day, a part of the day, a reminder's words.
    struct Pick {
        var all = false, both = false
        var names: [String] = []
        var time: Clock?
        var day: (days: Int, said: String)?
        var part: (range: ClosedRange<Int>, said: String)?
        var text: String?
        /// Words before the noun the grammar did not take: no cancel ("the swimming alarm": "You have no swimming alarm").
        var unknown: [String] = []
        var filters: Bool { !names.isEmpty || time != nil || day != nil || part != nil || text != nil }

        func keeps(_ b: HandsBooking, clock: HandsClock) -> Bool {
            let at = Date(timeIntervalSince1970: b.fireAt)
            let (h, m) = clock.hourMinute(at)
            if let time, !time.fits(h, m) { return false }
            if let day {
                let cal = clock.calendar
                let d = cal.dateComponents([.day], from: cal.startOfDay(for: clock.now), to: cal.startOfDay(for: at)).day ?? -1
                if d != day.days { return false }
            }
            if let part, !part.range.contains(h) { return false }
            if !names.isEmpty, !names.contains(where: { HandsCancelParse.nameWords($0) == HandsCancelParse.nameWords(b.name ?? "") }) { return false }
            if let text, HandsCancelParse.nameWords(b.text) != HandsCancelParse.nameWords(text) { return false }
            return true
        }
    }

    /// A name's words for equality: "the Gym" and "gym" are one name; "gym class" is another.
    static func nameWords(_ name: String) -> [String] {
        words(name).filter { !["the", "my", "a", "an"].contains($0) }
    }

    /// The longest name of `known` that starts at the cursor, taken.
    static func takeName(_ c: inout Cursor, known: [HandsBooking]) -> String? {
        let names = Set(known.compactMap(\.name).map { nameWords($0) }.filter { !$0.isEmpty }).sorted { $0.count > $1.count }
        for n in names where c.take(n) { return n.joined(separator: " ") }
        return nil
    }

    /// A time at the cursor ("7am", "6:30", "6 o'clock"), taken.
    static func takeTime(_ c: inout Cursor) -> Clock? {
        guard let p = c.peek, let t = clock(p) else { return nil }
        c.i += 1
        _ = c.take(["o'clock"]) || c.take(["oclock"])
        return t
    }

    static func takeDay(_ c: inout Cursor, _ pick: inout Pick, clock: HandsClock) -> Bool {
        guard let p = c.peek, let d = day(p, clock: clock), pick.day == nil else { return false }
        c.i += 1
        pick.day = (d.days, d.said)
        if let part = d.part, pick.part == nil { pick.part = (part, "tonight") }
        return true
    }

    static func takePart(_ c: inout Cursor, _ pick: inout Pick) -> Bool {
        let at = c.i
        _ = c.take(["in", "the"]) || c.take(["this"])
        guard let p = c.peek, let r = parts[p], pick.part == nil else { c.i = at; return false }
        c.i += 1
        pick.part = (r, p)
        return true
    }

    // MARK: an order (outside the slot)

    static let verbs: [[String]] = [["turn", "off"], ["switch", "off"], ["shut", "off"], ["get", "rid", "of"], ["forget", "about"],
                                    ["cancel"], ["delete"], ["remove"], ["clear"], ["stop"], ["kill"], ["dismiss"], ["scrap"], ["forget"]]

    /// His whole words as one cancel order of `kind`, or nil (anything left over, or not an order).
    static func order(_ w: [String], kind: HandsBooking.Kind, known: [HandsBooking], clock: HandsClock) -> Pick? {
        var c = Cursor(w)
        while c.takeOne(fillers) != nil {}
        _ = c.take(["please"])
        _ = c.take(["can", "you"]) || c.take(["could", "you"]) || c.take(["would", "you"]) || c.take(["will", "you"])
        _ = c.take(["please"])
        var offAfter = false
        if !verbs.contains(where: { c.take($0) }) {
            guard c.takeOne(["turn", "switch", "shut"]) != nil else { return nil }
            offAfter = true
        }
        var p = Pick()
        if c.take(["all", "of", "my"]) || c.take(["all", "of", "the"]) || c.take(["all", "my"]) || c.take(["all", "the"])
            || c.take(["all"]) || c.take(["every"]) { p.all = true }
        else if c.take(["both", "of", "my"]) || c.take(["both", "of", "the"]) || c.take(["both", "my"]) || c.take(["both", "the"])
            || c.take(["both"]) { p.both = true }
        else { _ = c.takeOne(["the", "my", "that", "this", "those", "these", "any", "our"]) }
        let noun = Set([kind.rawValue, kind.rawValue + "s"])
        // Before the noun: a name she knows, a day, a part of the day, a time (not for a timer: 22-b).
        while let word = c.peek, !noun.contains(word) {
            if kind != .reminder, let n = takeName(&c, known: known) { p.names.append(n); continue }
            if kind != .timer {
                if takeDay(&c, &p, clock: clock) || takePart(&c, &p) { continue }
                if p.time == nil, let t = takeTime(&c) { p.time = t; continue }
            }
            p.unknown.append(word)
            c.i += 1
        }
        guard let said = c.takeOne(noun) else { return nil }
        if offAfter { guard c.take(["off"]) else { return nil } }
        // After the noun.
        while !c.done {
            if politeTail.contains(where: { c.take($0) }) { continue }
            if c.take(["i'm", "awake"]) || c.take(["i'm", "up"]) || c.take(["i", "am", "awake"]) || c.take(["i", "am", "up"])
                || c.take(["i'm", "getting", "up"]) || c.take(["i'm", "already", "up"]) { continue }
            if c.take(["that", "i", "set"]) || c.take(["i", "set"]) || c.take(["you", "set"]) || c.take(["that", "you", "set"]) { continue }
            let at = c.i
            if kind == .reminder, c.takeOne(["to", "about", "for"]) != nil, !c.done {
                let rest = c.rest.filter { !["please", "thanks"].contains($0) }
                if known.contains(where: { nameWords($0.text) == rest.filter { !["the", "my", "a", "an"].contains($0) } }) {
                    p.text = rest.joined(separator: " ")
                    c.i = c.w.count
                    continue
                }
                c.i = at
            }
            if kind != .timer {
                if c.takeOne(["at", "for", "by"]) != nil, p.time == nil, let t = takeTime(&c) { p.time = t; continue }
                c.i = at
                _ = c.takeOne(["on", "for"])
                if takeDay(&c, &p, clock: clock) { continue }
                c.i = at
                if takePart(&c, &p) { continue }
            }
            if kind != .reminder, c.takeOne(["for", "called", "named"]) != nil {
                _ = c.takeOne(["the", "my"])
                if let n = takeName(&c, known: known) { p.names.append(n); continue }
            }
            c.i = at
            return nil
        }
        if said.hasSuffix("s"), !p.both, !p.filters, p.unknown.isEmpty { p.all = true }
        return p
    }

    // MARK: his answer to "Which one should I cancel?"

    enum Answer {
        /// "never mind", "neither": nothing.
        case nothing
        case pick([HandsBooking])
        /// An ordinal whose booking has gone off since she asked.
        case gone(String)
        /// A whole time or day she did not name.
        case notNamed
        /// A selection that does not fit what she named ("both" of three, a name two share): ask again.
        case again(String)
        /// It holds a name she listed, an ordinal or both / all, and more: ask again, once.
        case unclear
        /// Not an answer: the slot is dropped and the turn goes its normal way (a new order, or her mind).
        case notMine
    }

    static let nothingSaid: [[String]] = [["never", "mind"], ["nevermind"], ["none"], ["neither"], ["neither", "of", "them"],
                                          ["nothing"], ["forget", "it"], ["no"], ["nope"], ["no", "thanks"], ["leave", "it"],
                                          ["leave", "them"], ["none", "of", "them"]]
    static let leadIns: Set<String> = ["cancel", "delete", "remove", "just", "only", "kill", "scrap", "stop", "clear"]

    /// `spoken`: the ids she listed, in her order; `listed`: those still set, in that order.
    static func answer(_ said: String, kind: HandsBooking.Kind, spoken: [String], listed: [HandsBooking], clock: HandsClock) -> Answer {
        if isQuestion(said) { return .notMine }
        var w = words(said)
        while let f = w.first, fillers.contains(f) { w.removeFirst() }
        var trimmed = true
        while trimmed {
            trimmed = false
            for tail in politeTail where w.count > tail.count && Array(w.suffix(tail.count)) == tail {
                w.removeLast(tail.count)
                trimmed = true
            }
        }
        if nothingSaid.contains(w) { return .nothing }
        let whole = w
        // A whole cancel order on the answer turn reaches only what she listed.
        if let p = order(whole, kind: kind, known: listed, clock: clock), p.unknown.isEmpty, p.all || p.both || p.filters {
            if p.both, spoken.count != 2 { return .again("I named \(spoken.count), not two") }
            let chosen = listed.filter { p.keeps($0, clock: clock) }
            if p.all || p.both { return chosen.isEmpty ? .notNamed : .pick(chosen) }
            return chosen.count == 1 ? .pick(chosen) : chosen.isEmpty ? .notNamed : .again("Those are \(chosen.count) of the ones I named")
        }
        // Lead-ins: "cancel the", "just the", "get rid of", "turn ... off".
        var c = Cursor(w)
        var offAfter = false
        while true {
            if c.takeOne(leadIns) != nil || c.take(["get", "rid", "of"]) || c.take(["turn", "off"]) || c.take(["switch", "off"]) { continue }
            if c.takeOne(["turn", "switch", "shut"]) != nil { offAfter = true; continue }
            break
        }
        var body = c.rest
        if offAfter { guard body.last == "off" else { return unclear(whole, listed, kind: kind) }; body.removeLast() }
        // both / all, as the whole of it.
        let both: [[String]] = [["both"], ["both", "of", "them"], ["both", "of", "those"], ["them", "both"]]
        let all: [[String]] = [["all"], ["all", "of", "them"], ["all", "of", "those"], ["everything"], ["them", "all"], ["the", "lot"]]
        if both.contains(body) { return spoken.count == 2 ? .pick(listed) : .again("I named \(spoken.count), not two") }
        if all.contains(body) { return .pick(listed) }
        if let f = body.first, ["the", "my", "that"].contains(f) { body.removeFirst() }
        let noun: Set<String> = [kind.rawValue, kind.rawValue + "s", "one", "ones"]
        if let l = body.last, noun.contains(l), body.count > 1 { body.removeLast() }
        // An ordinal, in the order she spoke: "the second one", "number two".
        var ordinal: String?
        if body.count == 1, ordinals.contains(body[0]) || body[0] == "last" { ordinal = body[0] }
        if body.count == 2, body[0] == "number", let n = numberWords.firstIndex(of: body[1]) ?? Int(body[1]).map({ $0 - 1 }),
           ordinals.indices.contains(n) { ordinal = ordinals[n] }
        if let ordinal {
            let index = ordinal == "last" ? spoken.count - 1 : ordinals.firstIndex(of: ordinal) ?? -1
            guard spoken.indices.contains(index) else { return .again("I named only \(spoken.count)") }
            guard let b = listed.first(where: { $0.id == spoken[index] }) else { return .gone(ordinal) }
            return .pick([b])
        }
        // "the one at 6", "the one on Thursday", "the one for tomorrow morning".
        if body.first == "one" {
            body.removeFirst()
            if let f = body.first, ["at", "on", "for", "from"].contains(f) { body.removeFirst() }
        }
        // A time or a day (and a part of it) she named, as the whole of it.
        if kind != .timer, !body.isEmpty {
            var t = Cursor(body)
            var p = Pick()
            while !t.done {
                if p.time == nil, let time = takeTime(&t) { p.time = time; continue }
                if takeDay(&t, &p, clock: clock) || takePart(&t, &p) { continue }
                _ = t.take(["at"])
                if p.time == nil, let time = takeTime(&t) { p.time = time; continue }
                break
            }
            if t.done, p.time != nil || p.day != nil {
                let chosen = listed.filter { p.keeps($0, clock: clock) }
                return chosen.count == 1 ? .pick(chosen) : chosen.isEmpty ? .notNamed : .again("Those are \(chosen.count) of the ones I named")
            }
        }
        // Names she listed, by their words, joined by "and": "the gym one and the run one".
        if kind != .reminder, !body.isEmpty {
            let groups = body.split(separator: "and").map { part -> [String] in
                var g = Array(part)
                if let f = g.first, ["the", "my", "that"].contains(f) { g.removeFirst() }
                if let l = g.last, noun.contains(l), g.count > 1 { g.removeLast() }
                return g
            }
            var chosen: [HandsBooking] = []
            var allNamed = !groups.isEmpty
            for g in groups {
                let fits = listed.filter { !g.isEmpty && nameWords($0.name ?? "") == g }
                if fits.count == 1, !chosen.contains(where: { $0.id == fits[0].id }) { chosen.append(fits[0]) }
                else if fits.count > 1 { return .again("\(fits.count) of the ones I named are \(g.joined(separator: " "))") }
                else { allNamed = false }
            }
            if allNamed, !chosen.isEmpty { return .pick(chosen) }
        }
        return unclear(whole, listed, kind: kind)
    }

    /// His words are an order to cancel this kind (Hands.intent).
    static func cancels(_ said: String, kind: HandsBooking.Kind) -> Bool {
        switch Hands.intent(said) {
        case .cancelTimer: kind == .timer
        case .cancelAlarm: kind == .alarm
        case .cancelReminders: kind == .reminder
        default: false
        }
    }

    /// Not a selection. She asks again (once) only when it is shaped as one with more besides: a selector (a whole
    /// name she listed, an ordinal, both / all) said as a choice ("the second one", "the gym one", "both of them",
    /// "number two") or with a cancel verb. Anything else, talk that happens to hold "first" or "gym" too, is not his
    /// answer: the turn goes its normal way.
    static func unclear(_ w: [String], _ listed: [HandsBooking], kind: HandsBooking.Kind) -> Answer {
        let after: Set<String> = ["one", "ones", kind.rawValue, kind.rawValue + "s"]
        let verb = verbs.contains { v in w.count >= v.count && (0...(w.count - v.count)).contains { Array(w[$0..<$0 + v.count]) == v } }
        func choice(_ end: Int) -> Bool { verb || (end < w.count && after.contains(w[end])) }
        for (i, x) in w.enumerated() {
            if ordinals.contains(x) || x == "last", choice(i + 1) { return .unclear }
            if x == "number", i + 1 < w.count, numberWords.contains(w[i + 1]) || Int(w[i + 1]) != nil { return .unclear }
            if ["both", "all"].contains(x) {
                let rest = Array(w[(i + 1)...].prefix(2))
                if verb || rest.isEmpty || rest == ["of", "them"] || rest == ["of", "those"] { return .unclear }
            }
        }
        for b in listed {
            let n = nameWords(b.name ?? "")
            guard !n.isEmpty, n.count <= w.count else { continue }
            for i in 0...(w.count - n.count) where Array(w[i..<i + n.count]) == n && choice(i + n.count) { return .unclear }
        }
        return .notMine
    }
}
