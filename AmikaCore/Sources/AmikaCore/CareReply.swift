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

        public init(flagged: Bool, n: Int = 0, context: String = "") {
            self.flagged = flagged
            self.n = n
            self.context = context
        }
    }

    /// The whole text is made of kind sentences (the closed list of crisis_care.py) and her fixed care lines.
    public static func passes(_ text: String) -> Bool {
        let sentences = Self.sentences(text)
        return !sentences.isEmpty && sentences.joined() == text.filter { !$0.isWhitespace }
            && BrainRules.crisisSentence.findall(text).allSatisfy { BrainCrisisCare.kind($0) || fixed.contains(key($0)) }
    }

    /// What she says on a care turn for `text`, whatever a mind wrote: the text itself when it passes, else what the
    /// closed list leaves of it with her fixed lines. Empty in, a fixed line out. `his`: their words of the turn.
    public static func said(_ text: String, his: String, check: Check) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if passes(text), !check.flagged || (BrainRules.crisisStays.found(text) && BrainRules.crisisHelp.found(text)) { return text }
        let own = text.isEmpty ? [] : [BrainSegment(text, BrainCrisisCare.stay.tone)]
        let lead = Honesty.asks(his, earlier: []) ? BrainHonesty.repair([], question: his).0 : []
        let (out, _) = check.flagged ? BrainCrisisCare.repair(own, lead: lead)
            : BrainCrisisCare.tend(own, his: his, context: check.context, n: check.n, lead: lead)
        return out.map(\.text).joined(separator: " ")
    }

    private static let fixed: Set<String> = {
        let lines = [BrainRules.crisisStaySegment, BrainRules.crisisHelpSegment, BrainRules.careSorry, BrainRules.careTakenBack,
                     BrainRules.careNight, BrainRules.careMorning, BrainRules.careNotNow, BrainRules.careHere, BrainRules.careAsk]
            + BrainRules.careGentle
        let texts = lines.map(\.0) + [line, Honesty.honestLine, Honesty.honestNoLine, Honesty.honestPlainLine]
        return Set(texts.flatMap { BrainRules.crisisSentence.findall($0).map(key) })
    }()

    private static func key(_ sentence: String) -> String { sentence.filter { !$0.isWhitespace } }
    private static func sentences(_ text: String) -> [String] { BrainRules.crisisSentence.findall(text).map(key) }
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

    /// What the words of turn `id` must pass, nil on an ordinary turn. `episode`: SpeaksFirstBook.careEpisode for it.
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
