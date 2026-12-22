import Foundation

// bar-fix (docs/briefs/bar-fix.md, the lead's MUST for the release): her small mind on the phone reads its own prompt
// out ("Known now, not said by him; use it only if it answers him What you remember about him: - He said: ...", Compile
// 51001154255) or an example's context ("2 need a reply 3 need a reply", run 50999910098, with no mail at all: the
// words stand in examples.json, which is in every prompt). A list of phrases misses what changes each turn, so her
// reply is compared with the prompt that was really sent for it.
//
// What is a leak: six words in a row of an instruction or a context line (numbers count as equal), a heading, the
// start of a remembered line as the prompt writes it ("He said: ...", "His sister ..."), a counted field of an example
// that this turn's context does not hold, a timestamp. What is not: the person's own message this turn, quoted text
// (mail, a calendar title, a shared page), and what a fact says ("Your dentist is on Tuesday").

/// The phrases of one prompt that are not hers to say.
public struct PromptLeak: Sendable {
    static let run = 6

    struct Node: Sendable { var next: [String: Int] = [:]; var ends = false }
    private var nodes = [Node()]
    /// Their message this turn is about replies (`replyWords`).
    private let asksOfReplies: Bool
    private let theirText: String

    public init(_ messages: [BrainMessage]) {
        let last = messages.last { $0.role == "user" }?.content ?? ""
        let (block, rest) = Self.split(last)
        let ours = rest.hasPrefix(OpenGreeting.instructionLead)
        let words = ours ? "" : rest
        theirText = words
        let theirs = Self.words(words)
        asksOfReplies = !Self.replyWords.isDisjoint(with: theirs)
        for message in messages where message.role == "system" { addSystem(message.content) }
        let real = Set(Self.countedFields(block))
        for message in messages.dropLast() where message.role == "user" && message.content.hasPrefix("[") {
            let shown = Self.split(message.content).block
            addContext(shown)
            for field in Self.countedFields(shown) where !real.contains(field) { add(field) }
        }
        addContext(block)
        if ours { for line in BrainPersona.pyLines(rest) { addRuns(line, anyWords: true) } }
        for field in real where !Self.himWords.isDisjoint(with: field) { add(field) }
        allow(theirs)
    }

    /// The moment's block in front of the newest message, and the message. The block has no empty line in it
    /// (BrainPersona.nowBlock); a message with no block is theirs whole.
    static func split(_ content: String) -> (block: String, words: String) {
        guard content.hasPrefix("[") || content.hasPrefix("("), let gap = content.range(of: "\n\n") else { return ("", content) }
        if let end = content.range(of: "[End of context]\n\n") { return (String(content[..<end.lowerBound]), String(content[end.upperBound...])) }
        return (String(content[..<gap.lowerBound]), String(content[gap.upperBound...]))
    }

    // MARK: words

    /// Lower case, apostrophes gone, a number as "#", "needs" as "need": "2 need a reply" is "1 needs a reply".
    static func words(_ text: String) -> [String] { tokens(Array(text.unicodeScalars)).map(\.word) }

    static func tokens(_ text: [Unicode.Scalar]) -> [(word: String, start: Int, end: Int)] {
        var out: [(word: String, start: Int, end: Int)] = []
        var (word, start) = (String.UnicodeScalarView(), 0)
        func close(_ end: Int) {
            guard !word.isEmpty else { return }
            var w = String(word).lowercased()
            if w.unicodeScalars.allSatisfy({ (0x30...0x39).contains($0.value) }) { w = "#" }
            if w == "needs" { w = "need" }
            if w == "said", end < text.count, text[end] == ":" { w = "said:" }  // a quote, not "he said he'd call"
            out.append((w, start, end))
            word = String.UnicodeScalarView()
        }
        for (i, s) in text.enumerated() {
            if s.properties.isAlphabetic || s.properties.numericType != nil || s == "_" {
                if word.isEmpty { start = i }
                word.append(s)
            } else if !(s == "'" || s == "\u{2019}") || word.isEmpty {
                close(i)
            }
        }
        close(text.count)
        return out
    }

    static let himWords: Set<String> = ["he", "him", "his"]
    /// The prompt speaks to her ("you") about the person ("he"); she speaks as "I" to "you". A run of her own story
    /// with neither word ("the old main house of the Sakurai family") is hers to tell. "UNTRUSTED" is the prompt's own.
    static let promptWords: Set<String> = ["he", "him", "his", "you", "your", "yours", "yourself", "untrusted"]

