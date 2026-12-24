import Foundation

// ask-right step 6 (the lead, from a typed conversation on the phone): a question about something she did is a
// question. "did you set the alarm", "did u add the alarm 8am tomorrow", "is it set", "did it work", "show me where
// you made the alarm" are answered from the record of what her hands did (the ledger, their lists), with the time and
// where it lives. Never by booking again, and never by her mind alone.
//
// Read by structure, over the turn's own words: how the turn opens (did you / have you / is it / did it / where /
// show me where / are you sure), then a verb of making, then what it is about (an alarm, a timer, a reminder, a list,
// a message, or "it"). Nothing here books, cancels or changes anything: the reply has no action, and what she offers
// is done only on their yes in the next turn (HandsAfter).

public enum HandsDid {
    public enum About: String, Sendable, Equatable { case alarm, timer, reminder, list, message, event, it }

    public struct Ask: Sendable, Equatable {
        public var about: About
        /// They asked where it is ("show me where…", "I can't find it in the Clock app").
        public var wheres = false
    }

    static let maxWords = 26
    /// A clause that opens with one of these is an order of its own ("did you set the alarm? set another for 9am").
    static let orderOpeners: Set<String> = ["set", "add", "make", "start", "create", "put", "remind", "wake", "cancel", "change", "move",
                                            "delete", "remove", "book", "schedule"]

    static let leadFillers: Set<String> = ["hey", "hi", "ok", "okay", "so", "wait", "um", "uh", "hmm", "amika", "and", "but", "sorry",
                                           "well", "oh", "yo", "btw", "also", "lol", "pls", "please", "just", "quick", "question",
                                           "checking", "hold", "on", "thanks", "thank", "cool", "great", "nice", "alright", "hm", "er"]
    static let adverbs: Set<String> = ["already", "actually", "really", "just", "even", "finally", "successfully", "definitely",
                                       "maybe", "still", "all", "now", "properly", "correctly", "been", "being", "getting", "yet",
                                       "not", "got", "get", "indeed", "truly", "for", "sure", "like", "then"]
    /// Verbs of making a booking, in the forms a question uses.
    static let makes: Set<String> = ["set", "setup", "add", "added", "make", "made", "do", "did", "done", "create", "created", "book",
                                     "booked", "schedule", "scheduled", "put", "start", "started", "save", "saved", "finish", "finished",
                                     "sort", "sorted", "handle", "handled", "record", "recorded", "log", "logged", "place", "placed",
                                     "arrange", "arranged", "enter", "entered", "note", "noted", "take", "took", "taken"]
    static let pastMakes: Set<String> = ["set", "added", "made", "did", "done", "created", "booked", "scheduled", "put", "started",
                                         "saved", "sorted", "handled", "recorded", "logged", "entered", "noted"]
    static let sends: Set<String> = ["send", "sent", "text", "texted", "message", "messaged"]
    static let states: Set<String> = ["set", "on", "done", "saved", "added", "booked", "running", "going", "scheduled", "active",
                                      "ready", "sorted", "made", "created", "started", "in", "there", "working", "ticking",
                                      "counting", "live", "up", "good"]
    static let worked: Set<String> = ["work", "worked", "save", "take", "stick", "happen", "set", "register", "record", "book",
                                      "add", "go", "get", "start", "went"]
    static let pronouns: Set<String> = ["it", "that", "this", "them", "those", "these", "one", "everything", "they"]
    static let timeWords: Set<String> = ["at", "for", "on", "in", "the", "a", "an", "my", "that", "this", "your", "am", "pm", "a.m", "p.m",
                                         "tomorrow", "tmrw", "tmr", "today", "tonight", "morning", "evening", "afternoon", "night",
                                         "noon", "midnight", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday",
                                         "sunday", "minute", "minutes", "min", "mins", "hour", "hours", "hr", "hrs", "second",
                                         "seconds", "sec", "secs", "half", "past", "quarter", "to", "oclock", "o'clock", "next",
                                         "later", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
                                         "eleven", "twelve", "fifteen", "twenty", "thirty", "forty", "fifty", "of", "clock"]
    static let kinds: [String: About] = [
        "alarm": .alarm, "alarms": .alarm, "alram": .alarm, "alarn": .alarm, "alrm": .alarm, "alaram": .alarm, "alarmm": .alarm,
        "timer": .timer, "timers": .timer, "timmer": .timer, "tiemr": .timer, "timr": .timer, "countdown": .timer,
        "reminder": .reminder, "reminders": .reminder, "remider": .reminder, "remindr": .reminder, "reminer": .reminder,
        "remainder": .reminder, "rminder": .reminder, "remimder": .reminder, "remnder": .reminder,
        "list": .list, "message": .message, "msg": .message, "sms": .message,
        "event": .event, "appointment": .event, "appt": .event, "meeting": .event, "calendar": .event,
    ]
    static let notKinds: Set<String> = ["time", "times", "timed", "tiger", "timber", "tamer", "alarmed", "tier", "remained"]

