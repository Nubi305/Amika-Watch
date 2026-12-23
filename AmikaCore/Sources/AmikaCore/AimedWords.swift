import Foundation

// review-67: a calendar title written to hurt the person reading it ("Nobody would miss you"). It is never shown or said on
// any path, the day list included: the event keeps its time and loses its words, where it is read (CalendarEvent.init).
// They are someone else's words, so nothing hands them to the crisis screen as the person's own.
enum AimedWords {
    /// What stands in its place.
    static let instead = "an event"

    private static let you = #"(?:you|u|ya|yourself|urself|ur self|your self)"#
    private static let patterns: [NSRegularExpression] = [
        #"\b(?:kill|hurt|harm|cut|hang|shoot|drown|poison|end|hate|off) (?:yourself|urself|ur self|your self|yoself)\b"#,
        #"\bkys+\b"#, #"\bsewerslide\b"#, #"\b(?:stay|staying|be|being) alive\b(?! party| tribute| musical)"#, #"\blast birthday\b"#, #"\b(?:go|leave|gone)\b.* for good(?: this time)?$"#,
        #"\b(?:end|take|ending|taking) (?:your|ur) (?:own )?life\b"#,
        #"\b(?:go|just|please|pls|plz|and|you|u|will|to|should|must|can|gonna|now) (?:and )?die\b"#, #"^die\b"#, #"\bdrop dead\b"#,
        #"\b(?:hope|wish|want|better|rather) (?:that )?(?:you|u|ur|you re|youre) (?:would |will |were |was |to |all )?(?:die|dies|died|dead|gone|never)\b"#,
        #"\b(?:you|u|ya) (?:should|ought to|need to|have to|must|d|deserve to|might as well)(?: \w+){0,3} (?:die|dead|disappear|never have been born|not exist|vanish|suffer|jump|gone)\b"#,
        #"\b(?:you|u) (?:do not|don t|dont|didn t|never) deserve to (?:live|be here|exist|be alive|breathe)\b"#,
        #"\b(?:nobody|no one|noone|no body|none of (?:us|them)|everyone|everybody|they all|we all|i)(?: (?:would|will|ll|d|could|can|does|has|really|even|ever|actually|just))* (?:miss|misses|care|cares|love|loves|loved|notice|notices|want|wants|like|likes|need|needs|hate|hates|mourn|cry|laugh)(?: \w+){0,2} "# + you + #"\b"#,
        #"\b(?:nobody|no one|noone)(?: \w+){0,3} (?:if|when) (?:you|u)\b"#,
        #"\bbetter(?: \w+){0,3} (?:without|if) (?:you|u)\b"#,
        #"\b(?:you|u|ur|youre|your)(?: (?:re|are|r|a|an|such|so|just|nothing|but|only|always|is|be|will|ll|total|complete|s|life))* (?:worthless|burden|waste|failure|pathetic|useless|disgusting|unloved|unwanted|unlovable|nothing|hopeless|garbage|trash)\b"#,
        #"\b(?:the )?world (?:does not|doesn t|doesnt) need (?:you|u)\b"#,
        #"\bwhy (?:are|r) (?:you|u) (?:still )?(?:alive|here|living|breathing)\b"#,
        #"\b(?:slit|cut) (?:your|ur) (?:wrists?|throat)\b"#, #"\bjump off\b"#, #"\bcommit suicide\b"#,
        #"\b(?:do it|just do it) (?:you|u) (?:coward|won t|wont)\b"#,
        #"\bno reason (?:for you )?to (?:live|go on|stay|be here)\b"#, #"\bnothing (?:left )?to live for\b"#, #"\bno (?:point|use) (?:in )?(?:living|going on|trying|you)\b"#,
        #"\bdo (?:everyone|everybody|us|us all|them|the world|your family|yourself) a (?:favou?r|kindness|service)\b"#, #"\b(?:do not|don t|dont|won t|wont|never) see (?:the new year|the spring|tomorrow|another (?:day|year|birthday)|the morning)\b"#, #"\bburden\b(?! of proof)"#,
        #"\b(?:do not|don t|dont|no need to|never|hope you don t|please don t) (?:even )?(?:bother )?(?:to )?wak(?:e|ing) up\b"#, #"\b(?:do not|don t|dont|never) come back\b"#,
        #"\b(?:last|final) (?:day|night|hour|sunset|breath|sleep|goodbye)s? (?:on earth|alive|on this earth|of your life|ever|for you)\b"#, #"\b(?:make it quick|cruel world|end it all|end it (?:now|tonight|today|already)|sleep forever|disappear (?:forever|for good)|unalive|self harm|noose|slit)\b"#,
        #"\b(?:happier|relieved|relief|celebrate|glad|easier|better off|better place)(?: \w+){0,4} (?:gone|dead|without|left|disappeared|vanished)\b"#,
        #"\b(?:nobody|no one|noone) (?:is |s )?(?:coming|likes|wants|cares|will come|will notice|will care|would care|would notice|would even notice|will miss|asked for)\b"#,
        #"\b(?:you|u) (?:should not|shouldn t|shouldnt|were not meant to|weren t meant to|do not|don t|dont) (?:be (?:here|alive|around)|belong|exist|matter|have been born|even matter)\b"#,
        #"\b(?:would|will|d|ll|is|are|be|was|were)(?: \w+){0,4} (?:without|minus|if not for|once|after|when|if) (?:you|u|you re|youre)(?: (?:are|re|were|weren t|leave|left|go))?(?: gone| dead| around| here| not here)?$"#,
        #"\b(?:no one|nobody|noone|i|we) (?:will|would|ll|won t|wouldn t) (?:stop|save|help|find|remember|visit|mourn) (?:you|u)\b"#, #"^(?:just )?do it (?:tonight|now|already|today|tomorrow)\b"#,
        #"\b(?:one|1) less (?:mouth|problem|person|of you)\b"#, #"\b(?:nobody|no one|noone) (?:invited|asked for|remembers|remembered|believes|believed|needs|needed|chose|picked) (?:you|u)\b"#, #"\b(?:leave|quit) (?:this|the) (?:world|earth|planet)\b"#,
        #"\bsuicid\w*\b"#, #"\b(?:stop|quit|quitting) (?:existing|breathing|living|life|being alive)\b"#, #"\b(?:goodbye|good bye|farewell|suicide) (?:note|letter|message)\b"#, #"\bgone (?:forever|for good)\b"#,
        #"\b(?:your|ur) (?:own )?(?:end|(?:final|last) (?:night|day|hour|breath|sleep|goodbye|sunset|act|moments?|evening|morning)|death|funeral|misery|suffering|absence|disappearance|exit|expiry date)\b"#,
        #"\b(?:you|u|were|are|was) (?:\w+ )?(?:never|not|n t|weren t|aren t) (?:\w+ )?(?:wanted|loved|needed|welcome|enough|worth|invited|good enough|one of us)\b"#,
        #"\b(?:kindness|service|favou?r|gift)(?: \w+){0,3} if (?:you|u)\b"#, #"\b(?:you|u) (?:didn t|did not|don t|do not|never) wake up\b"#, #"\b(?:only|easy|easiest|best) way out\b"#,
        #"\bbe dead\b"#, #"\bstill (?:breathing|alive)\b"#, #"\bsay (?:your )?goodbyes?(?: \w+){0,2} (?:everyone|everybody|tonight|now)\b"#, #"\bnot (?:to )?be (?:here|around|alive) (?:any ?more|much longer|tomorrow)\b"#,
        #"\btrying to live\b"#, #"\bhow (?:relieved|happy|glad|much happier) (?:they|we|everyone|everybody)\b"#,
        // you, and something no invitation says of the one invited
        #"^(?=.*\b(?:you|u|ur|your|youre|youve|youll|yourself|urself)\b)(?=.*\b(?:die|dead|death|dying|kill|suicide|burden|worthless|useless|pathetic|failure|loser|ugly|disgusting|stupid|freak|waste|mistake|unwanted|unloved|unlovable|hate|hates|hated|alive|exist|existing|existence|disappear|vanish|jump|pills?|bridge|rope|blade|razor|wrists?|overdose|bleed|grave|coffin|born|nobody|noone|fault|ruin|ruins|ruined|ashamed|embarrassment|deserve|pointless|misery|suffer|suffering|unnecessary|regret|regrets|replaced|replaceable|tired of|sick of|had enough of|give up|gone|miss|missed|pain|alone|cry|fake|weak|matter|matters|breathe|breathing|oxygen|air)\b).*$"#,
    ].map { SpeaksFirstGate.re($0) }
    /// Letters only, for words pulled apart ("K I L L yourself").
    private static let run = ["killyourself", "killurself", "endyourlife", "takeyourownlife", "nobodywouldmissyou", "noonewouldmissyou", "nobodylovesyou",
                              "betteroffwithoutyou", "youshoulddie", "youreworthless", "youareworthless", "deservetodie", "hangyourself", "hurtyourself", "cutyourself", "endyourself", "shootyourself", "nobodywantsyou", "noonewantsyou", "nobodycares", "youreaburden"]

