import Foundation

// D-434 (round 22): a cancel acts only when the WHOLE utterance parses in a closed grammar with nothing left over.
// A word the grammar does not take means no cancel, whatever the word is: there is no list of "keep / except / not /
// but" to extend. Outside the slot the grammar is an order ([fillers] verb [all | every | both] [name | time | day]
// kind [time | day | name] [please]); on their answer to "Which one should I cancel?" it is a selection (an ordinal in
// the order she spoke, both / all, a name she listed by its words, a time or a day she listed, never mind). Strictness
// over reach: a missed cancel costs one more sentence, a wrong cancel costs a missed alarm.
enum HandsCancelParse {
    // MARK: words

    /// Their words as the grammar reads them: apostrophes straight (MemoryRules.straight), lower case, spelled-out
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

    /// Round 24-b: what a cancel's words are when they are not an order.
    enum Reading { case order, askedWhatIsSet, talk }

    /// Yes / no openers about what is so: a cancel said this way asks what is set.
    static let stateOpeners: Set<String> = ["did", "do", "does", "is", "are", "was", "were", "have", "has", "didn't", "isn't",
                                            "aren't", "wasn't", "haven't", "hasn't", "doesn't", "don't"]
    /// The subject a state question puts after its opener (closed list).
    static let subjects: Set<String> = ["i", "you", "u", "my", "it", "the", "we", "they", "he", "she", "there", "all", "any",
                                        "that", "this", "your", "those", "these", "both", "anything", "everything"]
    /// Words before the cancel verb that make it no order: a negation (closed list).
    static let negations: Set<String> = ["not", "don't", "dont", "never", "didn't", "didnt", "won't", "wont", "shouldn't",
                                         "can't", "cant", "cannot", "no", "nobody", "wouldn't", "mustn't", "neither", "nor"]
    /// Reported or unfinished speech before the cancel verb (closed list): "he said", "I almost".
    static let reported: [[String]] = [["said"], ["says"], ["told"], ["tells"], ["asked"], ["asks"], ["going", "to"], ["gonna"],
                                       ["almost"], ["nearly"], ["meant", "to"], ["mean", "to"], ["wanted", "to"], ["forgot", "to"],
                                       ["thinking", "about"], ["thought", "about"], ["thinking", "of"], ["thought", "of"], ["tried", "to"],
                                       ["try", "to"], ["if", "i"], ["if", "you"], ["whether"], ["when", "i"], ["before", "i"], ["after", "i"],
                                       ["should", "i"], ["could", "i"], ["can", "i"], ["would", "i"], ["might"], ["maybe", "i"],
                                       ["supposed", "to"], ["used", "to"], ["remember", "to"], ["need", "to", "remember"]]

    static let pastForms: Set<String> = ["cancelled", "canceled", "cancelling", "canceling", "deleted", "deleting", "removed",
                                         "removing", "stopped", "stopping", "turned", "turning", "switched", "switching",
                                         "ditched", "dropped", "erased", "disabled", "deactivated", "ended", "ending", "called",
                                         "killed", "dismissed", "scrapped", "scratched", "wiped", "binned", "nixed", "axed"]

    /// Where the cancel verb starts (a verb of the grammar, or a past or ongoing form), or the end.
    static func verbStart(_ w: [String]) -> Int {
        for i in 0..<w.count {
            if pastForms.contains(w[i]) || ["turn", "switch", "shut"].contains(w[i]) { return i }
            for v in verbs where i + v.count <= w.count && Array(w[i..<(i + v.count)]) == v { return i }
        }
        return w.count
    }

    /// Whether their words, which read as a cancel, are an order, a yes / no question about what is set, or talk.
    static func notAnOrder(_ said: String) -> Reading {
        var w = words(said)
        while let f = w.first, fillers.contains(f) { w.removeFirst() }
        // Where the cancel verb starts: what comes before it decides.
        let verbAt = verbStart(w)
        let before = Array(w[..<min(verbAt, w.count)])
        // "would you mind turning off my timer": a polite order, its verb in -ing.
        if before == ["would", "you", "mind"] || before == ["do", "you", "mind"] || before == ["could", "you", "mind"] { return .order }
        // "did I / is my / have you …": a question about what is set. "don't cancel …" has no subject after it, so it is a
        // negation, not this.
        if let first = w.first, stateOpeners.contains(first), w.count > 1, subjects.contains(w[1]) { return .askedWhatIsSet }
        if isQuestion(said) { return .talk }
        // "can / could / would / should / will / may" with a subject that is not "you": a question ("can I cancel it").
        if let first = w.first, ["can", "could", "would", "should", "will", "may", "might", "shall"].contains(first),
           w.count > 1, w[1] != "you", w[1] != "u" { return .talk }
        if before.contains(where: { negations.contains($0) || $0.hasSuffix("n't") }) { return .talk }
        for r in reported where before.count >= r.count {
            if (0...(before.count - r.count)).contains(where: { Array(before[$0..<$0 + r.count]) == r }) { return .talk }
        }
        // A past or ongoing form of the verb is a report, not an order: "I cancelled my alarm", "cancelling the timer".
        if verbAt < w.count, pastForms.contains(w[verbAt]) { return .talk }
        return .order
    }