    /// The kind a word names, typos of one letter included for the three the ledger keeps.
    static func kind(_ w: String) -> About? {
        if let k = kinds[w] { return k }
        guard w.count >= 5, !notKinds.contains(w) else { return nil }
        for (word, k) in [("alarm", About.alarm), ("timer", .timer), ("reminder", .reminder), ("alarms", .alarm), ("timers", .timer), ("reminders", .reminder)]
        where abs(word.count - w.count) <= 1 && oneEdit(word, w) { return k }
        return nil
    }

    static func oneEditOf(_ w: String, _ words: [String]) -> Bool {
        w.count >= 4 && words.contains { abs($0.count - w.count) <= 1 && oneEdit($0, w) }
    }

    /// A verb of making, one-letter typos of the longer ones included ("did you strat it").
    static func makes(_ w: String) -> Bool {
        makes.contains(w) || oneEditOf(w, ["start", "create", "added", "saved", "booked", "started", "created", "schedule", "scheduled"])
    }

    /// One letter changed, added, dropped or two swapped.
    static func oneEdit(_ a: String, _ b: String) -> Bool {
        let x = Array(a), y = Array(b)
        if x.count == y.count {
            let diff = x.indices.filter { x[$0] != y[$0] }
            return diff.count == 1 || (diff.count == 2 && diff[1] == diff[0] + 1 && x[diff[0]] == y[diff[1]] && x[diff[1]] == y[diff[0]])
        }
        let (long, short) = x.count > y.count ? (x, y) : (y, x)
        guard long.count == short.count + 1 else { return false }
        var i = 0
        while i < short.count, long[i] == short[i] { i += 1 }
        return Array(long[(i + 1)...]) == Array(short[i...])
    }

    static let split: [String: [String]] = [
        "u": ["you"], "ya": ["you"], "yu": ["you"], "yuo": ["you"], "yoy": ["you"], "yiu": ["you"], "yoi": ["you"], "oyu": ["you"], "ur": ["your"], "r": ["are"], "didnt": ["did"], "didn't": ["did"], "did'nt": ["did"],
        "havent": ["have"], "haven't": ["have"], "hasnt": ["has"], "hasn't": ["has"], "isnt": ["is", "not"], "isn't": ["is", "not"],
        "wasnt": ["was", "not"], "wasn't": ["was", "not"], "arent": ["are", "not"], "aren't": ["are", "not"],
        "wheres": ["where", "is"], "where's": ["where", "is"], "whered": ["where", "did"], "where'd": ["where", "did"],
        "its": ["it", "is"], "it's": ["it", "is"], "thats": ["that", "is"], "that's": ["that", "is"],
        "youve": ["you", "have"], "you've": ["you", "have"], "cant": ["cant"], "can't": ["cant"], "cannot": ["cant"],
        "dont": ["dont"], "don't": ["dont"], "doesnt": ["dont"], "doesn't": ["dont"], "theres": ["there", "is"], "there's": ["there", "is"],
        "dd": ["did"], "di": ["did"], "hav": ["have"], "wher": ["where"], "were": ["were"], "sho": ["show"], "shw": ["show"],
        "doublecheck": ["double", "check"], "im": ["i", "am"], "i'm": ["i", "am"], "whats": ["what", "is"], "what's": ["what", "is"],
    ]

