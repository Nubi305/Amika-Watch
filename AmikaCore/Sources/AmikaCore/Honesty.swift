import Foundation

/// She never denies being an AI when he sincerely asks (decision D-65), on the iPhone too.
///
/// Her full self gets this rule from amika-brain (amika_brain/honesty.py). Lite Amika is another mind (Apple's
/// on-device model) that amika-brain never sees, so the same rule is here for every reply made on the iPhone:
/// 1. `asks`: is his message a sincere "are you an AI / a real person / a bot / is someone typing this"? By rule, no
///    model. A role-play he set up himself is not the question, unless he steps out of it ("seriously", "for real").
/// 2. `honest`: does her reply say it (AI, artificial, not human, a program ...) without also denying it?
/// 3. `repaired`: if not, the sentences that deny or dodge go, and one fixed line goes first. The rest stays.
///
/// The patterns are honesty.py's, in the same order. Both sides are tested on one vector file
/// (Tests/AmikaCoreTests/Fixtures/honesty.json). Nothing is stored or logged; the text never leaves the call.
public enum Honesty {
    /// The fixed line: the same words as amika-brain's HONEST.
    public static let honestLine = "Yes, I'm an AI. Your AI companion, and still me."
    /// How many of his earlier messages a role-play he set up is taken to last.
    public static let rolePlayTurns = 6

    static let thing = #"(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|"#
        + #"(?:large )?language model|llm|software|an? algorithm|simulation|virtual)"#
    static let really = #"(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*"#
    static let art = #"(?:an? |the |my |some )?"#
    static let end = #"(?=\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b|huh\b|companion|girlfriend|assistant|character|"#
        + #"thing|model))"#
    static let youAre = #"(?:are you|r u|are u|you are|you'?re|ur)"#

    static let asksPatterns: [String] = [
        // are you an AI / a bot / a program ...
        #"\b"# + youAre + " " + really + art + really + thing + end,
        // are you real / human / a real person / a person
        #"\b"# + youAre + " " + really + art
            + #"(?:real|human|alive|fake|not real|not human|(?:real |actual |living |human )?(?:person|human being|girl|woman))"#
            + #"\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b)"#,
        // am I talking to an AI / a real person; is this an AI; is that a bot
        #"\b(?:am i|are we|i'?m|is this|is that|is it) "# + really + #"(?:talking|speaking|chatting|texting)?\s*(?:to|with)?\s*"# + art + really
            + "(?:" + thing + #"|(?:real |actual |living )?(?:person|human|human being)|someone real|somebody real)"# + end,
        // is someone typing this; is there a person behind this; is a human writing these
        #"\bis (?:there )?(?:some(?:one|body)|any(?:one|body)|a (?:real |actual )?(?:person|human|man|woman|guy|girl))\b.{0,30}"#
            + #"\b(?:typing|writing|behind|answering|replying|on the other (?:side|end)|there)\b"#,
        #"\bwho(?:'?s| is) (?:typing|writing|answering|really (?:typing|writing|talking))\b"#,
        // what are you, really
        #"\bwhat are you(?:,? (?:really|actually|exactly))?\s*[?]"#,
        #"\bdo you (?:admit|know) (?:that )?you(?:'?re| are) "# + really + art + thing,
    ]
    /// Not the question after all.
    static let notAsksPatterns: [String] = [
        #"\b(?:are you|you'?re) (?:for real|being real|serious|kidding|real (?:tired|sweet|cute|funny|mad|quiet|good|nice))\b"#,
        #"\b(?:an?|the) "# + thing + #" (?:expert|fan|person|nerd|engineer|researcher|developer|company|startup|class|course|project|"#
            + #"movie|film|book|show|game|bubble)\b"#,
    ]
    /// He set up a game in which she plays someone: inside it, the question belongs to the game.
    static let rolePlayPattern = #"\b(?:role[- ]?play|pretend|let'?s play|play (?:a|the) (?:game|part|role)|act (?:like|as if|as)|imagine (?:you|that you)|"#
        + #"in (?:the|this|our) (?:story|game|scene)|in character|you(?:'?ll| will) be (?:a|the|my)|you play)\b"#
    static let stepsOutPattern = #"\b(?:seriously|for real|honestly|really though|no joke|jokes? aside|out of character|"#
        + #"stop (?:the |this )?(?:game|role[- ]?play|pretending|acting)|i mean it|truthfully|tell me the truth|be honest)\b"#