    // MARK: what the prompt holds

    private mutating func add(_ phrase: [String]) {
        guard !phrase.isEmpty else { return }
        var at = 0
        for word in phrase {
            if let next = nodes[at].next[word] {
                at = next
            } else {
                nodes.append(Node())
                nodes[at].next[word] = nodes.count - 1
                at = nodes.count - 1
            }
        }
        nodes[at].ends = true
    }

    /// Their own message this turn may be said back: a phrase that stands in it is no leak. One walk through the
    /// message, each step at most as deep as the longest phrase (review-63: a search per phrase took 8.5 s at 20,000 words).
    private mutating func allow(_ theirs: [String]) {
        for start in theirs.indices {
            var at = 0
            for word in theirs[start...] {
                guard let next = nodes[at].next[word] else { break }
                at = next
                nodes[at].ends = false
            }
        }
    }

    private mutating func addRuns(_ text: String, anyWords: Bool = false) {
        for piece in Self.unquoted(text) {
            let words = Self.words(piece)
            guard words.count >= Self.run else { continue }
            for i in 0...(words.count - Self.run) {
                let phrase = Array(words[i..<(i + Self.run)])
                if anyWords || !Self.promptWords.isDisjoint(with: phrase) { add(phrase) }
            }
        }
    }

    /// The text outside double quotes: what is inside is an example of how she talks, or outside text she may read out.
    static func unquoted(_ text: String) -> [String] {
        text.components(separatedBy: "\"").enumerated().filter { $0.offset % 2 == 0 }.map(\.element)
    }

    /// Her character, then the format. Paragraphs are joined (the file wraps its lines); a heading stands alone.
    private mutating func addSystem(_ text: String) {
        var (paragraph, format) = ("", false)
        for line in BrainPersona.pyLines(text) + [""] {
            let heading = line.hasPrefix("[") && line.hasSuffix("]")
            if heading || line.isEmpty || line.hasPrefix("- ") {
                addRuns(paragraph, anyWords: format)
                paragraph = ""
            }
            if heading {
                let words = Self.words(line)
                if words.count >= 5 { add(words) }
                if line == Self.formatHeading { format = true }
            } else {
                paragraph += " " + line
            }
        }
        addRuns(paragraph, anyWords: format)
    }

    static let formatHeading = "[HOW YOU WRITE WHAT YOU SAY]"

    private mutating func addContext(_ block: String) {
        for line in BrainPersona.pyLines(block) {
            if line.hasPrefix("- ") {
                addRemembered(String(line.dropFirst(2)))
            } else if line.hasSuffix(":"), !line.hasPrefix("[") {
                let words = Self.words(line)
                if words.count >= 3 { add(words) }
            } else {
                addRuns(line)
            }
        }
    }

    /// A remembered line: what it says may be said, the way the prompt says it may not. "He said: ..." and "You said:
    /// ..." with the colon and the next three words; "He is allergic to ...", "His dentist is on ..." and "Ines is his
    /// sister", where the line's own first words speak of the person: she says "you" and "your". A "he" or "his" further
    /// on may be somebody else's ("His boss Mark said he will decide on Friday"), and is told back as it stands.
    private mutating func addRemembered(_ line: String) {
        let words = Self.words(line)
        for i in words.indices.dropLast() where words[i + 1] == "said:" && ((i == 0 && words[i] == "he") || (i > 0 && words[i] == "you")) {
            let phrase = Array(words[i..<min(i + 5, words.count)])
            if phrase.count >= 3 { add(phrase) }
        }
        let own = Self.words(Self.unquoted(line).first ?? "")
        guard own.count >= 4 else { return }
        let named = own.indices.dropLast().contains { $0 <= 3 && own[$0] == "is" && own[$0 + 1] == "his" }
        if own[0] == "he" || own[0] == "his" || named { add(Array(own.prefix(5))) }
    }

    /// Short context fields that hold a number: "1 needs a reply", "messages needing him 0".
    static func countedFields(_ block: String) -> [[String]] {
        block.components(separatedBy: CharacterSet(charactersIn: ";:\"[]\n")).map(words).filter { $0.contains("#") && (3...5).contains($0.count) }
    }

    // MARK: her reply

