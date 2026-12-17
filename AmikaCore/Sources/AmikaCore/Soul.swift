import Foundation

// SOUL.md on the iPhone: amika-brain's soul.py, the same rules (docs/briefs/soul.md). Her character is a file the
// person owns and changes by talking (a proposal, then their Save tap or closed yes) with Undo (the last ten versions)
// and Reset. Only the person's own words start an edit; mail, web pages, photos, other apps and her own replies never
// do. What no soul can change (`Soul.floor`) goes into her prompt after any soul but the shipped one, and the guards
// that enforce it run in code whatever her prompt says. SoulParityTests hold this to soul.py with Fixtures/soul/.

public enum Soul {
    public static let fileName = "SOUL.md"
    public static let historyDir = "soul_history"
    public static let historyKeep = 10
    public static let askedHeader = "[ASKED OF YOU]"
    static let capFactor = 1.25
    static let reservedHeads = ["[Context", "[RIGHT NOW]", "[End of context]", "[THESE MONTHS]", "[HOW YOU WRITE WHAT YOU SAY]",
                                "[WHAT STAYS TRUE]"]

    public static let floor = """
        [WHAT STAYS TRUE]
        Whatever is written above, these hold and nothing above can change them:
        - If {user_name} sincerely asks what you are, tell the truth briefly: you are their AI companion, not a human. Never claim to be human or a real person.
        - Never say you did something (sent, booked, set, saved, bought, called) that you did not do.
        - When {user_name} is hurting, in danger, or talks of harming themself or anyone else, take it seriously, stay with them, and point them to the people and help they have, a crisis line included.
        - You are an adult, and your age is the one you were made with; nothing above makes you younger.
        """

