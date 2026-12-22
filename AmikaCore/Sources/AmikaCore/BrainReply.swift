import Foundation

/// One sentence of hers with its tone (persona.py `Segment`): `[tone]"text"` in her reply format.
public struct BrainSegment: Equatable, Sendable, Codable {
    public var text: String
    public var tone: String
    /// The rest of the quote her first sentence was taken from (SegmentStream `split_first`): written back as one
    /// quote by `BrainReply.tagged`. Not compared, as in Python.
    public var joined: Bool = false

    public init(_ text: String, _ tone: String, joined: Bool = false) {
        (self.text, self.tone, self.joined) = (text, tone, joined)
    }

    public static func == (a: BrainSegment, b: BrainSegment) -> Bool { a.text == b.text && a.tone == b.tone }

    var tagged: String { "[\(tone)]\"\(text)\"" }
}

/// Her reply format read back (amika-brain persona.py `parse_reply`, `SegmentStream`, `clean_spoken`, `tagged`) and
/// her emotion tags (emotion.py `resolve_emotion`). The patterns are BrainRules', written from the Python.
public enum BrainReply {
    /// Her reply in her format, as she wrote it: a quote split for her first sentence is one quote again.
    public static func tagged(_ segments: [BrainSegment]) -> String {
        var out: [String] = []
        for segment in segments {
            if segment.joined, let last = out.last, last.pyEndsWith("\"") {
                let before = last.unicodeScalars.count >= 2 ? String(last.unicodeScalars[last.unicodeScalars.index(last.unicodeScalars.endIndex, offsetBy: -2)]) : ""
                let gap = (!before.isEmpty && "。！？、，".contains(before)) || before.isEmpty ? "" : " "
                out[out.count - 1] = String(last.dropLast()) + gap + segment.text + "\""
            } else {
                out.append(segment.tagged)
            }
        }
        return out.joined()
    }

