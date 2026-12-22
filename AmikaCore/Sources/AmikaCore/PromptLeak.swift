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
    private let theirs: [String]
    private let theirText: String

    public init(_ messages: [BrainMessage]) {
        let last = messages.last { $0.role == "user" }?.content ?? ""
        let (block, rest) = Self.split(last)
        let ours = rest.hasPrefix(OpenGreeting.instructionLead)
        let words = ours ? "" : rest
        theirText = words
        theirs = Self.words(words)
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
        guard !phrase.isEmpty, !Self.contains(theirs, phrase) else { return }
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

    static func contains(_ all: [String], _ part: [String]) -> Bool {
        guard part.count <= all.count else { return false }
        return (0...(all.count - part.count)).contains { all[$0..<($0 + part.count)].elementsEqual(part) }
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

    /// A remembered line: what it says may be said, the way the prompt says it may not. "He said: ..." and
    /// "You said: ..." with their next three words; and what stands outside quotes about "him" or "his" ("Ines is his
    /// sister"), five words of it or the whole line: she says "your sister".
    private mutating func addRemembered(_ line: String) {
        let words = Self.words(line)
        for i in words.indices.dropLast() where words[i + 1] == "said" && ((i == 0 && words[i] == "he") || (i > 0 && words[i] == "you")) {
            let phrase = Array(words[i..<min(i + 5, words.count)])
            if phrase.count >= 3 { add(phrase) }
        }
        for piece in Self.unquoted(line) {
            let words = Self.words(piece)
            guard words.count >= 4 else { continue }
            let run = min(5, words.count)
            for i in 0...(words.count - run) {
                let phrase = Array(words[i..<(i + run)])
                if !Self.himWords.isDisjoint(with: phrase) { add(phrase) }
            }
        }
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
        guard Self.replyWords.isDisjoint(with: theirs) else { return false }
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
/// it is known to hold nothing of the prompt. It ends before the sentence a leak starts in, and before a whole sentence
/// she has said already in this reply (a small mind that loops goes on to its length limit).
public struct PromptLeakReader: Sendable {
    /// `earlier`: the whole reply was one of her last ones; nothing of it was handed on.
    public enum End: String, Sendable { case leak, repeated = "repeat", earlier }
    let leak: PromptLeak
    let earlier: [[String]]
    /// With `.earlier`: the reply it was.
    public private(set) var copied: [String]?
    private var waiting: [Unicode.Scalar] = []
    /// Her sentences so far, as words.
    private var said: Set<[String]> = []
    public private(set) var end: End?
    /// Her first sentence was handed on, and what follows it has not been told to be the next (BrainSegmentStream.over).
    private var firstEnded: Unicode.Scalar?
    private var toldFirst = false
    /// A word of hers was handed on.
    public private(set) var gaveWords = false

    public init(_ leak: PromptLeak, earlier: [[String]] = []) { (self.leak, self.earlier) = (leak, earlier) }

    static let repeatWords = 4

    public mutating func feed(_ text: String) -> String {
        guard end == nil else { return "" }
        waiting += text.unicodeScalars
        // Nothing can be decided before a sentence ends.
        let out = text.unicodeScalars.contains(where: Self.ends) ? read(final: false) : ""
        return end == nil ? out + tellFirst() : out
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
        waiting.removeFirst()
        return String(next) + BrainSegmentStream.over
    }

    public mutating func finish() -> String { end == nil ? read(final: true) : "" }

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

    private mutating func read(final: Bool) -> String {
        let tokens = PromptLeak.tokens(waiting)
        let words = tokens.map(\.word)
        let open = !final && tokens.last?.end == waiting.count
        var (given, token) = (0, 0)
        var i = 0
        while i < waiting.count {
            guard ends(at: i) || (final && i == waiting.count - 1) else { i += 1; continue }
            while i + 1 < waiting.count, Self.ends(waiting[i + 1]) { i += 1 }  // `."` and "..." end one sentence
            i += 1
            var next = token
            while next < tokens.count, tokens[next].start < i { next += 1 }
            let sentence = String(String.UnicodeScalarView(waiting[given..<i]))
            if next == token {
                // Her sentence's own end, piece by piece (`."`, "..."): hers with it. Anything else goes with her next words.
                if gaveWords, final || waiting[given..<i].allSatisfy(Self.ends) {
                    if firstEnded != nil, waiting[i - 1] != "\"" { firstEnded = waiting[i - 1] }
                    given = i
                }
                continue
            }
            var held = false
            for at in token..<next {
                switch leak.match(words, at: at, open: open) {
                case .no: continue
                case .yes: return finish(.leak, given)
                // One or two words of a possible run are no leak yet; three wait for the next sentence.
                case .maybe: if !final, words.count - at >= 3 { held = true }
                }
            }
            if leak.timestamp(sentence) || leak.aboutReplying(Array(words[token..<next])) { return finish(.leak, given) }
            if !gaveWords, !earlier.isEmpty {
                // Her reply so far, while it is word for word the start of an earlier one, waits: the whole of it may be.
                let all = words.dropLast(open ? 1 : 0).filter { !$0.contains("_") }
                if final {
                    if earlier.contains(all) { copied = all; return finish(.earlier, 0) }
                } else if earlier.contains(where: { $0.starts(with: all) }) {
                    held = true
                }
            }
            if held { break }
            // A tag ("[casual_smile]") is no word of hers, so the same sentence in another tone is the same.
            let own = words[token..<next].filter { !$0.contains("_") }
            if own.count >= Self.repeatWords, !said.insert(own).inserted { return finish(.repeated, given) }
            if !own.isEmpty {
                gaveWords = true
                if firstEnded == nil, !toldFirst { firstEnded = waiting[i - 1] }
            }
            (given, token) = (i, next)
        }
        return hand(given)
    }

    private mutating func finish(_ why: End, _ given: Int) -> String {
        end = why
        return hand(given)
    }

    private mutating func hand(_ count: Int) -> String {
        let out = String(String.UnicodeScalarView(waiting[..<count]))
        waiting.removeFirst(count)
        return out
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
