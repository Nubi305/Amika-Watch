// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// "Forget that." said to her (review 67 A and its follow-up): the closed grammar of the ask and of the answer to her
// question, and her closed lines. memory.py has the same patterns and lines (`asks_forget`, `_forget_answer`,
// `forget_line`); the store's side is MemoryForgetSaid.swift. It is always about their last message: she asks, with their
// words in the question, and only a clear yes deletes. "forgotten" is said only for `gone`: read back and not there.
import Foundation

/// What came of "forget that" (memory.py `ForgetSaid`).
public struct ForgetSaid: Sendable, Equatable {
    public enum State: String, Sendable { case gone, ask, none, kept, failed, later, missing }
    public var state: State
    /// ask: their own words, on one line, and whether they are private (then she does not read them aloud).
    public var quote = ""
    public var isPrivate = false
    /// gone: `ForgetSpoken.named` when they named the thing themselves (her-sense, ForgetTopic.swift); else "".
    public var name = ""
    /// gone: how many other things they said still hold a sentence of it.
    public var left = 0
    /// The turns that went (that message, and the one she asked her question in), and their words that went.
    public var turns: [String] = []
    public var texts: [String] = []

    public init(state: State, quote: String = "", isPrivate: Bool = false, name: String = "", left: Int = 0, turns: [String] = [], texts: [String] = []) {
        (self.state, self.quote, self.isPrivate) = (state, quote, isPrivate)
        (self.name, self.left, self.turns, self.texts) = (name, left, turns, texts)
    }

    /// What she says aloud.
    public var line: String { ForgetSpoken.line(self) }
    /// What Chat shows: the same, with their words also where she does not read them aloud.
    public var shown: String { ForgetSpoken.line(ForgetSaid(state: state, quote: quote, name: name, left: left)) }
    /// What is kept of it in her memory and the next prompt: the same with nothing of theirs in it.
    public var keptLine: String { ForgetSpoken.line(ForgetSaid(state: state, name: name, left: left)) }
}

public enum ForgetSpoken {
    /// Whether the WHOLE utterance is a Forget in the closed grammar: an optional opener, the ask, an optional closer,
    /// and nothing else. "Forget it", "never mind" and "drop it" are none: people say them to let a thing go.
    public static func isStrict(_ text: String) -> Bool { all.fullmatch(plain(text)) != nil }

    /// memory.py `forget_line`.
    public static func line(_ said: ForgetSaid) -> String {
        switch said.state {
        case .gone:
            let what = said.name.isEmpty ? "what you just told me" : "what you said about \(said.name)"
            guard said.left > 0 else { return "Okay, I've forgotten \(what)." }
            let things = said.left == 1 ? "1 other thing you said" : "\(said.left) other things you said"
            return "Okay, I've forgotten \(what). \(things) may still mention it. You can check in Memory on your iPhone."
        case .ask where said.isPrivate: return "Forget the last thing you said? It's on the screen."
        case .ask: return said.quote.isEmpty ? "Forget the last thing you said?" : "Forget \"\(said.quote)\"?"
        case .kept: return "Okay, I'm keeping it."
        case .missing: return notFound
        case .later: return BrainRules.careLater.0
        case .failed: return "I couldn't forget that just now, so I still have it. Please try again."
        case .none:
            return "I can't find your last message in my memory, so I haven't deleted anything. You can check in Memory on your iPhone."
        }
    }

    // MARK: their words (memory.py's rules, the same patterns)

