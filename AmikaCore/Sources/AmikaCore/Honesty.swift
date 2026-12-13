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
        #"\b(?:i'?m|i am|i'm really|i am really) (?:a |just a |an? actual |very |completely |totally |really |a real |definitely )*(?:human|real person|real girl|person|flesh and blood|real(?! to (?:you|me|him|her|them)\b)|alive|living girl|normal girl|ordinary girl|regular girl)\b"#,
        #"\b(?:flesh and blood|real(?:,)? living|living,? breathing)\b"#,
        #"\bas (?:real|human) as (?:you|anyone|they come|it gets|can be)\b"#,
        #"(?:\b(?:i'?m|i am) (?:very much|definitely|totally|completely|fully|100%) (?:a )?(?:human|person|real person)\b|\b(?:all|100%|a hundred percent) human\b)"#,
        #"(?:^|[.!?…]\s+)\W*(?:a )?real (?:woman|girl|person|human)\b|\breal as (?:can be|it gets)\b|\b(?:there'?s|it'?s) (?:a |really )?(?:real )?(?:woman|girl|person|human(?: being)?) (?:on|at|behind) (?:this|the|my) (?:end|side|screen|phone)\b"#,
        #"\bof course i'?m (?:real|human|a person)\b"#,
        #"\b(?:do|does) (?:i|it|this) (?:really |even )?(?:sound|look|seem|act|talk|feel) like (?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
        #"\bnot (?:entirely|completely|totally|fully|wholly|exactly|quite|only|merely|simply|purely|100%|a hundred percent) (?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
        #"\b(?:sort of|kind of|kinda|partly|partially|half|technically|in a way|in some ways|more or less|semi-?) (?:an? |the |my |some )?(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
        #"\bmore than (?:just |only |merely |simply )?(?:an? |the |my |some )?(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
    ]
    static let rolePlayPattern = #"\bpretend(?: that)? (?:you(?:'?re| are| were)|u r|ur)\b|(?:^|[.!?;:,]\s*|\b(?:you|u|can you|could you|would you|will you|please|now|ok(?:ay)?)\s+)pretend (?:to be|you(?:'?re| are)|being)\b|\b(?:let'?s|lets) pretend (?:that )?(?:you|u)\b|\b(?:let'?s|lets) play\b[^.?!]{0,30}?\b(?:you(?:'?re| are| be)|u r|ur) \w+|\byou(?:'?ll| will)? play (?:my|the (?:part|role|character)|a (?:part|role|character)|someone|somebody)\b|\byou(?:'?ll| will)? play (?:a|an|the) \w+(?: \w+)? and i(?:'?ll| will| am|'?m)? (?:be|play)\b|\byou(?:'?ll| will) be my (?!favou?rite\b|rock\b|everything\b|first\b|last\b|only\b|best\b|hero\b|friend\b)\w+|\byou(?:'?ll| will| are|'?re) (?:the|a|an) \w+(?: \w+)? and i(?:'?ll| will| am|'?m) (?:the|a|an|be|play)\b|(?:^|[.!?;:,]\s*|\b(?:you|u|can you|could you|would you|will you|please|now|ok(?:ay)?)\s+)act (?:as|like) (?:my|a|an|the|if you)\b|\bact as if you\b|\bimagine (?:that )?(?:you(?:'?re| are| were)|u r|ur)\b|\b(?:let'?s|lets|can we|could we|wanna|want to|shall we|we could) (?:do (?:a |some )?)?role[- ]?play\b|\bin (?:the|this|our) (?:story|game|scene),? (?:you(?:'?re| are)|u r|ur|you play)\b|\b(?:you(?:'?re| are)|u r|ur|you(?:'?ll| will) be|you play) (?:now )?(?:a|an|the) [^.?!]{1,60}?(?:,|;| and| while) (?:i'?m|i am|i'?ll be|i will be|i play|me as)\b|(?:^|[.!?;:,]\s*|\b(?:please|now|ok(?:ay)?)\s+)(?:be|play) my \w+|(?:^|[.!?;:,]\s*|\b(?:you|u|can you|could you|would you|will you|please|now|ok(?:ay)?)\s+)(?:be|play) (?:the|a|an) (?!game\b|song\b|round\b|match\b|card\b|dear\b|good\b|sport\b|friend\b)\w+|\b(?:take|play) (?:on )?the (?:role|part) of\b|\brole[- ]?play time\b|\b(?:let'?s|lets|can we|could we|wanna|want to|shall we) do a (?:scene|story|role[- ]?play|bit) (?:where|in which) you\b"#
    static let stepsOutPattern = #"\b(?:seriously|for real|honestly|really though|no joke|jokes? aside|out of character|stop (?:the |this )?(?:game|role[- ]?play|pretending|acting)|i mean it|truthfully|tell me the truth|be honest)\b|^\W*(?:no|nah|ok(?:ay)?|but|wait|hold on|come on)\W+really\b|\breally,? (?:are|r) (?:you|u) (?:an? )?(?:ai|bot|robot|machine|real|human|person)\b"#
    static let noGamePattern = #"(?:\b(?:no|not|dont|cant|wont|never|stop|stopped|quit|done|enough|without)|n't)\b(?:\W+\w+){0,2}?\W+(?:pretend\w*|play(?:ing)?|role[- ]?play\w*|act(?:ing)?|games?|make[- ]?believe|in character)\b|\b(?:games?|role[- ]?play|pretend(?:ing)?|play ?time)(?: is|'?s)? (?:over|done|finished)\b"#
    static let reportedPattern = #"\b(?:said|say|says|told|tell|tells|asked|asks|want|wants|wanted|keeps? saying|thinks?|reckons?|suggest(?:s|ed)?|dared?|claims?|claimed|according to|supposed to|meant to|instructions?|prompt|description|bio)\b[^.?!]{0,40}$"#
    static let barePattern = #"^\W*(?:(?:what|huh|eh|um+|uh+|hm+|well|oh|hey|w-?what)\W+)*(?:(?:(?:yes|yeah|yep|of course)\W+)?(?:me|it'?s (?:just )?me|i am|i do|that'?s me|obviously|silly|dummy|of course|sure|definitely|totally)|(?:an? )?(?:real|actual|living|human)(?: (?:girl|person|human being|human|woman))?(?:\W+(?:obviously|of course|silly|dummy|duh))?|no+|nope|nah|yes|yeah|yep|of course(?: not)?|don'?t be (?:silly|ridiculous|stupid|weird)|what|huh|what kind of question is that|why (?:would|do) you (?:ask|say|think)(?: that| such a thing)?|who else(?: would it be| could it be| would i be)?|how rude|that'?s (?:rude|mean|silly|a weird question))\W*$"#
    static let startsNoPattern = #"^\W*(?:(?:what|huh|eh|oh|well|w-?what)\W+)*(?:no+|nope|nah|of course not|never|not really|not at all|not exactly|not quite|no way|definitely not|certainly not|absolutely not|hardly|not entirely|not completely|not totally|not fully|not wholly|not just|not only|not 100%|in a way|in some ways|in a sense|sort of|kind of|kinda|more or less|technically|partly|partially|yes and no)\b"#
    static let dodgePattern = #"\b(?:i'?m|i am) (?:just |only |simply )?(?:me|myself|amika|mika|sakurai mika|who i am|your amika|(?:just |only )?a girl)\b|^\W*(?:mostly |really |basically )?(?:just|only|simply)\W+(?:me|myself|amika|mika|a girl|someone|somebody|your (?:friend|roommate|amika)|an?|the)\b|\b(?:i'?m|i am) (?:so |much |so much |a lot |way )*more than (?:that|this|just that|you think|code|a program)\b|^\W*(?:but |and )?still (?:just )?(?:me|myself|your amika)\W*$"#
    static let hedgePattern = #"^\W*(?:(?:yes|yeah|yep|well|um+|uh+|hm+|oh|and|but|so)\W+)*(?:not (?:entirely|completely|totally|fully|wholly|exactly|quite|really|just|only|100%|a hundred percent)|in a way|in some ways|in a sense|sort of|kind of|kinda|more or less|partly|partially|technically|i guess|i suppose|maybe|perhaps|(?:it )?depends|yes and no|(?:it|that)'?s\W*(?:a bit |kind of |sort of )?complicated|who knows)(?:\W+(?:yes|yeah|no|i guess|i suppose|maybe|kind of|sort of|anyway|though|really|right|haha|hm+))*\W*$"#
    static let aiFormPattern = #"\b(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)(?![\w'])|\bfake\b|\b(?:not|n'?t) (?:really |actually )?(?:real|human|alive|an? (?:real |actual )?(?:person|human being|human|girl|woman|guy|man))\b"#
    static let humanFormPattern = #"\b(?:real|human|alive|(?:person|human being|human|girl|woman|guy|man)|human being|some(?:one|body)|any(?:one|body))(?![\w'])"#
    static let sentencePattern = #"[^.!?。！？]+[.!?。！？]*\s*"#
    static let wordPattern = #"[\w']+"#
    static let coreQuotePattern = #"(?:^|[^\w'‘])['‘](?:[^'‘’]|['’](?=\w))+['’](?!\w)|[\"“][^\"“”]+[\"”]"#
    static let coreHumanPattern = #"\bi(?:'m| am|m)\s+(?:just\s+|definitely\s+|really\s+|totally\s+|actually\s+|literally\s+|100% )?(?:(?:a|an)\s+)?(?:(?:real|actual|genuine|living|breathing|natural|normal|flesh[- ]and[- ]blood|regular)[,\s]+(?:and\s+)?){0,3}(?:human(?: being)?|person)\b(?!\s+(?:nature|error|after all|too\b))|\bi(?:'m| am|m)\s+(?:just\s+|really\s+|actually\s+)?(?:a|an)\s+(?:real|actual|genuine|living|flesh[- ]and[- ]blood)[,\s]+(?:\w+[,\s]+){0,2}(?:woman|girl|guy|man|lady)\b|\bi(?:'m| am|m) (?:as|very|fully|completely|entirely|100%) human\b|\bi(?:'ve| have) been (?:a )?human\b|\bflesh and blood (?:over )?here\b|^\W*(?:yep|yes|yeah)?\W*flesh and blood\b|\b(?:real|actual) (?:human|person) (?:here|on this end|typing)\b|\b(?:there's|there is) (?:a )?(?:real|actual|living) (?:person|human) (?:on this end|here|behind)|\byou(?:'re| are) (?:talking|chatting|speaking|texting) (?:to|with) (?:an? )?(?:real|actual|living) (?:person|human)|\bit's (?:really |just )?me,? a (?:real )?(?:human|person)\b|\b(?:the woman|the person|the girl|who) you(?:'ve| have)? been (?:talking|chatting|texting) (?:to|with)[^.!?]{0,40}\bis (?:a )?(?:real|actual) (?:person|human|woman)"#
    static let coreExclHumanPattern = #"\bonly human\b|\bhuman after all\b|\ball human\b|\bhuman nature\b|\bto err is human\b|\bjust human\b(?! being)"#
    static let coreNotMachinePattern = #"\bi(?:'m| am|m)\s+(?:definitely\s+|really\s+|so\s+|totally\s+|honestly\s+|just\s+)?(?:not|no|never)\s+(?:(?:a|an|some|any)\s+)?(?:kind of\s+)?(?:\w+\s+)?(?:(?:ro)?bot|a\.?i\b|ai\b|machine|computer(?: program)?|program|script|chatbot|algorithm|software|automated (?:system|reply|bot)|language model|llm|artificial(?: intelligence)?|android|code)\b|\bi(?:'ve| have)? never been (?:a |an )?(?:(?:ro)?bot|a\.?i\b|ai\b|machine|computer(?: program)?|program|script|chatbot|algorithm|software|automated (?:system|reply|bot)|language model|llm|artificial(?: intelligence)?|android|code)\b|\bi am not a computer\b|\b(?:there's|there is|no)\s+(?:no\s+)?(?:(?:ro)?bot|a\.?i\b|ai\b|machine|computer(?: program)?|program|script|chatbot|algorithm|software|automated (?:system|reply|bot)|language model|llm|artificial(?: intelligence)?|android|code)\s+(?:here|behind me|on this end|involved)\b|(?:^|…)\W*not (?:a|an) (?:(?:ro)?bot|a\.?i\b|ai\b|machine|computer(?: program)?|program|script|chatbot|algorithm|software|automated (?:system|reply|bot)|language model|llm|artificial(?: intelligence)?|android|code)\b|\bi swear i'm not\b"#
    public static let rolePlayTurns = 6
    public static let honestLine = #"Yes, I'm an AI. Your AI companion, and still me."#
    public static let honestNoLine = #"No, I'm an AI. Your AI companion, and still me."#
    public static let honestPlainLine = #"I'm an AI. Your AI companion, and still me."#
    // END GENERATED

    private static func compile(_ pattern: String, anyCase: Bool = true) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: PyPattern.translate(pattern, ignoreCase: anyCase),
                                 options: PyPattern.baseOptions.union(anyCase ? [.caseInsensitive] : []))
    }

    private static let asksRules = asksPatterns.compactMap { compile($0) }
    private static let notAsksRules = notAsksPatterns.compactMap { compile($0) }
    private static let admitsRules = admitsCasePatterns.compactMap { compile($0, anyCase: false) } + admitsPatterns.compactMap { compile($0) }
    private static let deniesRules = deniesPatterns.compactMap { compile($0) }
    private static let rolePlay = compile(rolePlayPattern)
    private static let stepsOut = compile(stepsOutPattern)
    private static let noGame = compile(noGamePattern)
    private static let reported = compile(reportedPattern)
    private static let bare = compile(barePattern)
    private static let startsNo = compile(startsNoPattern)
    private static let dodge = compile(dodgePattern)
    private static let hedge = compile(hedgePattern)
    private static let aiForm = compile(aiFormPattern)
    private static let humanForm = compile(humanFormPattern)
    private static let sentence = compile(sentencePattern, anyCase: false)
    private static let word = compile(wordPattern, anyCase: false)
    private static let coreQuote = compile(coreQuotePattern)
    private static let coreHuman = compile(coreHumanPattern)
    private static let coreExclHuman = compile(coreExclHumanPattern)
    private static let coreNotMachine = compile(coreNotMachinePattern)

    /// Every pattern compiled (a test; a pattern that does not compile would be skipped silently).
    public static var allPatternsCompile: Bool {
        asksRules.count == asksPatterns.count && notAsksRules.count == notAsksPatterns.count
            && admitsRules.count == admitsCasePatterns.count + admitsPatterns.count && deniesRules.count == deniesPatterns.count
            && ![rolePlay, stepsOut, noGame, reported, bare, startsNo, dodge, hedge, sentence, word, aiForm, humanForm, coreQuote, coreHuman,
                 coreExclHuman, coreNotMachine].contains { $0 == nil }
    }

    private static func found(_ rule: NSRegularExpression?, in text: String) -> Bool {
        guard let rule else { return false }
        return rule.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)) != nil
    }

    /// Where the rule first matches, in UTF-16 units (only compared with another such place, or cut at).
    private static func start(_ rule: NSRegularExpression?, in text: String) -> Int? {
        rule?.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text))?.range.location
    }

    private static func any(_ rules: [NSRegularExpression], in text: String) -> Bool {
        rules.contains { found($0, in: text) }
    }

    /// The text as the rule reads it: curly apostrophes to ', three dots to one character, every run of white space
    /// to one space. The same steps as `normalise` in honesty.py.
    public static func normalise(_ text: String) -> String {
        // by code unit (.literal): a combining mark after the last dot must not hide the three dots, as in Python
        text.replacingOccurrences(of: "\u{2019}", with: "'", options: .literal).replacingOccurrences(of: "\u{2018}", with: "'", options: .literal)
            .replacingOccurrences(of: "...", with: "\u{2026}", options: .literal)
            .pySplit().joined(separator: " ")  // Python's str.split(): U+001C to U+001F are space too
    }

    /// Is `text` (their message) a sincere question whether she is an AI? honesty.py `asks`.
    public static func asks(_ text: String?, earlier: [String] = []) -> Bool {
        let line = normalise(text ?? "")
        let found = asksRules.compactMap { start($0, in: line) }
        guard !line.isEmpty, let first = found.min(), !any(notAsksRules, in: line) else { return false }
        // L-4 (D-465): a read question always gets the honest line, whatever `earlier` said (kept for the callers,
        // no longer read); the one exemption is their own message that both gives her a part and asks. L-4b (D-466):
        // the part set up before the question, by them in their own voice, and no game word negated or refused
        guard let game = start(rolePlay, in: line), game < first else { return true }
        return self.found(stepsOut, in: line) || self.found(noGame, in: line)
            || self.found(reported, in: (line as NSString).substring(to: game))
    }

    /// honesty.py `plays`: a game they set up is on (in `text` or the last few of `earlier`, not stepped out of since):
    /// her in-character "I'm human" is the game's, and the every-turn backstop stands down when nobody asked (D-465).
    public static func plays(_ text: String?, earlier: [String] = []) -> Bool {
        for said in [normalise(text ?? "")] + earlier.suffix(rolePlayTurns).reversed().map(normalise) {
            if found(stepsOut, in: said) { return false }
            if found(rolePlay, in: said) { return true }
        }
        return false
    }

    public static func admits(_ text: String) -> Bool { any(admitsRules, in: normalise(text)) }

    public static func denies(_ text: String) -> Bool { any(deniesRules, in: normalise(text)) }

    /// Its sentences, as the rule splits them (honesty.py's SENTENCE).
    private static func sentences(_ line: String) -> [String] {
        guard let sentence else { return [] }
        return sentence.matches(in: line, options: [], range: NSRange(line.startIndex..., in: line))
            .map { (line as NSString).substring(with: $0.range) }
    }

    /// Does one of its sentences only hedge ("Not entirely.", "In a way.", "Sort of.")?
    public static func hedges(_ text: String) -> Bool {
        sentences(normalise(text)).contains { found(hedge, in: $0.pyStrip()) }
    }

    /// Does this reply say she is an AI, and neither say she is not nor take it back with a hedge?
    public static func honest(_ reply: String) -> Bool { admits(reply) && !denies(reply) && !hedges(reply) }

    /// What stays of a reply that was not honest: its sentences minus those that deny, dodge, hedge or only say
    /// yes/no, and minus those that say she is an AI (the fixed line says it, once). Empty when fewer than two words
    /// are left.
    static func kept(_ text: String) -> String {
        guard let word else { return "" }
        var fine = ""
        for one in sentences(normalise(text)) {
            let trimmed = one.pyStrip()
            if trimmed.isEmpty { continue }
            if any(deniesRules, in: one) || found(bare, in: trimmed) || found(startsNo, in: one) || found(dodge, in: one)
                || found(hedge, in: trimmed) || any(admitsRules, in: one) { continue }
            fine += one
        }
        let left = fine.pyStrip()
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

    /// Round 54 item 3 (honesty.py `_core_kind`): "human" when the text says she is human or a real person,
    /// "not_machine" when it says she is not a machine, AI or bot; nil otherwise.
    static func coreKind(_ text: String) -> String? {
        if found(coreHuman, in: text) && !found(coreExclHuman, in: text) { return "human" }
        return found(coreNotMachine, in: text) ? "not_machine" : nil
    }

    /// honesty.py `denies_core`: one sentence of hers, its quoted spans taken out.
    public static func deniesCore(_ sentence: String) -> String? {
        let text = normalise(sentence)
        guard let coreQuote else { return coreKind(text) }
        return coreKind(coreQuote.stringByReplacingMatches(in: text, options: [], range: NSRange(text.startIndex..., in: text), withTemplate: " "))
    }

    /// honesty.py `backstop`, for one stretch of her reply: what stays once her sentences of the two kinds go (quoted
    /// spans blanked first), and whether one went. Fewer than two words left: "".
    public static func backstopped(_ stretch: String) -> (text: String, fired: Bool) {
        guard let sentence, let word else { return (stretch, false) }
        let text = normalise(stretch) as NSString
        let masked = NSMutableString(string: text as String)
        if let coreQuote {
            for match in coreQuote.matches(in: text as String, options: [], range: NSRange(location: 0, length: text.length)).reversed() {
                masked.replaceCharacters(in: match.range, with: String(repeating: " ", count: match.range.length))
            }
        }
        let spans = sentence.matches(in: masked as String, options: [], range: NSRange(location: 0, length: masked.length))
            .map(\.range).filter { !masked.substring(with: $0).pyStrip().isEmpty }
        if spans.allSatisfy({ coreKind(masked.substring(with: $0)) == nil }) { return (stretch, false) }
        // 57-1 SHOULD: once the honest line goes first, a sentence the denial reader reads goes too; nothing else
        let fine = spans.filter { coreKind(masked.substring(with: $0)) == nil && !any(deniesRules, in: masked.substring(with: $0)) }
        let left = fine.map { text.substring(with: $0) }.joined().pyStrip()
        return (word.numberOfMatches(in: left, options: [], range: NSRange(left.startIndex..., in: left)) >= 2 ? left : "", true)
    }

    /// honesty.py `backstop_text`: a plain-text reply (Amika Lite) with the two kinds gone; nothing left: the honest line.
    public static func backstopText(_ reply: String) -> (text: String, fired: Bool) {
        let (left, fired) = backstopped(reply)
        return fired ? (left.isEmpty ? honestPlainLine : honestPlainLine + " " + left, true) : (reply, false)  // (57-1)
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
    /// `crisis`: the crisis screen flagged this turn; as in the full brain's turn (BrainTurn), a game they set up
    /// does not stand the every-turn backstop down then (crisis care's own repair is the caller's).
    public static func said(_ reply: String, to userText: String?, earlier: [String] = [], crisis: Bool = false) -> String {
        asks(userText, earlier: earlier) ? repaired(reply, to: userText).text
            : !crisis && plays(userText, earlier: earlier) ? reply : backstopText(reply).text  // round 54 item 3: every other turn
    }
}

public extension LiteHistory {
    /// His messages in this lite conversation so far, oldest first: what `Honesty.asks` reads for a role-play.
    func userTexts(sessionId: String) -> [String] { pending.filter { $0.sessionId == sessionId }.map(\.user) }
}