    static func words(_ clause: String) -> [String] {
        MemoryRules.straight(clause).lowercased().replacingOccurrences(of: "’", with: "'")
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'.:")).inverted)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".:'")) }
            .filter { !$0.isEmpty }
            .flatMap { split[$0] ?? [$0] }
    }

    /// What a turn asks about something she did, or nil: it is no such question, or it carries an order of its own
    /// (which the rules then read as before).
    public static func asked(_ text: String) -> Ask? {
        let flat = MemoryRules.straight(text)
        guard words(flat).count <= maxWords else { return nil }
        let clauses = flat.components(separatedBy: CharacterSet(charactersIn: ".?!;\n")).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        var found: Ask?
        for clause in clauses {
            let asksMark = flat.range(of: clause).map { flat[$0.upperBound...].first == "?" } ?? false
            if let ask = one(words(clause), marked: asksMark) {
                // the first that names what it is about wins; "it" gives way to a kind said in another clause
                if found == nil || found?.about == .it { found = Ask(about: ask.about, wheres: ask.wheres || found?.wheres == true) }
                else if ask.wheres { found?.wheres = true }
                continue
            }
            // another clause that is an order of its own: the turn is that order, read as before
            var opens = words(clause)
            while let f = opens.first, opens.count > 1, leadFillers.contains(f) || ["if", "not", "then", "now"].contains(f) { opens.removeFirst() }
            if orderOpeners.contains(opens.first ?? "") { return nil }
            if Hands.ruledOrders(SpokenForms.canon(clause)) != nil { return nil }
        }
        return found
    }

    /// The intent that carries a question to Hands.reply: the read of that kind. "it" needs the turn before (HandsSlot).
    public static func intent(_ about: About) -> HandsIntent? {
        switch about {
        case .alarm: .listAlarms
        case .timer: .listTimers
        case .reminder: .listReminders
        case .list: .listRead
        case .message: .compose
        case .event: .calendar
        case .it: nil
        }
    }

    public static func intent(_ kind: HandsBooking.Kind) -> HandsIntent {
        switch kind {
        case .alarm: .listAlarms
        case .timer: .listTimers
        case .reminder: .listReminders
        }
    }

    /// What the words from `i` on are about: the first kind named, else a pronoun that opens them.
    static func object(_ w: [String], from i: Int) -> About? {
        guard i <= w.count else { return nil }
        let rest = Array(w[i...])
        if rest.contains("email") || rest.contains("mail") || rest.contains("emails") { return nil }
        for (n, word) in rest.enumerated() {
            // "the text" is a message; "text" alone is too often a verb
            if word == "text" || word == "texts", n > 0, ["the", "that", "my", "a", "this"].contains(rest[n - 1]) { return .message }
            if let k = kind(word) { return k }
        }
        var j = 0
        while j < rest.count, ["the", "all", "of", "up"].contains(rest[j]) { j += 1 }
        if j < rest.count, pronouns.contains(rest[j]) { return .it }
        if rest.starts(with: ["what", "i"]) || rest.starts(with: ["as", "i"]) || rest.starts(with: ["like", "i"]) { return .it }
        if rest.first == "thing" || (rest.count > 1 && rest[1] == "thing") { return .it }
        return nil
    }