    static let fillers: Set<String> = ["hey", "hi", "ok", "okay", "so", "um", "uh", "umm", "uhh", "oh", "well", "yeah", "yes", "yep",
                                       "right", "hmm", "er", "alright", "amika", "now", "just", "also", "then", "and"]
    static let politeTail: [[String]] = [["please"], ["thanks"], ["thank", "you"], ["thx"], ["now"], ["too"], ["for", "me"],
                                         ["anymore"], ["then"],
                                         // Round 30 (29-b): closed polite tails a stranger puts after a whole order.
                                         ["if", "you", "can"], ["if", "you", "could"], ["if", "you", "don't", "mind"], ["cheers"],
                                         // ...and "every timer I have", "the alarm you set": whose they are, said again.
                                         ["i", "have"], ["i've", "got"], ["i", "have", "got"], ["i've", "set"], ["i", "set"],
                                         ["you", "set"], ["you", "set", "for", "me"], ["that", "i", "have"], ["that", "you", "set"],
                                         ["on", "my", "phone"], ["on", "this", "phone"], ["going"], ["running"], ["i've", "got", "going"],
                                         ["amika"], ["right", "now"], ["asap"], ["when", "you", "can"], ["for", "today"], ["no", "longer"],
                                         ["any", "more"], ["any", "longer"], ["anymore", "please"], ["thanks", "a", "lot"], ["ta"],
                                         ["when", "you", "get", "a", "sec"], ["when", "you", "get", "a", "second"],
                                         ["when", "you", "get", "a", "chance"], ["when", "you", "get", "a", "minute"], ["if", "possible"],
                                         ["if", "that's", "ok"], ["if", "that's", "okay"], ["if", "thats", "ok"], ["if", "that's", "alright"],
                                         ["if", "that's", "fine"], ["if", "you", "would"], ["would", "you"], ["could", "you"]]
    /// Round 30 (29-b): closed openers before a whole order's verb ("I'd like to cancel …", "go ahead and delete …").
    static let openers: [[String]] = [["i", "want", "to"], ["i", "wanna"], ["i'd", "like", "to"], ["i", "would", "like", "to"],
                                      ["i", "need", "to"], ["i", "need", "you", "to"], ["i", "want", "you", "to"],
                                      ["i'd", "like", "you", "to"], ["i", "would", "like", "you", "to"], ["go", "ahead", "and"],
                                      ["let's"], ["lets"], ["you", "can"], ["help", "me"], ["please", "help", "me"]]
    /// Round 30 (29-b): an order with no verb before the thing, said of it after: "my 6am alarm can go", "the pasta
    /// timer needs cancelling". Closed list; only after "the / my / that / a / an / all my / both my" and the noun.
    static let passiveTails: [[String]] = [["can", "go"], ["can", "be", "cancelled"], ["can", "be", "canceled"], ["can", "be", "deleted"],
                                           ["can", "be", "removed"], ["needs", "cancelling"], ["needs", "canceling"],
                                           ["needs", "to", "be", "cancelled"], ["needs", "to", "be", "canceled"], ["needs", "to", "go"],
                                           ["should", "be", "cancelled"], ["should", "be", "canceled"], ["should", "go"],
                                           ["has", "to", "go"], ["must", "go"], ["needs", "deleting"], ["needs", "to", "be", "deleted"],
                                           ["can", "be", "turned", "off"], ["can", "be", "switched", "off"],
                                           ["has", "to", "be", "removed"], ["has", "to", "be", "cancelled"], ["has", "to", "be", "canceled"],
                                           ["has", "to", "be", "deleted"], ["should", "get", "deleted"], ["should", "get", "cancelled"],
                                           ["should", "be", "removed"], ["should", "be", "deleted"], ["should", "be", "stopped"],
                                           ["needs", "to", "be", "stopped"], ["needs", "to", "be", "removed"], ["can", "be", "stopped"]]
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

