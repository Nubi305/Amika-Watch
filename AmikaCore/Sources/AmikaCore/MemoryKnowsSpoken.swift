import Foundation

// Her answer to a question about themself, in her own fixed words (knows.py, "her answer, in her own fixed words"). A small
// model asked "What do you know about me?" says things nobody told it, whatever its prompt holds: "You like manga", her own
// liking, to someone who had told her none. So she answers it from what she knows, word for word, and her mind is not asked.
// Every line equals knows.py's (Fixtures/memory/knows.json).
extension MemoryKnows {
    static let spokenMost = 8    // things in one answer: more is a list read out
    static let spokenWords = 18  // a longer line is left for them to ask about
    static let openers = ["Okay, here's what I know about you.", "Let's see. This is what you've told me.", "Of course I remember."]
    static let sayMore = "There's more, but that's what comes to mind first."
    static let saySoFar = "That's what I've got so far."
    static let askNext = [("like", "What do you love doing?"), ("person", "Who's important to you?"),
                          ("goal", "What are you hoping to do or learn?"), ("work", "What fills your days?")]
    static let sayNone = [
        "": "You haven't told me much about yourself yet, and I don't want to guess. What do you love doing?",
        "like": "You haven't told me what you like yet. What's something you love?",
        "dislike": "You haven't told me what you don't like yet. What can't you stand?",
        "person": "You haven't told me who's in your life yet. Who's important to you?",
        "goal": "You haven't told me what you're working on yet. What would you love to do or learn?"]
    /// "You love jazz." and "You love rowing." are one sentence: "You love rowing and jazz."
    static let sameStart = PyRegex(#"^(You(?:'re| are)? (?:really |also )?(?:love|like|enjoy|hate|dislike|don't like|can't stand|want to|learning)) ([^,;:.!?]+)\.$"#, straighten: true)
    static let smallRest = 5
    static let twoThings = PyRegex(#"\b(?:and|but|or|you|your|it)\b"#)
    static let namesOnly = PyRegex(#"^(.+?) is your ([\w' -]+)\.$"#, straighten: true)
    static let livesOrFrom = PyRegex(#"^You live in or come from (.+?)\.$"#, straighten: true)
    static let ofSomeone = PyRegex(#"\b(?:what\s+(?:do|did|can)\s+(?:you|u)\s+(?:know|remember|tell\s+me)|tell\s+me|what\s+have\s+i\s+(?:told|said\s+to)\s+(?:you|u))\s+(?:everything\s+)?about\s+my\s+((?:[\w-]+\s+){0,1}[\w-]+)"#
        + #"(?:\s+(?:then|again|so\s+far|now|these\s+days|really|already|amika|actually|exactly|most|the\s+most|best|by\s+now))*\W*$"#, ignoreCase: true, straighten: true)

    static func joined(_ things: [String]) -> String {
        things.count == 1 ? things[0] : things.dropLast().joined(separator: ", ") + " and " + things[things.count - 1]
    }

    static func runTogether(_ lines: [String]) -> [String] {
        var out: [(start: String, rest: [String])] = []  // the shared start or "", and what follows it
        for line in lines {
            if let found = sameStart.search(line), let start = found.group(1), let rest = found.group(2),
               Py.split(rest).count <= smallRest, !twoThings.test(rest) {
                if let at = out.firstIndex(where: { $0.start == start }) { out[at].rest.append(rest) } else { out.append((start, [rest])) }
            } else {
                out.append(("", [line]))
            }
        }
        return out.map { $0.start.isEmpty ? $0.rest[0] : "\($0.start) \(joined($0.rest))." }
    }

    /// The lines without "Callum is your mate." where another says it too ("Your mate Callum is moving out"); their name before the rest.
    static func once(_ found: [MemoryKnown], beside: [MemoryKnown]) -> [MemoryKnown] {
        let left = found.filter { k in
            guard let name = namesOnly.search(k.text), let who = name.group(1), let role = name.group(2) else { return true }
            return !beside.contains { $0 != k && $0.text.contains(who) && $0.text.contains(role) }
        }
        let name = "Your name is "
        return left.filter { $0.text.hasPrefix(name) } + left.filter { !$0.text.hasPrefix(name) }  // who they are first
    }

    static func aloud(_ line: String) -> String {
        if let place = livesOrFrom.search(line)?.group(1) { return "You live in \(place), or come from there." }
        return line.last.map { ".!?".contains($0) } ?? false ? line : line + "."
    }

    /// Whether a message is that one question and nothing else: with anything beside it, her mind answers the whole.
    static func justAsks(_ message: String) -> Bool {
        R.sentences(message).count == 1 && R.askedApart(message).isEmpty && Py.split(message).count <= 14
    }

    /// Her answer to a question about themself, a part for each breath (at most three): what she knows, each line as they are
    /// shown it on the memory screen; when that is little, she says so and asks one thing; when nothing, only that.
    static func spoken(_ known: [MemoryKnown], _ kinds: [String], today: MemoryDay, dayOf: (Double) -> MemoryDay) -> [String] {
        let whole = kinds.count == Self.kinds.count
        let short = known.filter { Py.split($0.text).count <= spokenWords }
        let first = picked(short, kinds, today: today, budget: 10_000, most: spokenMost, dayOf: dayOf)
        let beside = first.flatMap(\.found)
        let left = picked(known, kinds, today: today, budget: 1_000_000, dayOf: dayOf).reduce(0) { $0 + $1.found.count } > beside.count
        let shown = first.map { (kind: $0.kind, found: once($0.found, beside: beside)) }.filter { !$0.found.isEmpty }
        let count = shown.reduce(0) { $0 + $1.found.count }
        if count == 0 {
            if whole { return [sayNone[""]!] }
            return known.contains { kinds.contains($0.kind) } ? [] : [sayNone[kinds.first ?? ""] ?? sayNone[""]!]
        }
        var out = whole && count >= few ? [openers[known.count % openers.count]] : []
        out.append(shown.flatMap { runTogether($0.found.map { aloud($0.text) }) }.joined(separator: " "))
        if whole, count < few, !left {
            let asks = askNext.first { ask in !shown.contains { $0.kind == ask.0 } }  // under four: some kind is missing
            out.append(saySoFar + " " + (asks?.1 ?? ""))
        } else if left {
            out.append(sayMore)
        }
        return out
    }

    /// Whom of theirs a message asks what she knows of ("What do you know about my brother?": "brother"), or "".
    static func askedOfSomeone(_ message: String) -> String {
        guard let who = ofSomeone.search(message)?.group(1)?.pyLower, let last = Py.split(who).last else { return "" }
        return R.kinStems.union(R.roleStems).contains(R.stem(last)) ? who : ""
    }

    /// The stems a note on them would hold: "brother", and what else a brother is called.
    static func wordsFor(_ who: String) -> Set<String> {
        let word = R.stem(Py.split(who).last ?? who)
        return Set([word]).union(R.synonyms[word] ?? [])
    }

    static func sayNoOne(_ who: String) -> [String] { ["You haven't told me about your \(who) yet, so I won't guess. What should I know?"] }
}