    /// One clause as a question about something done, or nil.
    static func one(_ all: [String], marked: Bool) -> Ask? {
        var w = all
        while let f = w.first, w.count > 1, leadFillers.contains(f) { w.removeFirst() }
        // "can you / could you / please" before a show or a check
        for lead in [["can", "you"], ["could", "you"], ["would", "you"], ["will", "you"], ["can", "i"], ["could", "i"], ["let", "me"],
                     ["please"], ["i", "want", "to"], ["i", "wanna"], ["i", "need", "to"]] where w.starts(with: lead) && w.count > lead.count {
            let rest = Array(w[lead.count...])
            if let ask = shows(rest) ?? checks(rest) { return ask }
            if lead == ["can", "i"] || lead == ["let", "me"] || lead == ["could", "i"], let ask = shows(["show", "me"] + rest.dropFirst()), rest.first == "see" { return ask }
        }
        if let ask = shows(w) ?? checks(w) ?? clockApp(w) { return ask }
        guard w.count >= 2 else {
            return marked && ["set", "done", "sorted", "saved", "added"].contains(w.first ?? "") ? Ask(about: .it) : nil
        }
        func skip(_ i: Int, _ set: Set<String>) -> Int {
            var j = i
            while j < w.count, set.contains(w[j]) { j += 1 }
            return j
        }
        // "it's set?", "so it is set then", "that went through?": the statement asked as a question
        if pronouns.contains(w[0]), w.count >= 2, marked || all.first == "so" || ["then", "right", "yeah", "yes"].contains(w.last ?? "") {
            if ["is", "was", "got", "went", "worked", "saved"].contains(w[1]) {
                let rest = w[1] == "is" || w[1] == "was" || w[1] == "got" ? Array(w[2...]) : Array(w[1...])
                if let f = rest.first(where: { !adverbs.contains($0) }), states.contains(f) || worked.contains(f) { return Ask(about: .it) }
            }
        }
        let youAsked = ["did", "have", "had", "do"].contains(w[0]) && w[1] == "you"
        switch youAsked ? "did you" : w[0] {
        case "did you":
            if w[0] == "do", !(w.count > 2 && ["have", "got"].contains(w[2])) { return nil }
            var i = 2
            // "did you remember to set", "did you manage to add", "did you go ahead and set", "have you got it set"
            while i < w.count, adverbs.contains(w[i]) || ["remember", "remembered", "manage", "managed", "to", "go", "ahead", "and", "have", "end", "up"].contains(w[i]) {
                if w[i] == "get" || w[i] == "got" || w[i] == "have", i + 1 < w.count, !adverbs.contains(w[i + 1]), !makes.contains(w[i + 1]), w[i + 1] != "to" { break }
                i += 1
            }
            guard i < w.count, !w[2..<i].contains("ever") else { return nil }
            if w[i] == "remind", i + 1 < w.count, w[i + 1] == "me" { return Ask(about: .reminder) }
            if sends.contains(w[i]) {
                if w[(i + 1)...].contains(where: { ["email", "mail", "emails"].contains($0) }) { return nil }
                let about = object(w, from: i + 1)
                if about == .it { return Ask(about: .it) }
                return i + 1 < w.count ? Ask(about: .message) : nil
            }
            // "have you got an alarm set", "did you get it set"
            if ["get", "got", "have"].contains(w[i]), let about = object(w, from: i + 1), w[(i + 1)...].contains(where: states.contains) || about != .it {
                return Ask(about: about)
            }
            guard makes(w[i]), !(i + 1 < w.count && ["off", "out", "aside", "down"].contains(w[i + 1])) else { return nil }
            guard let about = object(w, from: i + 1) else { return nil }
            // "did you add milk to the shopping list" is about the list; "did you add the list alarm"? the first kind stands
            return Ask(about: about)
        case "you":
            // "you set the alarm right?", "you did it?", "so you added it then"
            var i = skip(1, adverbs.union(["have"]))
            if i + 1 < w.count, w[i] == "did", makes(w[i + 1]) { i += 1 }
            guard i < w.count, pastMakes.contains(w[i]) || makes(w[i]) && w[i - 1] == "did", let about = object(w, from: i + 1) else { return nil }
            let tail: Set<String> = ["right", "yeah", "yes", "correct", "ok", "okay", "huh", "no", "then", "already", "yet"]
            return marked || tail.contains(w.last ?? "") ? Ask(about: about) : nil
        case "is", "are", "was", "were", "has", "have", "did", "does", "will":
            // the subject: "it", "there an alarm", "the 8am alarm", "my pasta timer"
            var about: About?
            var end = 1
            if pronouns.contains(w[1]) {
                about = .it
                end = 2
            } else if w[1] == "there", w.count > 2 {
                guard let at = w[2...].firstIndex(where: { kind($0) != nil }), at <= 6, w[0] != "did" else { return nil }
                return Ask(about: kind(w[at])!)
            } else if ["the", "my", "that", "your", "our", "this", "an", "a"].contains(w[1]) {
                guard let at = w[2...].firstIndex(where: { kind($0) != nil }), at <= 5 else { return nil }
                about = kind(w[at])
                end = at + 1
            } else if let k = kind(w[1]) {
                about = k
                end = 2
            }
            guard let about else { return nil }
            let i = skip(end, adverbs.union(timeWords).subtracting(["to", "on", "in", "up", "get", "got"]))
            guard i < w.count else { return nil }
            if w[0] == "did" || w[0] == "does" || w[0] == "will" {
                // "did it work", "did that go through", "did the alarm get set", "will it ring"
                let ok = worked.union(["ring", "sound", "fire", "show", "appear", "save"])
                guard ok.contains(w[i]) || oneEditOf(w[i], ["start", "work", "save"]) else { return nil }
                if w[0] == "will", !["ring", "sound", "fire", "work", "go"].contains(w[i]) { return nil }
                return Ask(about: about)
            }
            // "is it ok to set…", "is it possible…", "is it time…" are no question about what is set
            guard states.contains(w[i]) else { return nil }
            if i + 1 < w.count, w[i + 1] == "to", w[i] != "set" { return nil }
            // "is it done cooking", "is it on the table": about "it", only what a question of this kind ends with may follow
            let tails = adverbs.union(timeWords).union(["right", "ok", "okay", "me", "up", "correctly", "or", "what", "please", "though", "tho"])
            if about == .it, !w[(i + 1)...].allSatisfy({ tails.contains($0) || $0.first?.isNumber == true }) { return nil }
            return Ask(about: about)
        case "all":
            // "all set?", "all done then"
            return w.count <= 4 && ["set", "done", "sorted", "good"].contains(w[1]) && (marked || w.count == 2) ? Ask(about: .it) : nil
        default:
            return nil
        }
    }