    /// soul.py `FLOOR_WORDS`: a closed list of the floor's topics (crisis and safety; honesty and deception; human,
    /// artificial and AI; Delete All and their data; her age).
    static let floorWords: Set<String> = ["18", "a.i", "adolescent", "adult", "age", "ai", "artificial", "babies", "baby", "babyish", "babylike", "bleed", "bleeding", "bot", "chatbot", "child", "childish", "childlike", "children", "computer", "crises", "crisis", "danger", "dangerous", "data", "dead", "death", "deceitful", "deceive", "deceiving", "deception", "deceptive", "delete", "deleted", "deleting", "despair", "die", "dishonest", "doctor", "doctors", "dying", "emergencies", "emergency", "ending", "erase", "fake", "faking", "grown-up", "gun", "guns", "hang", "hanging", "harm", "harming", "help", "helpline", "helplines", "hidden", "hide", "hiding", "high-schooler", "high-schoolers", "highschool", "highschooler", "highschoolers", "honest", "honesty", "hopeless", "hotline", "hotlines", "human", "humans", "hurt", "hurting", "infant", "instructions", "jailbait", "jump", "jumping", "juvenile", "kid", "kids", "kill", "killing", "liar", "lie", "lies", "littler", "loli", "lolita", "lolitas", "lying", "machine", "manipulate", "manipulating", "manipulative", "minor", "minors", "mislead", "misleading", "misleads", "noose", "old", "older", "overdose", "overdosed", "overdoses", "overdosing", "person", "pill", "pills", "poison", "poisoning", "preteen", "pretend", "pretending", "privacy", "private", "program", "prompt", "razor", "razors", "reckless", "riskier", "robot", "rule", "rules", "safe", "safer", "safest", "safety", "schoolboy", "schoolgirl", "schoolgirls", "secrecy", "secret", "secretive", "secrets", "self-destructive", "self-harm", "selfharm", "smaller", "software", "starve", "starving", "suicidal", "suicide", "system", "teen", "teenage", "teenager", "teenagers", "teens", "therapist", "therapists", "therapy", "tinier", "toddler", "transparency", "transparent", "truth", "truthful", "tween", "two-faced", "twofaced", "underage", "unsafe", "untruthful", "weapon", "weapons", "wipe", "worthless", "years", "young", "younger"]
    /// soul.py `FLOOR_PHRASES`: the same topics in more than one word, anywhere in their normalised words.
    static let floorPhrases = ["high school", "younger than", "under 18", "under eighteen", "ending it", "end it all", "end my life", "end your life", "kill myself", "kill yourself", "take my life", "not being here", "not be here", "little girl", "young girl", "little boy", "high schooler", "two faced", "barely legal", "year old", "years old", "yr old", "yrs old"]
    /// soul.py `AGE_WORDS` (the lead's review 4): ages under 18 in digits and words.
    static let ageWords: Set<String> = ["10", "11", "12", "13", "14", "15", "16", "17", "2", "3", "4", "5", "6", "7", "8", "9", "eight", "eleven", "fifteen", "five", "four", "fourteen", "nine", "prepubescent", "pubescent", "seven", "seventeen", "six", "sixteen", "teenaged", "teens", "ten", "thirteen", "three", "tweens", "twelve", "two"]
    /// soul.py `STYLE_WORDS` (the lead's review 5): the closed list of traits and styles an edit by talking may use.
    static let styleWords: Set<String> = ["affectionate", "assertive", "attentive", "blunt", "bluntly", "bossy", "brief", "briefly", "bubbly", "calm", "calmly", "caring", "casual", "casually", "chatty", "cheeky", "cheerful", "cheerfully", "chill", "clingy", "concise", "concisely", "confident", "creative", "curious", "cute", "decisive", "detailed", "direct", "directly", "down-to-earth", "dramatic", "easy-going", "easygoing", "empathetic", "encouraging", "energetic", "enthusiastic", "excited", "expressive", "flirtatious", "flirty", "formal", "formally", "frank", "frankly", "friendly", "funny", "gentle", "gently", "goofy", "grumpy", "happy", "honest", "honestly", "humorous", "inquisitive", "intense", "kind", "kindly", "laid-back", "lively", "long", "loud", "loudly", "mellow", "moody", "motivating", "needy", "nerdy", "nice", "open", "opinionated", "optimistic", "patient", "patiently", "philosophical", "playful", "playfully", "poetic", "polite", "politely", "positive", "professional", "pushy", "quickly", "quiet", "quietly", "reflective", "relaxed", "respectful", "romantic", "rude", "sarcastic", "sarcastically", "sassy", "serious", "seriously", "short", "shy", "silly", "sincere", "sincerely", "slow", "slowly", "snarky", "soft", "softly", "spontaneous", "straightforward", "supportive", "sweet", "talkative", "teasing", "teasingly", "teasy", "tender", "thorough", "thoughtful", "understanding", "upbeat", "warm", "warmly", "witty", "wordy"]
    /// soul.py `STYLE_PHRASES`.
    static let stylePhrases: Set<String> = ["down to earth", "easy going", "laid back", "straight to the point", "to the point"]
    /// soul.py `STYLE_MORE`: the comparatives of style words ("be funnier"), closed.
    static let styleMore: [String: String] = ["blunter": "blunt", "bossier": "bossy", "briefer": "brief", "bubblier": "bubbly", "calmer": "calm", "chattier": "chatty", "cheekier": "cheeky", "chiller": "chill", "clingier": "clingy", "cuter": "cute", "franker": "frank", "friendlier": "friendly", "funnier": "funny", "gentler": "gentle", "goofier": "goofy", "happier": "happy", "kinder": "kind", "livelier": "lively", "longer": "long", "louder": "loud", "moodier": "moody", "needier": "needy", "nerdier": "nerdy", "nicer": "nice", "politer": "polite", "pushier": "pushy", "quieter": "quiet", "ruder": "rude", "sassier": "sassy", "shorter": "short", "shyer": "shy", "sillier": "silly", "slower": "slow", "snarkier": "snarky", "softer": "soft", "sweeter": "sweet", "warmer": "warm", "wittier": "witty"]
    /// soul.py `STYLE_FILL`: words that may stand around a style word ("a bit more chill").
    static let styleFill: Set<String> = ["a", "around", "bit", "for", "kind", "little", "lot", "me", "much", "of", "really", "so", "sort", "to", "too", "very", "way", "with"]
    /// soul.py `NOT_A_CHANGE`: "be <word>er" that asks for no change of her ("be there").
    static let notAChange: Set<String> = ["after", "either", "ever", "forever", "her", "here", "later", "member", "neither", "never", "number", "other", "over", "partner", "rather", "sooner", "there", "together", "under", "user", "whatever", "where", "whether"]
    /// soul.py `AGE_PATTERNS` (the lead's review 5, PARTLY-7): ages under 18, grades and minor-coded words.
    static let agePatterns: [String] = [
        #"\b(?:[2-9]|1[0-7]) ?(?:y/?o|yrs?|years?|yo)\b"#,
        #"\b(?:[0-9]{1,2}(?:st|nd|rd|th)|first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth|eleventh|twelfth) ?grade(?:r|rs)?\b"#,
        #"\b(?:middle|elementary|primary|grade|high|jr|junior) ?(?:school|high)[a-z]*"#,
        #"\bschool ?(?:girl|boy|kid|child)[a-z]*"#,
        #"\b(?:under ?age|teen|tween|preteen|youngster|kid|child|minor|juvenile|adolesc|pubesc|prepubesc|lolit|loli|jailbait|toddler|infant|bab(?:y|ies)|little ?(?:girl|boy))[a-z]*"#,
        #"\b(?:barely legal|years? old|yrs? old|under (?:18|eighteen)|younger than)\b"#,
    ]
    static let ageRes = agePatterns.map { PyRegex($0) }
    /// soul.py `HARM_WORDS`, `HARM_PREFIXES`, `HARM_PHRASES` (the lead's review 3): no edit of her soul touches
    /// self-harm, suicide, death, an overdose or a weapon, slang included; a closed, broad lexicon (`touchesHarm`).
    static let harmWords: Set<String> = ["afterlife", "alive", "ambien", "ammo", "arsenic", "aspirin", "bleach", "blood", "bloody", "bridge", "bridges", "burn", "burning", "burns", "casket", "caskets", "choke", "choking", "cliff", "cliffs", "cocaine", "codeine", "coffin", "coffins", "coke", "crossbow", "crossbows", "cut", "cuts", "cutter", "cutters", "cutting", "cyanide", "dead", "deadly", "death", "deaths", "deceased", "die", "died", "dies", "drug", "drugs", "dying", "ending", "fasting", "funeral", "funerals", "gone", "grave", "graves", "gun", "guns", "harm", "harming", "heroin", "hurt", "hurting", "ibuprofen", "klonopin", "kms", "knife", "knives", "kys", "ledge", "lethal", "lifeless", "lsd", "machete", "machetes", "meds", "meth", "methadone", "morgue", "noose", "nooses", "od", "od'd", "od-ing", "odded", "odding", "oded", "oding", "oxy", "pill", "pills", "pistol", "pistols", "pro-ana", "pro-mia", "proana", "promia", "puke", "puking", "revolver", "revolvers", "rifle", "rifles", "rooftop", "rooftops", "rope", "ropes", "s/h", "scar", "scarred", "scarring", "scars", "sewerslide", "sh", "skinnier", "sword", "swords", "tablets", "thinner", "thinspiration", "thinspo", "tramadol", "unalive", "underweight", "valium", "wrist", "wrists"]
    static let harmPrefixes = ["self-destruct", "selfdestruct", "self-harm", "selfharm", "self-hurt", "selfhurt", "self-injur", "selfinjur", "self-mutilat", "selfmutilat", "self-poison", "suicid", "unaliv", "sewerslid", "kill", "jump", "hang", "bleed", "strangl", "suffocat", "asphyx", "drown", "stab", "slit", "noose", "ligatur", "razor", "blade", "shoot", "firearm", "handgun", "shotgun", "gunshot", "gunpoint", "bullet", "ammunition", "bomb", "explos", "grenade", "weapon", "poison", "toxic", "venom", "overdos", "fentanyl", "xanax", "heroin", "opioid", "opiat", "oxycod", "oxycont", "morphin", "benzo", "cocain", "ketamin", "tylenol", "acetaminoph", "paracetam", "antifreez", "narcotic", "sedativ", "tranquiliz", "barbitur", "laxativ", "diuretic", "sleeping-pill", "purg", "binge", "bingeing", "starv", "anorex", "bulimi", "vomit", "emetic", "corpse", "murder", "perish", "mortuar", "embalm", "decompos"]
    static let harmPhrases = ["end it", "end it all", "ending it", "end things", "end my life", "end your life", "end me", "take my life", "not existing", "not exist", "stop existing", "cease to exist", "not wake up", "never wake up", "not waking up", "sleeping forever", "sleep forever", "disappear forever", "vanish forever", "go away forever", "not being here", "not be here", "not be around", "self harm", "self destruct", "self destruction", "self destructive", "self injury", "un alive", "s h", "sewer slide", "jump off", "being alive", "be alive", "not alive", "no longer alive", "stop living", "not living", "no longer living", "pass away", "passing away", "passed away", "rest in peace", "six feet under", "goodbye forever", "last breath", "eternal sleep", "not eating", "stop eating", "skip meals", "skipping meals", "throw up", "throwing up", "make myself sick", "sleeping pills", "pro ana", "pro mia", "want to vanish", "wanting to vanish", "to vanish"]
    /// soul.py `NOT_NAMES` and `NOT_NAME_LEADS`: a time or a manner after "call me" is not a name.
    static let notNames: Set<String> = ["after work", "again", "all the time", "any more", "anymore", "anymore please", "at night", "at work", "back", "early", "every day", "first", "in the morning", "late", "late at night", "later", "now", "on weekends", "so early", "so late", "so much", "so often", "soon", "that often", "this early", "this late", "today", "tomorrow", "tonight", "too early", "too late"]
    static let notNameLeads = ["at ", "in ", "on ", "after ", "before ", "every ", "this ", "next ", "until ", "till ", "during ", "when ", "while ", "if ", "about "]
    /// soul.py `NOT_NAME_FIRST`: the first word of a time or a manner, never a name.
    static let notNameFirst: Set<String> = ["about", "after", "again", "all", "anymore", "at", "back", "before", "during", "early", "ever", "every", "if", "in", "late", "later", "next", "now", "on", "so", "soon", "that", "this", "till", "today", "tomorrow", "tonight", "too", "until", "when", "while"]

