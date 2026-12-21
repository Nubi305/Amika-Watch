import Foundation

// docs/briefs/real-tasks.md, step 2: spoken and typed forms read as the plain words her hands' rules know. The same
// function as the Bridge's bridge/spoken_forms.py `canon` (vectors: amika-watch-bridge/tools/gen_hands_vectors.py,
// hands_vectors.json `spoken_forms`), so the two ports read a turn alike. Classes, never single sentences: chat
// shorthand (a closed table), a one-letter typo of one of the hands' own order words (never an English word of its
// own: "cancer" is never "cancel"), lengths said as fractions, and an indirect reminder order at the start of the turn
// read as "remind me…" ("I need to remember to…" only with a time in it: without one it is their own talk).
// The crisis vet still reads their own words too (Hands.reply): this adds no way past it.

public enum SpokenForms {
    static let shorthand: [String: String] = [
        "tmrw": "tomorrow", "tmr": "tomorrow", "tmrow": "tomorrow", "tmw": "tomorrow", "2moro": "tomorrow",
        "2morrow": "tomorrow", "2mrw": "tomorrow", "tomoz": "tomorrow",
        "tonite": "tonight", "2nite": "tonight", "2night": "tonight",
        "pls": "please", "plz": "please", "plss": "please", "plez": "please",
        "rn": "right now", "wats": "what's", "wuts": "what's", "whats": "what's", "wat": "what", "u": "you", "ur": "your", "wkae": "wake", "waek": "wake",
    ]
    static let orderWords = ["remind", "reminder", "reminders", "alarm", "alarms", "timer", "timers", "tomorrow", "tonight",
                             "calendar", "cancel", "minutes", "nearest", "directions"]
    static let realWords: Set<String> = [
        "reminds", "reminded", "remains", "rewind", "remand", "timed", "times", "timber", "timely", "tamer", "tiger",
        "alarmed", "cancer", "cancels", "canceled", "candor", "calendars", "minuets", "minute", "mutes", "tonights",
        "torment", "rewinds", "reminding", "mitten", "taller", "tower", "time", "remain", "romance", "neatest", "direction",
    ]

    /// One letter added, dropped or changed, or two next to each other swapped.
    static func oneEdit(_ x: [Character], _ y: [Character]) -> Bool {
        if x == y || abs(x.count - y.count) > 1 { return false }
        if x.count == y.count {
            let diff = x.indices.filter { x[$0] != y[$0] }
            if diff.count == 1 { return true }
            return diff.count == 2 && diff[1] == diff[0] + 1 && x[diff[0]] == y[diff[1]] && x[diff[1]] == y[diff[0]]
        }
        let (a, b) = x.count < y.count ? (x, y) : (y, x)
        var i = 0
        while i < a.count, a[i] == b[i] { i += 1 }
        return Array(a[i...]) == Array(b[(i + 1)...])
    }

    static func word(_ w: String) -> String {
        let low = w.lowercased()
        if let short = shorthand[low] { return short }
        guard low.count >= 4, low.allSatisfy({ $0.isASCII && $0.isLetter }), !realWords.contains(low),
              !orderWords.contains(low) else { return w }
        let chars = Array(low)
        for word in orderWords where chars.first == word.first && oneEdit(chars, Array(word)) && (chars.count >= 5 || word.count == 5) {
            return word
        }
        return w
    }