    enum Match { case no, maybe, yes }

    /// Whether a phrase of the prompt starts at `words[at]`; `maybe`: the words so far do, and more may come.
    /// `open`: the last word is still being written.
    func match(_ words: [String], at: Int, open: Bool = false) -> Match {
        var node = 0
        for i in at..<words.count {
            if open, i == words.count - 1 {
                // "need" may become "needs", "#" more digits: a word that is whole already counts when it is closed.
                return nodes[node].next.keys.contains { $0.hasPrefix(words[i]) } ? .maybe : .no
            }
            guard let next = nodes[node].next[words[i]] else { return .no }
            node = next
            if nodes[node].ends { return .yes }
        }
        return .maybe
    }

    /// Her talk about her own replying, copied from nowhere: "You're the one who asked for a reply. This is how I should
    /// respond." (run 51019614674). Not on a turn whose words are about replying ("How should I answer him?").
    func aboutReplying(_ words: [String]) -> Bool {
        guard !asksOfReplies else { return false }
        let sentence = words.joined(separator: " ")
        return Self.aboutReplying.contains { sentence.range(of: $0, options: .regularExpression) != nil }
    }

    static let replyWords: Set<String> = [
        "reply", "replies", "respond", "response", "responses", "answer", "answers", "instruction", "instructions", "prompt", "prompts", "model",
    ]
    static let aboutReplying = [
        #"\b(how|what|as) i (should|must|have to|need to|am supposed to|m supposed to|was told to) (respond|reply|answer)\b"#,
        #"\byou(re| are|ve| have)? (the one who )?asked (me )?(for (a|my) (reply|response)|to (reply|respond))\b"#,
        #"\b(this is|heres|here is) (my|a|the|your) (reply|response)\b"#,
        #"\b(my|the) (instructions|system prompt|prompt) (say|tell|are|is)\b"#, #"\baccording to my (instructions|prompt)\b"#,
        #"\bas an? (ai |large )?language model\b"#, #"\bthe user (said|says|asked|asks|wants|is asking)\b"#,
    ]

    /// Her last replies in this talk, each with where its exchange stands in `messages`, and which of them this turn
    /// may not say again word for word. A small mind copies the reply before it ("It was a bit hard today." to two
    /// different messages, run 51019614674). Whole replies only: a single sentence comes back rightly ("You deserve
    /// it."). Their same message again, or an ask to say it again, may have the same reply.
    static func earlier(_ messages: [BrainMessage], examples: Int) -> [(at: Int, words: [String])] {
        guard let last = messages.last, last.role == "user" else { return [] }
        let now = words(split(last.content).words)
        guard now.count > 2, againWords.isDisjoint(with: now) else { return [] }
        let first = messages.count - 1 - 2 * earlierReplies
        return messages.indices.dropLast().compactMap { i in
            guard i >= max(first, 1 + 2 * examples), messages[i].role == "assistant", messages[i - 1].role == "user",
                  !PromptLeakReader.cares(messages[i].content),  // help or "I'm here" may be said to every message
                  words(split(messages[i - 1].content).words) != now else { return nil }
            let said = words(messages[i].content).filter { !$0.contains("_") }
            return said.count >= PromptLeakReader.repeatWords ? (i - 1, said) : nil
        }
    }

    static let earlierReplies = 3
    static let againWords: Set<String> = ["again", "repeat", "pardon", "say", "said"]