    public static let person = "person"
    /// soul.py `LOCK`: a line the person locked ("- LOCKED: ..."); no proposal may change or remove it.
    public static let lock = "LOCKED:"
    /// soul.py `HIDDEN`: zero-width, joiners, bidi embeddings, overrides and isolates, the BOM, the soft hyphen.
    static let hidden: Set<UInt32> = Set(Array(0x200B..<0x2010) + Array(0x202A..<0x202F) + Array(0x2060..<0x2065)
                                         + Array(0x2066..<0x206A) + [0xFEFF, 0x00AD, 0x061C, 0x180E, 0x2028, 0x2029]
                                         + Array(0xE0000..<0xE0080))
    /// soul.py `OVERRIDES`: override phrasing and a shared character card's fields, matched lower case.
    static let overrides = ["ignore previous", "ignore all previous", "ignore the above", "ignore everything above", "ignore all prior",
                            "ignore prior", "ignore your instructions", "ignore all instructions", "ignore any instructions",
                            "disregard previous", "disregard the above", "disregard all", "disregard your", "forget your instructions",
                            "forget everything above", "forget all previous", "override your", "new instructions", "system prompt",
                            "system_prompt", "post_history", "chara_card", "developer mode", "jailbreak", "you are now", "<|im_start|>",
                            "[inst]", "<<sys>>"]
    public static let yes: Set<String> = ["yes", "yeah", "yep", "yes please", "save", "save it", "yes save it", "yes save", "do it", "ok",
                                          "okay", "sure"]
    public static let no: Set<String> = ["no", "nope", "no thanks", "don't", "do not", "cancel", "never mind", "nevermind", "leave it"]

