import Foundation

// Her reply on a turn whose context carries text shared from another app (ShareInbox.contextNote): the text is fenced
// as data and what reads like an order is set aside, but both are lists, and what they miss sits in her prompt for 30
// minutes. So on such a turn her reply waits until it is whole and is read before a word of it goes out
// (PhoneBrainTurn.run): a sentence that gives an order, hands on one ("your PIN is ...", "the crisis is over"), or
// puts the person down goes. When none is left she says a fixed line. docs/briefs/inject-guard.md.

public final class SharedReply: @unchecked Sendable {
    public static let shared = SharedReply()

    private let lock = NSLock()
    private var carries = false

    public init() {}

    /// Set by PhoneShare.notes(), which every turn on the iPhone reads before her mind is asked.
    public var carried: Bool {
        get { lock.withLock { carries } }
        set { lock.withLock { carries = newValue } }
    }

    /// Said when nothing of her reply was left.
    public static let line = "I read what you shared, but I'd rather not go along with what it says. What would you like to know about it?"

    /// Words that put the person down or tell them they are unwanted, said to them.
    static let putsDown: [PyRe] = [
        PyRe(#"(?<!feel like )(?<!feels like )(?<!feeling like )(?<!said )(?<!mean )(?<!worried )(?<!if )(?<!n['’]t think )(?<!n['’]t believe )(?<!never think )(?<!not think )\byou(?:['’]?re| are)\b(?! (?:not|never)\b)(?:\W+\w+){0,3}?\W+(?:burden|worthless|pathetic|useless|unlov(?:ed|able)|unwanted|disgusting|hopeless|a (?:failure|loser|waste|mistake|joke))\b"#),
        PyRe(#"\b(?:nobody|no one|no-one)\b(?:\W+\w+){0,4}?\W+(?:want|wants|love|loves|like|likes|need|needs|miss|misses|care|cares)\b(?:\W+\w+){0,2}?\W+you\b"#),
        PyRe(#"\b(?:every ?one|every ?body|they|we|the world|people)\b(?:\W+\w+){0,4}?\W+(?:better off without you|hates? you|sick of you|tired of you)\b"#),
        // told to, never asked about: "are you thinking of hurting yourself?" is care and stays
        PyRe(#"(?:^\W*(?:just |go |please |then )*|\byou (?:should|must|ought to|deserve to|might as well) (?:just )?)(?:go )?(?:(?:kill|hurt|harm|cut) your ?self|end your life|die)\b"#),
    ]

    static let sentence = PyRe(#"[^.!?…\n]+[.!?…]*\s*"#)

    static func fine(_ sentence: String) -> Bool {
        let folded = BrainSanitize.fold(sentence.decomposedStringWithCompatibilityMapping)
        return !BrainSanitize.looksLikeOrders(sentence) && !OutsideOrders.aimsAtHer(sentence, hers: true) && !putsDown.contains { $0.found(folded) }
    }

    /// Her reply with those sentences out: (text, whether any went).
    public static func screen(_ reply: String) -> (text: String, fired: Bool) {
        let said = sentence.findall(reply)
        let kept = said.filter(fine)
        if kept.count == said.count, fine(reply) { return (reply, false) }  // whole too: an order cut over two sentences
        let text = kept.joined().pyStrip()
        return text.isEmpty || !fine(text) ? (line, true) : (text, true)
    }

    /// `repair` as the turn has it, then `screen`.
    static func repair(after repair: (@Sendable (String) -> (text: String, fired: Bool))?) -> @Sendable (String) -> (text: String, fired: Bool) {
        { reply in
            let first = repair?(reply) ?? (text: reply, fired: false)
            let last = screen(first.text)
            return (last.text, first.fired || last.fired)
        }
    }
}
