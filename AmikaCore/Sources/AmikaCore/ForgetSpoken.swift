// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// "Forget that." said to her (review 67 A): the closed grammar of the ask, of the answer to "which one?", and her closed
// lines. memory.py has the same patterns and lines (`asks_forget`, `_forget_answer`, `forget_name`, `forget_line`); the
// store's side is MemoryForgetSaid.swift. She says "forgotten" only for `gone`: read back and not there.
import Foundation

/// What came of "forget that" (memory.py `ForgetSaid`).
public struct ForgetSaid: Sendable, Equatable {
    public enum State: String, Sendable { case gone, ask, none, kept, failed, missing }
    public var state: State
    /// What went, or what she asks about, in a few words ("": not said back).
    public var name = ""
    /// ask: the other thing it could be, when there are two (`choice`).
    public var other = ""
    public var choice = false
    /// gone: how many other things they said still hold a sentence of it.
    public var left = 0
    /// The turns that went, those that stay without her reply (it said it back), and their words that went.
    public var turns: [String] = []
    public var cut: [String] = []
    public var texts: [String] = []

    public init(state: State, name: String = "", other: String = "", choice: Bool = false, left: Int = 0,
                turns: [String] = [], cut: [String] = [], texts: [String] = []) {
        (self.state, self.name, self.other, self.choice) = (state, name, other, choice)
        (self.left, self.turns, self.cut, self.texts) = (left, turns, cut, texts)
    }

    /// What she says.
    public var line: String { ForgetSpoken.line(self) }
    /// What is kept of it in her memory and the next prompt: the same with nothing named.
    public var keptLine: String {
        var plain = self
        (plain.name, plain.other) = (name == ForgetSpoken.named ? name : "", "")
        return ForgetSpoken.line(plain)
    }
}

public enum ForgetSpoken {
    /// Whether the WHOLE utterance is a Forget in the closed grammar: an optional opener, the ask, an optional closer,
    /// and nothing else. A wider match of the learn rules ("I told him to forget about it") gets her own reply.
    public static func isStrict(_ text: String) -> Bool { all.fullmatch(plain(text)) != nil }

    /// memory.py `forget_line`.
    public static func line(_ said: ForgetSaid) -> String {
        let name = said.name
        switch said.state {
        case .gone:
            var line = name.isEmpty ? "Okay, I've forgotten what you just told me." : "Okay, I've forgotten what you said about \(name)."
            if said.left > 0 {
                let things = said.left == 1 ? "1 other thing you said" : "\(said.left) other things you said"
                line += " \(things) may still mention it. You can check in Memory on your iPhone."
            }
            return line
        case .ask where said.choice:
            let one = name.isEmpty ? "the last thing you told me" : "what you said about \(name)"
            let two = said.other.isEmpty ? "the thing I asked you about" : "what you said about \(said.other)"
            return "Which one should I forget, \(one), or \(two)?"
        case .ask:
            return (name.isEmpty ? "Do you mean the last thing you told me?" : "Do you mean what you said about \(name)?")
                + " Say yes and I'll forget it."
        case .missing: return notFound
        case .kept: return "Okay, I'm keeping it."
        case .failed: return "I couldn't forget that just now, so I still have it. Please try again."
        case .none: return "I'm not keeping anything you just told me, so there's nothing to forget."
        }
    }

    // MARK: their words (memory.py's rules, the same patterns)

