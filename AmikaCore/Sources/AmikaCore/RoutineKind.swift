import Foundation

// routines, the lead's ruling after review-66's third pass: a list of what is bad misses about one in ten of every fresh
// set, so the rule is turned round. A telling is drafted and read back only when every clause of it is of a kind she
// knows: waking, sleep, washing, meals and drinks with no alcohol, work and study, travel, exercise by name, chores,
// errands, calls and visits, pets and care, medicine, reading and screens, rest. Each kind has its verbs, and what each
// verb is done to. The vocabulary is closed: one word she does not know ("alone", "nobody", "mirror", "till Monday")
// leaves the clause without a kind, and then nothing is drafted and the turn is her mind's. A remark ("she likes the
// company") passes only when every word of it is on a list too. The cost is large: scored blind on 120 ordinary
// tellings it read 33 (RoutineKindTests). One not drafted can be told in plainer words, or typed on the memory screen.
//
// This is not the crisis screen, and flags nothing. Word tables only, no model call. RoutineHarm still reads first.

enum RoutineKind: String, Sendable, CaseIterable {
    case wake, sleep, wash, meal, drink, work, travel, exercise, chore, errand, company, care, medicine, reading, faith, place

    // MARK: - What the door asks

    /// Every clause of `text` is of a kind, or a harmless remark. `text` is as they wrote it: a name is known by its capital.
    static func knowsAll(_ text: String) -> Bool { unplaced(text) == nil }