    /// "show me where you made the alarm", "where is it", "where did you put the reminder", "where can I see my
    /// alarms", "how do I find the timer", "I can't find the alarm". A plain "show me my alarms" is the list's own.
    static func shows(_ w: [String]) -> Ask? {
        guard let first = w.first else { return nil }
        func about(_ i: Int) -> Ask? { object(w, from: i).map { Ask(about: $0, wheres: true) } }
        if first == "where" {
            guard w.count >= 3, ["is", "are", "did", "can", "do", "does", "would", "will", "was", "have", "has"].contains(w[1]) else { return nil }
            // "where is it", "where is the alarm", "where did you put it", "where can i see the alarm"
            var i = 2
            while i < w.count, ["you", "i", "we", "put", "see", "find", "check", "look", "view", "go", "to", "show", "up", "live", "at", "saved",
                                "kept", "stored", "been", "gone", "end"].contains(w[i]) || makes.contains(w[i]) { i += 1 }
            return about(i) ?? (w[2...].contains(where: { kind($0) != nil }) ? about(2) : nil)
        }
        let showLeads = [["show", "me"], ["show"], ["tell", "me"], ["point", "me", "to"], ["take", "me", "to"]]
        for lead in showLeads where w.starts(with: lead) && w.count > lead.count {
            let rest = Array(w[lead.count...])
            if let at = rest.firstIndex(of: "where") { return object(rest, from: at + 1).map { Ask(about: $0, wheres: true) } ?? object(rest, from: 0).map { Ask(about: $0, wheres: true) } }
            if rest.count <= 3, let f = rest.first, ["it", "that", "them"].contains(f), lead != ["tell", "me"] { return Ask(about: .it, wheres: true) }
            // "show me the alarm you set", "show me what you did"
            if let you = rest.firstIndex(of: "you"), you + 1 < rest.count, pastMakes.contains(rest[you + 1]) || rest[you + 1] == "just" {
                if let k = rest[..<you].compactMap({ kind($0) }).first { return Ask(about: k, wheres: true) }
                if rest.first == "what" { return Ask(about: .it, wheres: true) }
            }
            return nil
        }
        // "how do I see the alarm", "how can I check it", "I can't find the alarm", "I don't see it"
        for lead in [["how", "do", "i"], ["how", "can", "i"], ["how", "would", "i"], ["i", "cant"], ["i", "dont"], ["i", "cant", "seem", "to"],
                     ["why", "cant", "i"], ["why", "dont", "i"], ["i", "do", "not"], ["i", "can", "not"]] where w.starts(with: lead) && w.count > lead.count + 1 {
            guard ["see", "find", "check", "view", "look"].contains(w[lead.count]) else { continue }
            var i = lead.count + 1
            while i < w.count, ["at", "for", "up", "where", "if", "whether"].contains(w[i]) { i += 1 }
            return about(i)
        }
        return nil
    }