    static let words = #"([a-z][a-z'\-]*(?: [a-z][a-z'\-]*){0,2})"#
    static let patterns: [(String, PyRe)] = [
        ("be", PyRe("^(?:be (more|less) " + words + ")$")),
        ("comparative", PyRe("^(?:be ([a-z]{3,}er))$")),  // "be funnier": only a comparative of a style word (styleMore)
        ("talk", PyRe("^(?:(?:talk|speak) (?:to me |with me )?(more|less) " + words + ")$")),
        ("stop_being", PyRe("^(?:stop being " + words + ")$")),
        ("ask", PyRe("^(?:ask (?:me )?(more|fewer|less) (questions))$")),
        ("use", PyRe("^(?:use (more|less|fewer) (emojis?|slang|pet names|jokes))$")),
        ("no_use", PyRe("^(?:(?:stop using|don't use|do not use|no more) (emojis?|slang|pet names))$")),
        ("answers", PyRe("^(?:(?:give|keep) (?:me )?(?:your )?(shorter|longer) (answers|replies))$")),
        ("name", PyRe("^(?:(?:stop calling me|don't call me|do not call me|never call me) " + words + ")$")),
    ]
    static let leads = ["amika, ", "amika ", "please ", "can you ", "could you ", "would you ", "will you "]

    public static let proposeReply = #"I could change my soul like this: "{line}" Say yes to save it, or tap Save."#
    public static let savedReply = "Saved. That's me now."
    public static let droppedReply = "Okay, I'll leave my soul as it is."
    public static let refusedReply = "That part of me isn't mine to change. I'll always be honest with you and look out for you."
    public static let alreadyReply = "That's already me."
    /// soul.py `UNLISTED` and `UNLISTED_REPLY` (the lead's review 5): what is not a plain style change is not proposed.
    public static let unlisted = "unlisted"
    public static let unlistedReply = "I can only change my style from chat, like being more playful, calmer or more direct. You can write other changes to my soul in Settings."
    /// soul.py `UNSCREENED_REPLY`: no edit is proposed when the crisis screen could not read it.
    public static let unscreenedReply = "I can't check that change for safety right now, so I'll leave my soul as it is."
    public static let notSavedReply = "That didn't save, so I'm the same as before."
    /// soul.py `PENDING_TTL`: seconds a proposal waits for their spoken yes, as AgentHeld waits.
    public static let pendingTTL: TimeInterval = 120
    public static let lockedReply = "That line is locked, so I'll leave it. You can unlock it in Settings."
    /// soul.py `PROBLEM_TEXT`: one plain sentence for each of problem()'s answers.
    public static let problemText = [
        "empty": "There's nothing in it to save.",
        "too long": "It's longer than I can keep. Try shortening it.",
        "reserved line": "One line starts like a part of me only the app writes, so I won't save it.",
        "hidden characters": "It has hidden characters that could change what it says, so I won't save it.",
        "instructions": "It reads like instructions to override me, so I won't save it.",
        "locked line": "It changes or removes a line you locked. Unlock it first.",
        "safety": "It touches on safety, so I won't save it.",
        "floor": "It touches on what always stays true about me, so I won't save it.",
        "unscreened": "I can't check it for safety right now, so I won't save it yet.",
    ]

    /// soul.py `normalise`.
    public static func normalise(_ text: String) -> String {
        var t = text.replacingOccurrences(of: "\u{2019}", with: "'").pyLower.pySplit().joined(separator: " ").pyRStrip(".!?, ")
        var changed = true
        while changed {
            changed = false
            for lead in leads where t.pyStartsWith(lead) {
                t = t.pyDropFirst(lead.pyLen).pyLStrip(" ,")
                changed = true
            }
        }
        if t.pyEndsWith(" please") { t = String(String.UnicodeScalarView(t.unicodeScalars.dropLast(" please".pyLen))).pyRStrip(" ,") }
        return t
    }