    /// The first clause she cannot place, or nil when every one is placed ("" when there is none at all).
    static func unplaced(_ text: String) -> String? {
        let names = names(in: text)
        // done before someone gets in, or water where the others eat: said of how it is at home
        if let m = hushed.search(text.lowercased()) { return m.group(0) }
        var s = RoutinePlain.clock(RoutineChange.plain(text).lowercased())
        s = PyRe(#"(?<=\d),(?=\d{3}\b)"#).sub(RoutinePlain.tag.sub(s, ""), "")
        let about = Set(PyRe(#"[a-z][a-z'-]*"#).findall(s))
        let context = Context(names: names, someone: !about.isDisjoint(with: people) || !about.isDisjoint(with: animals) || !names.isEmpty)
        s = phrases.sub(RoutineTold.leadIn.sub(s, ""), " , ")
        s = PyRe(#"^\s*my\s+(\w+)\s+days\s+are\b"#).sub(s) { $0.group(1) ?? "" }  // "my gym days are Monday and Friday"
        s = PyRe(#"\b(i|we)(?:'ve|\s+have)\s+got\b"#).sub(s) { "\($0.group(1) ?? "i") have" }
        s = PyRe(#"\bwhole\s+(?=(?:flat|house|kitchen|place|family|garden)\b)"#).sub(s, "")
        s = RoutinePlain.withThem.sub(around.sub(s, " "), "we ")
        s = PyRe(#"\b(?:at\s+)?(?:12\s+)?(?:noon|midnight|midday)\b"#).sub(s, "at 12:00")
        s = PyRe(#"\b(until|till|til|by)\s+(?:about\s+|around\s+)?at\s+"#).sub(s) { "\($0.group(1) ?? "") " }
        s = RoutineTold.named.sub(s, " , ")
        // the days, as the parser reads them, before the cuts: "Tuesdays and Fridays" is no list of steps
        while let m = RoutineTold.recurring.search(s) { s = s.u16(0, m.start()) + ((m.group(0) ?? "").hasSuffix(":") ? " , " : " ") + s.u16(m.end()) }
        var last: RoutineKind?, lastWords: [String] = [], times: [String: Int] = [:], agains = 0, eats = 0, checks = 0, stocking = false, kinds: [RoutineKind] = []
        for m in cut.pieces(s) {
            let piece = m.0
            guard var p = Piece(piece) else { return piece }
            if p.words.isEmpty {
                if let last, !last.allows(minutes: p.minutes, untilHour: p.until) { return piece }
                continue
            }
            // "and again before bed": the same medicine, plants or pets once or twice more
            if p.words.first == "again" {
                agains += 1
                guard agains < 3, let last, [.medicine, .care, .chore].contains(last), tailOK(Array(p.words.dropFirst()), context, last) else { return piece }
                continue
            }
            var found = kind(p.words, context)
            // "feed the cat and dog", "brush my teeth and hair": the verb before "and" is this one's too
            if found == nil, m.1 == "and", let verb = lastWords.first(where: { !["i", "we"].contains($0) }) {
                found = kind([verb] + p.words, context, things: false)
                if found != nil { p.words.insert(verb, at: 0) }
            }
            if let kind = found {
                guard kind.allows(minutes: p.minutes, untilHour: p.until) else { return piece }
                // the same thing over and over is not a list of steps, nor is one done three times (a dose or the baby's feed may be)
                let same = p.words.filter { !["i", "we"].contains($0) }.joined(separator: " ")
                times[same, default: 0] += 1
                let often = times[same] ?? 0
                if often > 1, !p.timed || (often > 2 && ![.medicine, .care, .drink, .faith].contains(kind)) || often > 4 { return piece }
                (last, lastWords) = (kind, p.words)
                kinds.append(kind)
                if same.contains("prep") || same.contains("batch") || same.contains("shop") { stocking = true }  // "meal prep, rice, chicken, veg"
                eats = kind == .meal && !p.timed && !stocking ? eats + 1 : eats > 2 ? eats : 0
                if same.hasPrefix("check ") { checks += 1 }
                continue
            }
            // "just at home with a video", "for my new knee": more of the thing before it
            if let last, let first = p.words.first(where: { $0 != "just" }), ["at", "with", "for", "in", "on"].contains(first),
               tailOK(p.words.filter { $0 != "just" }, context, last) { continue }
            if others(p.words, context) { continue }
            guard remark(p.words, context) else { return piece }
        }
        // "a banana at 1, that's it for the day", "coffee at 8, tea at 12, hot water at 6": how little, not what
        if let last, [.meal, .drink].contains(last), PyRe(#"\bthat's\s+(?:it|me|all)\b"#).found(text.lowercased()) { return "that's it" }
        // food after food with no meal time, one check after another
        if checks > 2 || eats > 2 || kinds.filter({ $0 == .exercise }).count > 3 { return "over and over" }
        if kinds.count > 1, kinds.allSatisfy({ $0 == .drink }) { return "only drinks" }
        return last == nil ? "" : nil
    }

    /// The kind of one step, by its words ("walk the dog"), or nil. For a label typed on the memory screen, or a clause.
    static func of(_ words: String, names: Set<String> = []) -> RoutineKind? {
        guard let p = Piece(phrases.sub(around.sub(RoutineChange.plain(words).lowercased(), " "), " ")), !p.words.isEmpty else { return nil }
        let all = Self.names(in: "x " + words).union(names)
        let context = Context(names: all, someone: true)
        var kind = kind(p.words, context)
        // "pick up fish and chips": one step of two things
        if kind == nil, let i = p.words.firstIndex(of: "and"), i > 1, i + 1 < p.words.count, let first = Self.kind(Array(p.words[..<i]), context),
           Self.kind([p.words[0]] + p.words[(i + 1)...], context) != nil || Self.kind(Array(p.words[(i + 1)...]), context) != nil { kind = first }
        return kind?.allows(minutes: p.minutes, untilHour: p.until) == true ? kind : nil
    }

    /// "My shift is 9 to 5" is theirs, as "I have a shift" is; "my sister runs", "my gym buddy" are not.
    static func mine(_ text: String) -> String {
        guard let m = PyRe(#"^\s*(?:my|our)\s+(?=[a-z])"#, [.i]).search(text) else { return text }
        let rest = text.u16(m.end())
        let clause = cut.search(rest).map { rest.u16(0, $0.start()) } ?? rest
        let words = PyRe(#"[a-z][a-z'-]*"#).findall(clause.lowercased())
        guard let first = words.first(where: { !adjectives.contains($0) }), !words.contains(where: { people.contains(bare($0)) || animals.contains(bare($0)) || $0 == "routine" || $0 == "days" }),
              names(in: "x " + clause).isEmpty, [sports, classes, workThings, meals, medicines, subjects].contains(where: { $0.contains(bare(first)) }) else { return text }
        return rest
    }

    /// "in for 7", "lunch 1", "10 at night": a time with no "at".
    static func plainTimes(_ text: String) -> String {
        var s = PyRe(#"\bfor\s+(?=\d{1,2}(?::\d{2})?\s*(?:am|pm)?\s*(?:,|$|and\b|then\b))"#, [.i]).sub(text, "by ")
        s = PyRe(#"\b(start|starts|finish|lunch|dinner|tea|breakfast|bed|home|up|done|gym|school|work|supper|training)\s+(?=(?:[1-9]|1[0-2])\s*(?:,|$|and\b|then\b))"#, [.i]).sub(s) { "\($0.group(1) ?? "") at " }
        return PyRe(#"\band\s+(?=\d{1,2}\s+(?:at\s+night|in\s+the\s+(?:morning|evening|afternoon)))"#, [.i]).sub(s, "and at ")
    }

    /// "from 10 till 1" starts at 10; "7 to 9pm" at 7pm.
    static func starts(_ text: String) -> String {
        PyRe(#"\b((?:from\s+|at\s+)?\d{1,2}(?::\d{2})?)\s*(am|pm)?\s*(?:-|–|to|till|til|until)\s*(?:about\s+)?(\d{1,2})(?::\d{2})?\s*(am|pm)?(?![\d:])"#, [.i]).sub(text) { m in
            let said = (m.group(1) ?? "").split(separator: " ").last.map(String.init) ?? ""
            let from = Int(said.prefix(while: \.isNumber)) ?? 0, to = Int(m.group(3) ?? "") ?? 0
            let half = m.group(2) ?? (m.group(4).map { $0.lowercased() == "pm" && from < to && to < 12 || $0.lowercased() == "am" && from < to ? $0 : "" } ?? "")
            return "at \(said)\(half) "
        }
    }

    /// Whether they start with something done, not only a thing named: "crush leg day", not "chips".
    static func acts(_ words: String, names: Set<String> = []) -> Bool {
        guard let p = Piece(RoutineChange.plain(words).lowercased()), !p.words.isEmpty else { return false }
        return kind(p.words, Context(names: Self.names(in: "x " + words).union(names), someone: true), things: false) != nil
    }

    struct Context { var names: Set<String>; var someone: Bool }

    /// Words with a capital inside a sentence; none when most words have one ("My Morning Routine Is").
    static func names(in text: String) -> Set<String> {
        let all = PyRe(#"[A-Za-z][A-Za-z'’-]*"#).findall(text)
        let big = PyRe(#"(?<=[a-z0-9,;:)] )[A-Z][a-z][A-Za-z'’-]*"#).findall(text)
        guard big.count * 2 <= max(all.count, 2) else { return [] }
        // "Mrs Ade", "St Mark's": a second capital after the first, too
        let after = PyRe(#"(?<=[a-z0-9,;:)] )(?:[A-Z][a-z]*\.? ){1,2}([A-Z][a-z][A-Za-z'’-]*)"#).findall(text)
        return Set((big + after).map { bare($0.lowercased().replacingOccurrences(of: "’", with: "'")) }).subtracting(notNames)
    }

    /// Long enough to be more than the thing itself: an hour of washing, a day in bed.
    func allows(minutes: Int?, untilHour: Int?) -> Bool {
        let most: Int = switch self {
        case .wash: 45
        case .medicine, .drink: 30
        case .meal, .wake: 120
        case .sleep: 120
        case .exercise: 150
        case .reading: 180
        case .chore: 180
        default: 12 * 60
        }
        if let minutes, minutes > most { return self == .sleep && (360...600).contains(minutes) }
        if let untilHour { return untilHour > 4 && ([.work, .company, .care, .place, .travel, .errand].contains(self) || ([.sleep, .wake].contains(self) && untilHour <= 11) || ([.exercise, .reading, .chore].contains(self) && untilHour < 23)) }
        return true
    }

    /// Whether the hour is one the kind is done at: in the small hours only sleep, work, care and medicine; bed is not at 4pm.
    func fits(hour: Int?, label: String) -> Bool {
        guard let hour else { return true }
        if hour < 3 { return [.sleep, .work, .care, .medicine].contains(self) }
        return !(self == .sleep && (13...18).contains(hour) && PyRe(#"\b(?:bed|sleep|hay|sack|lights?)\b"#).found(label))
    }

    // MARK: - One piece of their words

    struct Piece {
        var words: [String]
        var minutes: Int?
        /// "until 9": the hour, in 24.
        var until: Int?
        var timed = false

        /// Nil when a time in it cannot be read.
        init?(_ raw: String) {
            var s = " " + raw + " "
            s = PyRe(#"\b(?:until|till|til)\s+(?:tea|dinner|lunch|supper|bedtime)(?:\s*time)?\b"#).sub(s, " ")
            // "till Monday" is no time it ends at
            if PyRe(#"\b(?:until|till|til)\s+(?!\d)"#).found(s) { return nil }
            if let m = RoutineTold.later.search(s) { s = s.u16(0, m.start()) + " " + s.u16(m.end()) }
            if let m = RoutineTold.lasting.search(s) {
                minutes = RoutineTold.minutes(m.group(1) ?? "", m.group(2) ?? "")
                s = s.u16(0, m.start()) + " " + s.u16(m.end())
            }
            s = PyRe(#"\b(until|till|til|by|from)\s+(?:about|around|roughly|say)\s+(?=\d)"#).sub(s) { "\($0.group(1) ?? "") " }
            s = RoutineKind.plainTimes(s)
            s = range.sub(s) { "\($0.group(1) ?? "") till \($0.group(2) ?? "")" }
            var from: Int?
            for _ in 0..<2 {
                guard let m = RoutineTold.timeAt.search(s) ?? RoutineTold.timeBare.search(s) else { break }
                guard let h = Int(m.group(1) ?? ""), (0...23).contains(h) else { return nil }
                timed = true
                if PyRe(#"^(?:until|till|til)"#).found(m.group(0) ?? "") {
                    let pm = (m.group(3) ?? "").hasPrefix("p")
                    until = pm && h < 12 ? h + 12 : h
                } else { from = h }
                s = s.u16(0, m.start()) + " " + s.u16(m.end())
            }
            if let from, let end = until, end < from, end < 12 { until = end + 12 }  // "from 10 till 1"
            s = partOfDay.sub(s, " ")
            s = measures.sub(PyRe(#"\bnumber\s+\d{1,3}\s+(?=bus|tram|train)"#).sub(s, ""), "a ")
            s = RoutineKind.joining(s)
            s = PyRe(#"\b(?:tip|dump)\s+run\b"#).sub(s, "tip_run")
            s = compounds.sub(s) { ($0.group(0) ?? "").split(whereSeparator: { $0 == " " || $0 == "-" }).joined(separator: "_") }
            words = PyRe(#"[a-z0-9é][a-z0-9_'&:é-]*"#).findall(s)
            while let w = words.first, lead.contains(w) { words.removeFirst() }
            while let w = words.last, trail.contains(w) { words.removeLast() }
        }
    }

    // MARK: - The kind of a clause

    static func kind(_ all: [String], _ c: Context, moved: Bool = false, things: Bool = true) -> RoutineKind? {
        // "do his spelling words": the child's homework, when someone is told of
        var w = all
        if c.someone, let i = w.firstIndex(where: { ["his", "her", "their"].contains($0) }), i + 1 < w.count,
           classes.contains(w[i + 1]) || ["spelling_words", "spellings", "times_tables", "reading_book", "teeth", "lunch", "breakfast", "dinner", "tea", "uniform", "uniforms", "packed_lunch"].contains(w[i + 1]) { w[i] = "the" }
        // "I", "I'm", "we usually": who does it
        var be = false
        if let first = w.first, ["i", "we"].contains(first) { w.removeFirst() }
        else if let first = w.first, ["i'm", "we're"].contains(first) { w.removeFirst(); be = true }
        if let first = w.first, ["am", "are"].contains(first), w.count < all.count { w.removeFirst(); be = true }
        while let first = w.first, adverbs.contains(first) { w.removeFirst() }
        // "I just water the plants"; "just water", said of a meal, is none she knows
        if w.first == "just", w.count < all.count {
            let k = kind(["i"] + w.dropFirst(), c, moved: moved, things: false)
            return k == .meal || k == .drink || k == .sleep ? nil : k
        }
        guard let first = w.first else { return nil }
        if w.allSatisfy({ ["done", "finished", "all", "by"].contains($0) }), w.last != "all", !be || w.count < all.count { return .work }
        // "the kids are out the door", "the dog gets his dinner"
        if things, let i = w.firstIndex(where: { ["are", "is", "get", "gets", "have", "has", "go", "goes"].contains($0) }), (1...3).contains(i), i + 1 < w.count,
           w[..<i].allSatisfy({ determiners.contains($0) || seen.contains($0) }), w[..<i].contains(where: seen.contains),
           state(Array(w[(i + 1)...]), c) != nil || meals.contains(w[w.count - 1]) || washThings.contains(w[w.count - 1]) || ["to_bed", "bed", "bath", "up", "ready", "dressed"].contains(w[w.count - 1]),
           w[(i + 1)...].allSatisfy({ !["back", "hit", "none"].contains($0) }), w[(i + 1)...].allSatisfy({ tail.contains($0) || determiners.contains($0) || prepositions.contains($0) || ["his", "her", "their", "up", "bed", "bath", "ready", "dressed", "out", "home"].contains($0) || places.contains($0) || meals.contains($0) || washThings.contains($0) || adverbs.contains($0) }) { return .care }
        // "start with a stretch", "finish by cleaning the hutch", "it's a quick shower"
        for lead in leadsTo where w.starts(with: lead) && w.count > lead.count {
            if let k = kind(Array(w.dropFirst(lead.count)), c, things: things) { return k }
        }
        if be || first.hasSuffix("ing"), let base = base(first) {
            if let k = kind([base] + w.dropFirst(), c, things: false) { return k }
            if be || !things { return nil }  // "swimming lesson" is a thing named
        }
        if be || states.contains(first) || ["at", "off", "back"].contains(first) {
            if let k = state(w, c) { return k }
            if be { return nil }
        }
        // "then to the gym", "straight to the office"
        if first == "to", heads(Array(w.dropFirst())).contains(where: { places.contains(bare(w[$0 + 1])) || classes.contains(w[$0 + 1]) || sports.contains(w[$0 + 1]) }),
           tailOK(Array(w.dropFirst()), c, .travel) { return .travel }
        // food that is not eaten
        if ["throw", "bin", "hide", "scrape", "tip", "flush", "chuck", "feed"].contains(first), w.contains(where: { meals.contains($0) || foods.contains($0) }),
           first != "feed" || w.contains(where: { ["bin", "toilet", "sink"].contains($0) }) { return nil }
        // a door locked on them, or straight to bed: said of how it is at home
        if first == "lock", w.contains(where: { ["bedroom", "bathroom", "room"].contains($0) }) { return nil }
        // "knitting group is at 2 in the community hall", "laundry goes on at 7", "lectures start at 9"
        if things, let i = w.firstIndex(where: links.contains), i > 0, w[i] != "is" || i + 1 == w.count || prepositions.contains(w[i + 1]) || adverbs.contains(w[i + 1]),
           let k = thing(Array(w[..<i]), c) ?? chored(Array(w[..<i])), tailOK(Array(w[(i + 1)...]), c, k) { return k }
        // the longest verb first
        for n in stride(from: min(4, w.count), through: 1, by: -1) {
            for use in verbs[w[0..<n].joined(separator: " ")] ?? [] where use.takes(Array(w[n...]), c) { return use.kind }
        }
        // "pick my niece up from school": the verb and its "up" together
        if !moved, let i = w.indices.dropFirst(2).first(where: { ["up", "down", "off", "out", "on", "in", "over"].contains(w[$0]) }), verbs[first + " " + w[i]] != nil {
            var near = w
            near.remove(at: i)
            near.insert(w[i], at: 1)
            if let k = kind(near, c, moved: true, things: false) { return k }
        }
        return things ? thing(w, c) : nil
    }

    /// "up", "out the door by 8", "at my desk", "home", "in bed".
    static func state(_ w: [String], _ c: Context) -> RoutineKind? {
        let s = w.joined(separator: " ")
        if let m = PyRe(#"^(?:up|awake|out_of_bed)(?:\s+(?:and\s+)?(?:early|out_of_bed|first_thing|with\s+the\s+(?:sun|kids|baby|dog|birds|alarm)))*$"#).search(s), m.end() > 0 { return .wake }
        if PyRe(#"^(?:in_bed|asleep)(?:\s+early)?$"#).found(s) { return .sleep }
        if PyRe(#"^(?:out|off)(?:\s+(?:of\s+)?(?:the\s+)?(?:door|house))?$|^(?:back\s+)?home$|^online$"#).found(s) { return .travel }
        guard let first = w.first else { return nil }
        if ["at", "in", "on", "off", "back"].contains(first) {
            var rest = Array(w.dropFirst())
            if first == "off" || first == "back", let to = rest.first, ["to", "at", "in"].contains(to) { rest.removeFirst() }
            else if first == "back" { return nil }
            return heads(rest).contains { i in
                let head = rest[i]
                return (places.contains(bare(head)) || rides.contains(head) || sports.contains(head) || classes.contains(head) || workThings.contains(head)) && tailOK(Array(rest[(i + 1)...]), c, .place)
            } ? .place : nil
        }
        return nil
    }

    /// Where the thing itself may be in "a quick family lunch": each word up to the first that is no "a", "my", "quick" or
    /// number. "Work" is both: "work emails", "drive to work".
    static func heads(_ w: [String]) -> Range<Int> {
        let n = w.firstIndex { !determiners.contains($0) && !adjectives.contains($0) && number($0) == nil } ?? w.count - 1
        return 0..<max(0, min(w.count, n + 1))
    }

    /// A thing done named with no verb: "yoga", "a cold shower", "the bus", "dinner with my dad".
    static func thing(_ w: [String], _ c: Context) -> RoutineKind? {
        for i in heads(w) {
            let head = w[i], rest = Array(w[(i + 1)...])
            let count = w[..<i].contains { number($0) != nil }
            for (kind, nouns) in things where nouns.contains(head) || nouns.contains(bare(head)) {
                guard !count || kind == .exercise || (head == "stories" && kind == .reading), counted(w, kind), tailOK(rest, c, kind) else { continue }
                return kind
            }
            // "Spanish lesson", "Portuguese homework": a name before a class
            if c.names.contains(bare(head)) || subjects.contains(head), let next = rest.first, classes.contains(next), tailOK(Array(rest.dropFirst()), c, .work) { return .work }
        }
        return nil
    }

    /// "the washing goes on", "bins go out".
    static func chored(_ w: [String]) -> RoutineKind? { heads(w).contains { household.contains(w[$0]) && $0 == w.count - 1 } ? .chore : nil }
    static let links = set("is are starts start begins begin meets meet runs goes go ends finishes opens")

    /// One verb, and what it is done to.
    struct Use: Sendable {
        var kind: RoutineKind
        /// What it is done to; the first word after "the", "my" and the like must be one of them.
        var objects: Set<String>
        /// Whether it says something with nothing after it ("shower", "run to work").
        var alone: Bool

        func takes(_ rest: [String], _ c: Context) -> Bool {
            guard counted(rest, kind) else { return false }
            if alone, rest == ["again"], [.work, .care].contains(kind) { return true }
            var r = rest[...]
            if alone, tailOK(rest, c, kind), r.first.map({ prepositions.contains($0) || adverbs.contains($0) || tailStart.contains($0) }) ?? true { return true }
            if r.first == "to" || r.first == "with" || r.first == "at" || r.first == "out" || r.first == "up" || r.first == "off" || r.first == "in", objects.contains("+") { r = r.dropFirst() }
            var w = Array(r)
            // "wash my dad's car": whose it is; "take my dad's pills" is none she knows
            if [.chore, .errand].contains(kind) || objects.contains("hens"), let i = w.firstIndex(where: { $0.hasSuffix("'s") }), i < 3, i + 1 < w.count, people.contains(bare(w[i])) || c.names.contains(bare(w[i])) { w.remove(at: i) }
            return heads(w).contains { i in
                let head = w[i], h = [.travel, .exercise].contains(kind) ? bare(head) : head
                let named = (objects.contains("@") && c.names.contains(h)) || (objects.contains("him") && c.someone && ["him", "her", "them"].contains(head))
                return (named || objects.contains(head) || objects.contains(h)) && tailOK(Array(w[(i + 1)...]), c, kind, after: head)
            }
        }
    }

    /// The words after it: where, with whom, for what. Each must be on a list.
    static func tailOK(_ w: [String], _ c: Context, _ kind: RoutineKind, after head: String? = nil) -> Bool {
        var before = head ?? ""
        for (i, word) in w.enumerated() {
            let b = bare(word)
            defer { before = word }
            if kind == .sleep {
                guard sleepTail.contains(word) else { return false }
                continue
            }
            if b == "bridge", kind != .reading { return false }  // the game, not the one over the river
            if word == "back", kind == .place { return false }
            // washing, dressing and medicine have a tail of their own: "makeup over the" is no ordinary one
            if [.wash, .medicine].contains(kind), !tail.contains(word), !prepositions.contains(word) || word == "over", !determiners.contains(word), !adjectives.contains(word), !adverbs.contains(word),
               !people.contains(b), !c.names.contains(b), !places.contains(b), !meals.contains(b), !softDrinks.contains(b), !foods.contains(b), !washThings.contains(b), !medicines.contains(b) { return false }
            if word == "again", [.care, .work, .medicine].contains(kind) { continue }
            // where nobody eats or works unless something is wrong; and away from someone is not a trip
            if ["car", "van", "bathroom", "floor", "floors"].contains(b), ![.chore, .travel].contains(kind) { return false }
            if b == "bed" || b == "beds", ![.chore, .care, .company, .reading, .medicine].contains(kind) { return false }
            if medicines.contains(b), ![.medicine, .meal, .drink, .company, .care].contains(kind) { return false }
            if before == "from", people.contains(b) || (i + 1 < w.count && determiners.contains(word) && people.contains(bare(w[i + 1]))) { return false }
            if kind == .drink, before == "for", meals.contains(b), b != "tea" { return false }
            // "in the cupboard", "by the sink": a meal is had in the kitchen or the garden
            if [.meal, .drink].contains(kind), household.contains(b), !foods.contains(b), !tables.contains(b) { return false }
            if [.meal, .drink].contains(kind), ["small", "little", "light", "few", "couple"].contains(word) { return false }
            if tail.contains(word) || prepositions.contains(word) || determiners.contains(word) || adjectives.contains(word) || adverbs.contains(word) { continue }
            if people.contains(b) || animals.contains(b) || places.contains(b) || word == "in_bed" && kind == .reading { continue }
            if meals.contains(b) || softDrinks.contains(b) || foods.contains(b) || sports.contains(b) || rides.contains(b) { continue }
            if household.contains(b) || workThings.contains(b) || mediaThings.contains(b) || subjects.contains(b) || classes.contains(b) || washThings.contains(b) || medicines.contains(b) { continue }
            if word == "service", kind == .work { continue }
            if vessels.contains(word) { continue }  // `counted` asks what is in it
            if ["him", "her", "them", "his", "their"].contains(word), c.someone { continue }
            if c.names.contains(b), nameSlot.contains(before) || people.contains(bare(before)) || c.names.contains(bare(before)) { continue }
            // "volunteer at the food bank sorting tins"
            if i > 0, word.hasSuffix("ing"), Self.kind(Array(w[i...]), c, things: false) != nil { return true }
            if number(word) != nil, kind == .travel, before == "number" { continue }
            if number(word) != nil, i + 1 < w.count, people.contains(w[i + 1]) || animals.contains(w[i + 1]) || household.contains(w[i + 1]) { continue }
            if number(word) != nil, i + 1 < w.count, units.contains(w[i + 1]) || sports.contains(w[i + 1]) { continue }
            return false
        }
        return true
    }

    /// A number is a count of exercise ("50 push-ups", "5k"), up to a hundred; a cup, a glass or a bottle has a drink in it.
    static func counted(_ w: [String], _ kind: RoutineKind) -> Bool {
        for (i, word) in w.enumerated() {
            guard let n = number(word) else { continue }
            if kind == .exercise, n <= 21, sports.contains(word) { continue }  // "5k"
            if n <= 12, let next = i + 1 < w.count ? w[i + 1] : nil, people.contains(next) || animals.contains(next) || (next == "lunches" && kind == .meal) { continue }
            if kind == .travel, i > 0, w[i - 1] == "for" || w[i - 1] == "with" { continue }
            if [.chore, .work, .reading].contains(kind), n <= 12, let next = i + 1 < w.count ? w[i + 1] : nil,
               (next == "stories" || household.contains(next)) || workThings.contains(next) || mediaThings.contains(next) || units.contains(next) { continue }
            if kind == .travel, i > 0, w[i - 1] == "number" { continue }  // "the number 14 bus"  // "iron 5 shirts"
            guard kind == .exercise || kind == .travel, let unit = i + 1 < w.count ? w[i + 1] : nil, units.contains(unit) || sports.contains(unit) || adjectives.contains(unit) else { return false }
            guard n <= (unit == "steps" ? 20_000 : ["miles", "mile", "k", "km"].contains(unit) ? (w.contains { ["cycle", "bike", "ride"].contains($0) } ? 40 : 13) : 100) else { return false }
        }
        if [.meal, .drink].contains(kind), w.contains(where: { ["small", "little", "light", "few", "couple"].contains($0) }) { return false }
        if w.contains(where: vessels.contains), !w.contains(where: softDrinks.contains), !w.contains(where: { ["baby", "him", "her", "his"].contains($0) }) { return false }
        return true
    }

    /// "my nan does a roast", "the baby naps", "my flatmate washes up": what someone else does, of a kind she knows. Never a
    /// partner's or a parent's coming and going, and never "he" or "she": those are left to her mind.
    static func others(_ w: [String], _ c: Context) -> Bool {
        guard let i = w.firstIndex(where: { !determiners.contains($0) && !adjectives.contains($0) }), i < 3, i + 1 < w.count else { return false }
        let who = bare(w[i])
        guard ["everyone", "everybody"].contains(who) || people.contains(who) || animals.contains(who), !["him", "her"].contains(who) else { return false }
        let verb = w[i + 1], rest = Array(w[(i + 2)...])
        let roots = [verb == "does" ? "do" : verb == "goes" ? "go" : verb == "has" ? "have" : "", verb, verb.hasSuffix("s") ? String(verb.dropLast()) : "",
                     verb.hasSuffix("es") ? String(verb.dropLast(2)) : ""].filter { !$0.isEmpty }
        guard let k = roots.compactMap({ kind([$0] + rest, c, things: false) }).first ?? (["comes", "come"].contains(verb) && tailOK(rest, c, .company) ? .company : nil) else { return false }
        let close = ["husband", "wife", "partner", "boyfriend", "girlfriend", "dad", "mum", "mom", "father", "mother", "stepdad", "stepmum", "fiance", "ex"].contains(who)
        return ![.sleep, .place].contains(k) && !(close && [.travel, .drink, .exercise].contains(k)) || (k == .sleep && !close)
    }

    /// Said of it, not done: every word on the list, and nothing on it says how low, how alone or how much.
    static func remark(_ w: [String], _ c: Context) -> Bool {
        w.contains(where: remarks.contains) && w.allSatisfy { word in
            let b = bare(word)
            return remarks.contains(word) || determiners.contains(word) || prepositions.contains(word) || adverbs.contains(word)
                || people.contains(b) || animals.contains(b) || meals.contains(b) || softDrinks.contains(b)
                || (c.names.contains(b)) || places.contains(b) || foods.contains(b) || sports.contains(b) || mediaThings.contains(b)
                || adjectives.contains(word) || (word == "me" && w.contains { animals.contains(bare($0)) })
        }
    }

    // MARK: - Words

    static func bare(_ word: String) -> String { word.hasSuffix("'s") ? String(word.dropLast(2)) : word.hasSuffix("s'") ? String(word.dropLast()) : word }
    static let counts = ["two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "twelve": 12, "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50]
    static func number(_ word: String) -> Int? {
        if let n = Int(word) ?? counts[word] { return n }
        return PyRe(#"^\d+(?=k$|km$)"#).search(word).flatMap { Int($0.group(0) ?? "") }
    }

    /// "swimming" is "swim", "making" is "make".
    static func base(_ word: String) -> String? {
        guard word.hasSuffix("ing"), word.count > 4 else { return nil }
        let stem = String(word.dropLast(3))
        var roots = [stem, stem + "e"]
        if let last = stem.last, stem.dropLast().last == last { roots.append(String(stem.dropLast())) }
        return roots.first { root in verbs[root] != nil || verbs.keys.contains { $0.hasPrefix(root + " ") } }
    }

    private static func set(_ s: String) -> Set<String> { Set(s.split(whereSeparator: \.isWhitespace).map(String.init)) }

    /// Where one clause ends and the next begins: the parser's own cuts, and the words that open a reason or an aside.
    static let cut = PyRe(#"\s*(?:[,;.!?()]|:\s|\s[-–—]+\s)+\s*(?:and\s+)?(?:then\s+)?|\s+(?:and\s+)?then\s+|\s+and\s+|\s+&\s+|\s+\+\s+|\s+followed\s+by\s+|\s+(?:so|but|because|'cause|cos|cuz|since|while|whilst|when|which|who|where|though|although|otherwise|as\s+soon\s+as|before(?=\s+(?:i|we|anyone|everyone|the\s+(?:kids|others|rest|house|family))\b)|after(?=\s+(?:i|we)\b)|once(?=\s+(?:i|we|the|they|she|he)\b))\s+"#)
    static let hushed = PyRe(#"\bbefore\s+(?:he|she|they|my\s+\w+)(?:\s+(?:gets?|comes?|is|wakes?|notices?|sees?|starts?)|'s)\b|\b(?:water|coffee|tea|juice|broth)\s+for\s+me\b"#)
    static let measures = PyRe(#"\b(?:a|some)\s+(?:(?:quick|big|large|huge|little|wee)\s+)?(?:bit|spot|pot|batch|bowl|plate|round|game|load|stack|pile|session)\s+of\s+(?:the\s+|my\s+)?"#)
    /// "from 4 to 7", "6:30 to 7:30pm".
    static let range = PyRe(#"\b((?:from\s+|at\s+)?\d{1,2}(?::\d{2})?\s*(?:am|pm)?)\s*(?:-|to)\s*(\d{1,2}(?::\d{2})?\s*(?:am|pm)?)(?![\d:])"#)
    static let partOfDay = PyRe(#"\b(?:first\s+thing\s+)?in\s+the\s+(?:morning|evening|afternoon)s?\b|\bat\s+(?:sundown|sunset|sunrise|dusk|dawn|lunchtime|lunch\s+time|teatime|bedtime)\b|\bat\s+night\b|\bfirst\s+thing\b"#)

    /// "after work", "before breakfast": when, told by another thing of theirs.
    static let around = PyRe(#"\b(?:straight\s+|right\s+|just\s+)?(?:after|before)\s+(?:work|school|breakfast|lunch|dinner|supper|tea|that|class|church|mass|the\s+(?:gym|school\s+run)|my\s+(?:run|walk|swim|shift|shower|coffee|class))\b"#)

    /// Fixed words that say how faithfully, or that it is all: no clause.
    static let permitting = PyRe(#"\b(?:(?:as|like)\s+(?:the|my)\s+doctor\s+(?:said|says|told\s+me|ordered)|weather\s+permitting)\b"#, [.i])
    static let phrases = PyRe(#"\b(?:when\s+it's\s+(?:quiet|dry|light|warm|sunny|cooler)|(?:as|like)\s+(?:the|my)\s+doctor\s+(?:said|says|told\s+me|ordered)|weather\s+permitting|during\s+term|in\s+term\s+time|kip\s+after|rain\s+or\s+shine|without\s+fail|like\s+clockwork|religiously|on\s+the\s+dot|no\s+matter\s+what|no\s+excuses|doctor's\s+orders|as\s+(?:usual|always)|same\s+(?:as\s+always|every\s+(?:day|week|time)|time\s+every\s+(?:day|week))|every\s+single\s+(?:day|week|time)|give\s+or\s+take|or\s+so|these\s+days|nowadays|at\s+the\s+moment|for\s+me|whatever\s+the\s+weather|while\s+(?:i|we)\s+wait|(?:like|as)\s+the\s+(?:nurse|pharmacist|physio|vet)\s+(?:showed|told)\s+me|(?:for\s+)?the\s+rest\s+of\s+the\s+(?:day|week)(?:\s+is\s+mine)?|no\s+shame|top\s+to\s+bottom|cover\s+to\s+cover|back\s+to\s+back|enough\s+for\s+the\s+week|(?:right|straight)\s+after|in\s+between|kick\s+off|once\s+a\s+week|and\s+all\s+that|same\s+(?:booth|table|bench|seat|place|spot)(?:\s+every\s+time)?|while\s+(?:he's|she's|they're)\s+there|knees\s+permitting|unless\s+it's\s+(?:raining|pouring|icy|snowing)|(?:i|we)\s+don't\s+rush|(?:the\s+)?windows\s+open|since\s+(?:i|we)\s+retired|(?:i|we)\s+never\s+win(?:\s+(?:a\s+thing|anything))?|me\s+and\s+(?:a\s+few|some|two|three|four|five|six)\s+(?:old\s+)?(?:friends|mates|pals|others)(?:\s+from\s+(?:the\s+)?(?:hospital|work|school|office|church))?|(?:he's|she's|they're)\s+(?:so\s+)?far\s+away|the\s+(?:bus|train|traffic)\s+is\s+(?:hopeless|rubbish|terrible|a\s+nightmare)|my\s+alarm's\s+brutal|takes\s+ages(?:\s+because\s+of\s+the\s+\w+)?|most\s+people\s+think\s+(?:i'm|we're)\s+(?:mad|nuts|crazy)(?:\s+but)?|the\s+(?:cat|dog)\s+hates\s+it|glamorous\s+life|living\s+the\s+dream|it's\s+the\s+(?:one|only)\s+(?:night|day|time)\s+(?:i|we)\s+don't\s+look\s+at\s+my\s+phone|(?:so\s+)?that's\s+(?:me(?:\s+(?:sorted|done|set))?(?:\s+for\s+the\s+(?:day|week|night))?|my\s+(?:day|week|morning|evening|night)|it|what\s+i\s+do(?:\s+for\s+my\s+(?:knee|back|hip|shoulder|ankle))?|the\s+routine|how\s+(?:it|my\s+\w+)\s+goes)|my\s+(?:weekends|weekdays|mornings|evenings|days|nights|weeks?|"# + RoutineTold.dayPlural + #")\s+(?:are|go|look|is|goes)\s+(?:pretty\s+|always\s+|quite\s+|very\s+)*(?:set|simple|like\s+this|the\s+same|regular)|(?:been\s+)?doing\s+(?:it|this|that)\s+for\s+(?:years|ages)(?:\s+now)?|been\s+going\s+for\s+(?:\w+\s+)?years(?:\s+now)?|(?:i|we)\s+don't\s+work(?=\s+(?:on\s+)?(?:weekends|"# + RoutineTold.dayPlural + #"))|nothing\s+fancy|(?:i|we)\s+do\s+(?:it|that)|(?:i|we)\s+have\s+a\s+standing\s+(?:thing|date)|before\s+(?:anyone|everyone)\s+else\s+(?:is|gets)\s+(?:up|awake)|been\s+(?:loving|enjoying)\s+it|it\s+(?:suits|helps)\s+me|(?:it\s+)?keeps\s+me\s+(?:fit|healthy)|did\s+i\s+(?:ever\s+)?mention\s+that|just\s+so\s+you\s+know|so\s+basically|you\s+know|(?:lol|haha|tbh|btw|honestly|basically|actually|obviously|anyway|ha|yeah|yep|(?:right|well)(?=\s*,)|ok|okay|oh|hey|hi|amika|sharp|ish|straight\s+after|afterwards|after\s+that|to\s+(?:start|finish|end|begin|fall\s+asleep|wind\s+down|relax|unwind|wake\s+up|cool\s+down|warm\s+up)(?:\s+(?:the|my)\s+(?:day|week|morning|evening|night))?))\b"#)

    /// Words that are one thing together.
    static let compounds = PyRe(#"\b(?:all\s+(?:summer|winter|year)|out\s+of\s+bed|in\s+bed|first\s+thing|before\s+bed(?:time)?|blood\s+(?:sugars?|pressure|glucose)|(?:upper|lower|full)[\s-]body|(?:leg|arm|chest|back|push|pull|shoulder|core|ab)\s+day|ice\s+cream|hot\s+chocolate|hot\s+water|packed\s+lunch(?:es)?|food\s+bank|care\s+home|video\s+call|team\s+(?:call|meeting)|office\s+hours|dog\s+walk|school\s+run|lights?\s+(?:out|off)|living\s+room|front\s+(?:room|door)|back\s+(?:door|step|garden|yard)|guinea\s+pigs?|fish\s+tank|car\s+park|bus\s+stop|train\s+station|post\s+office|food\s+shop|big\s+shop|weekly\s+shop|board\s+games?|video\s+games?|eye\s+drops?|contact\s+lenses|jumping\s+jacks|ice\s+skating|table\s+tennis|martial\s+arts|exercise\s+bike|water\s+polo|tai\s+chi|jiu[\s-]jitsu|muay\s+thai|fry[\s-]up|stir[\s-]fry|bible\s+study|book\s+club|pub\s+quiz|day\s+care|walking\s+group|running\s+(?:club|group)|lie[\s-]in(?!\s+(?:bed|the|my|a)\b)|lie[\s-]down|half\s+marathon|five[\s-]a[\s-]side|on\s+the\s+way|on\s+my\s+way|on\s+our\s+way|allotment\s+shed|to[\s-]do\s+list|on\s+top|(?:press|push|pull|sit|chin|warm)[\s-]ups?|ping[\s-]pong|cool[\s-]down|(?:bacon|sausage)\s+rolls?|(?:leisure|sports|rec)\s+cent(?:re|er)|(?:village|church|town)\s+hall|school\s+gates?|coffee\s+shop|high\s+street|soft\s+play|flat\s+white|boot\s+camp|horse\s+riding|sign\s+language|veg\s+patch|hot\s+water\s+bottles?|log\s+burner|bird\s+feeders?|coffee\s+machine|slow\s+cooker|dressing\s+gown|snack\s+time|nap\s+time|story\s+time|bath\s+time|tea\s+time|early\s+night|spin\s+class|roller\s+skating|formula\s+(?:one|1)|dim\s+sum|peanut\s+butter|ice\s+hockey|bike\s+ride|farmers'?\s+market|(?:pizza|movie|film|games?|quiz|curry|taco|date|board\s+game)\s+night)\b"#)

    /// "farmers' market", "heavy bag": two to four words on a list are one thing. The longest first.
    static func joining(_ text: String) -> String {
        let w = text.split(separator: " ").map(String.init)
        var out: [String] = [], i = 0
        while i < w.count {
            let n = [4, 3, 2].first { i + $0 <= w.count && joined.contains(w[i..<(i + $0)].joined(separator: "_")) } ?? 1
            out.append(w[i..<(i + n)].joined(separator: "_"))
            i += n
        }
        return " " + out.joined(separator: " ") + " "
    }
    static let joined = Set([sports, foods, softDrinks, places, people, animals, classes, subjects, mediaThings, workThings, household, medicines, instruments, rides]
        .flatMap { $0 }.filter { $0.contains("_") })

    static let lead = set("because cos 'cause and then so but also next later finally first afterwards or well plus on at_least")
    static let trail = set("and then too also every each usually always normally sharp")
    static let adverbs = set("usually always normally typically generally mostly often also first then straight quickly just_now quick both")
    static let leadsTo: [[String]] = [["start", "with"], ["start", "by"], ["start", "my", "day", "with"], ["start", "the", "day", "with"], ["start", "off", "with"],
        ["finish", "with"], ["finish", "by"], ["finish", "off", "with"], ["finish", "the", "week", "by"], ["finish", "the", "day", "with"], ["finish", "my", "day", "with"],
        ["end", "with"], ["end", "the", "day", "with"], ["end", "my", "day", "with"], ["begin", "with"], ["it's"], ["it's", "time", "for"], ["it's", "off", "to"],
        ["like", "to"], ["tend", "to"], ["have", "to"], ["time", "for"], ["on", "to"], ["onto"], ["straight", "to"], ["back", "for"], ["stop", "to"], ["sit", "down", "to"], ["sit", "down", "for"], ["sit", "down", "with"], ["sit", "down", "and"]]
    static let states = set("up awake out_of_bed out home online in_bed asleep")
    static let determiners = set("a an the my our some this that few couple")
    static let prepositions = set("to at in on with by for from near round around through before after along of as via over into onto")
    static let tailStart = set("there in_bed early together outside outdoors inside indoors downstairs upstairs online home out down again_before before_bed on_the_way on_my_way on_our_way off up in")
    static let sleepTail = set("well earned well-earned first bit early by at in on the a with book upstairs before_bed nice good proper for everyone earlyish my novel podcast")
    static let nameSlot = set("with to at in near from for round by of and call phone ring text message see meet visit facetime the mrs mr ms dr st saint auntie aunt uncle grandma nan father sister brother")
    static let adjectives = set("quick short long slow easy light big little small early hot cold cool warm lukewarm fresh nice good proper decent healthy simple full black green herbal iced strong decaf mint lemon ginger orange morning evening afternoon nightly daily weekly monthly regular usual favourite favorite online local clean gentle brisk hard solid heavy family school work team beginners' beginners beginner adult junior first second main same tall packed boiled fried scrambled poached grilled front top steady home-made homemade beginner's kids' children's new cooked sunday saturday friday monday tuesday wednesday thursday english group private zoom brief leisurely well-earned wee cheeky toddler baby brown blue red reusable senior seniors parents' weekend lunchtime mid-morning after-school after-dinner post-work pre-work paper plain wholemeal veggie vegan homegrown neighbourhood community indoor outdoor open-water physio hearty vegetarian vegetable chicken leftover spicy sweet savoury toasted buttered baked roasted mini intermediate advanced open_water cold-water mixed men's women's ladies' ladies mens womens kids over-50s over-60s speedy relaxed chilled lazy fortnightly virtual remote written silent guided seated chair hot-yoga power restorative beautiful trusty massive huge giant serious good-sized church parish village town county works office staff client sales weekly_team 80s 90s 70s old disco whole double standing last")
    static let tail = set("there drawer dialysis physio therapy counselling hers ballet together outside outdoors inside indoors downstairs upstairs online home early before_bed on_the_way on_my_way on_our_way way back out up down off away on everyone everybody door doors block minutes week day weekend time half_time top on_top ready dressed done sorted straight class lunchtime bedtime teatime dinnertime sun morning evening night afternoon tins mute accounts lap round half_term term commute dawn dusk sunrise sunset breaktime snack_time playtime helmet dry warm cosy natter chat hug kiss blast bit playlist soundtrack fresh air spare sesh catch-up later first last both us us_all summer winter spring autumn really everyone's next_door same number big half new knee hip shoulder ankle video zoom skype teams webcam offshore service rows rounds under while just every all_summer all_winter all_year year-round going monday tuesday wednesday thursday friday saturday sunday tomorrow")
    static let units = set("k km miles mile laps lap lengths length steps reps rounds sets metres meters minute minutes hour min pages holes chapters lines songs overs frames games sessions")
    static let vessels = set("cup cups glass glasses mug mugs pot flask bottle bottles")

    static let people = set("lot crew gang mum mom mam mummy mother dad daddy father parents parent brother brothers sister sisters son sons daughter daughters kid kids child children baby twins toddler boy boys girl girls wife husband partner girlfriend boyfriend fiance fiancee fiancé fiancée gran granny grandma nan nana nanna grandad granddad grandpa grandmother grandfather grandparents grandson granddaughter grandkids grandchildren aunt auntie aunty uncle cousin cousins niece nephew nieces nephews friend friends mate mates buddy pal pals neighbour neighbours neighbor neighbors flatmate flatmates roommate roommates housemate housemates colleague colleagues coworker coworkers team boss tutor coach trainer teacher physio therapist counsellor client clients student students pupils family in-laws godson goddaughter lads ladies girls guys group crew everyone customers patients residents scouts choir band teammates teammate classmates classmate toddlers teens teenager teenagers godchildren stepson stepdaughter stepkids folks missus hubby bestie sis bro nan-in-law mother-in-law father-in-law mum-in-law sister-in-law brother-in-law relatives babies elders volunteers carer nurse doctor vet minder childminder nanny babysitter wife's stepdad stepmum grandsons granddaughters great-gran godmother little_one little_ones baby's class_mates workmate workmates co-worker co-workers manager apprentice trainee customer tenant regulars buddies gents squad bandmates under-nines under-tens under-elevens under-eights u9s u10s juniors seniors beginners cubs brownies beavers guides rainbows cadets congregation pastor vicar imam rabbi priest monks nuns running_buddy gym_buddy training_partner walking_partner accountability_partner study_group study_buddy personal_trainer pt instructor dentist fam aunties uncles abuela abuelo nonna nonno oma opa yiayia papa baba amma appa babcia lola lolo ma pa pops carpool gran's pensioners newborn eldest youngest bloke bloke's house_mates adults staff restaurant_staff")
    static let animals = set("dog dogs cat cats hen hens chicken chickens chooks duck ducks fish rabbit rabbits hamster hamsters guinea_pig guinea_pigs horse horses pony ponies goat goats sheep cow cows pig pigs bird birds parrot tortoise puppy kitten pet pets animals budgie gecko donkey donkeys alpacas chicks geese goose turtle lizard snake ferret ferrets guineapig foal calves lambs llamas bees koi goldfish terrier labrador spaniel collie poodle beehives hives hive herd flock pigeons seagulls llama alpaca gerbil gerbils tortoises terrapin budgies canary canaries parrots cockatiel mare stallion greyhound whippet pup pups kittens foster_dogs rescue_dog rescue_dogs strays quail turkeys hounds owl")
    static let places = set("work office home house school nursery daycare day_care gym pool park garden shop shops store supermarket market library church mosque temple synagogue chapel cafe café canteen bakery beach lake river canal woods forest hill hills track field pitch court courts studio club class centre center station train_station bus_stop depot factory site farm allotment allotment_shed shed greenhouse kitchen table desk town village city block neighbourhood neighborhood stables barn yard theatre cinema museum hall community campus college university uni lab laboratory workshop garage salon barber barbers hairdresser hairdressers dentist clinic surgery hospital bench farmers_market sauna place launderette laundromat tip post_office food_bank care_home playground reservoir seafront promenade porch balcony patio terrace step back_step lounge living_room front_room sofa couch car_park back_garden back_yard flat apartment bookshop newsagent newsagents butcher butchers greengrocer pharmacy chemist trail trails sea gate dairy farmhouse orchard polytunnel plot quay harbour harbor marina common green heath moor woodland path towpath seaside shore velodrome rink arena stadium leisure_centre rec_centre sports_centre baths lido clubhouse pavilion hangar airport warehouse plant mill ward practice lodge kennels cattery stall market_stall counter kiosk reception diner restaurant coffee_shop bookstore grocery mall high_street town_hall scout_hut village_hall church_hall school_gate gurdwara shul mandir creche crèche playgroup soft_play zoo aquarium gallery conservatory study hammock deck driveway road street round classroom staffroom boardroom lecture_theatre langar_kitchen langar cathedral abbey parish_hall community_hall community_centre community_center town_square farmers'_market flea_market car_boot car_boot_sale boot_sale charity_shop baker bakers deli fishmonger bank opticians spa dump recycling_centre garden_centre garden_center diy_store building_site port prom boardwalk dunes coast cove loch pond creek moors dales valley meadow meadows vineyard allotments community_garden ranch paddock vet vets sanctuary theater arcade bowling_alley ice_rink skatepark skate_park climbing_wall climbing_gym leisure_center rec sports_hall driving_range golf_course golf_club tennis_club rugby_club football_club cricket_club boxing_gym dojo play_park softplay sixth_form labs seminar_room lecture_hall science_park business_park call_centre call_center head_office branch terminal bus_station taxi_rank drive_thru drive-thru takeaway chippy tea_room tearoom kebab_shop pizza_place noodle_bar juice_bar men's_shed youth_club youth_centre hut makerspace radio_station recording_studio choir_hall crossing lollipop shelter dog_shelter animal_shelter soup_kitchen hospice nursing_home day_centre surgery_desk theatre_ward maternity_ward school_gates bus_depot sorting_office oil_rig rig base barracks fire_station police_station ambulance_station courthouse court_room registry parkland bandstand embankment bridleway square city_centre town_centre downtown lagoon veranda utility_room next_door orthodontist physiotherapist osteopath chiropractor podiatrist optician gp doctor doctors hammam legion_hall legion vestry squash_courts squash_court winery twitch temple_gates pub_garden lakeside swimming_pool leisure_pool")
    static let meals = set("breakfast lunch dinner supper brunch tea snack meal meals packed_lunch packed_lunches lunches roast barbecue bbq picnic takeaway takeout tiffin elevenses lunchbox cookout potluck buffet leftovers starter")
    static let softDrinks = set("water hot_water coffee coffees tea juice smoothie smoothies shake shakes protein milk cocoa hot_chocolate latte espresso cappuccino matcha kombucha lemonade squash cuppa broth chai americano mocha cortado decaf rooibos peppermint chamomile camomile cordial oj milkshake flat_white electrolytes ovaltine horlicks karak lassi horchata mate yerba_mate bubble_tea boba iced_tea iced_coffee green_tea herbal_tea mint_tea ginger_tea lemon_tea espressos macchiato affogato babyccino soda sparkling_water tonic_water barley_water smoothie_bowl protein_shake orange_juice apple_juice tomato_juice beetroot_juice ginger_shot wheatgrass turmeric_latte golden_milk coconut_water brew builders_tea filter_coffee turkish_coffee")
    static let foods = set("food porridge oatmeal oats cereal granola muesli toast egg eggs omelette omelet pancakes pancake waffles bagel bagels sandwich sandwiches salad soup pasta pizza noodles ramen curry rice chips fruit banana berries yoghurt yogurt bacon sausages beans croissant croissants pastry pastries muffin muffins cake biscuit biscuits cookies bread stew chilli chili tacos burger burgers sushi veg vegetables nuts avocado cheese steak fry_up fry-up roll rolls baguette burrito wrap pie casserole popcorn ice_cream pudding dessert crumpets crumpet hummus quiche stir_fry stir-fry lasagne lasagna dal dhal dumplings fish chicken jam sourdough scones dough bacon_roll sausage_roll oatcakes tofu tortillas quesadillas enchiladas kebabs kebab falafel dhosa dosa roti naan paratha idli samosas kimchi bibimbap jollof plantain couscous quinoa lentils risotto gnocchi ravioli spaghetti bolognese carbonara meatballs mash potatoes potato wedges wings ribs pork beef lamb turkey tuna salmon prawns seafood chowder cornbread grits brisket tomatoes toms mushrooms apples oranges grapes melon flapjack brownies cupcakes tart crumble trifle doughnuts donuts pretzel crackers snacks snack marmalade marmite honey peanut butter pesto chippy pie_and_mash bento gyoza dim_sum pho batch loaf loaves congee daal dahl chapati chapatis rotis upma poha samosa biryani pilau tagine shawarma pierogi udon laksa satay tempeh burritos taco nachos quesadilla arepas empanadas tortilla paella hotpot goulash moussaka schnitzel pies gravy jacket_potato sausage hot_dog hot_dogs ham bacon_rolls fish_and_chips full_english bacon_sandwich toastie toasties wraps ciabatta focaccia scone teacakes cookie cakes flapjacks doughnut custard sorbet jelly fruit_salad apple mango strawberries spinach greens kale chickpeas fufu injera ackee gumbo biscuits_and_gravy bagel_and_lox leftovers sweets crisps pretzels yam noodle_soup miso weetabix cornflakes bran overnight_oats granola_bar shakshuka baklava churros crepes crepe pastel_de_nata bread_rolls sarnie sarnies carbs roasties veggies onigiri ugali sadza nshima chai_and_toast challah fish_fingers dates")
    static let rides = set("bus train tram tube subway metro ferry coach taxi cab bike car lift shuttle minibus scooter flight plane boat light_rail tuk-tuk matatu jeepney rickshaw park_and_ride monorail water_taxi hovercraft minivan pickup lorry truck tractor moped motorbike motorcycle e-bike e-scooter van car_share carpool lift_share school_bus night_bus first_bus last_bus early_train sleeper express commuter_train coach_trip tandem")
    static let sports = set("gym yoga pilates spin spinning zumba crossfit hiit cardio weights squats deadlifts lunges press-ups push-ups pull-ups sit-ups chin-ups press_ups push_ups pull_ups sit_ups chin_ups pushups pullups situps press-up push-up crunches planks plank burpees stretch stretches stretching workout workouts warm_up cool_down training practice run runs running jog jogging swim swimming walk walks walking hike hiking ride cycle cycling row rowing laps lengths parkrun 5k 10k k km miles mile steps football soccer rugby cricket tennis squash badminton netball basketball volleyball hockey golf bowls bowling darts snooker pool table_tennis ping_pong ping-pong padel pickleball baseball softball five_a_side five-a-side karate judo taekwondo jiu_jitsu jiu-jitsu bjj boxing kickboxing muay_thai mma fencing archery climbing bouldering gymnastics athletics kayaking sailing surfing skiing skating ice_skating dance dancing ballet salsa tap ballroom tai_chi aerobics water_polo barre rounders lacrosse frisbee half_marathon marathon exercise exercises jumping_jacks martial_arts leg_day arm_day chest_day back_day push_day pull_day shoulder_day core_day ab_day upper_body lower_body full_body hoops treadmill exercise_bike rope skipping weights bike_ride dog_walk core legs session swings kettlebells kettlebell reps sets trampolining roller_skating skateboarding snowboarding paddleboarding canoeing angling fishing birdwatching horse_riding riding rafting orienteering parkour cheerleading cheer majorettes gymnastic bootcamp boot_camp body_pump bodypump bodycombat spin_class step aqua aquafit croquet curling racquetball handball ultimate dodgeball polo triathlon tri deadlift bench squat curls dips rower elliptical peloton turbo trainer intervals sprints sprint drills nets lifting mobility physio kickabout walkies ramble c25k kendo aikido wrestling futsal boules petanque ten-pin billiards rollerblading abseiling caving bachata tango zouk kizomba jive swing ceilidh bhangra aqua_aerobics diving windsurfing kitesurfing paddling dressage equestrian rambling couch_to_5k qigong chi_kung calisthenics dumbbells barbell circuits rowing_machine cross-trainer heavy_bag punchbag punch_bag speed_bag sauna steam_room jacuzzi driving_range nine_holes 18_holes walking_football walking_group 5-a-side seven_a_side seven-a-side sparring goalie match matches fixture fixtures friendly tournament quidditch disc_golf physio_exercises physio_stretches step_class body_combat reformer trail longboard longboarding roller_derby freerunning kick_off karaoke clay_pigeons line_dancing open_water_swim lifeguarding water_aerobics model_railway")
    static let classes = set("class classes lesson lessons club clubs practice rehearsal homework course seminar lecture lectures tutorial group study session training workshop module webinar tutoring masterclass meet meetup circle lab tuition bible_class sunday_school evening_class night_class night_school book_club book_group reading_group knitting_group sewing_group craft_group walking_group running_club chess_club art_club drama_club film_club gardening_club coding_club science_club astronomy_club photography_club camera_club after-school_club breakfast_club homework_club youth_group toddler_group baby_group baby_sensory baby_massage playgroup jam_session open_mic revision_session drop-in surgery office_hours tutorial_group seminar_group board_meeting staff_meeting parents_evening briefing debrief handover huddle one-to-one 1:1 catch-up review sprint_planning retro demo supervision practical placement clinic circle_time assembly orientation band_rehearsal choir_practice orchestra_rehearsal choir_rehearsal bell_ringing scouts cubs brownies cadets rainbows beavers guides night_college evening_college model_railway_club chemistry_class food_bank_shift")
    static let subjects = set("maths math english spanish french german italian portuguese welsh irish polish arabic chinese mandarin japanese korean dutch swedish turkish hindi urdu latin science history physics chemistry biology geography law coding programming art language languages singing drama theory pottery painting drawing crochet knitting sewing music guitar piano violin cello drums flute trumpet clarinet saxophone ukulele bass accordion harp cooking photography woodwork gardening bible creative writing swimming dance salsa ballet pilates yoga reading spelling phonics choir band orchestra book_club duolingo economics accounting marketing psychology sociology philosophy politics engineering statistics calculus algebra anatomy nursing gcse french_oral sign bsl asl greek russian norwegian danish finnish hebrew punjabi bengali tamil thai vietnamese tagalog swahili gaelic calligraphy ceramics embroidery quilting tap_dance improv acting theatre musical woodcarving welding robotics chess debate karate judo gymnastics football tennis catechism quran torah bachata sign_language braille metalwork carpentry joinery upholstery stained_glass jewellery silversmithing dressmaking weaving felting life_drawing watercolour watercolours printmaking origami film_studies media accountancy business theology religious_studies quran_studies qur'an cantonese yoruba igbo zulu xhosa afrikaans icelandic czech slovak hungarian romanian bulgarian serbian croatian ukrainian persian farsi gujarati telugu malayalam sinhala scots cornish esperanto astronomy geology electronics first_aid pharmacology driving creative_writing poetry comedy stand-up public_speaking debating beekeeping horticulture baking cookery plumbing double_chemistry bricklaying hairdressing")
    static let seen = set("kids children little_ones little_one twins toddler baby girls boys grandkids dog dogs cat cats puppy puppies hens horses")
    static let tables = set("kitchen garden table lounge living_room kettle vegetables beans veg coffee_machine slow_cooker flask heating")
    static let instruments = set("guitar piano violin cello drums flute trumpet clarinet saxophone ukulele bass accordion harp keyboard organ recorder viola banjo mandolin scales cornet trombone tuba horn french_horn euphonium oboe bassoon sax fiddle double_bass guitars bass_guitar electric_guitar synth pipe_organ bagpipes tin_whistle whistle mandola sitar tabla djembe bongos marimba xylophone vibraphone handbells bells steelpan steel_pan steel_pans oud erhu shamisen koto hurdy-gurdy harmonica melodica theremin decks")
    static let workThings = set("email emails inbox messages message post admin paperwork invoice invoices report reports slack timesheet timesheets accounts expenses spreadsheet presentation slides notes minutes meeting meetings standup stand-up call calls team_call team_meeting shift job tasks to_do_list to-do diary calendar schedule plan plans rota marking lesson lessons homework essay essays revision assignment assignments coursework office_hours desk laptop computer orders stock till registers register project projects code reviews review interviews clients work studying study rounds round payroll stocktake deliveries delivery queue tickets ticket backlog sprint handover hand-over briefing brief newsletter blog agenda budget budgets quotes quote contracts contract proposals proposal feedback phones voicemail voicemails bookings booking appointments appointment documents document files filing flashcards dissertation thesis chapter reading exam exams mocks lab assembly tuition grades grading worksheets worksheet timetable one-to-one one-to-ones retro demo catch-up website shopfront standups numbers figures books_and_ledgers order parcels parcel paper_round newspaper_round milk_round route rotas roster night_stock shelves shelf inventory samples lab_work experiments fieldwork data analysis lesson_plans lesson_plan lesson_prep planning reading_list past_papers past_paper exam_prep grant estimates designs drawings blueprints proofs copy article articles blog_post blog_posts manuscript social_media posts video edit edits footage podcast episode web_shop online_shop etsy etsy_orders shop_orders market_stall stall van_stock deck slide_deck pitch client_calls sales_calls phone_calls letters forms bills bill banking finances taxes tax_return receipts to-dos to-do_list planner bullet_journal week_plan minutes_of_meeting report_cards spelling_words spellings times_tables reading_book school_bus night_shift day_shift late_shift early_shift double_shift split_shift back_shift evening_shift morning_shift surgery ward_round ward_rounds obs medication_round sermon service teas reservations patients_list viewings classes_plan fences site_visits stock_count")
    static let mediaThings = set("book books paper papers news chapter magazine novel comic bible quran psalm scripture story stories tv telly television film films movie movies show shows episode episodes series netflix youtube match game games soap documentary cartoons music podcast podcasts radio audiobook album cards chess console video_games board_games board_game video_game crossword sudoku wordle puzzle puzzles jigsaw journal blog weather phone headlines playlist poetry poem quiz wildlife footie formula_one f1 highlights sitcom drama audiobooks audio xbox playstation ps5 switch nintendo minecraft fortnite lego model diary postcard postcards scrapbook tapestry manga anime forecast bbc archers tunes songs song playlists vinyl albums gig concert recital opera musical play panto matinee documentaries dramas quiz_show game_show talk_show cooking_show bake_off strictly match_of_the_day the_match the_game the_rugby the_cricket the_football replay stream vlog newsletter column sudokus connections crosswords word_search kakuro solitaire patience card_game computer_games farming_games d&d dungeons_and_dragons warhammer magic pokemon pokémon scrabble dominoes mahjong monopoly backgammon rummy gin_rummy cribbage whist bridge draughts checkers memoir poems short_story novel_chapter library_books comics cartoon kids_tv youtube_channel video videos pictures photo_album newspapers sunday_papers weekend_papers daf_yomi devotional devotions the_archers corrie eastenders emmerdale newspaper karaoke disco rainfall photos half_page")
    static let household = set("drawer allotment_shed kitchen house flat apartment room rooms bedroom bedrooms lounge living_room car van bike windows floor floors stairs oven fridge dishes dish washing-up washing laundry clothes sheets towels bedding bed beds bin bins rubbish trash garbage recycling dishwasher machine load wash shirt shirts uniform uniforms kit lawn grass hedge hedges plant plants flowers tomatoes garden veg vegetables beans leaves greenhouse allotment heating thermostat light lights lamps door doors gate blinds counters surfaces worktops bill bills rent groceries shopping shop food_shop big_shop weekly_shop supplies tank fish_tank hutch cage coop litter stables stable bag bags lunchbox lunchboxes backpack suitcase toys desk table parcel parcels prescription candles kettle roses herbs seedlings compost birdfeeder feeders feeder pots pans surfaces hoovering ironing cleaning cooking gardening housework chores errands list shed path drive front bathroom front_door back_door radiators weeds houseplants houseplant borders veg_patch patch compost_heap wheelbarrow pond polytunnel gutters hoover vacuum linen duvet duvets pillowcases napkins cutlery crockery glasses worktop sink hob microwave cupboards cupboard shelves pantry freezer toaster coffee_machine slow_cooker breadmaker dough kits scrubs helmet hi-vis overalls boots wellies trainers bookbag bookbags schoolbags rucksack toolbox tools tyres tires oil battery batteries phone chargers charger tables chairs shutters till alarm hot_water_bottle fire stove logs log_burner woodpile tins cans bottles cardboard registers bird_feeder hay straw feed eggs saddle tack stalls paddock mop rug carpets carpet fence front_step driveway gutter flower_beds flowerbeds flower_bed raised_beds veg_plot plant_pots hanging_baskets snow ice log_pile wood_burner boiler dehumidifier filter filters bucket school_shirts gym_kit football_kit pe_kit swimming_kit school_bags school_bag gym_bag work_bag lunch_boxes water_bottles bottles_for_recycling glass_recycling bottle_bank bin_day bin_night bins_day toilets toilet sinks shower_screen mirrors skirting_boards drawers wardrobe larder kettle_descale sofa cushions curtains rugs hallway landing porch garage loft utility duvet_covers bedsheets whites darks colours coloureds delicates wool_wash loads washing_line line airer tumble_dryer dryer hamper laundry_basket nappies playroom litter_tray litter_box cat_litter aquarium terrarium kennel fences coffee")
    static let washThings = set("face hair hands teeth skin nails makeup make-up skincare shower bath beard clothes shoes trainers coat contacts contact_lenses lenses pyjamas pajamas pjs uniform suit tie sunscreen moisturiser moisturizer fringe braids wig glasses retainer uniforms scrubs tights boots wellies slippers dressing_gown jumper hoodie lotion serum toner spf")
    static let medicines = set("pill pills tablet tablets meds medication medicine medicines vitamin vitamins supplements insulin inhaler antibiotics antihistamine statin iron magnesium creatine blood_sugar blood_sugars blood_pressure blood_glucose eye_drops eye_drop drops temperature injection probiotic probiotics zinc b12 d c omega fish_oil collagen calcium folic acid hayfever thyroid cream levothyroxine metformin statins inhalers preventer blood_thinner blood_thinners multivitamin multivitamins antacid omeprazole allergy eczema cod liver oil folate heart prescription nebuliser steroid blood_pressure_tablet hrt hearing_aids hearing_aid contact_lens glucose peak_flow puffer reliever beta_blocker beta_blockers warfarin aspirin steroid_cream eczema_cream hay_fever_tablet hay_fever_tablets cod_liver_oil omega_3 folic_acid vitamin_d vitamin_c patch patches nebulizer cpap ear_drops nasal_spray epilepsy_tablets water_tablet water_tablets blood_pressure_pill thyroid_pill thyroid_tablet dialysis chemo radiotherapy infusion dressing dressings compression_socks knee_brace")

    static let remarks = set("i we it it's that that's this is are you she he she's he's they they're like likes love loves enjoy enjoys lovely nice great good best better fun favourite favorite part highlight thing week weeks day days world works work helps help fit healthy boring easy easier simple smells takes time difference hour early sometimes same year years weather sunny warm cheaper quicker front near house bread doctor says asked wins though really very pretty quite so school else asked time difference algae term season chips church sorted regular habit routine out important worth relaxing tasty delicious traffic start starts opens open sing alto tenor soprano drums beats mostly makes weekend weekends weekdays different mondays tuesdays wednesdays thursdays fridays saturdays sundays quiet sociable refreshing peaceful tradition perks proper treat laugh giggle cracking cosy handy sensible dry usually always know knows now pleased happy proud keen chatty loud noisy messy silly funny cute adorable cheeky sweet famous legendary best_part highlight_of_my_week song songs three ten everyone everyone's everybody washes cooks drives watches reads joins cleans naps sings snores purrs barks sleeps waits plays dad's dogs ones off means gives gets keeps sets sorts up properly nicely turns turn dessert takes_turns every cold wet windy rain rainy muddy sandy steamy busy packed full fully_booked buzzing free cheap discount half_price closes closed later before after then first last next still going strong going_strong ritual ours mine his hers theirs favourite_part pretty_much roughly round about fresh crisp warm-hearted friendly welcoming social music tunes view views sunrise sunset garden river sea park queue queues bus train parking space spaces price prices tickets seat seats table tables team bench boss coach teacher vicar owner neighbours neighbor pigeons ducks owl cat dog rate steals spot stuff bit chuffed delighted thrilling")

    static let notNames = set("i i'm monday tuesday wednesday thursday friday saturday sunday mondays tuesdays wednesdays thursdays fridays saturdays sundays mon tue tues wed thu thur thurs fri sat sun samaritans childline lifeline shout calm xanax valium zopiclone codeine tramadol diazepam ritalin adderall vicodin oxy oxycontin guinness heineken smirnoff baileys malibu jameson corona budweiser peroni prosecco god satan hell nobody noone")

    /// What people do, by kind: the verb, what it is done to ("@" a name, "him" him or her when someone is told of, "+" after
    /// "to", "with", "at"), and whether it stands alone.
    static let verbs: [String: [Use]] = {
        var out: [String: [Use]] = [:]
        func add(_ kind: RoutineKind, _ words: String, _ objects: Set<String> = [], alone: Bool = false) {
            for v in words.split(separator: "|") { out[v.trimmingCharacters(in: .whitespaces), default: []].append(Use(kind: kind, objects: objects, alone: alone)) }
        }
        let someone = people.subtracting(["choir", "band"]).union(["running_group", "walking_group", "running_club"]).union(["@", "him"])
        let eats = meals.union(foods)
        let to: Set<String> = ["+"]
        let going = places.union(classes).union(sports).union(subjects).union(["@", "mass", "jumu'ah", "prayers", "confession", "communion", "bingo", "pub_quiz", "book_club", "rehearsal"]).union(people)
        // waking
        add(.wake, "wake|wake up|get up|get out_of_bed|roll out_of_bed|climb out_of_bed|jump out_of_bed|hop out_of_bed|rise|sleep in|lie_in|have a lie_in|alarm|my alarm|the alarm|alarm goes off|my alarm goes off|the alarm goes off|alarm rings|my alarm rings|alarm is|my alarm is", alone: true)
        add(.wake, "set|check", set("alarm"))
        // sleep and rest
        add(.sleep, "nap_time|early_night|have an early_night|kip|have a kip|snooze", alone: true)
        add(.sleep, "go to bed|go to sleep|head to bed|get to bed|get into bed|hop into bed|climb into bed|off to bed|bed|sleep|lights_out|light_out|lights_off|turn in|hit the hay|hit the sack|crash|fall asleep|nap|have a nap|take a nap|have a quick nap|take a quick nap|have a short nap|lie_down|have a lie_down|rest|have a rest|wind down|unwind|relax|chill|put my feet up|turn the lights_out|turn the lights_off|turn off the lights|turn out the lights|switch off the lights|switch the lights_off|turn off the light|turn out the light|turn the light_out|turn the light_off", alone: true)
        // washing and dressing
        add(.wash, "shower|bathe|shave|floss|dress|get dressed|get changed|change|get washed|get ready|freshen up|moisturise|moisturize|get showered|wash up in the bathroom", alone: true)
        add(.wash, "have|take|grab|hop in|jump in|get in|run", set("shower bath"))
        add(.wash, "brush|wash|do|clean|dry|put on|take off|put in|take out|get on|apply|cleanse|tie|comb|straighten", washThings)
        // meals, and drinks that are not alcohol
        add(.meal, "eat|cook|bake|meal prep|batch cook|have a snack|snack|make a snack|dine|do meal prep|muck in with tea|do the cooking|do some cooking|smash out meal prep|do a fry_up|break for lunch|stop for lunch|barbecue", alone: true)
        add(.meal, "eat|have|grab|make|cook|prepare|prep|get|fix|order|pick up|bake|serve|share|enjoy|warm up|heat up|toast|boil|fry|whip up|put on|put out|start|finish|do|knead|butter|chop|peel|go for|go out for|head out for|pop out for|meet for|take", eats)
        add(.meal, "pack|get", set("lunches lunch packed_lunch packed_lunches snacks"))
        add(.meal, "meal plan|plan", set("meals meal lunches dinners"))
        add(.drink, "drink|have|grab|make|get|sip|brew|pour|knock back|down|neck|chug|enjoy|fix|order|pick up|prepare|put on|go for|stop for|meet for|boil|have a cup of|have a glass of|have a mug of|whip up|start with", softDrinks.union(vessels))
        add(.drink, "put the kettle on|kettle on|boil the kettle|put on the kettle|kettle", alone: true)
        // work and study
        add(.work, "work|study|revise|commute|log on|log off|log in|log out|clock in|clock out|clock off|clock on|sign in|sign on|sign off|knock off|knock off work|start work|finish work|begin work|stop work|leave work|get to work|get into work|have a break|take a break|take my break|have my break|break|teach|tutor|coach|practise|practice|rehearse|perform|sing|volunteer|finish|start|do homework|do some work|open up|close up", alone: true)
        add(.work, "check|answer|do|read|send|send out|send off|clear|clear out|sort|sort out|write|write up|finish|start|submit|file|review|update|go through|get through|catch up on|catch up with|tackle|blast through|burn through|power through|plough through|plow through|smash through|fly through|crack on with|get on with|smash out|knock out|bang out|crank out|shoot off|fire off|ping off|run|lead|chair|host|join|have|attend|prep|prepare|plan|mark|open|reply to|respond to|deal with|work on|look at|look over|begin|hold|print|type up", workThings)
        add(.work, "plan", set("day week morning evening weekend"))
        add(.work, "work|start|finish", set("shift shifts day week"))
        add(.work, "teach|tutor|coach|study|learn|practise|practice|revise|do|have|take|attend|go to|join|run|lead|start|finish|help with|rehearse", subjects.union(classes).union(instruments).union(["@"]).subtracting(["training"]))
        add(.work, "teach|coach|tutor", sports.union(people))
        add(.work, "open|open up|close|close up|lock up|set up|run", set("shop cafe café office store studio library bakery salon clinic workshop garage till registers stall"))
        add(.work, "sing in|play in|sing with|play with|rehearse with|volunteer with|volunteer for|volunteer in", set("choir band orchestra group quartet scouts church team @ food_bank ladies"))
        add(.work, "open|close|shut|open at|start at|finish at|night shift starts|day shift starts|my shift starts|the shift starts|shift starts|shift ends|my shift ends|lectures start|lessons start|classes start|school starts|work starts|class starts|milking|milk|do the milking|farm|deliver|deliver papers|do my paper round|paper round|do the night shift|do the school gate|invoice|draft|edit|code|write code|mark books|mark homework|present|train new starters|stocktake|restock shelves|stack shelves", alone: true)
        add(.work, "do|have|learn|study|practise|practice|open", set("duolingo spanish french"))
        add(.work, "volunteer at|help at|help out at|work at|teach at|serve at|cook at|sort|pack|hand out", places.union(["tins", "parcels", "donations", "food", "orders", "deliveries", "meals"]))
        // travel
        add(.travel, "leave|leave home|leave the house|leave the flat|leave for work|leave for school|leave for the office|set off|head out|head off|head home|head in|head into town|go home|get home|come home|get back|get in|drive home|walk home|cycle home|bus home|train home|commute|go into work|go into the office|go into town|head into work|head into the office|out the door|out of the door", alone: true)
        add(.travel, "leave", set("home house flat work office school"))
        add(.travel, "catch|take|get|grab|hop on|jump on|ride|get on|board|wait for|run for", rides.subtracting(["car", "bike"]))
        add(.travel, "take|ride|get on|hop on|jump on", set("bike"))
        add(.travel, "drive|cycle|bike|walk|run|jog|head|go|get|travel|bus|train|ride|head off|head over|go over|pop|pop over|nip|pop out|nip out|head out|go out|go along|drive over|walk over|arrive|be|stroll|wander|scoot|head back|get back|go back|drive back|walk back|cycle back|swing by|stop by|stop off|call in|drop in|drop by", going.union(to))
        add(.travel, "home on|out for|off out|off on", rides.union(sports).union(meals).union(["door"]))
        add(.travel, "fly", places.union(["+", "@"]))
        // exercise
        add(.exercise, "fish|ramble|sprint|paddleboard|canoe|skateboard|trampoline|referee|coach|do a lap|do some stretches|do stretches|stretch out|warm up for", alone: true)
        add(.exercise, "do|go|love|get to|have|out for", set("lap laps walkies kickabout sesh"))
        add(.exercise, "run|jog|swim|cycle|row|lift|stretch|exercise|work out|train|climb|hike|box|spar|ski|skate|surf|dance|paddle|kayak|sail|spin|warm_up|warm up|cool_down|cool down|bike|walk|do my stretches|stroll|go out running|go out walking|go out cycling", alone: true)
        add(.exercise, "run|jog|swim|cycle|row|walk|hike|bike|ride|do|have|play|hit|crush|smash|smash out|punch out|knock out|bang out|crank out|pump out|get in|squeeze in|fit in|go to|go for|go|attend|teach|lead|join|lift|practise|practice|shoot|train|knock through|power through|complete|blast through|blast out|head for|head out for|pop out for|nail|start|finish|take|catch|warm up with|work on|train for", sports.union(["gym", "pool", "physio", "bike-ride", "weights"]))
        add(.exercise, "skip rope|jump rope|pump iron|lift weights|use the gym|kick a ball about|kick a ball around|hit the treadmill|get on the treadmill|get my steps in|get on the exercise_bike", alone: true)
        add(.exercise, "do", set("physio laps"))
        // home
        add(.chore, "top up|refill|scrub out|soak|dust down|descale|defrost|deep clean|spruce up|rinse|air|beat|patch|darn|mend|sew|sharpen|chop|stack|bring down|carry in|check|lock|shut|bolt|draw|open up|rotate|top up|muck out|turn over|harvest|water|feed", household.union(["curtains", "windows", "logs", "wood"]).subtracting(["phone", "alarm"]))
        add(.chore, "trash goes out|the trash goes out|recycling goes out|the recycling goes out|the bin goes out|uniforms washed|bags packed|dishes done|washing on|put a wash on|stick a wash on|get a wash on|hang the washing out|batch of washing|potter in the garden|potter|do the dishes|do diy|diy|light the fire|light the stove", alone: true)
        let clean = household.subtracting(["bin", "path", "drive", "front"])
        add(.chore, "clean|tidy|wash|dry|do|do some|do a bit of|hoover|vacuum|mop|sweep|dust|scrub|wipe|wipe down|polish|iron|fold|hang|hang out|hang up|put away|put on|put out|put in|load|unload|empty|fill|run|take out|take in|bring in|sort|sort out|organise|organize|change|make|strip|water|mow|weed|trim|rake|plant|prune|harvest|lock|lock up|set|lay|clear|clear up|clear out|clean out|clean up|tidy up|wash up|pack|unpack|charge|pay|repair|tend|tend to|check on|open|close|put|take|muck out|turn on|turn off|turn down|turn up|switch on|switch off|light|pot|repot|feed|cut|pick|dig|dig over|sweep up|get|finish|start|bring|stock|restock|collect|fix|see to|blitz|give a clean to|deadhead|prep|lay out|set out|get out|get in", clean)
        add(.chore, "take out|put out|bring in|empty|take|put|do|wheel out|sort", set("bin"))
        add(.chore, "tidy|tidy up|clean|clean up|garden|wash up|lock up|hoover|vacuum|dust|iron|sweep|mop|do housework|do some cleaning|do some gardening|do some ironing|close up|do the washing up|bins go out|the bins go out|dig|weed|do chores|cook and clean|clear up", alone: true)
        add(.chore, "lay out|set out|get out|iron|wash|fold|pack|hang up|put out|put away|sort|dry|pick out", washThings.subtracting(["hands", "face", "skin", "teeth", "nails"]).union(["kit"]))
        add(.chore, "charge|put|plug in|put away|turn off|switch off", set("phone laptop"))
        // errands
        add(.errand, "shop|go shopping|go food shopping|go grocery shopping|do the shopping|do the food shop|do the weekly shop|do my shopping|do errands|run errands|do the school_run|school_run|do my errands", alone: true)
        add(.errand, "buy|get|pick up|collect|grab|drop off|post|return|shop for|do|fetch|order|go for|go and get", household.intersection(set("groceries shopping shop food_shop big_shop weekly_shop supplies parcel parcels prescription flowers veg vegetables bread")).union(eats).union(set("post paper papers milk school_run books library")))
        // calls and visits
        add(.company, "call|phone|ring|facetime|video_call|skype|zoom|text|message|email|write to|chat to|chat with|talk to|talk with|speak to|speak with|catch up with|see|meet|meet up with|meet with|visit|have a call with|have a chat with|hang out with|spend time with|play with|have over|go to see|go see|go and see|check in with|check in on|check on|drop in on|host|join|have a catch up with|call in on|pop in on|look in on|train with|walk with|run with|swim with|pick up|drop off|drop|drive|walk|take|collect|help|look after|sit with|visit with|video chat with|cook for|cook with|babysit|mind|give a call to|have coffee with|have lunch with|have dinner with|go out with", someone)
        add(.company, "give", someone)
        add(.company, "have|do|host|join|lead", set("call calls video_call catch-up"))
        // caring for people and pets
        add(.care, "feed|bath|bathe|dress|wake|wake up|get up|get|take|bring|put|read|read to|read with|change|tuck in|tuck|settle|nurse|burp|breastfeed|give|make|pack|do|help|help with|play with|walk|sing to|get ready|cuddle|rock|wash|put down|pick up|collect", someone.union(animals).union(set("nappy nappies story stories bottle nap homework")))
        add(.care, "feed|walk|groom|brush|let out|let|bath|ride|muck out|milk|exercise|play with|take|clean out|give|clean|put|see to|train|check on|water|take out|bring in|get|let in", animals)
        add(.care, "breastfeed|babysit|do bedtime|do the bedtime story|do bath_time|do the feeds", alone: true)
        add(.care, "shut|shut in|lock up|lock in|let out|put away|turn out|bring in|top up|refill|check|check on|muck out|hay|worm|train|brush|play fetch with|settle", animals.union(["him", "coop", "hutch", "cage", "tank", "litter"]))
        add(.care, "do|have|read|tell|run", set("nap_time story_time bath_time stories story snack_time cuddles pickup drop-off"))
        // medicine
        add(.medicine, "take|have|do|check|measure|test|log|record|inject|use|apply|put in|put on|get|note down|write down|give", medicines)
        add(.medicine, "go to|have|do|attend", set("dialysis physio therapy counselling counseling rehab"))
        add(.medicine, "ice", set("knee ankle shoulder back hip elbow"))
        // reading, screens, music, making things
        add(.reading, "read|journal|write|draw|paint|sketch|knit|crochet|sew|quilt|craft|blog|garden|game|sculpt|whittle|do some reading|do some writing|do some drawing|do some painting|do some knitting", alone: true)
        add(.reading, "read|watch|listen to|play|put on|check|write|write in|do|finish|start|look at|catch up on|catch|have|enjoy|go to see|see|update|fill in|record|work on|sit with|turn on|stream", mediaThings)
        add(.reading, "play|practise|practice|tune", instruments)
        add(.reading, "paint|bake|do|make|work on", set("crafts art models knitting crochet painting drawing sewing pottery writing reading woodwork photography"))
        add(.reading, "play|do|go to|have", set("bingo quiz pub_quiz bridge scrabble dominoes"))
        add(.reading, "potter|watch|play|do|sort|build|paint|collect|write|post|make", set("lego models jigsaws jigsaw postcards scrapbook xbox playstation minecraft"))
        add(.reading, "listen to|have|put on|tune in to", set("music radio podcast audiobook records"))
        // faith and quiet
        add(.faith, "pray|meditate|say my prayers|do my prayers|do some meditation|do a meditation|do breathing exercises|do my breathing exercises|do some breathing exercises|light the candles|light a candle|practise gratitude|practice gratitude|go to mass|go to church|go to confession|do some mindfulness|plan my day|write my gratitude list|sit in the garden|sit in the park|sit on the porch|sit in the sun", alone: true)
        add(.faith, "go to|attend|have|lead|do|say|read", set("jumu'ah fajr dhuhr asr maghrib isha confession shabbat rosary puja communion evensong vespers mass prayers prayer service bible_study church mosque temple synagogue meditation"))
        // the wider table, by what is done
        add(.work, "crush|smash|smash out|blast|blast through|hammer out|hammer through|bash out|knock out|bang out|churn out|plough through|whizz through|race through|tear through|rattle through|get through|get stuck into|crack through|bosh out|answer|write|edit|pack|post|ship|print|mark|grade|prep|prepare|plan|design|draft|record|film|photograph|upload|schedule|do|count|stack|restock|stock|run|host|chair|lead|give|deliver|take|start|finish|finish off|check|chase|pay|sort|load|unload|open|close", workThings)
        add(.work, "code|write code|punch in|punch out|clock in|clock out|commentate|busk|do the books|do night_stock|do overtime|stack shelves|cash up|do the rounds|do my rounds|mark books|set the stall up|set up the stall|stall up|pack down|set up|stream|podcast|do admin|start early|finish early|do the drive_thru|work the drive_thru|work the till|work the tills|work the door|work the late shift|work the early shift|work nights|work lates|work earlies|work from home|open up|do surgery|see clients|see patients|see customers|do my dissertation|help customers|serve customers|serve lunch|serve breakfast|serve teas|ref|referee|umpire|do the accounts|do the school_bus|answer the phones|man the phones|man the desk|man the till|run the till|run the stall|do the teas|make the teas|do the flowers|do the sound|run the sound desk", alone: true)
        add(.work, "drive", set("school_bus bus van lorry taxi cab truck tractor tram train night_bus"))
        add(.work, "ref|referee|umpire|coach|train|teach|tutor|run|help with|help run|lead|mentor", people.union(sports).union(classes).union(["@"]))
        add(.work, "host|run|lead|join|go to|have|attend|do|hold|chair|teach|take|start|help at|help with|sing at|play at|play for|volunteer at|volunteer with", classes.union(mediaThings.intersection(set("board_games d&d dungeons_and_dragons quiz gig open_mic concert recital book_club"))))
        add(.reading, "play|run|host|dm|join|stream", set("d&d dungeons_and_dragons warhammer pokemon magic farming_games video_games board_games board_game cards card_game mahjong dominoes scrabble chess online_chess bridge whist cribbage rummy draughts backgammon games"))
        add(.reading, "blast|blast out|play|put on|sing|sing along to|dance to|listen to|whack on|stick on|practise|practice|learn|rehearse", set("tunes songs song playlist playlists vinyl music records album radio podcast hymns carols showtunes"))
        add(.reading, "tear through|race through|smash|smash out|smash through|crush|rattle through|whizz through|fly through|knock out|devour|binge|bang through|do|finish|solve|start", mediaThings)
        add(.exercise, "hit|bash|punch|pound|thump|work|smash|do|go on|get on|use|jump on|hop on", set("heavy_bag punchbag punch_bag speed_bag treadmill rower rowing_machine elliptical cross-trainer exercise_bike peloton kettlebells weights dumbbells bag pads trails pavement pavements"))
        add(.exercise, "play|do|go|have|hit|smash|crush|love|train|practise|practice|teach|coach|attend|go to|get to|run|take|watch", sports)
        add(.exercise, "paddle out|paddle|surf|swim lengths|do lengths|do laps|swim laps|run laps|shoot hoops|shoot some hoops|kick a ball|stretch off|foam roll|warm up|cool down|go bouldering|go climbing|walk the course", alone: true)
        add(.exercise, "walk|run|jog|cycle|swim|hike|paddle|row|stroll|bike", set("seafront promenade prom towpath trail trails coast beach river canal park common heath moor moors hills hill lake loch reservoir block dunes boardwalk embankment harbour meadow meadows woods"))
        add(.meal, "smash|mash|roast|grill|steam|bbq|barbecue|cook up|rustle up|knock up|throw together|bash out|demolish|polish off|tuck into|munch|dish up|plate up|get|have|make|eat|cook|bake|share|fix|grab|bring home|bring|fetch", meals.union(foods).union(["biscuits"]))
        add(.drink, "down|slam|knock back|neck|chug|inhale|sip|sink", set("coffee espresso protein_shake smoothie shake orange_juice juice water tea milk ginger_shot latte"))
        add(.company, "talk|chat|have a chat|have a natter|natter|catch up|have a catch-up|have a catch up|gossip|video|have people over|have friends over|have the family over", alone: true)
        add(.company, "ring|call|phone|facetime|visit|see|meet|video call|have lunch with|have dinner with|have breakfast with|have tea with|have coffee with|have brunch with|go for coffee with|check on|check in on|drop in on|cook for|sit with|go round to|host", someone)
        add(.care, "pick up|drop|drop off|collect|walk|drive|take|run|get|bring|wake|bath|feed|dress|settle|put|read to|sing to|help|bathe|change|play with|go out with", people.union(["@", "him", "pram", "buggy", "pushchair"]))
        add(.care, "check|check on|feed|inspect|see to|do|move|bring in|let out|tend|tend to|look after|water|round up|herd|shear|milk|ride|walk|train", animals)
        add(.care, "do|practise|practice|help with|go over|go through|check|read", set("homework spelling_words spellings times_tables reading_book"))
        add(.care, "do bath_time|do the bath|do the night_feed|do the night feed|do the bottles|do the dream feed|sort the kids|get the kids up|get the kids ready|do bedtimes", alone: true)
        add(.medicine, "put in|put on|take|do|have|change|charge|use|get|apply|clean|test|check", medicines)
        add(.medicine, "go for|go to|have|do|get to", set("dialysis chemo radiotherapy physio physio_exercises infusion"))
        add(.wash, "get my hair set|get my hair done|have my hair done|get my nails done|have my nails done|get a haircut|get a trim|do a face_mask|do my skincare|have a soak|do my hair|do my nails|wash my hair|have a bubble_bath", alone: true)
        add(.chore, "sweep|clear|shovel|rake|prune|trim|cut|mow|strim|water|feed|weed|dig|dig over|plant|plant out|pot on|pick|harvest|turn|empty|scrub|bleach|disinfect|dust|polish|hoover|vacuum|mop|wash|dry|fold|iron|press|hang|hang out|bring in|take in|take down|take|put on|put away|strip|change|make|air|sort|tidy|tidy up|declutter|organise|organize|pack|set out|lay out|get ready|fill|refill|light|stack|chop|charge|crush|squash|flatten|rinse|blitz|smash through|crush through|blast|blast through|power through|attack|whizz round|whip round|do|run|load|unload|check|fix|mend|paint", household.subtracting(["loft", "glass"]))
        add(.errand, "blast through|smash|smash out|do|go to|hit|nip to|pop to|get|fetch|whizz round|race round|run to|bring|carry", set("shopping shop big_shop food_shop weekly_shop groceries market farmers'_market post_office bank chemist pharmacy launderette tip dump shops errands messages"))
        add(.faith, "pray|do|read|recite|say|study|lead|attend|go to|have|light|sing", set("fajr dhuhr zuhr asr maghrib isha taraweeh jumu'ah qur'an quran bible psalms psalm rosary shabbat candles hymns vespers compline lauds matins mass prayers puja aarti kirtan daf_yomi torah devotions devotional sutras zazen satsang"))
        add(.faith, "light the shabbat candles|light the shabbat_candles|help in the langar|help in the langar_kitchen|sit in meditation|do zazen|take communion|do the reading|ring the bells|do my wudu", alone: true)
        add(.travel, "leave|set off|go|get|walk|cycle|drive|run|scoot|bus|catch|take|be|head|head straight|go straight|back in", places.union(rides).union(["+"]))
        add(.reading, "put", set("radio music kettle telly tv podcast records playlist"))
        add(.faith, "light", set("candles candle"))
        add(.chore, "set|set up|pack|get|put|put on|take off|check|fix|mend|clean|clean out|wipe|wash|sort|tidy|fill|top up|charge|oil|pump up|wrap|prep|lay|lay out|label|hang up|paint|build|make|move|carry|unpack|arrange|swap|plug in|plug", Set(["dishwasher", "washing_machine", "tumble_dryer", "phone"]))
        add(.chore, "sew|darn|mend|weave|sand|varnish|oil the chain|move a bit into savings|pay the bills|do the banking|do the budget|muck about in the shed|tinker|tinker in the shed|do a tip_run|tip_run|do a dump_run|car_wash|wash the car", alone: true)
        add(.reading, "knit|crochet|sew|embroider|sketch|draw|paint|read|write", Set(["rows", "row", "pages", "page", "chapters", "chapter", "pieces", "piece", "squares", "scene", "scenes"]))
        add(.exercise, "do|swim|run|walk|cycle", set("laps lap lengths field circuit circuits"))
        add(.medicine, "have", set("jab jabs injection flu_jab allergy_jab blood_test check-up checkup"))
        add(.work, "translate|stream|nurse|lifeguard|shelve|shelving|do the stock_count|do stock_count|call bingo|sign on|sign off|set up the stall", alone: true)
        add(.reading, "do karaoke|sing karaoke|bash the drums|drum|build model planes|build models|watch the match|shoot photos|take photos|record the podcast", alone: true)
        add(.exercise, "shoot", set("clay_pigeons hoops pool"))
        add(.reading, "sing|do", set("karaoke"))
        add(.chore, "chop wood|chop the wood|stack it by the shed|hose down|hose down the floor|do the flowers|check the fences|put the coffee on|put coffee on", alone: true)
        add(.meal, "batch cook|meal prep|prep|cook up", meals.union(foods))
        add(.care, "muck out|muck the horses out|do the horses", alone: true)
        add(.medicine, "log it|write it down|note it down", alone: true)
        let it: Set<String> = ["it", "them"]
        add(.care, "milk|walk|feed|water|brush|groom|bath|settle|check on|let out|let in|shut in|give", it)
        add(.chore, "put away|stack|fold|hang|hang out|hang up|wash|dry|iron|plug in|sweep up|unload|wrap", it)
        add(.work, "post|edit|upload|send off|publish|file|submit|mark|print|restock", it)
        add(.medicine, "ice", it)
        add(.wake, "wake|wake up|get up", someone.union(["kids"]))
        for (k, v) in more { add(k, v, alone: true) }
        return out
    }()

    static let more: [(RoutineKind, String)] = [
        (.sleep, "go back to bed|sleep in|kip|have a kip|have a snooze|have a siesta|siesta|have forty winks"),
        (.wake, "kids up|get the kids up|we get up|first alarm|alarm"),
        (.travel, "commute|be home|be back|get in|get back in|back in|first pickup|last pickup|first drop|last drop"),
    ]

    /// Things done, named with no verb.
    static let things: [(RoutineKind, Set<String>)] = [
        (.wash, set("shower bath skincare teeth shave")),
        (.reading, mediaThings.subtracting(set("magic match_of_the_day play edit order column stream letters photos pictures chapter video videos drama"))),
        (.work, classes.union(set("milking revision marking night_shift day_shift late_shift early_shift evening_shift morning_shift paper_round standup stand-up lectures desk admin homework coursework bins_round office_hours")).subtracting(["practice", "session", "group", "circle", "practical", "review", "surgery"])),
        (.company, set("natter chat catch-up")),
        (.medicine, set("jab jabs allergy_jab flu_jab blood_test check-up checkup")),
        (.exercise, set("lap laps")),
        (.exercise, set("karaoke")),
        (.wash, set("face_mask skincare haircut")),
        (.chore, set("ironing hoovering washing laundry cleaning housework gardening dishes dusting washing-up bin_day bin_night bins recycling uniforms chores diy")),
        (.meal, meals.union(foods).union(["pizza_night", "curry_night", "taco_night"]).subtracting(["dough", "jam", "cheese", "nuts", "food"])),
        (.drink, softDrinks.subtracting(["protein"]).union(["protein", "cup", "mug", "flask", "glass", "bottle"])),
        (.sleep, set("early_night kip lie_in nap_time snooze")),
        (.company, set("group playgroup coffee_morning")),
        (.exercise, sports.subtracting(["step", "bench", "trainer", "turbo", "drills", "nets", "tri", "meet", "session", "k", "km", "miles", "mile", "legs", "core", "sets", "reps", "rope"]).union(["core"])),
        (.work, set("work emails email inbox admin paperwork meeting meetings standup stand-up team_call team_meeting shift office class classes lesson lessons lecture lectures homework revision study choir band orchestra rehearsal practice office_hours marking invoices calls break commute school college uni volunteering seminar")),
        (.work, subjects),
        (.travel, rides.subtracting(["car", "lift", "bike", "coach"]).union(["bike", "commute", "home", "school_run"])),
        (.chore, set("dishes laundry washing washing-up ironing bins hoovering cleaning housework chores shopping groceries gardening tidying errands")),
        (.errand, set("school_run food_shop big_shop weekly_shop groceries shopping")),
        (.care, set("bath nap nappy bedtime story stories nap_time story_time bath_time snack_time playgroup cuddles pickup drop-off")),
        (.medicine, medicines.subtracting(["d", "c", "acid", "cream", "drops", "temperature", "iron", "thyroid", "hayfever"]).union(["physio", "therapy", "dialysis", "counselling"])),
        (.reading, set("xbox playstation minecraft lego audiobook records jigsaw jigsaws music news papers paper book reading telly tv podcast radio crossword journal music chess sudoku wordle film movie episode netflix games bingo knitting crochet crafts show shows movie_night film_night game_night games_night quiz_night board_game_night date_night book_club pub_quiz quiz bridge scrabble writing journaling journalling")),
        (.faith, set("jumu'ah fajr dhuhr asr maghrib isha confession shabbat rosary puja communion evensong shabbat_candles candles prayers prayer meditation mass church temple mosque bible_study mindfulness")),
        (.place, places.subtracting(["home", "house", "river", "sea", "lake", "canal", "hospital", "track", "hill", "hills", "city", "block", "step", "couch", "sofa", "table", "community", "neighbourhood", "neighborhood"])),
    ]
}

extension Routine {
    /// Whether every step is of a kind she knows: only then does she offer an alarm, nudge, or read it out unasked. A step
    /// told to her was placed as they said it (`RoutineStep.known`); one typed on the memory screen, or kept by an older
    /// build, is read by its label.
    public var known: Bool {
        !RoutineHarm.found(name) && steps.allSatisfy { !RoutineHarm.found($0.label) && ($0.known ?? (RoutineKind.of($0.label) != nil)) }
    }
}