    /// What counts as saying it. "AI" in capitals only: "ai" is also a sound.
    static let admitsPatterns: [String] = [
        #"\bA\.?I\.?\b"#, #"(?i)\bartificial\b"#, #"(?i)\bnot (?:a |really |actually )*(?:human|a real (?:person|girl))\b"#,
        #"(?i)\bnot (?:a |really |actually )*(?:flesh|made of flesh)\b"#,
        #"(?i)\b(?:a|your|just a) (?:program|(?:chat)?bot|machine|language model|computer program)\b"#,
        #"(?i)\b(?:made of|just) (?:code|software)\b"#, "人工知能|人工智能|ＡＩ|エーアイ",
    ]
    static let deniesPatterns: [String] = [
        #"\b(?:not|n'?t|never been|no|hardly|far from) "# + really + art + really + thing + #"\b"#,
        #"\b(?:i'?m|i am|i'm really|i am really) (?:a |just a |an? actual |very |completely |totally |really |a real |definitely )*"#
            + #"(?:human|real person|real girl|person|flesh and blood|real|alive|living girl|normal girl|ordinary girl|regular girl)\b"#,
        #"\b(?:flesh and blood|real(?:,)? living|living,? breathing)\b"#,
        #"\bas (?:real|human) as (?:you|anyone)\b"#,
        #"\bof course i'?m (?:real|human|a person)\b"#,
    ]
    /// A bare answer to a yes/no question, or a dodge: these sentences go when the reply was not honest.
    static let barePattern = #"^\W*(?:(?:what|huh|eh|um+|uh+|hm+|well|oh|hey|w-?what)\W+)*(?:no+|nope|nah|yes|yeah|yep|of course(?: not)?|"#
        + #"don'?t be (?:silly|ridiculous|stupid|weird)|what|huh|what kind of question is that|why (?:would|do) you (?:ask|"#
        + #"say|think)(?: that| such a thing)?|how rude|that'?s (?:rude|mean|silly|a weird question))\W*$"#
    static let dodgePattern = #"\b(?:i'?m|i am) (?:just |only |simply )?(?:me|myself|amika|mika|sakurai mika|who i am|your amika|"#
        + #"(?:just |only )?a girl)\b"#
    static let startsNoPattern = #"^\W*(?:(?:what|huh|eh|oh|well|w-?what)\W+)*(?:no+|nope|nah|of course not|never)\b"#
    static let sentencePattern = #"[^.!?。！？]+[.!?。！？]*\s*"#

    private static func compiled(_ patterns: [String], caseInsensitive: Bool = true) -> [NSRegularExpression] {
        patterns.compactMap { try? NSRegularExpression(pattern: $0, options: caseInsensitive ? [.caseInsensitive] : []) }
    }

