import Foundation

/// What of an Amika Lite answer may be on screen while the model is still writing it (the Lite honesty follow-up,
/// gap 2). Before this the draft showed every streamed snapshot as it came, so a sentence the finished answer drops
/// (the every-turn backstop's two kinds of false denial) could be read for a moment before it went.
///
/// The draft is the snapshot's whole sentences, passed through `Honesty.said` with the same `to:`, `earlier:` and
/// `crisis:` the finished answer gets: one rule, not a copy. What is shown:
/// - nothing while a reply is held (`Honesty.holdsReply`: a plain ask she reads); the finished answer comes whole;
/// - a sentence only once text follows its end mark, so it is complete, and only where `LiteBudget.clip` cannot cut it
///   off the finished answer (at or before the last space within the clip's reach);
/// - never the honest line the rule adds: it is in the finished answer, in its place there; the draft keeps to the
///   model's own sentences, in its order;
/// - from two words up, and never shrinking: a snapshot that would drop a sentence already shown leaves the draft as
///   it was.
/// Her voice is untouched: it starts with the finished answer (PhoneModel.relayLite), as before.
public struct LiteDraft: Sendable {
    public let userText: String
    public let earlier: [String]
    public let crisis: Bool
    /// What the draft shows now ("" for nothing).
    public private(set) var text = ""
    private let holds: Bool

    public init(userText: String, earlier: [String] = [], crisis: Bool = false) {
        self.userText = userText
        self.earlier = earlier
        self.crisis = crisis
        holds = Honesty.holdsReply(to: userText, earlier: earlier)
    }

    /// The draft for this snapshot of the streamed reply (the whole text so far, as Foundation Models gives it).
    public mutating func shown(for partial: String) -> String {
        guard !holds, let prefix = Self.wholeSentences(of: partial) else { return text }
        let ruled = Honesty.said(prefix, to: userText, earlier: earlier, crisis: crisis)
        let own = Set(Self.sentences(prefix))
        let added = Set([Honesty.honestLine, Honesty.honestNoLine, Honesty.honestPlainLine].flatMap(Self.sentences))
        // The honest line the rule adds goes in the finished answer only; the model's own sentences stay as ruled.
        let all = Self.sentencesKeepingText(ruled)
        let kept = all.filter { !(added.contains($0.key) && !own.contains($0.key)) }
        let candidate = kept.count == all.count ? ruled.trimmingCharacters(in: .whitespacesAndNewlines)
            : kept.map(\.text).joined(separator: " ")
        guard Self.words(candidate) >= 2, Self.isInOrder(Self.sentences(text), in: Self.sentences(candidate)) else { return text }
        text = candidate
        return text
    }

    // MARK: - sentences, as Honesty splits them

    private static let sentenceRule = try? NSRegularExpression(pattern: Honesty.sentencePattern)
    private static let wordRule = try? NSRegularExpression(pattern: Honesty.wordPattern)
    private static let marks: Set<Character> = [".", "!", "?", "。", "！", "？"]

    private static let quoteRule = try? NSRegularExpression(pattern: Honesty.coreQuotePattern, options: [.caseInsensitive])
    /// Where a quote could open (Honesty.coreQuotePattern's openers): a double quote, or a single one after no letter.
    private static let openerRule = try? NSRegularExpression(pattern: #"(?:^|[^\w'‘])(['‘])|([\"“])"#)

    /// The snapshot up to the end of its last sentence that is complete and that the clip keeps; nil if none is.
    ///
    /// Judged as the finished text could still be judged (core reviewer, LD-1 and LD-2): the backstop blanks quoted
    /// spans over the whole text before it reads sentences, so a quote that opened and has not closed can still turn
    /// what precedes its close into one sentence, and a kept one into a dropped denial. So, closed side: quotes that
    /// have closed are blanked as the backstop blanks them (a mark inside one ends no sentence), and from a quote that
    /// is still open nothing is shown until it closes (the stream's end closes it: the finished answer is shown then).
    static func wholeSentences(of partial: String) -> String? {
        guard let sentenceRule else { return nil }
        let body = String(partial.drop { $0.isWhitespace })  // LiteBudget.clip trims too
        let ns = body as NSString
        // LiteBudget.clip keeps at most the text before the last space in its first maxReplyChars - 1 characters
        // (when the answer is longer); a sentence ending at or before that space is kept whatever comes after.
        let reach = String(body.prefix(LiteBudget.maxReplyChars - 1)) as NSString
        let lastSpace = reach.range(of: " ", options: .backwards).location
        guard lastSpace != NSNotFound else { return nil }
        let whole = NSRange(location: 0, length: ns.length)
        let masked = NSMutableString(string: body)
        for match in quoteRule?.matches(in: body, options: [], range: whole) ?? [] {
            // A span that closes on the snapshot's last character may not be closed (a letter after a single quote
            // makes it an apostrophe): it stays open.
            guard match.range.location + match.range.length < ns.length else { continue }
            masked.replaceCharacters(in: match.range, with: String(repeating: " ", count: match.range.length))
        }
        let openAt = openerRule?.firstMatch(in: masked as String, options: [], range: whole).map { match in
            [match.range(at: 1), match.range(at: 2)].first { $0.location != NSNotFound }?.location ?? match.range.location
        } ?? ns.length
        var end: Int?
        for match in sentenceRule.matches(in: masked as String, options: [], range: whole) {
            let after = match.range.location + match.range.length
            guard after < ns.length else { break }  // nothing follows it yet: it may go on
            let piece = masked.substring(with: match.range)
            let core = piece.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let last = core.last, marks.contains(last) else { continue }
            // "..." is one mark ("…") in the rule's own reading (Honesty.normalise): not a sentence's end there.
            let run = String(core.reversed().prefix { marks.contains($0) })
            guard !run.contains("...") else { continue }
            let markEnd = match.range.location + (piece as NSString).range(of: core).location + (core as NSString).length
            guard markEnd <= lastSpace, markEnd <= openAt else { break }
            end = markEnd
        }
        return end.map { ns.substring(to: $0) }
    }

    /// Its sentences, as the honesty rule reads them (normalised, trimmed, each with a word): what two texts are
    /// compared by.
    public static func sentences(_ text: String) -> [String] { sentencesKeepingText(text).map(\.key) }

    private static func sentencesKeepingText(_ text: String) -> [(key: String, text: String)] {
        // Split as the rule splits: the whole text normalised first ("..." is one mark there, not a sentence's end).
        guard let sentenceRule else { return [] }
        let normal = Honesty.normalise(text), ns = normal as NSString
        return sentenceRule.matches(in: normal, options: [], range: NSRange(location: 0, length: ns.length)).compactMap { match in
            let piece = ns.substring(with: match.range).trimmingCharacters(in: .whitespacesAndNewlines)
            // A piece of marks alone (". . ." spaced out) is no sentence: the backstop's output can drop it, and a
            // draft compared by it would freeze (LD-3: such a dot can still differ between draft and answer).
            return words(piece) == 0 ? nil : (piece, piece)
        }
    }

    static func words(_ text: String) -> Int {
        wordRule?.numberOfMatches(in: text, options: [], range: NSRange(text.startIndex..., in: text)) ?? 0
    }

    /// Are `shown`'s sentences all in `answer`, in the same order (others may come between)?
    public static func isInOrder(_ shown: [String], in answer: [String]) -> Bool {
        var rest = answer[...]
        for one in shown {
            guard let at = rest.firstIndex(of: one) else { return false }
            rest = rest[rest.index(after: at)...]
        }
        return true
    }
}
