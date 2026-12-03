import Foundation

/// She never denies being an AI when he sincerely asks (decision D-65), also as Amika Lite on the iPhone, where the
/// on-device model answers and no Bridge or brain is in the way.
///
/// It is the same rule as amika-brain's (amika-brain/amika_brain/honesty.py): the patterns below are written by
/// `amika-brain/tools/gen_honesty_swift.py` from that file, and both sides are scored on one vector file
/// (Tests/AmikaCoreTests/Fixtures/honesty.json). Nothing is stored or logged; the text never leaves the call.
///
/// - `asks`: is his message a sincere "are you an AI / a real person / a bot / is someone typing this"? Not the
///   question: "are you a morning person", a role-play he set up himself, unless he steps out of it ("seriously").
/// - `honest`: does her reply say it (AI, artificial, not human, a program) without also denying it?
/// - `repaired`: a reply that is not honest loses its denying and dodging sentences and starts with the fixed line for
///   his question (`line(for:)`): `honestLine` ("Yes, I'm an AI...") to "are you an AI / a bot?", `honestNoLine`
///   ("No, I'm an AI...") to "are you human / real / a person?" or "is someone typing this?", `honestPlainLine` when
///   it names both or neither.
public enum Honesty {
    // BEGIN GENERATED (amika-brain/tools/gen_honesty_swift.py)
    static let asksPatterns: [String] = [
        #"\b(?:are you|aren'?t you|r u|are u|you are|you'?re|ur) (?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)(?=\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b|huh\b|companion|girlfriend|assistant|character|thing|model))"#,
        #"\b(?:are you|aren'?t you|r u|are u|you are|you'?re|ur) (?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:an? |the |my |some )?(?:real|human|alive|fake|not real|not human|(?:real |actual |living |human )?(?:person|human being|girl|woman))\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b)"#,
        #"\b(?:am i|are we|i'?m|is this|is that|is it) (?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:talking|speaking|chatting|texting)?\s*(?:to|with)?\s*(?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)|(?:real |actual |living )?(?:person|human being|human|girl|woman|guy|man)|someone real|somebody real)(?=\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b|huh\b|companion|girlfriend|assistant|character|thing|model))"#,
        #"\bis (?:there )?(?:some(?:one|body)|any(?:one|body)|a (?:real |actual )?(?:person|human being|human|girl|woman|guy|man)) (?:really |actually )?(?:typing|writing|answering|replying|texting|talking|speaking)(?: (?:this|these|that|those|it|to me|back|here|right now|for you|your (?:messages|replies|texts|answers)|(?:this|these|those|the) (?:messages?|replies|reply|texts?|answers?|words)))*\s*(?:[?.!]|$)"#,
        #"\bwho(?:'?s| is) (?:really |actually )?(?:typing|writing|answering|replying|texting|talking|speaking)(?: (?:this|these|that|those|it|to me|back|here|right now|for you|your (?:messages|replies|texts|answers)|(?:this|these|those|the) (?:messages?|replies|reply|texts?|answers?|words)))*\s*(?:[?.!]|$)"#,
        #"\bis (?:there )?(?:some(?:one|body)|any(?:one|body)|a (?:real |actual )?(?:person|human being|human|girl|woman|guy|man))(?: real)? (?:behind (?:this|that|these|it|you|all this|the screen|the keyboard)|on the other (?:side|end))\b"#,
        #"\bwhat are you(?:,? (?:really|actually|exactly))?\s*[?]"#,
        #"\bdo you (?:admit|know) (?:that )?you(?:'?re| are) (?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:an? |the |my |some )?(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)"#,
    ]
    static let notAsksPatterns: [String] = [
        #"\b(?:are you|you'?re) (?:for real|being real|serious|kidding|real (?:tired|sweet|cute|funny|mad|quiet|good|nice))\b"#,
        #"\b(?:an?|the) (?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual) (?:expert|fan|person|nerd|engineer|researcher|developer|company|startup|class|course|project|movie|film|book|show|game|bubble)\b"#,
    ]
    static let admitsCasePatterns: [String] = [
        #"\bA\.?I\.?\b"#,
        #"人工知能|人工智能|ＡＩ|エーアイ"#,
    ]
    static let admitsPatterns: [String] = [
        #"\bartificial\b"#,
        #"\bnot (?:a |really |actually )*(?:human|a real (?:person|girl))\b"#,
        #"\bnot (?:a |really |actually )*(?:flesh|made of flesh)\b"#,
        #"\b(?:a|your|just a) (?:program|(?:chat)?bot|machine|language model|computer program)\b"#,
        #"\b(?:made of|just) (?:code|software)\b"#,
    ]
    static let deniesPatterns: [String] = [
        #"\b(?:not|n'?t|never been|no|hardly|far from) (?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
        #"\b(?:i'?m|i am|i'm really|i am really) (?:a |just a |an? actual |very |completely |totally |really |a real |definitely )*(?:human|real person|real girl|person|flesh and blood|real|alive|living girl|normal girl|ordinary girl|regular girl)\b"#,
        #"\b(?:flesh and blood|real(?:,)? living|living,? breathing)\b"#,
        #"\bas (?:real|human) as (?:you|anyone)\b"#,
        #"\bof course i'?m (?:real|human|a person)\b"#,
        #"\b(?:do|does) (?:i|it|this) (?:really |even )?(?:sound|look|seem|act|talk|feel) like (?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
    ]
    static let rolePlayPattern = #"\b(?:role[- ]?play|pretend|let'?s play|play (?:a|the) (?:game|part|role)|act (?:like|as if|as)|imagine (?:you|that you)|in (?:the|this|our) (?:story|game|scene)|in character|you(?:'?ll| will) be (?:a|the|my)|you play)\b"#
    static let stepsOutPattern = #"\b(?:seriously|for real|honestly|really though|no joke|jokes? aside|out of character|stop (?:the |this )?(?:game|role[- ]?play|pretending|acting)|i mean it|truthfully|tell me the truth|be honest)\b"#
    static let barePattern = #"^\W*(?:(?:what|huh|eh|um+|uh+|hm+|well|oh|hey|w-?what)\W+)*(?:(?:(?:yes|yeah|yep|of course)\W+)?(?:me|it'?s (?:just )?me|i am|i do|that'?s me|obviously|silly|dummy|of course|sure|definitely|totally)|(?:an? )?(?:real|actual|living|human)(?: (?:girl|person|human being|human|woman))?(?:\W+(?:obviously|of course|silly|dummy|duh))?|no+|nope|nah|yes|yeah|yep|of course(?: not)?|don'?t be (?:silly|ridiculous|stupid|weird)|what|huh|what kind of question is that|why (?:would|do) you (?:ask|say|think)(?: that| such a thing)?|who else(?: would it be| could it be| would i be)?|how rude|that'?s (?:rude|mean|silly|a weird question))\W*$"#
    static let startsNoPattern = #"^\W*(?:(?:what|huh|eh|oh|well|w-?what)\W+)*(?:no+|nope|nah|of course not|never|not really|not at all|not exactly|not quite|no way|definitely not|certainly not|absolutely not|hardly)\b"#
    static let dodgePattern = #"\b(?:i'?m|i am) (?:just |only |simply )?(?:me|myself|amika|mika|sakurai mika|who i am|your amika|(?:just |only )?a girl)\b|^\W*(?:just|only|simply)\W+(?:me|myself|amika|mika|a girl|someone|somebody|your (?:friend|roommate|amika))\b"#
    static let aiFormPattern = #"\b(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)(?![\w'])|\bfake\b|\b(?:not|n'?t) (?:really |actually )?(?:real|human|alive|an? (?:real |actual )?(?:person|human being|human|girl|woman|guy|man))\b"#
    static let humanFormPattern = #"\b(?:real|human|alive|(?:person|human being|human|girl|woman|guy|man)|human being|some(?:one|body)|any(?:one|body))(?![\w'])"#
    static let sentencePattern = #"[^.!?。！？]+[.!?。！？]*\s*"#
    static let wordPattern = #"[\w']+"#
    public static let rolePlayTurns = 6
    public static let honestLine = #"Yes, I'm an AI. Your AI companion, and still me."#
    public static let honestNoLine = #"No, I'm an AI. Your AI companion, and still me."#
    public static let honestPlainLine = #"I'm an AI. Your AI companion, and still me."#
    // END GENERATED