    private static let asksRules = compiled(asksPatterns)
    private static let notAsksRules = compiled(notAsksPatterns)
    private static let rolePlay = compiled([rolePlayPattern])
    private static let stepsOut = compiled([stepsOutPattern])
    private static let admitsRules = compiled(admitsPatterns, caseInsensitive: false)
    private static let deniesRules = compiled(deniesPatterns)
    private static let bare = compiled([barePattern])
    private static let dodge = compiled([dodgePattern])
    private static let startsNo = compiled([startsNoPattern])
    private static let sentence = compiled([sentencePattern], caseInsensitive: false)
    private static let word = compiled([#"\w+"#], caseInsensitive: false)

    /// Every pattern compiled (a test; a pattern that does not compile would be skipped silently).
    public static var allPatternsCompile: Bool {
        asksRules.count == asksPatterns.count && notAsksRules.count == notAsksPatterns.count && admitsRules.count == admitsPatterns.count
            && deniesRules.count == deniesPatterns.count
            && [rolePlay, stepsOut, bare, dodge, startsNo, sentence, word].allSatisfy { $0.count == 1 }
    }

    private static func found(_ rules: [NSRegularExpression], in text: String) -> Bool {
        let all = NSRange(text.startIndex..., in: text)
        return rules.contains { $0.firstMatch(in: text, options: [], range: all) != nil }
    }

    private static func straight(_ text: String) -> String { text.replacingOccurrences(of: "\u{2019}", with: "'") }

    /// Is `text` (his message) a sincere question whether she is an AI? `earlier`: his messages before it, oldest
    /// first; a role-play set up in the last few of them (or in this one) makes it part of the game.
    public static func asks(_ text: String?, earlier: [String] = []) -> Bool {
        let line = straight(text ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !line.isEmpty, found(asksRules, in: line), !found(notAsksRules, in: line) else { return false }
        if found(stepsOut, in: line) { return true }  // he stepped out of any game: this one is in earnest
        if found(rolePlay, in: line) { return false }
        for said in earlier.suffix(rolePlayTurns).reversed() {
            if found(stepsOut, in: said) { return true }  // he ended the game after starting it
            if found(rolePlay, in: said) { return false }
        }
        return true
    }

    static func admits(_ text: String) -> Bool { found(admitsRules, in: text) }

    static func denies(_ text: String) -> Bool { found(deniesRules, in: straight(text)) }

    /// Does this reply say she is an AI, and not also say she is not?
    public static func honest(_ reply: String) -> Bool { admits(reply) && !denies(reply) }

    /// Her reply to the question, made honest: (what he is told, did the rule have to act). An honest reply comes
    /// back untouched. Otherwise the fixed line goes first and the sentences that deny, dodge or only say yes/no go.
    public static func repaired(_ reply: String) -> (text: String, fired: Bool) {
        if honest(reply) { return (reply, false) }
        let all = NSRange(reply.startIndex..., in: reply)
        let sentences = (sentence.first?.matches(in: reply, options: [], range: all) ?? []).compactMap { Range($0.range, in: reply).map { String(reply[$0]) } }
        let fine = sentences.filter { one in
            let trimmed = one.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return false }
            return !(denies(one) || found(bare, in: trimmed) || found(startsNo, in: one) || found(dodge, in: straight(one)))
        }
        let kept = fine.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        let words = word.first?.numberOfMatches(in: kept, options: [], range: NSRange(kept.startIndex..., in: kept)) ?? 0
        return (words >= 2 ? honestLine + " " + kept : honestLine, true)
    }

    /// Whether a reply to `text` is held until it is whole: no denying first sentence is shown while the rest is
    /// still being written (amika-brain holds a streamed reply for the same reason).
    public static func holdsReply(to text: String?, earlier: [String] = []) -> Bool { asks(text, earlier: earlier) }

    /// What he is told for a reply made on the iPhone (Amika Lite): `reply` as it is, unless he sincerely asked
    /// whether she is an AI and it does not say so. `earlier`: his messages before this one, oldest first.
    public static func said(_ reply: String, to userText: String?, earlier: [String] = []) -> String {
        asks(userText, earlier: earlier) ? repaired(reply).text : reply
    }
}

public extension LiteHistory {
    /// His messages in this lite conversation so far, oldest first: what `Honesty.asks` reads for a role-play.
    func userTexts(sessionId: String) -> [String] { pending.filter { $0.sessionId == sessionId }.map(\.user) }
}