    static let fractions: [(HandsPattern, String)] = [
        (HandsPattern(#"\b(?:an|one) hour and a half\b|\b(?:an|one) and a half hours?\b"#), "90 minutes"),
        (HandsPattern(#"\btwo hours and a half\b|\btwo and a half hours\b"#), "150 minutes"),
        (HandsPattern(#"\bthree hours and a half\b|\bthree and a half hours\b"#), "210 minutes"),
        (HandsPattern(#"\b(?:a|one) quarter of an hour\b|\bquarter of an hour\b"#), "15 minutes"),
        (HandsPattern(#"\bthree quarters of an hour\b"#), "45 minutes"),
    ]
    /// Review-48 re-check: the same with digits ("2 and a half hours", "3 hours and a half"): spoken_forms._DIGIT_HALVES.
    static let digitHalves = HandsPattern(#"\b(\d{1,2})\s+(?:hours?|hrs?)\s+and\s+a\s+half\b|\b(\d{1,2})\s+and\s+a\s+half\s+(?:hours?|hrs?)\b"#)
    static let lead = #"^(\W*(?:(?:hey|hi|ok|okay|so|and|also|just|amika|um|uh|oh|well|now|alright|right)\b\W*)*)"#
    static let ask = #"(?:(?:can|could|would|will) you\s+)?(?:please\s+)?"#
    static let time = HandsPattern(
        #"\b(?:at|by|in)\s+(?:\d|an?\b|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty"#
        + #"|forty|half|noon|midday|midnight)|\b(?:tomorrow|tonight|today)\b|\bthis (?:morning|afternoon|evening)\b"#
        + #"|\b\d{1,2}(?::\d{2})?\s*[ap]\.?m\b|\b(?:on )?(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#)
    /// (pattern, keeps the "to"/"about" group, needs a time in what follows)
    static let openers: [(HandsPattern, Bool, Bool)] = [
        (HandsPattern(lead + ask + #"(?:don'?t|do not) let me forget\s+(to|about)\s+(.+)$"#), true, false),
        (HandsPattern(lead + ask + #"make sure (?:that )?i (?:remember|don'?t forget|do not forget)\s+(to|about)\s+(.+)$"#), true, false),
        (HandsPattern(lead + ask + #"(?:give|send) me a (?:nudge|ping|shout|heads[- ]up|buzz)\s+(.+)$"#), false, false),
        (HandsPattern(lead + ask + #"(?:i need|i want|i'd like|can i get|can i have|set|make|create|add) (?:me )?a reminder\s+(to|about)\s+(.+)$"#),
         true, false),
        (HandsPattern(lead + #"i (?:need|have|want) to remember\s+(to|about)\s+(.+)$"#), true, true),
    ]
    static let thenAsk = HandsPattern(
        lead + #"i(?:'ve| have)? (?:have to|need to|got to|gotta|must)\s+(.+?)\s*[,.;]?\s*(?:so\s+)?(?:can|could|would|will) you"#
        + #"(?: please)? remind me(?: about it| about that| of it| of that| to do it| to do that)?\W*$"#)

    static var allPatternsCompile: Bool {
        (fractions.map(\.0) + openers.map(\.0) + [time, thenAsk]).allSatisfy { $0.regex != nil }
    }

    /// Each run of whitespace as one character: a newline when the run holds one, else a space. The order patterns'
    /// `\s+` around their joiners take time growing with the square of a run's length (crash-proof, the Fable
    /// review's S1: 20,000 spaces took 43 s); one character a run reads in a straight line.
    public static func oneSpace(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.utf8.count)
        var run: Character?
        for ch in text {
            if ch.isWhitespace {
                if run == nil { run = ch.isNewline ? "\n" : " " } else if ch.isNewline { run = "\n" }
                continue
            }
            if let r = run { out.append(r); run = nil }
            out.append(ch)
        }
        if let r = run { out.append(r) }
        return out
    }

    /// Their words, in the forms the hands' rules read. Idempotent.
    public static func canon(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var out = ""
        var token = ""
        func flush() {
            if !token.isEmpty { out += word(token) }
            token = ""
        }
        for ch in text.replacingOccurrences(of: "’", with: "'") {
            if ch.isASCII && (ch.isLetter || ch.isNumber) { token.append(ch) } else { flush(); out.append(ch) }
        }
        flush()
        var s = out
        for (pattern, replacement) in fractions { s = pattern.sub(replacement, s) }
        s = HandsReminder.rewrite(s, digitHalves) { m in
            Int(m.group(1) ?? m.group(2) ?? "").map { "\($0 * 60 + 30) minutes" }
        }
        if let m = thenAsk.search(s), m.range.location == 0 {
            s = (m.group(1) ?? "") + "remind me to " + (m.group(2) ?? "")
        }
        for (pattern, keeps, needsTime) in openers {
            guard let m = pattern.search(s), m.range.location == 0 else { continue }
            let rest = (keeps ? m.group(3) : m.group(2)) ?? ""
            if needsTime && !time.matches(rest) { continue }
            s = (m.group(1) ?? "") + "remind me " + (keeps ? (m.group(2) ?? "") + " " : "") + rest
            break
        }
        return s
    }
}