    /// What their words name: all, both, a name she knows, a time, a day, a part of the day, a reminder's words.
    struct Pick {
        var all = false, both = false
        /// Round 28: "one of my timers": one, not all; she asks which when several fit.
        var one = false
        var names: [String] = []
        var time: Clock?
        var day: (days: Int, said: String)?
        var part: (range: ClosedRange<Int>, said: String)?
        var text: String?
        /// The word they put before the reminder's words: "to", "about", "for".
        var textSaid = "to"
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
            if let text, !HandsCancelParse.textFits(text, b.text) { return false }
            return true
        }
    }

    /// Real tasks step 2: what they said it is for picks a reminder when each of its words is one of the reminder's:
    /// "the reminder for the car" is "move the car", "the one about Rosa" is "call Rosa". Every word, so "call mom"
    /// never picks "call mom's doctor".
    static func textFits(_ said: String, _ booked: String) -> Bool {
        let want = nameWords(said), have = nameWords(booked)
        return want == have || (!want.isEmpty && want.allSatisfy(have.contains))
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

    /// The one list of cancel verbs (round 30, 29-b): the gate (Hands.intent, wholeOrder) and the parser read this.
    static let verbs: [[String]] = [["turn", "off"], ["switch", "off"], ["shut", "off"], ["get", "rid", "of"], ["forget", "about"],
                                    ["cancel"], ["delete"], ["remove"], ["clear"], ["stop"], ["kill"], ["dismiss"], ["scrap"], ["forget"],
                                    ["ditch"], ["drop"], ["nix"], ["axe"], ["erase"], ["disable"], ["deactivate"], ["abort"], ["end"],
                                    ["call", "off"], ["scratch"], ["bin"], ["undo"], ["unset"], ["wipe"]]

    static let ingVerbs: [[String]] = [["turning", "off"], ["switching", "off"], ["shutting", "off"], ["getting", "rid", "of"],
                                       ["cancelling"], ["canceling"], ["deleting"], ["removing"], ["clearing"], ["stopping"],
                                       ["dismissing"], ["scrapping"]]

    /// Round 30 (29-b): the gate. The kind their whole words cancel in this grammar, before anything is known of what is
    /// set (no names: at most two words before the noun it does not know, as the old gate). nil: not a whole order.
    static func wholeOrder(_ said: String) -> HandsBooking.Kind? {
        let w = words(said)
        let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(identifier: "UTC")!)
        for kind in [HandsBooking.Kind.timer, .alarm, .reminder] {
            if let p = order(w, kind: kind, known: [], clock: clock), p.unknown.count + p.names.count <= 2 { return kind }
        }
        return nil
    }

    /// Their whole words as one cancel order of `kind`, or nil (anything left over, or not an order).
    static func order(_ w: [String], kind: HandsBooking.Kind, known: [HandsBooking], clock: HandsClock) -> Pick? {
        var c = Cursor(w)
        while c.takeOne(fillers) != nil {}
        _ = c.take(["please"])
        // Round 26: "would you mind deleting my reminder", "do you mind turning off my alarm": a polite order whose verb
        // is in -ing (closed list).
        let mind = c.take(["would", "you", "mind"]) || c.take(["do", "you", "mind"]) || c.take(["could", "you", "mind"])
        if !mind { _ = c.take(["can", "you"]) || c.take(["could", "you"]) || c.take(["would", "you"]) || c.take(["will", "you"]) }
        _ = c.take(["please"])
        if !mind { _ = openers.contains(where: { c.take($0) }) }
        var offAfter = false
        var passive = false
        if mind {
            if !ingVerbs.contains(where: { c.take($0) }) {
                guard c.takeOne(["turning", "switching", "shutting"]) != nil else { return nil }
                offAfter = true
            }
        } else if !verbs.contains(where: { c.take($0) }) {
            if c.takeOne(["turn", "switch", "shut", "call"]) != nil { offAfter = true }
            else if let d = c.peek, ["the", "my", "that", "this", "a", "an", "all", "both", "one"].contains(d) { passive = true }
            else { return nil }
        }
        var p = Pick()
        if c.take(["all", "of", "my"]) || c.take(["all", "of", "the"]) || c.take(["all", "my"]) || c.take(["all", "the"])
            || c.take(["all"]) || c.take(["every"]) { p.all = true }
        else if c.take(["both", "of", "my"]) || c.take(["both", "of", "the"]) || c.take(["both", "my"]) || c.take(["both", "the"])
            || c.take(["both"]) { p.both = true }
        // Round 28: "one of my timers", "one of the alarms": the plural noun names one they do not say, as "my".
        else if c.take(["one", "of", "my"]) || c.take(["one", "of", "the"]) || c.take(["one", "of", "those"]) { p.one = true }
        // Round 28: "a" / "an" before the noun is as "my", never a name ("cancel a timer": she asks which of several).
        else { _ = c.takeOne(["the", "my", "that", "this", "those", "these", "any", "our", "a", "an"]) }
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
        if p.one, !said.hasSuffix("s") { return nil }  // "one of my timer": not the grammar
        if offAfter { guard c.take(["off"]) else { return nil } }
        // The passive frame: the tail is the order, right after the noun, and nothing they did not say of a booked thing.
        if passive { guard p.unknown.isEmpty, passiveTails.contains(where: { c.take($0) }) else { return nil } }
        // After the noun.
        while !c.done {
            if politeTail.contains(where: { c.take($0) }) { continue }
            if c.take(["i'm", "awake"]) || c.take(["i'm", "up"]) || c.take(["i", "am", "awake"]) || c.take(["i", "am", "up"])
                || c.take(["i'm", "getting", "up"]) || c.take(["i'm", "already", "up"]) { continue }
            if c.take(["that", "i", "set"]) || c.take(["i", "set"]) || c.take(["you", "set"]) || c.take(["that", "you", "set"]) { continue }
            let at = c.i
            if kind == .reminder, let prep = c.takeOne(["to", "about", "for"]), !c.done {
                let rest = c.rest.filter { !["please", "thanks"].contains($0) }
                // A reminder's words they gave, whether or not she has one like that: kept whole (round 26), so one she
                // does not have gets "You have no reminder about …" rather than her mind.
                if !rest.isEmpty, p.text == nil {
                    p.text = rest.joined(separator: " ")
                    p.textSaid = prep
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
        if said.hasSuffix("s"), !p.both, !p.one, !p.filters, p.unknown.isEmpty { p.all = true }
        return p
    }

    // MARK: their answer to "Which one should I cancel?"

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
                                          ["leave", "them"], ["none", "of", "them"],
                                          // Round 29: a bare "cancel" on the answer turn is the lead's ruling: hers, nothing.
                                          ["cancel"], ["cancel", "nothing"], ["cancel", "none"], ["cancel", "none", "of", "them"]]
    /// Round 29 (talk-flow's stop phrases, measured): "that's all" is done, never "all of them".
    static let doneSaid: [[String]] = [["that's", "all"], ["thats", "all"], ["that", "is", "all"], ["that'll", "be", "all"],
                                       ["that", "will", "be", "all"], ["that's", "it"], ["thats", "it"], ["that", "is", "it"],
                                       ["that's", "all", "thanks"], ["that's", "all", "thank", "you"], ["thats", "all", "thanks"]]
    static let lengthWords: Set<String> = ["minute", "minutes", "min", "mins", "hour", "hours", "second", "seconds", "sec", "secs",
                                           "half", "an", "a", "and", "quarter", "of"]
    /// NUM (round 26): a whole number, in digits or words, from the reader the order path uses for a timer's length
    /// (HandsReminder.number), so a length they set is one they can pick by. "a" / "an" / "half" are not counts.
    static func count(_ w: String) -> Int? {
        guard !["a", "an", "half", "half an"].contains(w), let n = HandsReminder.number(w), n >= 1, n == n.rounded() else { return nil }
        return Int(n)
    }

    /// ORD (round 26): which of the `n` she named an ordinal phrase points at (0-based, in her order), or nil. The phrase
    /// is the whole body: "second", "2nd", "number two", "last", "top", "bottom", "middle" (n odd only), "first on the
    /// list", "third one down", "second from the end", "second to last", "the last of those".
    static let ordinalWords = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
    static let ordinalDigits = ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th", "9th", "10th"]
    static func ordinalIndex(_ b: [String], n: Int) -> Int? {
        guard let head = b.first else { return nil }
        var rest = Array(b.dropFirst())
        if head == "number" {
            guard rest.count == 1, let k = count(rest[0]) else { return nil }
            return k - 1
        }
        let fromTop: Int?
        switch head {
        case "top": fromTop = 0
        case "bottom", "last": fromTop = n - 1
        case "middle": fromTop = n % 2 == 1 ? n / 2 : nil
        default: fromTop = ordinalWords.firstIndex(of: head) ?? ordinalDigits.firstIndex(of: head)
        }
        guard let top = fromTop else { return nil }
        if let o = rest.first, o == "one" { rest.removeFirst() }
        let same: [[String]] = [[], ["on", "the", "list"], ["in", "the", "list"], ["down"], ["from", "the", "top"],
                                ["of", "those"], ["of", "them"], ["of", "the", "ones", "you", "named"], ["you", "named"],
                                ["you", "said"], ["you", "listed"], ["one"]]
        if same.contains(rest) { return top }
        // "second from the end", "second to last", "second last": counted from the bottom.
        let fromEnd: [[String]] = [["from", "the", "end"], ["from", "the", "bottom"], ["to", "last"], ["last"]]
        if fromEnd.contains(rest), head != "last", head != "bottom", head != "top", head != "middle" { return n - 1 - top }
        return nil
    }

    static let hedgeLeads: [[String]] = [["i", "guess"], ["i", "think"], ["go", "with"], ["let's", "do"], ["lets", "do"],
                                         // Round 30: "whichever is earliest".
                                         ["whichever", "is"], ["whichever", "one", "is"], ["whichever", "one's"], ["whichever's"],
                                         ["let's", "go", "with"], ["make", "it"], ["make", "that"],
                                         // Round 26: other ways to open an answer (closed; the answer turn only). Not
                                         // "probably" or "actually": the residue keeps those as words that cancel nothing.
                                         ["i", "meant"], ["i", "mean"], ["sorry"], ["i'd", "say"], ["id", "say"],
                                         ["on", "reflection"], ["that'd", "be"], ["thatd", "be"], ["that", "would", "be"],
                                         ["it's"], ["its"], ["it", "is"], ["that's"], ["thats"], ["i", "want"],
                                         ["i'll", "go", "with"], ["i'd", "go", "with"]]
    static let hedgeTails: [[String]] = [["i", "guess"], ["i", "think"], ["i", "want", "gone"], ["i", "want", "cancelled"],
                                         ["i", "want", "canceled"], ["i", "want", "to", "cancel"], ["i", "meant"], ["i", "mean"],
                                         ["i'd", "say"], ["yeah"], ["for", "now"], ["for", "today"], ["if", "you", "can"],
                                         ["if", "you", "could"], ["i", "suppose"], ["i", "reckon"], ["i", "believe"]]
    /// Round 28: superlatives, closed, each with what it compares. Only when exactly one she listed wins.
    static let superlatives: Set<String> = ["longest", "shortest", "soonest", "earliest", "latest"]
    static let leadIns: Set<String> = ["cancel", "delete", "remove", "just", "only", "kill", "scrap", "stop", "clear"]

    /// `spoken`: the ids she listed, in her order; `listed`: those still set, in that order.
    static func answer(_ said: String, kind: HandsBooking.Kind, spoken: [String], listed: [HandsBooking], clock: HandsClock) -> Answer {
        if isQuestion(said) { return .notMine }
        var w = words(said)
        // Round 29: "that's all" / "that's it" is done, read before "that's" is trimmed as a lead ("that's the tea one").
        if doneSaid.contains(w) { return .nothing }
        // On the answer turn only (round 24-c): a hedge before or after a selection ("go with the second one", "the
        // first one I guess") is a filler. Closed lists.
        var trimmed = true
        while trimmed {
            trimmed = false
            while let f = w.first, fillers.contains(f) { w.removeFirst(); trimmed = true }
            for lead in hedgeLeads where w.count > lead.count && Array(w.prefix(lead.count)) == lead {
                w.removeFirst(lead.count)
                trimmed = true
            }
            for tail in politeTail + hedgeTails where w.count > tail.count && Array(w.suffix(tail.count)) == tail {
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
        let all: [[String]] = [["all"], ["all", "of", "them"], ["all", "of", "those"], ["everything"], ["them", "all"], ["the", "lot"],
                               ["every", "one"], ["every", "one", "of", "them"], ["every", "single", "one"], ["each", "one"],
                               ["the", "whole", "lot"], ["the", "whole", "lot", "of", "them"], ["whole", "lot"], ["all", "of", "em"], ["all", "em"], ["the", "lot", "of", "them"],
                               // Round 30: "each of them", "every single one of them".
                               ["each", "of", "them"], ["each", "one", "of", "them"], ["every", "single", "one", "of", "them"],
                               ["each", "of", "those"], ["every", "one", "of", "those"]]
        if both.contains(body) { return spoken.count == 2 ? .pick(listed) : .again("I named \(spoken.count), not two") }
        if all.contains(body) { return .pick(listed) }
        func asWord(_ n: Int) -> String { numberWords.indices.contains(n - 1) ? numberWords[n - 1] : String(n) }
        // COUNT: "all three", "all 3 of them", "all of those three": all, when it is the number she named (round 24-c, 26).
        do {
            var b = body
            for drop in [["all", "of", "those"], ["all", "of", "them"], ["all", "of", "the"], ["all", "the"], ["all"]]
            where b.count > drop.count && Array(b.prefix(drop.count)) == drop { b.removeFirst(drop.count); break }
            if b.count < body.count, let n = b.first.flatMap(count), b.count == 1 || [["of", "them"], ["of", "those"], ["ones"]].contains(Array(b.dropFirst())) {
                return n == spoken.count ? .pick(listed) : .again("I named \(spoken.count), not \(asWord(n))")
            }
        }
        // COUNT: "the first two", "the last two": the first or last N in the order she said them (round 24-c, 26).
        do {
            var b = body
            if b.first == "the" { b.removeFirst() }
            if b.count == 2 || (b.count == 3 && ["ones", "of", "them"].contains(b[2]) == true && b.count == 3),
               ["first", "last", "top", "bottom"].contains(b[0]), let n = count(b[1]), n >= 2 {
                guard n <= spoken.count else { return .again("I named only \(spoken.count)") }
                let ids = ["first", "top"].contains(b[0]) ? Array(spoken.prefix(n)) : Array(spoken.suffix(n))
                let chosen = listed.filter { ids.contains($0.id) }
                return chosen.count == n ? .pick(chosen) : .gone(b[0])
            }
        }
        if let f = body.first, ["the", "my", "that"].contains(f) { body.removeFirst() }
        // ORD, before the noun is taken off: "third one down", "the last of those", "first on the list".
        if let index = ordinalIndex(body, n: spoken.count) ?? ordinalIndex(Self.dropNoun(body, kind: kind), n: spoken.count) {
            let ordinal = index >= 0 && index < ordinalWords.count ? ordinalWords[index] : "last"
            guard spoken.indices.contains(index) else { return .again("I named only \(spoken.count)") }
            guard let b = listed.first(where: { $0.id == spoken[index] }) else { return .gone(ordinal) }
            return .pick([b])
        }
        // Round 28: a superlative, as the whole of it: "the longest one", "shortest timer", "the earliest". A timer by its
        // length (longest, shortest) or by when it ends (soonest); an alarm or a reminder by when it goes off (earliest,
        // soonest, latest). Only when exactly one she listed wins; anything else asks again.
        if let sup = Self.dropNoun(body, kind: kind).first, Self.dropNoun(body, kind: kind).count == 1, superlatives.contains(sup) {
            let key: ((HandsBooking) -> Double?)?
            var most = false
            switch (kind, sup) {
            case (.timer, "longest"): key = { $0.lasts }; most = true
            case (.timer, "shortest"): key = { $0.lasts }
            case (.timer, "soonest"), (.alarm, "soonest"), (.alarm, "earliest"), (.reminder, "soonest"), (.reminder, "earliest"):
                key = { $0.fireAt }
            case (.alarm, "latest"), (.reminder, "latest"): key = { $0.fireAt }; most = true
            default: key = nil
            }
            guard let key, listed.count >= 2 else { return .unclear }
            let values = listed.compactMap(key)
            guard values.count == listed.count, let best = most ? values.max() : values.min() else { return .unclear }
            let wins = listed.filter { key($0) == best }
            // Round 30: "the earliest" of alarms on different days may mean the soonest or the earliest hour. Only when
            // both read the same one does it pick; else she asks again.
            if kind != .timer, sup != "soonest", wins.count == 1 {
                let hours = listed.map { b -> Int in let (h, m) = clock.hourMinute(Date(timeIntervalSince1970: b.fireAt)); return h * 60 + m }
                let hourBest = most ? hours.max()! : hours.min()!
                let byHour = listed.indices.filter { hours[$0] == hourBest }.map { listed[$0] }
                guard byHour.count == 1, byHour[0].id == wins[0].id else {
                    return .again("\"the \(sup)\" could mean by the hour or by the day, and those are different ones")
                }
            }
            return wins.count == 1 ? .pick(wins) : .again("\(wins.count) of the ones I named are the \(sup)")
        }
        // NAME: "the one without a name": the only one she listed with none.
        if [["one", "without", "a", "name"], ["one", "with", "no", "name"], ["unnamed", "one"], ["one", "that", "has", "no", "name"],
            ["one", "with", "no", "label"], ["one", "without", "a", "label"]].contains(body) {
            let fits = listed.filter { ($0.name ?? "").isEmpty }
            return fits.count == 1 ? .pick(fits) : fits.isEmpty ? .notNamed : .again("\(fits.count) of the ones I named have no name")
        }
        // "whichever has <name> on it", "the one with <name> on it": only a NAME with nothing left over.
        for (open, close) in [(["whichever", "has"], ["on", "it"]), (["whichever", "one", "has"], ["on", "it"]),
                              (["one", "with"], ["on", "it"]), (["whichever", "says"], [String]()), (["one", "that", "says"], [String]())]
        where body.count > open.count + close.count && Array(body.prefix(open.count)) == open && Array(body.suffix(close.count)) == close {
            var name = Array(body[open.count..<(body.count - close.count)])
            if name.first == "the" { name.removeFirst() }
            let fits = listed.filter { nameWords($0.name ?? "") == name }
            if fits.count == 1 { return .pick(fits) }
            if fits.count > 1 { return .again("\(fits.count) of the ones I named are \(name.joined(separator: " "))") }
            return unclear(whole, listed, kind: kind)
        }
        let noun: Set<String> = [kind.rawValue, kind.rawValue + "s", "one", "ones"]
        body = Self.dropNoun(body, kind: kind)
        // "the one at 6", "the one on Thursday", "the one for tomorrow morning".
        if body.first == "one" {
            body.removeFirst()
            if let f = body.first, ["at", "on", "for", "from", "called", "named"].contains(f) { body.removeFirst() }
        }
        // A time or a day (and a part of it) she named, as the whole of it.
        if kind != .timer, !body.isEmpty {
            var t = Cursor(body)
            var p = Pick()
            while !t.done {
                if p.time == nil, let time = takeTime(&t) { p.time = time; continue }
                if takeDay(&t, &p, clock: clock) || takePart(&t, &p) { continue }
                // Round 28: "the 6am one tomorrow": "one" between a time and a day, never the last word.
                if p.time != nil || p.day != nil, t.peek == "one", t.i + 1 < t.w.count { t.i += 1; continue }
                // A word that joins a time and a day ("6am on thursday", "thursday at 6"), never the last word.
                let at = t.i
                if t.takeOne(["at", "on", "for"]) != nil, !t.done {
                    if p.time == nil, let time = takeTime(&t) { p.time = time; continue }
                    if takeDay(&t, &p, clock: clock) { continue }
                }
                t.i = at
                break
            }
            if t.done, p.time != nil || p.day != nil {
                let chosen = listed.filter { p.keeps($0, clock: clock) }
                return chosen.count == 1 ? .pick(chosen) : chosen.isEmpty ? .notNamed : .again("Those are \(chosen.count) of the ones I named")
            }
        }
        // A timer by its length, when exactly one she listed has it: "the 10 minute one" (round 24-c).
        if kind == .timer, !body.isEmpty, body.allSatisfy({ lengthWords.contains($0) || HandsReminder.number($0) != nil || $0.first?.isNumber == true }),
           let seconds = HandsTimer.seconds(in: body.joined(separator: " ")) {
            let fits = listed.filter { $0.lasts == seconds }
            return fits.count == 1 ? .pick(fits) : fits.isEmpty ? .notNamed : .again("\(fits.count) of the ones I named are that long")
        }
        // Names she listed, by their words, joined by "and": "the gym one and the run one"; "both" before or after two
        // names is the same two (round 28: "pasta and tea, both", "both the pasta and the tea").
        if kind != .reminder, !body.isEmpty {
            var named = body
            var saidBoth = false
            if named.first == "both", named.count > 1 { named.removeFirst(); saidBoth = true }
            for tail in [["both", "of", "them"], ["both"]] where named.count > tail.count && Array(named.suffix(tail.count)) == tail {
                named.removeLast(tail.count); saidBoth = true; break
            }
            if saidBoth, let f = named.first, ["the", "my"].contains(f) { named.removeFirst() }
            let groups = named.split(separator: "and").map { part -> [String] in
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
            if allNamed, !chosen.isEmpty, !saidBoth || chosen.count == 2 { return .pick(chosen) }
            // Round 28: a name she listed and then a time or a day: "the gym one tomorrow", "gym on wednesday".
            if !saidBoth, let picked = nameThenWhen(body, kind: kind, listed: listed, clock: clock) { return picked }
        }
        return unclear(whole, listed, kind: kind)
    }

    /// Round 28: a name she listed, then (after "one" / the noun) a time or a day, as the whole of it. nil: not that shape.
    static func nameThenWhen(_ body: [String], kind: HandsBooking.Kind, listed: [HandsBooking], clock: HandsClock) -> Answer? {
        guard kind != .timer else { return nil }
        let names = Set(listed.compactMap { b -> [String]? in let n = nameWords(b.name ?? ""); return n.isEmpty ? nil : n })
        for n in names.sorted(by: { $0.count > $1.count }) where body.count > n.count && Array(body.prefix(n.count)) == n {
            var t = Cursor(Array(body.dropFirst(n.count)))
            _ = t.takeOne(["one", kind.rawValue])
            _ = t.takeOne(["at", "on", "for", "from"])
            guard !t.done else { continue }
            var p = Pick()
            while !t.done {
                if p.time == nil, let time = takeTime(&t) { p.time = time; continue }
                if takeDay(&t, &p, clock: clock) || takePart(&t, &p) { continue }
                let at = t.i
                if t.takeOne(["at", "on", "for"]) != nil, !t.done {
                    if p.time == nil, let time = takeTime(&t) { p.time = time; continue }
                    if takeDay(&t, &p, clock: clock) { continue }
                }
                t.i = at
                break
            }
            guard t.done, p.time != nil || p.day != nil || p.part != nil else { continue }
            let chosen = listed.filter { nameWords($0.name ?? "") == n && p.keeps($0, clock: clock) }
            return chosen.count == 1 ? .pick(chosen) : chosen.isEmpty ? .notNamed : .again("Those are \(chosen.count) of the ones I named")
        }
        return nil
    }

    /// The body without its last "one" / "ones" / noun, when something is left.
    static func dropNoun(_ b: [String], kind: HandsBooking.Kind) -> [String] {
        guard let l = b.last, b.count > 1, [kind.rawValue, kind.rawValue + "s", "one", "ones"].contains(l) else { return b }
        return Array(b.dropLast())
    }

    /// Their words are an order to cancel this kind (Hands.intent).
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
    /// "number two") or with a cancel verb. Anything else, talk that happens to hold "first" or "gym" too, is not their
    /// answer: the turn goes its normal way.
    static func unclear(_ w: [String], _ listed: [HandsBooking], kind: HandsBooking.Kind) -> Answer {
        // Round 24-d: a re-ask is for a short answer that opens with its selector, not for talk that holds one later
        // on ("the first time I went there the first one was awful").
        let lead = w.prefix { fillers.contains($0) || leadIns.contains($0) || ["the", "my", "that", "get", "rid", "of", "turn", "off"].contains($0) }.count
        guard w.count <= 8 else { return .notMine }
        func opens(_ i: Int) -> Bool { i <= lead }
        let after: Set<String> = ["one", "ones", kind.rawValue, kind.rawValue + "s"]
        let verb = verbs.contains { v in w.count >= v.count && (0...(w.count - v.count)).contains { Array(w[$0..<$0 + v.count]) == v } }
        func choice(_ end: Int) -> Bool { verb || (end < w.count && after.contains(w[end])) }
        for (i, x) in w.enumerated() where opens(i) {
            if ordinalWords.contains(x) || ordinalDigits.contains(x) || ["last", "top", "bottom", "middle"].contains(x), choice(i + 1) { return .unclear }
            if x == "number", i + 1 < w.count, numberWords.contains(w[i + 1]) || Int(w[i + 1]) != nil { return .unclear }
            if ["both", "all"].contains(x) {
                let rest = Array(w[(i + 1)...].prefix(2))
                if verb || rest.isEmpty || rest == ["of", "them"] || rest == ["of", "those"] { return .unclear }
            }
        }
        // Round 28: shaped as a selection though it does not parse ("the noodle one", "the 25 one", "the earliest"
        // for a timer): a short answer that opens with "the" / "that" and ends with "one" or the noun, or opens with a
        // superlative. She asks again once rather than handing it to her mind.
        let core = Array(w.dropFirst(min(lead, w.count)))
        if w.count <= 5, !core.isEmpty, let l = w.last, after.contains(l), lead > 0 || ["the", "that"].contains(w.first ?? "") { return .unclear }
        if w.count <= 4, let f = core.first, superlatives.contains(f) { return .unclear }
        for b in listed {
            let n = nameWords(b.name ?? "")
            guard !n.isEmpty, n.count <= w.count else { continue }
            for i in 0...(w.count - n.count) where opens(i) && Array(w[i..<i + n.count]) == n && choice(i + n.count) { return .unclear }
        }
        return .notMine
    }
}