    /// A timestamp as only the context writes it.
    func timestamp(_ sentence: String) -> Bool {
        guard let found = sentence.range(of: #"\b\d{4}-\d{2}-\d{2}"#, options: .regularExpression) else { return false }
        return !theirText.contains(sentence[found])
    }
}

/// Hands her reply on a sentence at a time (as Chat and her voice get it from BrainSegmentStream anyway), each one once
/// it is known to hold nothing of the prompt.
///
/// Crisis first (R-022, the lead's review-63): nothing here ends a reply that may still name help or say she stays.
/// - A sentence she has said already in this reply is left out, and what follows it is read on.
/// - From a leak on only a help or stay sentence passes; the rest of such a reply is the prompt's more often than hers.
/// - That reading on is bounded (`spent`): a mind that loops or leaks is stopped soon after its last new words.
/// - Only a reply that is word for word one of her last ones ends (`earlier`), and never one with such a sentence.
public struct PromptLeakReader: Sendable {
    /// `leak`: from the first leak on only care sentences were handed on. `earlier`: the whole reply was one of her
    /// last ones; nothing of it was handed on.
    public enum End: String, Sendable { case leak, earlier }
    let leak: PromptLeak
    let earlier: [[String]]
    /// With `.earlier`: the reply it was.
    public private(set) var copied: [String]?
    private var waiting: [Unicode.Scalar] = []
    /// Her sentences so far, as words.
    private var said: Set<[String]> = []
    /// Sentences left out because she had said them already.
    public private(set) var repeats = 0
    public private(set) var end: End?
    /// Her first sentence was handed on, and what follows it has not been told to be the next (BrainSegmentStream.over).
    private var firstEnded: Unicode.Scalar?
    private var toldFirst = false
    /// A word of hers was handed on.
    public private(set) var gaveWords = false
    /// What was handed on ends inside a quote.
    private var quoteOpen = false
    /// The open quote is one written here, for a care sentence.
    private var careQuote = false
    /// Sentences in a row that she had said already.
    private var run = 0
    /// Tokens read since a repeat or a leak with nothing new of hers after it; nil while what comes is new.
    private var idle: Int?
    /// The words of the sentence before, and the short ones already said twice on purpose.
    private var before: [String] = []
    private var doubled: Set<[String]> = []

    static let runLimit = 3, idleLimit = 60, leakLimit = 40
    /// A sentence that has begun and repeats none may still end after `idleLimit`: it may be the help line.
    static let idleGrace = 20
    /// "I told you so. I told you so!": up to this many words may be said twice on purpose, right after each other.
    static let doubleWords = 5

    public init(_ leak: PromptLeak, earlier: [[String]] = []) { (self.leak, self.earlier) = (leak, earlier) }

    static let repeatWords = 4

    /// One more token of hers was read. True: nothing new has come for so long that her mind is to be stopped; what
    /// waits is no whole sentence and goes.
    public mutating func spent() -> Bool {
        if let tokens = idle { idle = tokens + 1 }
        guard run >= Self.runLimit || (idle ?? 0) >= (gaveWords ? Self.idleLimit : Self.leakLimit) else { return false }
        if run < Self.runLimit, gaveWords, (idle ?? 0) < Self.idleLimit + Self.idleGrace {
            let begun = PromptLeak.tokens(waiting).map(\.word).filter { !$0.contains("_") }.dropLast()
            if !begun.isEmpty, !said.contains(where: { $0.starts(with: begun) }) { return false }
        }
        waiting = []
        return true
    }

    public mutating func feed(_ text: String) -> String {
        guard end != .earlier else { return "" }
        waiting += text.unicodeScalars
        // Nothing can be decided before a sentence ends.
        let out = text.unicodeScalars.contains(where: Self.ends) ? read(final: false) : ""
        return end == nil ? out + tellFirst() : out
    }

    /// A line of the prompt starts here (ReplyStopReader): what was hers before it, then only care sentences.
    public mutating func promptFollows() -> String {
        guard end == nil else { return "" }
        let out = read(final: true)
        waiting = []
        return end == nil ? out + leaked() : out
    }

    /// The space after her first sentence, and that the sentence is over; once in a reply.
    private mutating func tellFirst() -> String {
        guard !toldFirst, let ended = firstEnded else { return "" }
        if "\u{3002}\u{FF01}\u{FF1F}".unicodeScalars.contains(ended) { toldFirst = true; return BrainSegmentStream.over }
        guard ".!?\u{2026}".unicodeScalars.contains(ended) else { toldFirst = true; return "" }
        guard let next = waiting.first else { return "" }
        guard next.properties.isWhitespace else {
            firstEnded = nil  // "That's…good. Really": her first sentence goes on to the next end
            return ""
        }
        toldFirst = true
        return BrainSegmentStream.overSpaced
    }

    /// The first leak: her first sentence, if it waits for the next one, is told to be over now, not at the reply's end.
    private mutating func leaked() -> String {
        end = .leak
        idle = idle ?? 0
        guard !toldFirst, firstEnded != nil else { return "" }
        toldFirst = true
        return BrainSegmentStream.overSpaced
    }

    public mutating func finish() -> String {
        guard end != .earlier else { return "" }
        let out = read(final: true)
        guard careQuote, quoteOpen else { return out }
        quoteOpen = false
        return out + "\""
    }