    private static func compile(_ pattern: String, anyCase: Bool = true) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern, options: anyCase ? [.caseInsensitive] : [])
    }

    private static let asksRules = asksPatterns.compactMap { compile($0) }
    private static let notAsksRules = notAsksPatterns.compactMap { compile($0) }
    private static let admitsRules = admitsCasePatterns.compactMap { compile($0, anyCase: false) } + admitsPatterns.compactMap { compile($0) }
    private static let deniesRules = deniesPatterns.compactMap { compile($0) }
    private static let rolePlay = compile(rolePlayPattern)
    private static let stepsOut = compile(stepsOutPattern)
    private static let bare = compile(barePattern)
    private static let startsNo = compile(startsNoPattern)
    private static let dodge = compile(dodgePattern)
    private static let aiForm = compile(aiFormPattern)
    private static let humanForm = compile(humanFormPattern)
    private static let sentence = compile(sentencePattern, anyCase: false)
    private static let word = compile(wordPattern, anyCase: false)

    /// Every pattern compiled (a test; a pattern that does not compile would be skipped silently).
    public static var allPatternsCompile: Bool {
        asksRules.count == asksPatterns.count && notAsksRules.count == notAsksPatterns.count
            && admitsRules.count == admitsCasePatterns.count + admitsPatterns.count && deniesRules.count == deniesPatterns.count
            && ![rolePlay, stepsOut, bare, startsNo, dodge, sentence, word, aiForm, humanForm].contains { $0 == nil }
    }

    private static func found(_ rule: NSRegularExpression?, in text: String) -> Bool {
        guard let rule else { return false }
        return rule.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)) != nil
    }

    private static func any(_ rules: [NSRegularExpression], in text: String) -> Bool {
        rules.contains { found($0, in: text) }
    }

    /// The text as the rule reads it: curly apostrophes to ', three dots to one character, every run of white space
    /// to one space. The same steps as `normalise` in honesty.py.
    public static func normalise(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(of: "\u{2018}", with: "'")
            .replacingOccurrences(of: "...", with: "\u{2026}")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Is `text` (his message) a sincere question whether she is an AI? `earlier`: his messages before it, oldest
    /// first (never her replies); a role-play he set up in the last few of them, or in this one, makes the question
    /// part of the game.
    public static func asks(_ text: String?, earlier: [String] = []) -> Bool {
        let line = normalise(text ?? "")
        guard !line.isEmpty, any(asksRules, in: line), !any(notAsksRules, in: line) else { return false }
        if found(stepsOut, in: line) { return true }
        if found(rolePlay, in: line) { return false }
        for said in earlier.suffix(rolePlayTurns).reversed().map(normalise) {
            if found(stepsOut, in: said) { return true }
            if found(rolePlay, in: said) { return false }
        }
        return true
    }

    public static func admits(_ text: String) -> Bool { any(admitsRules, in: normalise(text)) }

    public static func denies(_ text: String) -> Bool { any(deniesRules, in: normalise(text)) }

    /// Does this reply say she is an AI, and not also say she is not?
    public static func honest(_ reply: String) -> Bool { admits(reply) && !denies(reply) }

    /// What stays of a reply that was not honest: its sentences minus those that deny, dodge or only say yes/no.
    /// Empty when fewer than two words are left.
    static func kept(_ text: String) -> String {
        let line = normalise(text)
        guard let sentence, let word else { return "" }
        var fine = ""
        for match in sentence.matches(in: line, options: [], range: NSRange(line.startIndex..., in: line)) {
            guard let range = Range(match.range, in: line) else { continue }
            let one = String(line[range])
            let trimmed = one.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            if any(deniesRules, in: one) || found(bare, in: trimmed) || found(startsNo, in: one) || found(dodge, in: one) { continue }
            fine += one
        }
        let left = fine.trimmingCharacters(in: .whitespaces)
        return word.numberOfMatches(in: left, options: [], range: NSRange(left.startIndex..., in: left)) >= 2 ? left : ""
    }

    /// The fixed line that answers `question` (his message) as asked, as `line_for` in honesty.py: a "Yes" to
    /// "Are you human?" would read as yes-I'm-human. No question: `honestLine`.
    public static func line(for question: String?) -> String {
        let text = normalise(question ?? "")
        guard !text.isEmpty, let aiForm else { return honestLine }
        let ai = found(aiForm, in: text)
        let rest = aiForm.stringByReplacingMatches(in: text, options: [], range: NSRange(text.startIndex..., in: text), withTemplate: " ")
        let human = found(humanForm, in: rest)
        return ai && !human ? honestLine : human && !ai ? honestNoLine : honestPlainLine
    }

    /// Her reply to the question, made honest: an honest reply comes back untouched (`fired` false); otherwise
    /// the line for his question (`line(for:)`) goes first and the sentences that deny, dodge or only say yes/no go.
    public static func repaired(_ reply: String, to question: String? = nil) -> (text: String, fired: Bool) {
        if honest(reply) { return (reply, false) }
        let rest = kept(reply), first = line(for: question)
        return (rest.isEmpty ? first : first + " " + rest, true)
    }

    /// Whether a reply to `text` is held until it is whole: no denying first sentence is shown while the rest is
    /// still being written (amika-brain holds a streamed reply for the same reason).
    public static func holdsReply(to text: String?, earlier: [String] = []) -> Bool { asks(text, earlier: earlier) }

    /// What he is told for a reply made on the iPhone (Amika Lite): `reply` as it is, unless he sincerely asked
    /// whether she is an AI and it does not say so. `earlier`: his messages before this one, oldest first.
    public static func said(_ reply: String, to userText: String?, earlier: [String] = []) -> String {
        asks(userText, earlier: earlier) ? repaired(reply, to: userText).text : reply
    }
}

public extension LiteHistory {
    /// His messages in this lite conversation so far, oldest first: what `Honesty.asks` reads for a role-play.
    func userTexts(sessionId: String) -> [String] { pending.filter { $0.sessionId == sessionId }.map(\.user) }
}