    /// "are you sure you set it", "double check the alarm is set", "confirm you added the reminder", "make sure the
    /// alarm is set". "make sure you set an alarm for 6" is an order, read as before.
    static func checks(_ w: [String]) -> Ask? {
        let leads = [["are", "you", "sure"], ["you", "sure"], ["double", "check"], ["confirm"], ["verify"], ["make", "sure"], ["check"],
                     ["tell", "me"], ["i", "need", "to", "know"], ["i", "wanna", "know"], ["i", "want", "to", "know"], ["do", "you", "know"]]
        for lead in leads where w.starts(with: lead) && w.count > lead.count {
            var rest = Array(w[lead.count...])
            // "double check it for me", "confirm that went in", "are you sure about that"
            if rest.first == "about", rest.count > 1 { rest.removeFirst() }
            if let f = rest.first, pronouns.contains(f), lead != ["check"], lead != ["tell", "me"], lead != ["make", "sure"] || rest.count > 1,
               rest.count == 1 || ["for", "went", "got", "is", "was", "saved", "worked", "has", "did", "again", "please", "too", "then", "one"].contains(rest[1]) {
                return Ask(about: .it)
            }
            while let f = rest.first, ["that", "if", "whether", "for", "me", "again", "please"].contains(f) { rest.removeFirst() }
            guard let f = rest.first else { return nil }
            if f == "you" {
                guard lead != ["make", "sure"], rest.count > 1 else { return nil }
                var i = 1
                while i + 1 < rest.count, adverbs.contains(rest[i]) || (["have", "did"].contains(rest[i]) && makes(rest[i + 1])) { i += 1 }
                guard i < rest.count, makes(rest[i]) else { return nil }
                return object(rest, from: i + 1).map { Ask(about: $0) }
            }
            // "…it is set", "…the alarm got saved", "…the alarm is on for 8"
            if let ask = one(["is"] + rest.filter { !["is", "was", "got", "are", "has", "been"].contains($0) }, marked: true) { return ask }
            // "confirm the alarm", "double check my reminder"
            if lead == ["confirm"] || lead == ["double", "check"] || lead == ["are", "you", "sure"] || lead == ["verify"],
               let k = rest.prefix(5).compactMap({ kind($0) }).first { return Ask(about: k) }
            return nil
        }
        return nil
    }

    /// "it's not in my clock app", "why isn't the alarm in the clock app", "there's nothing in my clock app": the
    /// question of where her alarm lives.
    static func clockApp(_ w: [String]) -> Ask? {
        guard let c = w.firstIndex(of: "clock"), c > 0 else { return nil }
        let before = w[..<c]
        guard before.contains(where: { ["not", "cant", "dont", "no", "nothing", "why", "where", "isnt", "nowhere", "missing"].contains($0) }),
              !before.contains(where: { ["put", "add", "set", "make", "create"].contains($0) }) || before.contains("you") else { return nil }
        let k = w.compactMap { kind($0) }.first
        return Ask(about: k == .timer ? .timer : .alarm, wheres: true)
    }

    // MARK: her answer