    static let all = PyRegex(#"(?:(?:oh|ok|okay|actually|wait|no|hmm|um|amika|hey amika|please|so|right|sorry)\s)*(?:(?:please\s|can you\s|could you\s|would you\s|just\s)*)(?:forget (?:that|about that|what i (?:just )?(?:said|told you)|i said that|i (?:just )?said that)|don't remember that|scratch that from your memory|delete that from your memory)(?:\s(?:please|amika|thanks|thank you|okay|ok|for me|for good|forever|completely))*"#)
    static let yes = PyRegex(#"(?:yes|yeah|yep|yup)(?: (?:yes|please|amika|do it|forget it))*|(?:please )?do it(?: (?:please|amika))*"#)
    static let no = PyRegex(#"(?:no|nope|nah)(?: (?:no|thanks|thank you|please|amika|don't|leave it|keep it))*|(?:please )?(?:don't|leave it|keep it|forget it|never ?mind)(?: (?:please|amika))*"#)
    static let privateWords = PyRegex(#"\b(?:doctor\w*|gp|hospital\w*|clinic\w*|diagnos\w*|cancer\w*|tumou?r\w*|hiv|aids|sti|std|herpes|pregnan\w*|miscarr\w*|abort\w*|ivf|fertility|depress\w*|anxi\w*|bipolar|adhd|autis\w*|therap\w*|counsell?\w*|psych\w*|medic\w*|pills?|tablets?|prescri\w*|dos(?:e|es|age)|insulin|surg\w*|operation|ill|illness\w*|sick\w*|disease\w*|disorder\w*|condition|blood|biops\w*|scans?|symptom\w*|infect\w*|rash\w*|lump\w*|pain\w*|hurt\w*|injur\w*|periods?|weight|overweight|sex\w*|gay|lesbian|bisexual|trans\w*|queer|virgin\w*|porn\w*|affair\w*|cheat\w*|divorc\w*|separat\w*|abus\w*|assault\w*|rap(?:e|ed|ist)|violen\w*|hit|drunk|drinking|alcohol\w*|drugs?|cocaine|weed|addict\w*|rehab|gambl\w*|debts?|owe[sd]?|bankrupt\w*|loans?|salar\w*|wages?|sacked|fired|redundan\w*|arrest\w*|police|court|prison|jail|crim\w*|lawyer\w*|solicitor\w*|immigra\w*|asylum|visa|religi\w*|church|mosque|synagogue|temple|funeral\w*|died|dead|death|die|dying|kill\w*|suicid\w*|secret\w*|asham\w*|embarrass\w*|passed away|laid off|bab(?:y|ies)|ex|lie[ds]?|lying|cr(?:y|ied|ying)|mortgage|vot(?:e|ed|ing)|password\w*|passcode\w*|pin|crush|kiss\w*|slept|naked|nudes?|stole|steal\w*|hate[ds]?|\d+\w*)\b"#, ignoreCase: true)
    /// memory.py FORGET_QUOTE: their words in her question, on one line.
    static let quoteLength = 80

    /// memory.py `_plain`: their words for a closed grammar, lower case, one apostrophe, no punctuation. A digit, or
    /// a letter past a to z, stays as "#", which no grammar here holds: "Yes, 42." is no yes.
    static func plain(_ text: String) -> String {
        let kept = MemoryRules.straight(text).lowercased().unicodeScalars.map { u -> Character in
            (u.value >= 97 && u.value <= 122) || u == "'" ? Character(u) : Py.isWord(u) && u != "_" ? "#" : " "
        }
        return String(kept).split(separator: " ").joined(separator: " ")
    }

    /// memory.py `_same_words`: words and numbers only, lower case: two copies of the same words are the same.
    static func sameWords(_ text: String) -> String {
        MemoryRules.straight(text).lowercased().unicodeScalars.split { !(Py.isWord($0) && $0 != "_") }
            .map { MemoryRules.scalarsString($0) }.joined(separator: " ")
    }

    /// memory.py `forget_quote`: their words for her question, cut to one line.
    static func quote(_ text: String) -> String {
        let said = MemoryRules.oneLine(text, limit: 1200).replacingOccurrences(of: "\"", with: "'")
        guard said.unicodeScalars.count > quoteLength else { return said }
        var cut = Py.prefix(said, quoteLength - 1)
        while let last = cut.last, last.isWhitespace { cut.removeLast() }
        return cut + "\u{2026}"
    }

    /// memory.py `forget_private`: what she does not read aloud.
    static func isPrivate(_ text: String) -> Bool {
        privateWords.test(text) || MemoryRules.distress.test(text) || MemoryRules.low.test(text)
    }

    /// memory.py `_YES_MARKS`: all a yes may hold: a to z, spaces and plain punctuation. Any other sign (a full-width
    /// question mark, a cross, a thumb down) makes it no clear yes.
    static let yesMarks = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz' \t\r\n\u{A0}.,!;:\u{2026}\u{2013}\u{2014}-".unicodeScalars)

    /// memory.py `_forget_answer`: a clear yes, a no, or nil (any other message).
    static func answer(_ text: String) -> Bool? {
        let said = plain(text)
        if text.contains("?") { return nil }
        if yes.fullmatch(said) != nil { return MemoryRules.straight(text).unicodeScalars.allSatisfy(yesMarks.contains) ? true : nil }
        return no.fullmatch(said) != nil ? false : nil
    }
}
