import Foundation

// The words of hers a head goes with (docs/ALIVE.md "Every move has a reason"): a nod on her yes, a small shake on her
// no, a tilt where she is not sure, her head up on good news. Read from the text she really says, never from what they
// said, and never in a sad or a soft sentence. A care turn or a crisis line gives none at all: AliveDirector drops the
// line then, and `LineMeaning` reads its sentences as sad or soft besides.

/// One of them, at the time it is said.
public struct HeadWord: Sendable, Equatable {
    public var at: TimeInterval
    /// `.agree`, `.disagree`, `.unsure` or `.goodNews`.
    public var reason: MoveReason

    public init(at: TimeInterval, reason: MoveReason) { (self.at, self.reason) = (at, reason) }
}

public enum HeadWords {
    static let yes: [[String]] = [["yes"], ["yeah"], ["yep"], ["yup"], ["of", "course"], ["exactly"], ["absolutely"], ["definitely"],
                                  ["totally"], ["agreed"], ["for", "sure"], ["that's", "right"], ["you're", "right"]]
    static let no: [[String]] = [["no"], ["nope"], ["nah"], ["not", "really"], ["never"], ["i", "don't", "think", "so"]]
    /// After "no" these make it no refusal at all ("no problem", "no way!", "no more rain").
    static let noButNot: Set<String> = ["problem", "problems", "worries", "worry", "rush", "doubt", "way", "wonder", "need", "matter", "more",
                                        "one", "hurry", "pressure", "idea", "thanks", "time", "big"]
    static let unsure: [[String]] = [["maybe"], ["perhaps"], ["i'm", "not", "sure"], ["not", "sure"], ["i", "don't", "know"], ["hard", "to", "say"],
                                     ["no", "idea"], ["who", "knows"], ["i", "guess"], ["hmm"]]
    static let good: [[String]] = [["congratulations"], ["congrats"], ["you", "did", "it"], ["we", "did", "it"], ["proud", "of", "you"],
                                   ["good", "news"], ["great", "news"], ["well", "done"], ["yay"], ["hooray"], ["amazing"], ["wonderful"],
                                   ["fantastic"], ["awesome"]]
    /// Before her yes or no, and not it ("Oh yes", "Well, no").
    static let before: Set<String> = ["oh", "well", "ah", "haha", "hmm", "um", "so", "and", "but", "ooh", "honestly", "mm"]

    /// The word of one sentence that her head goes with: which it is, counted from 0, and why. At most one a sentence.
    public static func of(_ sentence: String) -> (word: Int, reason: MoveReason)? {
        let meaning = LineMeaning.of(sentence)
        guard meaning != .sad, meaning != .soft else { return nil }
        let words = tokens(sentence)
        func at(_ i: Int, _ lists: [[String]]) -> Bool {
            lists.contains { p in i + p.count <= words.count && Array(words[i..<(i + p.count)]) == p }
        }
        // Yes and no only as the sentence opens: "is there no milk" and "say yes to it" are not hers to nod at.
        var first = 0
        while first < min(2, words.count), before.contains(words[first]), !at(first, unsure) { first += 1 }
        if first < words.count {
            if at(first, unsure) { return (first, .unsure) }
            if at(first, yes) { return (first, .agree) }
            if at(first, no), !(words[first] == "no" && first + 1 < words.count && noButNot.contains(words[first + 1]) && !comma(sentence, after: first)) {
                // "Never mind" is no no.
                if !(words[first] == "never" && first + 1 < words.count && words[first + 1] == "mind") { return (first, .disagree) }
            }
        }
        if meaning == .question { return nil }
        for i in words.indices where at(i, unsure) { return (i, .unsure) }
        guard meaning == .goodNews else { return nil }
        for i in words.indices where at(i, good) { return (i, .goodNews) }
        return nil
    }

    /// Whether `words` of theirs end in a question.
    public static func asks(_ words: String) -> Bool {
        words.trimmingCharacters(in: CharacterSet(charactersIn: " \n\t\"'\u{201D}\u{2019})")).hasSuffix("?")
    }

    /// The sentence's words as they are counted (LineMeaning.sentences counts the same ones), lowercased.
    static func tokens(_ sentence: String) -> [String] {
        raw(sentence).map { w in
            String(w.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").filter { $0.isLetter || $0.isNumber || $0 == "'" })
        }
    }

    private static func raw(_ sentence: String) -> [Substring] {
        sentence.split(whereSeparator: \.isWhitespace).filter { $0.contains { $0.isLetter || $0.isNumber } }
    }

    /// "No, one more" is a no; "No one came" is not.
    private static func comma(_ sentence: String, after i: Int) -> Bool {
        let words = raw(sentence)
        return i < words.count && !(words[i].last?.isLetter ?? true)
    }

    /// Those of a whole text, at the times its words are said (`wordTimes`, matched by position: the voice may split
    /// words differently from the text).
    static func of(_ text: String, wordTimes: [TimeInterval]) -> [HeadWord] {
        let sentences = split(text)
        let total = sentences.reduce(0) { $0 + tokens($1).count }
        guard total > 0, !wordTimes.isEmpty else { return [] }
        var before = 0, out: [HeadWord] = []
        for s in sentences {
            if let (word, reason) = of(s) {
                let k = Int((Double(before + word) / Double(total) * Double(wordTimes.count)).rounded())
                out.append(HeadWord(at: wordTimes[min(wordTimes.count - 1, k)], reason: reason))
            }
            before += tokens(s).count
        }
        return out
    }

    /// A text's sentences, split where LineMeaning splits them.
    static func split(_ text: String) -> [String] {
        var out: [String] = [], open = ""
        var last: Character = " "
        for c in text {
            if c.isNewline || (c.isWhitespace && ".!?\u{2026}\"\u{201D}".contains(last)) { out.append(open); open = "" } else { open.append(c) }
            last = c
        }
        out.append(open)
        return out.filter { !raw($0).isEmpty }
    }
}