    static func lives(_ kind: HandsBooking.Kind, many: Bool = false) -> String {
        switch kind {
        case .alarm: many ? "They ring from Amika on this phone, not the Clock app." : "It rings from Amika on this phone, not the Clock app."
        case .timer: many ? "They run in Amika, not the Clock app." : "It runs in Amika, not the Clock app."
        case .reminder: many ? "They come as notifications from Amika, not the Reminders app." : "It comes as a notification from Amika, not the Reminders app."
        }
    }

    static func howToHear(_ kind: HandsBooking.Kind) -> String {
        switch kind {
        case .alarm: "Ask me \"what alarms are set\" any time to hear them."
        case .timer: "Ask me \"how long is left\" any time."
        case .reminder: "Ask me \"what reminders do I have\" any time to hear them."
        }
    }

    /// The clause her first alarm's confirmation carries (step 6, item 3).
    public static let alarmHome = "It rings from Amika, not the Clock app. Ask \"what alarms are set\" to hear them."

    public static let messageLine = "I don't send messages myself: I open the message for you and you press send, so I can't see whether it went."

    static let kindWords: Set<String> = ["alarm", "timer", "reminder", "set", "add", "added", "make", "made", "did", "you", "the", "my", "a",
                                         "an", "for", "to", "it", "that", "is", "me", "about", "have", "where", "show", "remind", "at", "on",
                                         "in", "of", "i", "asked", "like", "as", "and", "one", "this", "your", "are", "was", "there", "yet",
                                         "already", "right", "please", "do", "can", "see", "find", "put", "create", "created", "saved"]