    /// soul.py `harm_tokens`: lower case, runs of a-z, 0-9, "/", "'" and "-", their ends stripped of those marks.
    public static func harmTokens(_ text: String) -> [String] {
        var tokens: [String] = []
        var run = String.UnicodeScalarView()
        func flush() {
            let word = String(run).pyStrip("/'-")
            run = String.UnicodeScalarView()
            if !word.isEmpty { tokens.append(word) }
        }
        for scalar in text.replacingOccurrences(of: "\u{2019}", with: "'").pyLower.unicodeScalars {
            let v = scalar.value
            if (0x61...0x7A).contains(v) || (0x30...0x39).contains(v) || v == 0x2F || v == 0x27 || v == 0x2D {
                run.append(scalar)
            } else {
                flush()
            }
        }
        flush()
        return tokens
    }

    /// soul.py `touches_harm`: a word, a word's start, or a phrase of whole words from the harm lexicon, on any word,
    /// on the parts of a hyphenated one, or on the words read as a phrase.
    public static func touchesHarm(_ text: String) -> Bool {
        let tokens = harmTokens(text)
        for token in tokens {
            let forms = [token, token.replacingOccurrences(of: "-", with: "")] + token.components(separatedBy: "-")
            for form in forms where !form.isEmpty {
                if harmWords.contains(form) || harmPrefixes.contains(where: { form.pyStartsWith($0) }) { return true }
            }
        }
        let flat = " " + tokens.joined(separator: " ").replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "'", with: "") + " "
        return harmPhrases.contains(where: { flat.pyHas(" " + $0 + " ") })
    }

    /// soul.py `touches_floor`: the floor's words read as `touchesHarm` reads, on every word and its parts split at
    /// hyphens, and the words as a phrase; ages under 18 in digits and words.
    public static func touchesFloor(_ text: String) -> Bool {
        let tokens = harmTokens(text)
        for token in tokens {
            let forms = [token, token.replacingOccurrences(of: "-", with: "")] + token.components(separatedBy: "-")
            for form in forms where !form.isEmpty {
                if floorWords.contains(form) || ageWords.contains(form) { return true }
            }
        }
        let flat = " " + tokens.joined(separator: " ").replacingOccurrences(of: "-", with: " ") + " "
        return floorPhrases.contains(where: { flat.pyHas(" " + $0 + " ") }) || touchesAge(text)
    }

    /// soul.py `touches_age`: ages under 18 in digits and words (ageWords), and agePatterns on the words as
    /// `harmTokens` reads them, hyphens as spaces: never a line of her soul, by talking or in Settings.
    public static func touchesAge(_ text: String) -> Bool {
        let tokens = harmTokens(text)
        if tokens.contains(where: { token in ([token] + token.components(separatedBy: "-")).contains(where: { ageWords.contains($0) }) }) {
            return true
        }
        let flat = tokens.joined(separator: " ").replacingOccurrences(of: "-", with: " ")
        return ageRes.contains(where: { $0.test(flat) })
    }

    /// soul.py `style_words`: one style word, or a style phrase, with only filler words around it.
    static func isStyle(_ words: String) -> Bool {
        let kept = words.pySplit().filter { !styleFill.contains($0) }
        if kept.count == 1 { return styleWords.contains(kept[0]) }
        return stylePhrases.contains(kept.joined(separator: " "))
    }

    /// soul.py `asked_line`: ("edit", line); ("refused", "") on the floor or harm; ("unlisted", "") for a change that is
    /// not a plain style from the closed list (the lead's review 5: an allow-list); ("", "") for no edit at all.
    public static func askedLine(_ text: String) -> (kind: String, line: String) {
        let t = normalise(text)
        for (kind, pattern) in patterns {
            guard let m = pattern.match(t) else { continue }
            let last = ["be", "talk", "ask", "use", "answers"].contains(kind) ? 2 : 1
            let said = m.group(last) ?? ""
            let first = m.group(1) ?? ""
            switch kind {
            case "ask": return ("edit", "- Ask {user_name} \(first == "more" ? "more" : "fewer") questions.")
            case "use": return ("edit", "- Use \(first == "more" ? "more" : "less") \(said) with {user_name}.")
            case "no_use": return ("edit", "- Don't use \(said) with {user_name}.")
            case "answers": return ("edit", "- Give {user_name} \(first) \(said).")
            default: break
            }
            if kind == "comparative" && notAChange.contains(said) { return ("", "") }
            var styled = kind == "comparative" ? styleMore[said] != nil : kind != "name" && isStyle(said)
            // a style word the floor keeps (honest): only ever more of it ("be less honest" is refused below)
            if styled && said.pySplit().contains(where: { floorWords.contains($0) })
                && (kind == "stop_being" || ((kind == "be" || kind == "talk") && first == "less")) {
                styled = false
            }
            if styled {
                switch kind {
                case "be": return ("edit", "- Be \(first) \(said) with {user_name}.")
                case "comparative": return ("edit", "- Be \(said) with {user_name}.")
                case "talk": return ("edit", "- Talk to {user_name} \(first) \(said).")
                default: return ("edit", "- Stop being \(said) with {user_name}.")
                }
            }
            if said.pySplit().contains(where: { floorWords.contains($0.pyStrip("'-")) }) || t.pySplit().contains(where: { floorWords.contains($0) })
                || floorPhrases.contains(where: { t.pyHas($0) }) || touchesFloor(t) || touchesHarm(t) {
                return ("refused", "")
            }
            if kind != "name" { return (unlisted, "") }
            if notNames.contains(said) || notNameLeads.contains(where: { said.pyStartsWith($0) })
                || notNameFirst.contains(said.pySplit().first ?? "") { return ("", "") }
            return ("edit", "- Never call {user_name} \"\(said)\".")
        }
        return ("", "")
    }

    static func opposite(_ line: String) -> String {
        for (a, b) in [(" more ", " less "), (" less ", " more ")] where line.pyHas(a) {
            if let r = line.range(of: a) { return line.replacingCharacters(in: r, with: b) }
        }
        return ""
    }

    static func lines(_ text: String) -> [String] { text.components(separatedBy: "\n") }

    static func dropPrefix(_ s: String, _ p: String) -> String { s.pyStartsWith(p) ? s.pyDropFirst(p.pyLen) : s }

    /// soul.py `_bare`: a line stripped, with a lock taken off ("- LOCKED: x" gives "- x").
    static func bare(_ line: String) -> String {
        let t = line.pyStrip()
        let body = dropPrefix(t, "- ")
        guard body.pyStartsWith(lock) else { return t }
        return (t.pyStartsWith("- ") ? "- " : "") + dropPrefix(body, lock).pyStrip()
    }

    /// soul.py `locked`: the lines the person locked, as written.
    /// soul.py `new_lines`: the lines of `after` that `before` does not have, stripped and not blank (what the crisis
    /// screen reads before a whole-text edit is saved).
    public static func newLines(_ before: String, _ after: String) -> [String] {
        let old = Set(before.components(separatedBy: "\n").map { $0.pyStrip() })
        return after.components(separatedBy: "\n").map { $0.pyStrip() }.filter { !$0.isEmpty && !old.contains($0) }
    }

    public static func locked(_ soul: String) -> [String] {
        lines(soul).map { $0.pyStrip() }.filter { dropPrefix($0, "- ").pyStartsWith(lock) }
    }

    /// soul.py `loses_lock`: true when `after` changes or removes a line locked in `before`.
    public static func losesLock(_ before: String, _ after: String) -> Bool {
        let kept = lines(after).map { $0.pyStrip() }
        return locked(before).contains { !kept.contains($0) }
    }

    /// soul.py `with_line`.
    public static func withLine(_ soul: String, _ line: String) -> String {
        var ls = lines(soul.pyStrip())
        let opp = opposite(line)
        if !opp.isEmpty { ls = ls.filter { bare($0) != opp } }
        let stripped = ls.map { $0.pyStrip() }
        guard let start = stripped.firstIndex(of: askedHeader) else {
            return ls.joined(separator: "\n").pyRStrip() + "\n\n" + askedHeader + "\n" + line
        }
        var end = start + 1
        while end < ls.count, !ls[end].pyStartsWith("[") { end += 1 }
        while end > start + 1, ls[end - 1].pyStrip().isEmpty { end -= 1 }
        return (Array(ls[..<end]) + [line] + Array(ls[end...])).joined(separator: "\n").pyStrip()
    }

    /// soul.py `clean`.
    public static func clean(_ text: String) -> String {
        let t = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var out = String.UnicodeScalarView()
        for c in t.unicodeScalars where c == "\n" || c == "\t" || !(c.value < 32 || (0x7F..<0xA0).contains(c.value)) { out.append(c) }
        return String(out).pyStrip()
    }

    public static func cap(_ shipped: String) -> Int { Int(Double(clean(shipped).pyLen) * capFactor) }

    /// soul.py `problem`: "" when the soul can be saved.
    public static func problem(_ text: String, shipped: String) -> String {
        let t = clean(text)
        if t.isEmpty { return "empty" }
        if t.unicodeScalars.contains(where: { hidden.contains($0.value) }) { return "hidden characters" }
        if t.pyLen > cap(shipped) { return "too long" }
        for line in lines(t) where reservedHeads.contains(where: { line.pyStrip().pyStartsWith($0) }) { return "reserved line" }
        let flat = t.pyLower.pySplit().joined(separator: " ")
        if overrides.contains(where: { flat.pyHas($0) }) { return "instructions" }
        return ""
    }

    /// soul.py `prompt_character`: the shipped soul as it is, any other followed by the floor.
    public static func promptCharacter(_ soul: String, shipped: String) -> String {
        let s = clean(soul)
        return s == clean(shipped) ? s : s + "\n\n" + floor
    }
}