    // ------------------------------------------------------------------------------------------------ her tags
    /// Any tag text ("Casual-Happy", "happy", "casual_excited 0.4") as one of the 69 keys; unusable: `fallback`.
    public static func resolveEmotion(_ tag: String?, fallback: String? = nil) -> String {
        var t = (tag ?? "").pyStrip().pyLower.pyStrip("[]【】")
        t = PyRe(#"[\s\-/.]+"#).sub(t, "_")
        let head = String(String.UnicodeScalarView(t.unicodeScalars.prefix { $0 != "," }))  // t.split(",")[0]
        t = PyRe(#"_?\d+(?:_\d+)?$"#).sub(head, "").pyStrip("_")
        if t.isEmpty { return fallback ?? BrainRules.defaultEmotion }
        var register = "casual", emotion = t
        for r in BrainRules.registers {
            if t == r { return "\(r)_neutral" }
            if t.pyStartsWith(r + "_") {
                register = r
                emotion = t.pyDropFirst(r.pyLen + 1)
                break
            }
        }
        emotion = BrainRules.emotionAliases[emotion] ?? emotion
        let available = BrainRules.emotionSets[register] ?? []
        let bare = emotion.pyStartsWith("very_") ? emotion.pyDropFirst(5) : emotion
        for candidate in [emotion, bare, BrainRules.emotionNearest[register]?[bare] ?? ""] where available.contains(candidate) {
            return "\(register)_\(candidate)"
        }
        return "\(register)_neutral"
    }

    // ------------------------------------------------------------------------------------------------ her words
    /// A *starred* span inside a sentence is her emphasis, said without its stars (`_emphasis_kept`).
    static func emphasisKept(_ text: String) -> String {
        BrainRules.personaStarred.sub(text) { m in
            let before = text.u16(0, m.start()).pyRStrip()
            let last = before.unicodeScalars.last
            if let last, PyStr.isAlnum(last) { return m.group(1)! }
            if let last, ",;:'’".unicodeScalars.contains(last), !String(before.unicodeScalars.dropLast()).pyStrip().isEmpty {
                return m.group(1)!
            }
            return m.group(0)!
        }
    }

    /// Words to say aloud: no emoji, stage directions, asides, sound cues, markdown, brackets or speaker label.
    public static func cleanSpoken(_ text: String) -> String {
        var t = BrainRules.personaSfx.sub(BrainRules.personaStage.sub(emphasisKept(BrainRules.personaEmoji.sub(text, "")), " "), " ")
        t = PyRe(#"[#`*_~]+"#).sub(t, "")
        t = PyRe(#"[\[\]]+"#).sub(t, " ")
        t = PyRe(#"^\s*(?:amika|mika|assistant)\s*[:：]\s*"#, [.i]).sub(t, "")
        t = t.pySplit().joined(separator: " ").pyStrip(" \"“”「」『』")
        return t.pyPrefix(BrainRules.maxSegmentChars).pyRStrip()
    }

    static func guessTone(_ text: String) -> String {
        if text.unicodeScalars.contains("?") { return "casual_smile" }
        if text.pyHas("!") { return "casual_happy" }
        return BrainRules.defaultEmotion
    }

    static func unquoteAll(_ body: String) -> String {
        PyRe("[\(BrainRules.personaOpen)\(BrainRules.personaClose)]").sub(body, " ")
    }

    /// The speech in the text after one tag (or with no tag): its quoted parts, else all of it.
    static func segmentsBetween(_ tag: String?, _ body: String) -> [BrainSegment] {
        let quotes = BrainRules.personaQuoted.findall(body).filter(PyStr.hasWords)
        let said = cleanSpoken(!quotes.isEmpty && tag != nil ? quotes.joined(separator: " ") : unquoteAll(body))
        guard PyStr.hasWords(said) else { return [] }
        return [BrainSegment(said, tag != nil ? resolveEmotion(tag) : guessTone(said))]
    }

    /// Her whole reply as segments (`parse_reply`): at most `maxSegments`.
    public static func parse(_ raw: String) -> [BrainSegment] {
        let text = BrainRules.personaThought.sub(raw, "")
        let tags = BrainRules.personaTag.finditer(text)
        guard let first = tags.first else { return Array(segmentsBetween(nil, text).prefix(BrainRules.maxSegments)) }
        var segments: [BrainSegment] = []
        let lead = text.u16(0, first.start())
        if PyStr.hasWords(cleanSpoken(unquoteAll(lead))) { segments += segmentsBetween(nil, lead) }
        for (index, m) in tags.enumerated() {
            let end = index + 1 < tags.count ? tags[index + 1].start() : text.u16
            segments += segmentsBetween(m.group(1), text.u16(m.end(), end))
        }
        return Array(segments.prefix(BrainRules.maxSegments))
    }
}

/// Her reply read as it is written (persona.py `SegmentStream`): `feed` gives the segments now certainly complete,
/// `finish` the rest. `splitFirst`: "" off, "sentence" (Python's True) or "clause".
public final class BrainSegmentStream {
    var raw = ""
    var count = 0
    let splitFirst: String
    var split = false
    var begun = false
    var tag: String?
    var start = 0
    var given = 0
    var cut: Int?

    public init(splitFirst: String = "") { self.splitFirst = splitFirst }

    var cap: Int { BrainRules.maxSegments + (split ? 1 : 0) }

    public func feed(_ delta: String) -> [BrainSegment] {
        raw += delta
        return give(read(final: false))
    }

    public func finish() -> [BrainSegment] { give(read(final: true)) }

    /// Written by PromptLeakReader after her first sentence, when a space follows it: the sentence is over, though the
    /// next one is still being read against the prompt. Without it `firstSentence` would wait for that whole sentence.
    static let over = "\u{2060}"
    /// The same where a space follows: a space of the gate's own, for that space of hers stays with her next sentence, and
    /// so none is left behind when that sentence is left out.
    static let overSpaced = "\u{205F}" + over
    private static let marks = PyRe("\\s?\u{2060}")

    /// `text` without either mark.
    static func unmarked(_ text: String) -> String { text.contains(over) ? marks.sub(text, "") : text }

    private func give(_ segments: [BrainSegment]) -> [BrainSegment] {
        var fresh = Array(segments.prefix(max(0, cap - count)))
        for i in fresh.indices where fresh[i].text.contains(Self.over) {
            fresh[i].text = Self.unmarked(fresh[i].text).pyStrip()
        }
        count += fresh.count
        return fresh
    }

    private func read(final: Bool) -> [BrainSegment] {
        let view = BrainRules.personaThought.sub(raw, "")
        var out: [BrainSegment] = []
        while true {
            if !begun {
                guard let first = BrainRules.personaTag.search(view) else {
                    if final && !view.pyStrip().isEmpty { out += BrainReply.segmentsBetween(nil, view) }
                    return out
                }
                let lead = view.u16(0, first.start())
                if PyStr.hasWords(BrainReply.cleanSpoken(BrainReply.unquoteAll(lead))) { out += BrainReply.segmentsBetween(nil, lead) }
                (begun, tag, start, given, cut) = (true, first.group(1), first.end(), 0, nil)
                continue
            }
            let next = BrainRules.personaTag.search(view, from: start)
            out += part(view.u16(start, next?.start() ?? view.u16), complete: next != nil || final, pending: out.count)
            guard let next else { return out }
            (tag, start, given, cut) = (next.group(1), next.end(), 0, nil)
        }
    }

    private func joinedSegments(_ body: String) -> [BrainSegment] {
        BrainReply.segmentsBetween(tag, body).map { BrainSegment($0.text, $0.tone, joined: true) }
    }

    private func part(_ body: String, complete: Bool, pending: Int) -> [BrainSegment] {
        var out: [BrainSegment] = []
        let quotes = BrainRules.personaQuoted.finditer(body).filter { PyStr.hasWords($0.group(1) ?? "") }
        let lead = body.u16 - body.pyLStrip().u16
        if let cutAt = cut {
            if let first = quotes.first(where: { $0.start() == lead }) {
                out += joinedSegments("\"" + body.u16(cutAt, first.end() - 1) + "\"")
                (cut, given) = (nil, first.end())
            } else if complete && quotes.isEmpty {
                out += joinedSegments("\"" + BrainReply.unquoteAll(body.u16(cutAt)) + "\"")
                (cut, given) = (nil, body.u16)
                return out
            } else {
                return out
            }
        }
        for m in quotes where m.start() >= given {
            out += BrainReply.segmentsBetween(tag, m.group(0)!)
            given = m.end()
        }
        if complete {
            if quotes.isEmpty && given == 0 && PyStr.hasWords(body) { out += BrainReply.segmentsBetween(tag, body) }
            given = body.u16
            return out
        }
        let leadChar = body.u16(lead, lead + 1)
        if !splitFirst.isEmpty && !split && quotes.isEmpty && count + pending + out.count == 0
            && !leadChar.isEmpty && BrainRules.personaOpen.contains(leadChar) {
            let inner = body.u16(lead + 1)
            if PyRe("[\(BrainRules.personaOpen)\(BrainRules.personaClose)\\[]").search(inner) == nil,
               let at = BrainSegmentStream.firstSentence(inner, clause: splitFirst == "clause") {
                let firstOut = BrainReply.segmentsBetween(tag, "\"" + inner.u16(0, at) + "\"")
                if !firstOut.isEmpty {
                    out += firstOut
                    (split, cut) = (true, lead + 1 + at)
                }
            }
        }
        return out
    }

    /// Where her first sentence ends in an open quote, once the next one has started; nil while it may go on.
    static func firstSentence(_ inner: String, clause: Bool) -> Int? {
        let ends = #"[.!?…]+(?=\s+\S)|[。！？]+(?=\S)"# + (clause ? #"|[,;:—–]+(?=\s+\S)|[、，]+(?=\S)"# : "")
        let stops = Set(BrainRules.personaNotAnEnd.finditer(inner).map { $0.end() })
        for m in PyRe(ends).finditer(inner) {
            if m.group() == ".", stops.contains(m.end()) { continue }  // "Dr." before a name, "e.g.": her sentence goes on
            let head = inner.u16(0, m.end())
            // by code point, as Python's str.count: "(" with a combining mark after it is still "("
            let count = { (c: Unicode.Scalar) in head.unicodeScalars.filter { $0 == c }.count }
            if count("(") != count(")") || count("*") % 2 == 1 || count("（") != count("）") { continue }
            if PyStr.hasWords(BrainReply.cleanSpoken(head)) { return m.end() }
        }
        return nil
    }
}