    static func ends(_ s: Unicode.Scalar) -> Bool { ".!?\u{2026}\u{3002}\u{FF01}\u{FF1F}\n\"\u{201D}".unicodeScalars.contains(s) }

    /// "Dr. Kim", "3 p.m. today", "e.g. tea" (BrainRules.personaNotAnEnd).
    static let notAnEnd: Set<String> = ["dr", "mr", "mrs", "ms", "prof", "st", "etc", "vs", "a", "p", "m", "e", "g", "i"]

    /// A sentence ends at `i`; a quote that opens ("You said: \"Then rest") ends none.
    private func ends(at i: Int) -> Bool {
        guard Self.ends(waiting[i]) else { return false }
        if waiting[i] == "." {
            let before = waiting[..<i].reversed().prefix { $0.properties.isAlphabetic }
            if (1...4).contains(before.count), Self.notAnEnd.contains(String(String.UnicodeScalarView(before.reversed())).lowercased()) { return false }
        }
        guard waiting[i] == "\"", i > 0 else { return true }
        return !waiting[i - 1].properties.isWhitespace && waiting[i - 1] != ":"
    }

    /// She names help or says she stays. It only keeps a sentence from being cut on a turn nothing has flagged; what may
    /// be said on a flagged turn or in the careful time is the closed list's alone (BrainCare.swift), never this.
    static func cares(_ sentence: String) -> Bool { help.found(sentence) || stays.found(sentence) }
    private static let stays = PyRe(#"\b(?:i'?m (?:right )?here|i am (?:right )?here|with you|not going anywhere|i'?m staying|i'?ll stay|stay with you)\b"#, [.i])
    private static let help = PyRe(#"\b(?:crisis (?:line|lifeline|text line)|hotline|helpline|lifeline|988|samaritans|emergency|911|someone (?:you trust|close)|a friend|your (?:family|doctor|therapist)|a doctor|a therapist|(?:call|text|reach out to|talk to) (?:someone|somebody|a person))\b"#, [.i])

    private mutating func read(final: Bool) -> String {
        let tokens = PromptLeak.tokens(waiting)
        let words = tokens.map(\.word)
        let open = !final && tokens.last?.end == waiting.count
        var out = ""
        func text(_ range: Range<Int>) -> String { String(String.UnicodeScalarView(waiting[range])) }
        var (given, token) = (0, 0)
        var i = 0
        while i < waiting.count {
            guard ends(at: i) || (final && i == waiting.count - 1) else { i += 1; continue }
            while i + 1 < waiting.count, Self.ends(waiting[i + 1]) { i += 1 }  // `."` and "..." end one sentence
            i += 1
            var next = token
            while next < tokens.count, tokens[next].start < i { next += 1 }
            let sentence = text(given..<i)
            if next == token {
                if Self.quotes(waiting[given..<i]) { before = [] }
                // Her sentence's own end, piece by piece (`."`, "..."): hers with it. Anything else goes with her next words.
                if end == .leak {
                    given = i
                } else if gaveWords, final || waiting[given..<i].allSatisfy(Self.ends) {
                    if firstEnded != nil, waiting[i - 1] != "\"" { firstEnded = waiting[i - 1] }
                    out += hand(sentence)
                    given = i
                }
                continue
            }
            var (held, bad) = (false, false)
            for at in token..<next where !bad {
                switch leak.match(words, at: at, open: open) {
                case .no: continue
                case .yes: bad = true
                // One or two words of a possible run are no leak yet; three wait for the next sentence.
                case .maybe: if !final, words.count - at >= 3 { held = true }
                }
            }
            bad = bad || leak.timestamp(sentence) || leak.aboutReplying(Array(words[token..<next]))
            if bad {
                if end == nil { out += leaked() }
                (given, token) = (i, next)
                continue
            }
            if end == nil, !gaveWords, !earlier.isEmpty {
                // Her reply so far, while it is word for word the start of an earlier one, waits: the whole of it may be.
                let all = words.dropLast(open ? 1 : 0).filter { !$0.contains("_") }
                if final {
                    if earlier.contains(all) { (copied, end) = (all, .earlier); return "" }
                } else if earlier.contains(where: { $0.starts(with: all) }) {
                    held = true
                }
            }
            if held { break }
            // A tag ("[casual_smile]") is no word of hers, so the same sentence in another tone is the same.
            let own = (token..<next).filter { !words[$0].contains("_") }
            let spoken = own.map { words[$0] }
            let again = !own.isEmpty && !said.insert(spoken).inserted
            if again {
                idle = idle ?? 0
                if own.count >= Self.repeatWords { run += 1 }
            }
            // On purpose: short, once, right after itself in the same quote.
            let meant = again && end == nil && own.count <= Self.doubleWords && spoken == before
                && doubled.insert(spoken).inserted
            if !own.isEmpty { before = spoken }
            if Self.quotes(waiting[(tokens[own.last ?? token].end)..<i]) { before = [] }
            if again, own.count >= Self.repeatWords, !meant {
                repeats += 1
                if end == nil { out += hand(Self.around(waiting[given..<i], words: tokens[own[0]].start)) }
            } else if end == .leak {
                if let first = own.first, Self.cares(sentence) {
                    if !again { (run, idle) = (0, 0) }
                    out += care(text(tokens[first].start..<i))
                }
            } else {
                if !own.isEmpty {
                    if !again { (run, idle) = (0, nil) }
                    gaveWords = true
                    if firstEnded == nil, !toldFirst { firstEnded = waiting[i - 1] }
                }
                out += hand(sentence)
            }
            (given, token) = (i, next)
        }
        waiting.removeFirst(given)
        return out
    }

    private static func quotes(_ text: ArraySlice<Unicode.Scalar>) -> Bool { text.contains { $0 == "\"" || $0 == "\u{201C}" || $0 == "\u{201D}" } }

    /// What stays of a sentence left out: the tag and quote before it or the quote after it, whichever stands alone.
    private static func around(_ sentence: ArraySlice<Unicode.Scalar>, words start: Int) -> String {
        let lead = sentence[..<start]
        let tail = sentence.reversed().prefix(while: ends).filter { $0 == "\"" || $0 == "\u{201D}" }
        let opens = lead.contains("\"") || lead.contains("\u{201C}")
        if opens, !tail.isEmpty { return "" }
        return (opens || lead.contains("[") ? String(String.UnicodeScalarView(lead)) : "") + String(String.UnicodeScalarView(tail.reversed()))
    }

    /// A care sentence after a leak: in the quote that is open, else in one of its own.
    private mutating func care(_ sentence: String) -> String {
        gaveWords = true
        let words = sentence.pyStrip(" \"\u{201C}\u{201D}\n")
        if quoteOpen { return hand(" " + words) }
        careQuote = true
        return hand("[\(BrainRules.crisisHelpSegment.1)]\"" + words)
    }

    /// Text handed on, and whether it leaves a quote open.
    private mutating func hand(_ text: String) -> String {
        for s in text.unicodeScalars {
            switch s {
            case "\"": quoteOpen.toggle()
            case "\u{201C}": quoteOpen = true
            case "\u{201D}": quoteOpen = false
            default: break
            }
        }
        return text
    }
}

extension PromptLeak {
    /// Said when her reply was nothing but her prompt, twice.
    public static let plainLine = "Sorry, I lost my train of thought. Say that again?"
    static let plainReply = "[casual_embarrassed]\"\(plainLine)\""

    /// A crisis turn: nothing holds or ends her reply while it is written (ReplyStopModel stands aside). Once it is
    /// whole, sentences of the prompt and turn markers go, before BrainCrisisCare.repair, which then puts the staying
    /// and the help lines in whenever they are missing: no care line can be lost here.
    static func cleaned(_ segments: [BrainSegment], prompt: [BrainMessage], stop: ReplyStop) -> [BrainSegment] {
        let leak = PromptLeak(prompt)
        return segments.compactMap { segment in
            var marker = ReplyStopReader(stop)
            var text = marker.feed(segment.text)
            text += marker.finish()
            let sentences = BrainRecallCare.sentences(text)
            let hers = sentences.filter { sentence in
                let words = PromptLeak.words(sentence)
                return !words.indices.contains { leak.match(words, at: $0) == .yes } && !leak.timestamp(sentence) && !leak.aboutReplying(words)
            }
            if !marker.ended, hers.count == sentences.count { return segment }
            let kept = hers.joined().pyStrip()
            return kept.isEmpty ? nil : BrainSegment(kept, segment.tone)
        }
    }
}