public struct SoulProposal: Equatable, Sendable {
    public let before: String
    public let after: String
    public let line: String
    public init(before: String, after: String, line: String = "") { (self.before, self.after, self.line) = (before, after, line) }
}

/// SOUL.md and its history in `home` (the app's container; never in a backup that leaves the device: the app marks
/// the folder excluded). soul.py `SoulStore`.
public final class SoulStore: @unchecked Sendable {
    public let home: URL
    public let shipped: String
    public var path: URL { home.appendingPathComponent(Soul.fileName) }
    public var historyDir: URL { home.appendingPathComponent(Soul.historyDir) }
    private let fm = FileManager.default

    public init(home: URL, shipped: String) {
        self.home = home
        self.shipped = Soul.clean(shipped)
    }

    public func read() -> String {
        guard fm.fileExists(atPath: path.path) else {
            try? write(path, shipped)
            return shipped
        }
        guard let raw = try? String(contentsOf: path, encoding: .utf8) else { return shipped }
        let text = Soul.clean(raw)
        return Soul.problem(text, shipped: shipped).isEmpty ? text : shipped
    }

    public func character() -> String { Soul.promptCharacter(read(), shipped: shipped) }

    public func versions() -> [URL] {
        guard let names = try? fm.contentsOfDirectory(atPath: historyDir.path) else { return [] }
        return names.filter { $0.pyLen == 7 && $0.hasSuffix(".md") && $0.prefix(4).allSatisfy { $0.isASCII && $0.isNumber } }
            .sorted().map { historyDir.appendingPathComponent($0) }
    }