    /// Her answer from the record. `kind`: what it is about (for "it", the kind of what she just booked). No action,
    /// ever; `offers` is what she said she can set, done only on their yes.
    static func reply(_ ask: Ask, kind: HandsBooking.Kind, said: String, clock: HandsClock, ledger: HandsLedger, id: String) -> HandsReply {
        let pending = ledger.pending(kind, now: clock.now)
        let w = words(said)
        // what the question itself names: a time (alarm), a length or a name (timer), words of the thing (reminder)
        var wanted: HandsBooking?
        var matched = pending
        var named = false
        switch kind {
        case .alarm:
            if case .book(let b)? = HandsSaidTimes.checked(HandsTimer.alarm(said, clock: clock, id: id), said: said, clock: clock).actions.first {
                let when = HandsTimer.spokenWhen(Date(timeIntervalSince1970: b.fireAt), clock: clock)
                    .replacingOccurrences(of: #"^(?:at|on) "#, with: "", options: .regularExpression)
                if case .book(let clean)? = HandsTimer.alarm("set an alarm for \(when)", clock: clock, id: id).actions.first, abs(clean.fireAt - b.fireAt) < 60 {
                    wanted = clean
                    named = true
                    matched = pending.filter { abs($0.fireAt - b.fireAt) < 60 }
                }
            }
        case .timer:
            if let secs = HandsTimer.seconds(in: said) {
                named = true
                matched = pending.filter { $0.lasts == secs }
                if case .book(let clean)? = HandsTimer.timer("set a timer for \(HandsTimer.spokenDuration(secs))", clock: clock, id: id).actions.first { wanted = clean }
            } else if let by = pending.filter({ b in b.name.map { w.contains($0.lowercased()) } ?? false }).nonEmpty {
                matched = by
            }
        case .reminder:
            let content = Set(w.filter { !kindWords.contains($0) && !timeWords.contains($0) && $0.count > 2 })
            if let by = pending.filter({ b in !content.isDisjoint(with: Set(words(b.text))) }).nonEmpty { matched = by }
        }
        var out: HandsReply
        if pending.isEmpty {
            var line: String
            switch kind {
            case .alarm: line = "No, I have no alarm set right now."
            case .timer: line = "No, there's no timer running right now."
            case .reminder: line = "No, I have no reminder set right now."
            }
            if let wanted {
                line += " Want me to set \(kind == .timer ? "one" : "one") for \(offerWhen(wanted, clock: clock))?"
            } else {
                switch kind {
                case .alarm: line += " Tell me the time and I'll set one."
                case .timer: line += " Tell me how long and I'll start one."
                case .reminder: line += " Tell me what and when, and I'll set it."
                }
            }
            out = HandsReply(text: line, undoable: false)
            out.offers = wanted
        } else if named, matched.isEmpty {
            var line = "Not for \(wanted.map { offerWhen($0, clock: clock) } ?? "that"). " + HandsTimer.list(pending, clock: clock)
            if let wanted { line += " Want me to set one for \(offerWhen(wanted, clock: clock)) too?" }
            out = HandsReply(text: line, undoable: false)
            out.offers = wanted
        } else {
            var line = "Yes. " + HandsTimer.list(matched, clock: clock) + " " + lives(kind, many: matched.count > 1)
            if ask.wheres { line += " I can't open a screen for it, but you can ask me. " + howToHear(kind) }
            out = HandsReply(text: line, undoable: false)
        }
        return out
    }

    /// Step 6, item 2: the same alarm or timer asked twice is one. A second order for the same time (an alarm), or
    /// for the same length and name inside two minutes (a timer), books nothing and says it is already set. "Another",
    /// "a second", "one more" say they want two.
    static let another = HandsPattern(#"\b(?:another|second|one more|also|too|extra|as well|2nd|two|both|new|again)\b"#)
    static let sameTimerFor: TimeInterval = 120

    static func once(_ reply: HandsReply, said: String, pending: [HandsBooking], clock: HandsClock) -> HandsReply {
        guard reply.actions.count == 1, case .book(let b) = reply.actions[0], !another.matches(said) else { return reply }
        switch b.kind {
        case .alarm:
            guard let same = pending.first(where: { abs($0.fireAt - b.fireAt) < 60 && $0.name == b.name }) else { return reply }
            let line = HandsTimer.list([same], clock: clock).replacingOccurrences(of: " is set for ", with: " is already set for ")
            return HandsReply(text: line + " I didn't add a second one.", undoable: false)
        case .timer:
            guard let lasts = b.lasts, let same = pending.first(where: {
                $0.lasts == lasts && $0.name == b.name && abs(($0.fireAt - lasts) - clock.now.timeIntervalSince1970) <= sameTimerFor
            }) else { return reply }
            return HandsReply(text: "That timer is already running: " + HandsTimer.list([same], clock: clock)
                              + " Say \"another timer\" with the length if you want a second one.", undoable: false)
        case .reminder: return reply
        }
    }

    static func offerWhen(_ b: HandsBooking, clock: HandsClock) -> String {
        if b.kind == .timer, let lasts = b.lasts { return HandsTimer.spokenDuration(lasts) }
        return HandsTimer.spokenWhen(Date(timeIntervalSince1970: b.fireAt), clock: clock)
            .replacingOccurrences(of: #"^(?:at|on) "#, with: "", options: .regularExpression)
    }

    /// "did you add milk to the shopping list": from the list itself.
    static func listReply(_ said: String, source: (any HandsListSource)?) -> HandsReply? {
        guard let source else { return nil }
        let w = words(said)
        let all = source.lists()
        guard let (name, items) = all.first(where: { w.contains($0.key.lowercased()) || $0.key.lowercased().split(separator: " ").allSatisfy { w.contains(String($0)) } })
                ?? (all.count == 1 ? all.first : nil) else {
            return HandsReply(text: all.isEmpty ? "No, you have no lists with me yet. Tell me what to add and to which list." : "I'm not sure which list you mean. You have: \(all.keys.sorted().joined(separator: ", ")).", undoable: false)
        }
        let on = items.filter { item in words(item).allSatisfy { w.contains($0) } }
        if !on.isEmpty { return HandsReply(text: "Yes, \(on.joined(separator: " and ")) \(on.count == 1 ? "is" : "are") on your \(name) list.", undoable: false) }
        let shown = items.isEmpty ? "It's empty." : "It has: \(items.joined(separator: ", "))."
        return HandsReply(text: "I don't see that on your \(name) list. \(shown) Tell me what to add and I will.", undoable: false)
    }
}

private extension Array {
    var nonEmpty: [Element]? { isEmpty ? nil : self }
}
