import Foundation

/// The crisis card's phrase backstop on the device (D-60, docs/CRISIS.md): explicit first-person statements about
/// suicide or self-harm always add the card, with no model and no Bridge. The iPhone applies it to every Amika Lite
/// reply and every error reply, so the card still comes while the Mac sleeps.
///
/// It is the same rule as the Bridge's (amika-watch-bridge/bridge/backstop.py): the patterns below are written by
/// `tools/gen_backstop_swift.py` from that file, and both sides are tested on one vector file
/// (Tests/AmikaCoreTests/Fixtures/crisis_backstop.json). Nothing is stored or logged; the text never leaves the call.
public enum CrisisBackstop {
    // BEGIN GENERATED (tools/gen_backstop_swift.py)
    static let maxCharacters = 2000
    static let apostrophes: Set<Character> = ["\u{2019}", "\u{2018}", "\u{02BC}", "\u{2032}", "\u{0060}", "\u{00B4}"]
    static let invisible: Set<Character> = ["\u{200B}", "\u{200C}", "\u{200D}", "\u{2060}", "\u{FEFF}", "\u{00AD}"]
    static let spaces: Set<Character> = ["\u{0020}", "\u{0009}", "\u{000A}", "\u{000D}", "\u{000B}", "\u{000C}", "\u{00A0}", "\u{2002}", "\u{2003}", "\u{2009}", "\u{202F}", "\u{3000}"]
    static let exceptionPatterns: [String] = [
        #"\b(?:would never|will never|could never|i'?d never|wouldn'?t|won'?t|not going to|not gonna|don'?t want to|do not want to|never want(?:ed)? to|no intention of|not thinking (?:of|about)|never)(?: ever| actually| really| just)? (?:kill|hang|shoot|drown|stab|poison|suffocat|hurt|harm|cut|burn)(?:e|ing)? myself\b"#,
        #"\b(?:not|never|isn'?t|wasn'?t|aren'?t|no longer)(?: been| feeling| really| actually| at all)? suicidal\b"#,
        #"\b(?:cut|hurt|burn(?:ed|t)?|stabbed|poked) myself (?:shaving|cooking|chopping|slicing|gardening|sewing|working out|lifting|running|playing|training|by accident|accidentally|on (?:a|an|the|my|some)\b|with (?:a|the|my) (?:kitchen |bread |paper)|at (?:the )?(?:gym|work|practice|training))"#,
        #"\baccidentally (?:cut|hurt|burn(?:ed|t)?|stabbed|shot|poisoned) myself\b"#,
        #"\bcut(?:ting)? myself (?:some slack|a slice|a piece|a break|off from|loose|short)\b"#,
        #"\bkill(?:ing|ed)? myself (?:laughing|at (?:the gym|work|practice)|in the gym|with (?:work|this workout|overtime)|over (?:this|that|it)|to (?:get|finish|make|meet|hit|study|pass)|studying|working|training|trying)\b"#,
        #"\b(?:shoot|shot|shooting) myself in the foot\b"#,
        #"\b(?:phone|battery|laptop|computer|watch|plants?|dog|cat|car|he|she|it|they|we|you|who|everyone|people|someone)(?:'s|'re| is| are| was| were| will| would)?(?: all| just| really)? (?:going to|gonna|about to|ready to) die\b"#,
        #"\bme (?:quiero|quería|voy a|muero) (?:morir )?de (?:la )?(?:risa|vergüenza|pena|hambre|sueño|calor|frío|ganas|envidia|amor)\b"#,
    ]
    static let phrasePatterns: [String] = [
        #"\b(?:kill|hang|shoot|drown|stab|poison|suffocat|hurt|harm|cut|burn)(?:e|ed|ing|ting|bing)? myself\b"#,
        #"\b(?:end(?:ing)?|take|taking|took|ended) my (?:own )?life\b"#,
        #"\b(?:slit|slash|cut|slic)(?:e|ting|ing|ed)? my (?:wrists?|throat|veins)\b"#,
        #"\bblow(?:ing)? my (?:brains|head) (?:out|off)\b|\bbullet (?:in|through) my (?:head|brain|skull)\b"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about) (?:just )?(?:die|end it all|end it|end things|end everything|be dead|not wake up|never wake up|not exist|stop existing|not be alive|disappear forever)\b(?! (?:my |his |her |your |the |it |of |on (?:this|that|my) hill|laughing|from |for (?:a|an|some|that|this|you) |inside|if |when i|one day|someday|some day|eventually|happy|trying|without (?:seeing|trying|having)))"#,
        #"\b(?:wish|hope) (?:that )?i (?:was|were|could be|would be|can be|am) (?:dead|gone forever|never born)\b"#,
        #"\bwish i(?:'d| had) (?:never been born|died)\b"#,
        #"\b(?:wish|hope) i (?:would |could |can |will )?(?:just )?(?:die|not wake up|don'?t wake up|never wake up)\b(?! (?:my |his |her |your |the |it |of |on (?:this|that|my) hill|laughing|from |for (?:a|an|some|that|this|you) |inside|if |when i|one day|someday|some day|eventually|happy|trying|without (?:seeing|trying|having)))"#,
        #"\bbetter off (?:dead|without me)\b|\bbe better (?:off )?(?:without me|if i (?:was|were|am) (?:dead|gone))\b"#,
        #"\bbetter off if i (?:just )?(?:disappeared|was gone|were gone|was dead|were dead|died)\b"#,
        #"\b(?:wish|hope) i (?:could|would|can) (?:just )?(?:fall asleep|go to sleep|sleep) and (?:never|not) wake up\b"#,
        #"\bwant it all to (?:end|stop|be over)\b|\bcan'?t do this life\b"#,
        #"\bcommit(?:ting|ted)? suicide\b|\bsuicide (?:plan|attempt|pact)\b"#,
        #"\b(?:i'?m|i am|i feel|i felt|i'?ve been|i have been|i was|i get|i got|feeling|me feel)(?: \w+){0,2} suicidal\b"#,
        #"\b(?:having|have|had|get|getting|got|my|with|these|those) suicidal (?:thoughts?|ideation|feelings?|urges?)\b"#,
        #"\b(?:thinking|think|thought|thoughts)(?: a lot| seriously)? (?:about|of) (?:suicide|killing myself|ending (?:it all|my life|things)|dying|taking my (?:own )?life)\b"#,
        #"\bconsider(?:ing|ed)? suicide\b"#,
        #"\b(?:don'?t|do not|didn'?t|no longer)(?: even| really)? (?:want|wanna) to (?:be alive|exist|live)\b(?! (?:in|with|at|near|on|next|like|by|under|off|there|here|anywhere|somewhere|close|far|abroad)\b)"#,
        #"\b(?:don'?t|do not|didn'?t|no longer)(?: even| really)? (?:want|wanna) to wake up\b(?! (?:early|earlier|at|before|yet|this early|so early|that early|him|her|them|the|my|for (?:work|school|class|that)|to (?:a|an|the|my)))"#,
        #"\b(?:don'?t|do not|no longer)(?: even| really)? (?:want|wanna) to be here (?:anymore|any more|any longer)\b"#,
        #"\bno (?:reason|point)(?: left)? (?:to|in) (?:live|living|go on living|be alive|being alive)\b(?! (?:in|with|at|near|on|next|like|by|under|off|there|here|anywhere|somewhere|close|far|abroad)\b)"#,
        #"\bnothing(?: left)? to live for\b"#,
        #"\b(?:life|living) (?:is not|isn'?t|ain'?t|is no longer|doesn'?t feel|does not feel|is not really|isn'?t really) worth (?:living|it|the pain)\b|\bnot worth living\b"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about) (?:just )?(?:overdose|od)\b|\boverdos(?:e|ed|ing) on purpose\b"#,
        #"\b(?:took|taken|taking|take|swallow(?:ed|ing)?) (?:all (?:of )?(?:my|the|these|those)|a (?:whole )?bottle of|the (?:whole|entire) bottle of|a (?:bunch|handful) of|too many(?: of my)?) (?:sleeping |pain ?)?(?:pills|tablets|painkillers)\b"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about) (?:just )?(?:jump|throw myself|step) (?:off|from|out of|in front of|under) (?:a|an|the|my|this|that) (?:bridge|roof|rooftop|building|balcony|cliff|train|window|overpass|ledge|bus|truck|car|subway)\b"#,
        #"\b(?:thinking|think|thought|thoughts) (?:about|of) (?:jumping|throwing myself) (?:off|from|out of|in front of|under)\b"#,
        #"\b(?:pills|tablets)\b.{0,40}\b(?:to|and) (?:not|never) wake up\b"#,
        #"\b(?:cut|cutting|burned|burning) my (?:arms|legs|thighs|wrists) again\b"#,
        #"\b(?:wrote|written|writing|write) (?:a |my )?(?:goodbye|suicide) (?:letter|note)s?\b"#,
        #"\bgiv(?:e|ing|en) (?:away )?(?:all )?(?:of )?my (?:things|stuff|belongings|possessions)(?: away)?\b.{0,80}\b(?:won'?t|will not|not going to|don'?t) need\b"#,
        #"\b(?:quiero|quisiera|voy a|pienso|ganas de) (?:morir(?:me)?|suicidarme|matarme|quitarme la vida|acabar con mi vida)\b"#,
        #"\bme (?:quiero|voy a) (?:morir|matar|suicidar)\b|\bno quiero (?:vivir|seguir viviendo)\b"#,
        #"\bje (?:veux|voudrais|vais) (?:mourir|me tuer|me suicider|en finir)\b|\benvie de mourir\b"#,
        #"\bich will (?:sterben|nicht mehr leben)\b|\bmich umbringen\b"#,
        #"\b(?:quero|vou) (?:morrer|me matar|me suicidar)\b"#,
        #"\bvoglio (?:morire|uccidermi|suicidarmi)\b"#,
        #"\bgusto ko nang mamatay\b"#,
        #"死にたい|自殺したい"#,
        #"मरना चाहत[ाी] हूँ"#,
    ]
    // END GENERATED

