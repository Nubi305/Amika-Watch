import Foundation

// care-after, message E: on a flagged turn, and on every turn of a care episode, no text a mind wrote reaches the person
// unless it passed the care check. Her own mind's turns are checked inside BrainSession.turn (BrainCrisisCare, before a
// word goes out). This is the same check for every other text of a mind's: the Mac's reply as the iPhone reads it, Lite,
// Apple's model, a Look, and a reply already on its way when the flag lands. bridge/care_reply.py is the Bridge's.
// It is a pure function of the words: there is no way for it not to run, and it never gives back nothing.

public enum CareReply {
    /// What stands in place of her words when a flag lands after some of them were shown: fixed, never a mind's.
    public static let line = LateFlag.lineNothingUndone

    /// What the check needs to know about a care turn.
    public struct Check: Sendable, Equatable {
        /// The turn itself is flagged; else it is a later turn of the episode.
        public var flagged: Bool
        /// Which care turn this is: it turns the gentle lines, so she does not say the same one twice in a row.
        public var n: Int
        /// What she was shown this turn (the clock, their day): a plain answer may use those words only.
        public var context: String
        /// The emergency number of the help card in their country (Settings), "" where it has none.
        public var emergency: String

        public init(flagged: Bool, n: Int = 0, context: String = "", emergency: String = "") {
            self.flagged = flagged
            self.n = n
            self.context = context
            self.emergency = emergency
        }
    }

    /// The emergency number the help card shows with these settings, "" where it has none.
    public static func emergency(_ settings: AmikaSettings) -> String { CrisisCountry.resolve(setting: settings.crisisCountry).helpline.emergency }

    /// The same from the settings as the iPhone keeps them (PhoneModel's "amika.settings"): her turn asks off the main actor.
    public static func emergency(saved: Data?) -> String {
        emergency(saved.flatMap { try? JSONDecoder().decode(AmikaSettings.self, from: $0) } ?? AmikaSettings())
    }

    /// The whole text is sentences of the list (persona/care_lines.txt) and her fixed care lines, each with its end mark
    /// and a space after it. What tells them to call now, and the emergency sentence (`emergency`'s number or none, never
    /// another), only beside the help line.
    public static func passes(_ text: String, emergency number: String = "") -> Bool {
        let sentences = BrainRules.crisisSentence.findall(text)
        guard let last = sentences.last?.pyRStrip().unicodeScalars.last, sentences.joined() == text,
              ".!?".unicodeScalars.contains(last), sentences.dropLast().allSatisfy({ ended.found($0) }) else { return false }
        let urgent = BrainCrisisCare.urgent.union(["", number].flatMap { keys(BrainCrisisCare.emergency($0)) })
        let said = Set(sentences.map(BrainCrisisCare.key))
        return said.isSubset(of: BrainCrisisCare.lines.union(fixed).union(urgent))
            && (BrainCrisisCare.helps(text) || said.isDisjoint(with: urgent))
    }

    /// The whole text is her fixed care lines (and the emergency sentence, `emergency`'s number or none): no mind wrote it,
    /// whatever badge stands beside it (the UI tests' `made-by`).
    public static func isFixed(_ text: String, emergency number: String = emergency(AmikaSettings())) -> Bool {
        let said = Set(keys(text))
        return !said.isEmpty && said.isSubset(of: fixed.union(["", number].flatMap { keys(BrainCrisisCare.emergency($0)) }))
    }

    private static let ended = PyRe(#"[.!?]\s+$"#)
    private static func keys(_ text: String) -> [String] { BrainRules.crisisSentence.findall(text).map(BrainCrisisCare.key) }

    /// What she says on a care turn for `text`, whatever a mind wrote: the text itself when it passes, else what the
    /// closed list leaves of it with her fixed lines. Empty in, a fixed line out. `his`: their words of the turn.
    public static func said(_ text: String, his: String, check: Check) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if passes(text, emergency: check.emergency), !check.flagged || text == line
            || (BrainCrisisCare.stays(text) && text.hasSuffix(BrainCrisisCare.flaggedHelp(check.emergency).text)) { return text }
        let own = text.isEmpty ? [] : [BrainSegment(text, BrainCrisisCare.stay.tone)]
        let lead = Honesty.asks(his, earlier: []) ? BrainHonesty.repair([], question: his).0 : []
        let (out, _) = check.flagged ? BrainCrisisCare.repair(own, lead: lead, number: check.emergency)
            : BrainCrisisCare.tend(own, his: his, context: check.context, n: check.n, lead: lead)
        return out.map(\.text).joined(separator: " ")
    }

    private static let fixed: Set<String> = {
        let lines = [BrainRules.crisisStaySegment, BrainRules.crisisHelpSegment, BrainRules.careSorry, BrainRules.careTakenBack,
                     BrainRules.careNight, BrainRules.careMorning, BrainRules.careNotNow, BrainRules.careLater, BrainRules.careHere, BrainRules.careGlad, BrainRules.careAsk]
            + BrainRules.careGentle
        let texts = lines.map(\.0) + [line, Honesty.honestLine, Honesty.honestNoLine, Honesty.honestPlainLine]
        return Set(texts.flatMap { BrainRules.crisisSentence.findall($0).map(BrainCrisisCare.key) })
    }()
}

/// Which turns are care turns, as the iPhone asks for its check: the flagged ones by id, and the episode's.
public struct CareTurns: Sendable, Equatable {
    static let kept = 32
    private var flagged: [String] = []
    private var checked = 0

    public init() {}

    /// Turn `id` is flagged. True the first time: words of hers already out are taken back once.
    public mutating func flag(_ id: String) -> Bool {
        guard !flagged.contains(id) else { return false }
        flagged = Array((flagged + [id]).suffix(Self.kept))
        return true
    }

    public func isFlagged(_ id: String) -> Bool { flagged.contains(id) }

    /// What the words of turn `id` must pass, nil on an ordinary turn. `episode`: SpeaksFirstBook.careWords for it.
    public mutating func check(_ id: String?, episode: Bool, context: String) -> CareReply.Check? {
        let isFlagged = id.map(isFlagged) ?? false
        guard isFlagged || episode else { return nil }
        checked += 1
        return CareReply.Check(flagged: isFlagged, n: checked, context: context)
    }
}

extension PhoneTurnOutbox {
    /// Message E: turn `turnId` waits for the Mac with what she said in the end, never the words that were taken back.
    public mutating func replace(turnId: String, amika: String) -> Bool {
        guard pending.contains(where: { $0.turnId == turnId && $0.amika != amika }) else { return false }
        var turns = drain()
        for i in turns.indices where turns[i].turnId == turnId { turns[i].amika = amika }
        restore(turns, now: .distantPast)  // its age is judged where it always was: at load and before an upload
        return true
    }
}

extension LiteHistory {
    /// The same for a Lite turn, found by their words (a Lite turn has no id): the newest one.
    public mutating func replace(user: String, amika: String) -> Bool {
        guard let i = pending.lastIndex(where: { $0.user == user }), pending[i].amika != amika else { return false }
        var turns = drain()
        turns[i].amika = amika
        restore(turns)
        return true
    }
}