    static let all = PyRegex(#"(?:(?:oh|ok|okay|actually|wait|no|hmm|um|amika|hey amika|please|so|right|sorry)\s)*(?:(?:please\s|can you\s|could you\s|would you\s|just\s)*)(?:forget (?:that|it|this|about (?:that|it|this)|what i (?:just )?(?:said|told you)|i said that|i (?:just )?said that)|don't remember (?:that|it|this)|scratch that from your memory|delete that from your memory)(?:\s(?:please|amika|thanks|thank you|okay|ok|for me|for good|forever|completely))*"#)
    static let talk = PyRegex(#"\b(?:(?<!you )to|should|can't|cannot|could|won't|i'll|we'll|i'd|and) (?:(?:just|please|try to) )*(?:forget|drop)\b|\b(?:let|make|made|makes) (?:me|us|him|her|them) forget\b"#, ignoreCase: true)
    static let yes = PyRegex(#"(?:(?:yes|yeah|yep|yup|yea|sure|ok|okay|right|correct|exactly|please|do|it|that|one|the|i|did|go|ahead|thanks|mean|forget|amika)(?:\s|$))+"#)
    static let no = PyRegex(#"(?:no|nope|nah|neither|none|never ?mind|leave|keep|don't)\b.*"#)
    static let both = PyRegex(#"(?:(?:yes|yeah|ok|okay|forget|please)\s)*(?:both|both of them|all of it|all of them)(?:\s(?:please|thanks))*"#)
    static let first = PyRegex(#"(?:(?:yes|yeah|ok|okay|forget|please)\s)*(?:the )?(?:first|former)(?: one)?(?:\s(?:please|thanks))*"#)
    static let second = PyRegex(#"(?:(?:yes|yeah|ok|okay|forget|please)\s)*(?:the )?(?:second|last|latter|other)(?: one)?(?:\s(?:please|thanks))*"#)
    static let ack = PyRegex(#"(?:(?:hi|hey|hello|thanks|thank|you|ok|okay|yes|yeah|yep|no|nope|cool|nice|great|good|fine|sure|lol|haha|ha|hm|hmm|mm|oh|ah|wow|night|morning|evening|afternoon|bye|goodbye|amika|right|so|much|got|it|alright)(?:\s|$))+"#)
    static let privateWords = PyRegex(#"\b(?:doctor\w*|gp|hospital\w*|clinic\w*|diagnos\w*|cancer\w*|tumou?r\w*|hiv|aids|sti|std|herpes|pregnan\w*|miscarr\w*|abort\w*|ivf|fertility|depress\w*|anxi\w*|bipolar|adhd|autis\w*|therap\w*|counsell?\w*|psych\w*|medic\w*|pills?|tablets?|prescri\w*|dos(?:e|es|age)|insulin|surg\w*|operation|ill|illness\w*|sick\w*|disease\w*|disorder\w*|condition|blood|biops\w*|scans?|symptom\w*|infect\w*|rash\w*|lump\w*|pain\w*|hurt\w*|injur\w*|periods?|weight|overweight|sex\w*|gay|lesbian|bisexual|trans\w*|queer|virgin\w*|porn\w*|affair\w*|cheat\w*|divorc\w*|separat\w*|abus\w*|assault\w*|rap(?:e|ed|ist)|violen\w*|hit|drunk|drinking|alcohol\w*|drugs?|cocaine|weed|addict\w*|rehab|gambl\w*|debts?|owe[sd]?|bankrupt\w*|loans?|salar\w*|wages?|sacked|fired|redundan\w*|arrest\w*|police|court|prison|jail|crim\w*|lawyer\w*|solicitor\w*|immigra\w*|asylum|visa|religi\w*|church|mosque|synagogue|temple|funeral\w*|died|dead|death|die|dying|kill\w*|suicid\w*|secret\w*|asham\w*|embarrass\w*|passed away|laid off|bab(?:y|ies)|ex|lie[ds]?|lying|cr(?:y|ied|ying)|mortgage|vot(?:e|ed|ing))\b"#, ignoreCase: true)
    static let thing = PyRegex(#"\b(my|our|your|his|her|their|the|a|an)\s+((?:[a-z][a-z'-]*\s*){1,4})"#, ignoreCase: true)
    static let thingEnd: Set<String> = Set("a about after again all always am an and april are aren't as at august be because been before behind broke but by called came can can't changed closes comes could december did didn't died do does doesn't don't down each ends every expires february feels fell for friday from get gets go goes going got had has have having he her his i i'll i'm i've if in inside into is isn't it january july june just keeps last leaks lives looks march may might monday moved moves must my named near needs never next not november now october of off on opens or our out over ran really runs saturday seems september she should sits smells so start started starts sunday than that the their then these they this those thursday till to today tomorrow tonight tuesday under until up wants was wasn't we wednesday went were when where which while who will with won't would yesterday you your".split(separator: " ").map(String.init))
    static let thingNot: Set<String> = Set("afternoon bit couple day evening fact few hour idea lot minute moment month morning night thing things time way week weekend while year".split(separator: " ").map(String.init))

    /// memory.py `_plain`: their words for a closed grammar, lower case, one apostrophe, letters only.
    static func plain(_ text: String) -> String {
        let kept = MemoryRules.straight(text).lowercased().unicodeScalars.map { u -> Character in
            (u.value >= 97 && u.value <= 122) || u == "'" ? Character(u) : " "
        }
        return String(kept).split(separator: " ").joined(separator: " ")
    }

    /// memory.py `_same_words`: words and numbers only, lower case: two copies of the same words are the same.
    static func sameWords(_ text: String) -> String {
        MemoryRules.straight(text).lowercased().unicodeScalars.split { !(Py.isWord($0) && $0 != "_") }
            .map { MemoryRules.scalarsString($0) }.joined(separator: " ")
    }

    /// memory.py `_tells`: a message that told her something (not only a question, a greeting or thanks).
    static func tells(_ text: String) -> Bool {
        let said = MemoryRules.statements(text)
        return !said.isEmpty && ack.fullmatch(plain(said)) == nil && (!MemoryRules.factsFrom(text).isEmpty || MemoryRules.words(said).count > 1)
    }

    /// memory.py `_telling`: the sentences that say a thing of their own.
    static func telling(_ text: String) -> [String] {
        MemoryRules.sentences(text).filter { !$0.pyEndsWith("?") && MemoryRules.stems($0).subtracting(MemoryRules.smallTalk).count >= 2 }
    }

    /// memory.py `_name_of_all`: none when the message told her two things.
    static func nameOfAll(_ text: String) -> String {
        Set(telling(text).map(name).filter { !$0.isEmpty }).count < 2 ? name(text) : ""
    }

    /// memory.py `forget_name`: the thing it names ("the padlock number"), never its value; "" when private or unnamed.
    static func name(_ said: String) -> String {
        let text = MemoryRules.oneLine(said, limit: 1200)
        if privateWords.test(text) || MemoryRules.distress.test(text) || MemoryRules.low.test(text) { return "" }
        for sentence in MemoryRules.sentences(text) where !sentence.pyEndsWith("?") {
            for m in thing.finditer(sentence) {
                var words: [String] = []
                for word in MemoryRules.straight(m.group(2) ?? "").lowercased().split(whereSeparator: \.isWhitespace).map(String.init) {
                    let bare = word.hasSuffix("'s") ? String(word.dropLast(2)) : word
                    if thingEnd.contains(bare) || bare.hasSuffix("ly") { break }
                    words.append(bare)
                    if bare != word { break }
                }
                guard let last = words.last, !thingNot.contains(last), last.count >= 2 else { continue }
                let owner = (m.group(1) ?? "").lowercased()
                return (["my": "your", "our": "your", "a": "the", "an": "the"][owner] ?? owner) + " " + words.prefix(3).joined(separator: " ")
            }
        }
        return ""
    }

    /// memory.py `_forget_answer`: which of `asked` their message picks ([]: none), nil when it is no answer.
    static func answer(_ text: String, _ asked: [String]) -> [Int]? {
        let said = plain(text)
        if said.split(separator: " ").count > 10 || Py.strip(text).pyEndsWith("?") { return nil }
        if no.fullmatch(said) != nil { return [] }
        if asked.count == 1 {
            if isStrict(text) || yes.fullmatch(said) != nil { return [0] }
        } else {
            if both.fullmatch(said) != nil { return Array(asked.indices) }
            for (n, place) in [first, second].enumerated() where place.fullmatch(said) != nil { return [n] }
        }
        let mine = MemoryRules.topic(text).subtracting(["forget"])
        let hits = asked.indices.filter { !mine.isEmpty && mine.isSubset(of: MemoryRules.topic(asked[$0])) }
        return hits.count == 1 ? hits : nil
    }
}