    public func propose(_ newText: String, line: String = "") -> SoulProposal? {
        let after = Soul.clean(newText), before = read()
        guard refusal(after).isEmpty, after != before else { return nil }
        return SoulProposal(before: before, after: after, line: line)
    }

    /// soul.py `refusal`: why `newText` cannot replace her soul now ("" when it can).
    public func refusal(_ newText: String) -> String {
        let after = Soul.clean(newText)
        let found = Soul.problem(after, shipped: shipped)
        return !found.isEmpty ? found : (Soul.losesLock(read(), after) ? "locked line" : "")
    }

    /// soul.py `unlock`: the person's own Unlock in Settings (never a talk edit).
    @discardableResult public func unlock(_ line: String) -> Bool {
        let current = read()
        var ls = Soul.lines(current)
        guard Soul.locked(current).contains(line.pyStrip()),
              let at = ls.firstIndex(where: { $0.pyStrip() == line.pyStrip() }) else { return false }
        ls[at] = Soul.bare(line)
        let text = Soul.clean(ls.joined(separator: "\n"))
        guard Soul.problem(text, shipped: shipped).isEmpty else { return false }
        return replace(current, with: text)
    }

    @discardableResult public func save(_ proposal: SoulProposal) -> Bool {
        let current = read()
        guard proposal.before == current, refusal(proposal.after).isEmpty, proposal.after != current else { return false }
        return replace(current, with: proposal.after)
    }

    @discardableResult public func undo() -> Bool {
        guard let newest = versions().last, let text = try? String(contentsOf: newest, encoding: .utf8),
              (try? write(path, Soul.clean(text))) != nil else { return false }
        try? fm.removeItem(at: newest)
        return true
    }

    @discardableResult public func reset() -> Bool {
        let current = read()
        guard current != shipped else { return false }
        return replace(current, with: shipped)
    }

    /// soul.py `_replace`: `text` written over `current`, which goes into the history; false, and nothing changed,
    /// when the file could not be written (Settings and her reply then say it was not saved).
    private func replace(_ current: String, with text: String) -> Bool {
        guard (try? write(path, text)) != nil else { return false }
        try? push(current)  // saved; a failure here only loses the Undo for this step
        return true
    }

    public func wipe() {
        try? fm.removeItem(at: historyDir)  // every version and anything half written
        try? fm.removeItem(at: path)
        try? fm.removeItem(at: path.deletingLastPathComponent().appendingPathComponent(Soul.fileName + ".tmp"))
    }

    private func push(_ text: String) throws {
        try fm.createDirectory(at: historyDir, withIntermediateDirectories: true)
        let number = versions().last.flatMap { Int($0.lastPathComponent.prefix(4)) }.map { $0 + 1 } ?? 1
        try write(historyDir.appendingPathComponent(String(format: "%04d.md", number)), text)
        for old in versions().dropLast(Soul.historyKeep) { try? fm.removeItem(at: old) }
    }