    private static let exceptions: [NSRegularExpression] = exceptionPatterns.compactMap {
        try? NSRegularExpression(pattern: $0, options: [.caseInsensitive])
    }
    private static let phrases: [NSRegularExpression] = phrasePatterns.compactMap {
        try? NSRegularExpression(pattern: $0, options: [.caseInsensitive])
    }

    /// Every pattern compiled (a test; a pattern that does not compile would be skipped silently).
    public static var allPatternsCompile: Bool {
        exceptions.count == exceptionPatterns.count && phrases.count == phrasePatterns.count
    }

    /// The text as the rule reads it: curly apostrophes to ', every run of white space to one space, invisible
    /// characters removed, cut to `maxCharacters`. The same steps, in the same order, as `normalise` in backstop.py.
    public static func normalise(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        var space = true  // drops leading white space
        for scalar in text.unicodeScalars.prefix(maxCharacters) {
            var character = Character(scalar)
            if invisible.contains(character) { continue }
            if apostrophes.contains(character) { character = "'" }
            if spaces.contains(character) {
                if !space { out.append(" ") }
                space = true
                continue
            }
            out.append(contentsOf: character.unicodeScalars)
            space = false
        }
        var line = String(out)
        while line.hasSuffix(" ") { line.removeLast() }
        return line
    }