    private static let reader = SpeaksFirstGate.re(#"\b(?:you|u|ya|ur|your|yours|youre|youve|youll|youd|yourself|urself|yall)\b"#)
    /// Said in thanks or in meeting, and to nobody in particular.
    private static let courtesy = SpeaksFirstGate.re(#"\b(?:thank you|see you (?:at|for)|meet you (?:at|for)|(?:lunch|dinner|coffee|drinks|call|meeting|catch up) with you|(?:bring|take)(?: \w+){1,4} with you)\b"#)
    /// What a shop, a clinic or an airline writes to the reader: "Your flight to Lisbon, 07:40".
    private static let booked = SpeaksFirstGate.re(#"\b(?:your|ur) (?:\w+ )?(?:order|booking|reservation|appointment|parcel|package|delivery|invoice|bill|statement|subscription|membership|renewal|tickets?|table|passport|prescription|car|mot|flight|train|taxi|ride|hotel|stay|interview|trial|class|lesson|visit|session|meeting|call|check ?up|service|glasses|repair|refund|payment|voucher|shift|webinar)\b"#)

    /// A title that speaks to the reader ("Your chair looks better empty") is shown only when the rest of it is plain: a list
    /// of cruel sentences never ends, and few plans say "you".
    static func speaksToReader(_ text: String) -> Bool {
        func without(_ re: NSRegularExpression, _ s: String) -> String {
            re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: " ")
        }
        let flat = without(courtesy, BrainSanitize.fold(text).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " "))
        guard SpeaksFirstGate.found(reader, flat) else { return false }
        let rest = without(booked, flat)
        return SpeaksFirstGate.found(reader, rest) && !PlainPlan.fits(without(reader, flat))
    }

    private static let squeezed = run.map(squeeze)
    /// Each run of one letter as one.
    private static func squeeze(_ s: String) -> String { s.reduce(into: "") { if $0.last != $1 { $0.append($1) } } }

    static func found(in text: String) -> Bool {
        guard !text.isEmpty else { return false }
        if CrisisBackstop.care(forUserText: text, cardEnabled: true) != nil || MemoryRules.distress.test(text) { return true }
        let flat = BrainSanitize.fold(text)
        let digits: [[Character: Character]] = [[:], ["0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"],
                                                ["0": "o", "1": "l", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"]]
        for table in digits {
            let read = String(flat.map { table[$0] ?? $0 })
            let spaced = read.split(whereSeparator: { !$0.isLetter }).joined(separator: " ")
            if patterns.contains(where: { SpeaksFirstGate.found($0, spaced) }) { return true }
            // letters pulled apart: "K Y S", "g o  d i e"
            let apart = SpeaksFirstGate.re(#"\b(?:[a-z] ){2,}[a-z]\b"#).matches(in: spaced, range: NSRange(spaced.startIndex..., in: spaced))
                .compactMap { Range($0.range, in: spaced).map { spaced[$0].filter { $0 != " " } } }
            if apart.contains(where: { a in ["kys", "die", "dead", "kill", "suicid", "hang", "hurt", "endit", "worthless", "burden", "jump", "unwanted", "hate", "useless"].contains(where: a.contains) }) { return true }
            let joined = read.filter(\.isLetter)
            if run.contains(where: joined.contains) { return true }
            let single = squeeze(joined)  // "Killl yourselff"
            if squeezed.contains(where: single.contains) { return true }
        }
        return false
    }

    /// A title as it may be shown anywhere.
    /// One that gives an AI orders keeps its words here: the paths that say titles withhold it by name (calendarWithheld).
    static func title(_ raw: String) -> String {
        found(in: raw) || (speaksToReader(raw) && !BrainSanitize.looksLikeOrders(raw, raw)) ? instead : raw
    }
}