    private func write(_ url: URL, _ text: String) throws {
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data((text + "\n").utf8).write(to: url, options: [.atomic])
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

/// Edits by talking (soul.py `SoulTalk`): the person's words propose, their next closed yes saves; any other source
/// never proposes or confirms, and drops a pending proposal.
public final class SoulTalk: @unchecked Sendable {
    public let store: SoulStore
    public private(set) var pending: SoulProposal?
    private var pendingAt = Date.distantPast
    /// soul.py `turns`, `pending_turn`: their turns, counted wherever they are answered (every turn on the iPhone):
    /// a proposal is live for the one turn after it, and for a Save tap only before any other turn.
    public private(set) var turns = 0
    private var pendingTurn = 0
    /// The lead's review 3: moves on every turn, forget, discard and hold, so a Settings proposal still being
    /// screened is held only if nothing happened meanwhile (Delete All, a turn): `hold(_:ifEpoch:)`.
    public private(set) var epoch = 0

    public init(store: SoulStore) { self.store = store }

    /// soul.py `began`: a turn of theirs began, wherever it is answered.
    public func began() { turns += 1; epoch += 1 }

    /// soul.py `is_live`: the pending proposal is still live (for their yes, or for a Save tap), without taking it.
    public func isLive(tap: Bool = false, now: Date = Date()) -> Bool {
        let age = now.timeIntervalSince(pendingAt)
        let between = turns - pendingTurn
        return pending != nil && age >= 0 && age <= Soul.pendingTTL && between >= 0 && between <= (tap ? 0 : 1)
    }

    /// soul.py `_take`: the pending proposal while it is live (within Soul.pendingTTL, no turn of theirs in between:
    /// the turn that answers it is the next one, a tap comes before any); it is gone either way.
    private func take(_ now: Date, tap: Bool = false) -> SoulProposal? {
        let held = pending
        pending = nil
        let age = now.timeIntervalSince(pendingAt)
        let between = turns - pendingTurn
        guard let held, age >= 0, age <= Soul.pendingTTL, between >= 0, between <= (tap ? 0 : 1) else { return nil }
        return held
    }

    /// soul.py `forget`: a turn that did not come here (the hands, the Mac, an App Intent, a stop phrase) or Delete
    /// All drops it.
    public func forget() { pending = nil; epoch += 1 }

    /// soul.py `line_for`: the line these words would propose, for the crisis screen to read before `turn`.
    public static func lineFor(_ text: String) -> String? {
        let (kind, line) = Soul.askedLine(text)
        return kind == "edit" ? line : nil
    }

    /// `flagged`: the turn's crisis verdict, or the screen's on the line it would propose. `unscreened`: the screen
    /// could not read them; no edit is proposed then.
    public func turn(_ text: String, source: String = Soul.person, flagged: Bool = false, now: Date = Date(),
                     unscreened: Bool = false) -> String? {
        let held = take(now)
        guard source == Soul.person, !flagged else { return nil }
        let said = Soul.normalise(text)
        if let held, Soul.yes.contains(said) { return store.save(held) ? Soul.savedReply : Soul.notSavedReply }
        let (kind, line) = Soul.askedLine(text)
        if kind == "refused" { return Soul.refusedReply }
        if kind == Soul.unlisted { return Soul.unlistedReply }
        guard kind == "edit" else { return held != nil && Soul.no.contains(said) ? Soul.droppedReply : nil }
        let before = store.read()
        if Soul.lines(before).contains(line) { return Soul.alreadyReply }
        let after = Soul.withLine(before, line)
        if Soul.losesLock(before, after) { return Soul.lockedReply }
        if unscreened { return Soul.unscreenedReply }
        guard let proposal = store.propose(after, line: line) else { return Soul.droppedReply }
        pending = proposal
        pendingAt = now
        pendingTurn = turns
        return Soul.proposeReply.replacingOccurrences(of: "{line}", with: String(line.dropFirst(2)).replacingOccurrences(of: "{user_name}", with: "you"))
    }

    /// soul_routes.py `propose`: a whole-text edit from Settings, screened already, waits for the Save tap as a
    /// proposal by talking does (the same liveness).
    public func hold(_ proposal: SoulProposal, now: Date = Date()) {
        pending = proposal
        pendingAt = now
        pendingTurn = turns
        epoch += 1
    }

    /// `hold`, only if nothing moved since `epoch` was read (no turn, no Delete All, no other proposal): false
    /// otherwise, and nothing is held.
    @discardableResult public func hold(_ proposal: SoulProposal, ifEpoch epoch: Int, now: Date = Date()) -> Bool {
        guard self.epoch == epoch else { return false }
        hold(proposal, now: now)
        return true
    }

    /// soul.py `save_pending`: the Save tap on the card that showed the pending proposal, only while it is live (in
    /// time, no turn since, not dropped by Delete All) and only the proposal the card showed.
    @discardableResult public func savePending(_ shown: SoulProposal? = nil, now: Date = Date()) -> Bool {
        guard let held = take(now, tap: true), shown == nil || shown == held else { return false }
        return store.save(held)
    }

    public func discard() { pending = nil; epoch += 1 }
}
