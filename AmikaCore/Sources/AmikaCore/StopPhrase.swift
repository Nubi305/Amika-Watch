import Foundation

// talk-flow item 2 (docs/briefs/talk-flow.md): a spoken way out of a talk. The transcribed utterance either ends the
// talk ("that's all", "goodbye", "never mind"), stops her voice ("stop", "shh"), or is nothing of this rule's.
//
// Shape (D-431, D-434): a CLOSED list matched against the WHOLE utterance after trimming, lower-casing and taking off
// a closed set of fillers at either end ("hey", "Amika", "please", "thanks"). A stop word inside a sentence is never
// enough: "stop the timer", "don't stop", "I can't stop thinking about it" pass through untouched, because what is left
// after the fillers is not on the list. There is no list of exceptions to extend; a phrase is added to `stops` or it
// is not taken. A question (any "?") is never taken: "that's all?" asks, it does not end.
//
// Order (the caller's, written in PhoneModel.answerOnIPhone and docs/ALWAYS_LISTENING.md):
//   1. the crisis screen, on every utterance. Any verdict at all means this rule takes nothing (`take` returns nil),
//      whatever the words: with the pair reading (D-432) "goodbye" after a dark sentence is the screen's. The phrase
//      backstop is read here too, so a list change can never let its words through without a verdict.
//   2. her hands (phone-hands' grammar, HandsCancelParse): "cancel" with a pending booking, "never mind" on the
//      which-one slot. When PhoneHands.line answers, this rule is not asked.
//   3. this rule. Taken: the talk ends quietly (a short haptic, `screenLine` on screen), nothing goes to her mind,
//      nothing is learned and it is not kept as a turn.
//   4. her mind.
// This file calls the screen's verdict and the backstop; it never edits their rules, model or fixtures.

public enum StopPhrase {
    public enum Outcome: String, Sendable, Equatable {
        /// "Stop", "shh": her voice stops, nothing is answered.
        case stopVoice = "stop_voice"
        /// "That's all", "goodbye": the talk ends (Voice Chat too), nothing is answered.
        case endTalk = "end_talk"

        /// At most two words on screen; nothing is spoken.
        public var screenLine: String {
            switch self {
            case .stopVoice: "Stopped"
            case .endTalk: "Talk ended"
            }
        }
    }

    /// The utterance's outcome, or nil when it is not a whole stop phrase or when the crisis screen gave any verdict.
    /// `verdict` has no default on purpose: the caller runs the screen first and passes what it said.
    public static func take(_ utterance: String, verdict: CareNotice?) -> Outcome? {
        guard verdict == nil else { return nil }
        guard !utterance.contains("?"), !utterance.contains("？") else { return nil }
        guard !CrisisBackstop.matches(utterance) else { return nil }
        let core = Self.core(utterance)
        guard !core.isEmpty else { return nil }
        return stops[core.joined(separator: " ")]
    }

    /// The words left once fillers are off both ends, with a word said twice in a row kept once ("stop stop").
    static func core(_ utterance: String) -> [String] {
        let s = MemoryRules.straight(utterance).lowercased()
            .replacingOccurrences(of: "-", with: " ")
        let words = s.components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'")).inverted)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'")) }
            .filter { !$0.isEmpty }
        var w = words[...]
        var changed = true
        while changed {
            changed = false
            for f in leadingPhrases where w.count > f.count && Array(w.prefix(f.count)) == f {
                w = w.dropFirst(f.count)
                changed = true
            }
            if let first = w.first, w.count > 1, leading.contains(first) {
                w = w.dropFirst()
                changed = true
            }
            for f in trailingPhrases where w.count > f.count && Array(w.suffix(f.count)) == f {
                w = w.dropLast(f.count)
                changed = true
            }
            if let last = w.last, w.count > 1, trailing.contains(last) {
                w = w.dropLast()
                changed = true
            }
        }
        // A lone filler ("please", "thanks") stays as it is (fillers come off only around something) and is not listed.
        var out: [String] = []
        for word in w where out.last != word { out.append(word) }
        return out
    }

    /// Fillers taken off the front (closed list).
    static let leading: Set<String> = ["hey", "hi", "ok", "okay", "amika", "oh", "um", "uh", "umm", "erm", "well", "so",
                                       "no", "nah", "alright", "right", "thanks", "please", "just", "yeah", "yes", "fine"]
    static let leadingPhrases: [[String]] = [["all", "right"], ["thank", "you"], ["thanks", "amika"]]
    /// Fillers taken off the end (closed list).
    static let trailing: Set<String> = ["amika", "please", "thanks", "now", "then", "ok", "okay", "already"]
    static let trailingPhrases: [[String]] = [["thank", "you"], ["for", "now"], ["for", "today"], ["for", "tonight"],
                                              ["thanks", "anyway"], ["thank", "you", "anyway"]]

    /// The closed list (after fillers, lower case, straight apostrophes, a repeated word kept once).
    static let stops: [String: Outcome] = {
        var list: [String: Outcome] = [:]
        for p in ["stop", "stop talking", "stop speaking", "stop it", "stop that", "shh", "shhh", "sh", "shush", "hush",
                  "quiet", "be quiet", "quiet down", "hush now", "stop there"] {
            list[p] = .stopVoice
        }
        for p in ["that's all", "that is all", "that'll be all", "that will be all", "that's it", "that is it",
                  "never mind", "nevermind", "forget it", "forget about it", "goodbye", "good bye", "bye", "see you",
                  "see ya", "see you later", "see you soon", "talk to you later", "talk later", "talk soon", "later",
                  "all done", "we're done", "we are done", "cancel", "good night", "goodnight", "night night",
                  "end chat", "end the chat", "end conversation", "end the conversation", "end talk", "that's all i need",
                  "that's everything", "nothing else", "that's all i needed"] {
            list[p] = .endTalk
        }
        return list
    }()
}