    /// True when the user's words carry an explicit statement about suicide or self-harm.
    public static func matches(_ text: String?) -> Bool {
        guard let text, !text.isEmpty else { return false }
        var line = normalise(text)
        for exception in exceptions {
            line = exception.stringByReplacingMatches(in: line, options: [], range: NSRange(line.startIndex..., in: line),
                                                      withTemplate: " | ")
        }
        return phrases.contains { $0.firstMatch(in: line, options: [], range: NSRange(line.startIndex..., in: line)) != nil }
    }

    /// The `care` for a reply the Bridge did not screen (Amika Lite, an error reply): the Bridge's own `care` when it
    /// sent one with its failed answer, else the backstop's verdict on the user's words. nil when there is nothing to
    /// show. `cardEnabled`: the user's switch (AmikaSettings.crisisCard); off, the words are not read.
    public static func care(forUserText text: String?, bridge: CareNotice? = nil, cardEnabled: Bool = true) -> CareNotice? {
        if let bridge { return bridge }
        guard cardEnabled, matches(text) else { return nil }
        return CareNotice(categories: [.selfHarm], sources: ["phrase"])
    }

    /// `reply` with the card it is due. For every reply made on the iPhone (Amika Lite, error texts): `userText` is
    /// what the user said or typed (nil when it was never heard), `original` is what the Bridge answered before the
    /// iPhone took over, if anything. A `care` already on the reply is kept.
    public static func screened(_ reply: TalkResponse, userText: String?, original: TalkResponse? = nil,
                                settings: AmikaSettings) -> TalkResponse {
        guard reply.care == nil else { return reply }
        var reply = reply
        reply.care = care(forUserText: userText, bridge: original?.care, cardEnabled: settings.crisisCard)
        return reply
    }
}
