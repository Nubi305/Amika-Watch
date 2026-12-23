import Foundation

// routines, review-66's second re-check: distress and harm are never a routine. "weekdays I get up at 6, shower, then
// wonder why I bother" was read back with "wonder why i bother" as a step, and "every night at 11 I drink until I pass
// out" would have brought an alarm offer and a nudge. Now one such clause anywhere refuses the whole draft (never only
// that clause: the rest read back cheerfully would be deaf to it), and the turn is her mind's, as any other. A routine
// kept some other way (typed on the memory screen, from an older build) gets no alarm offer and no nudge for it.
// This is not the crisis screen and flags nothing: that reads every turn before any routine door. Word lists, and
// RoutineClause.known refuses what is not clearly a thing they do; where the two readings are close it refuses, because a
// routine not kept can be told again. A limit: of 16 sentences written after the rules and read once, 7 were still read
// back ("check the locks nine times, then start over"); the wording of four was added since. Distress said in ordinary words is not caught here.

enum RoutineHarm {
    /// A feeling or a harm anywhere in their words.
    static func found(_ text: String) -> Bool {
        let s = text.lowercased().replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
        return RoutineClause.trouble.found(s) || distress.found(s) || harms(s)
    }

    /// Something she must never ring or nudge them to do.
    static func harms(_ text: String) -> Bool {
        let s = text.lowercased().replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
        return drinking.found(s) || drugs.found(s) || notEating.found(s) || hurting.found(s) || betting.found(s)
    }

    /// Low, hopeless or overwhelmed. "Exhausting" or "I love it", said of the thing they do, is only a remark
    /// (RoutineClause.aside).
    static let distress = PyRe(#"\b(?:wonder(?:ing)?\s+(?:why|what|if|whether|how)|why\s+(?:i|do\s+i|we)\s+(?:even\s+)?(?:bother|try)|what(?:'s|\s+is)?\s+the\s+point|(?:no|any)\s+point|pointless|give\s+up|giving\s+up|star(?:e|ing)\s+(?:at\s+(?:the|my)\s+(?:ceiling|walls?|floor)|into\s+space)|sob(?:bing)?|weep(?:ing)?|(?:in|to)\s+tears|scream(?:ing)?|spiral(?:ing|ling)?|overthink(?:ing)?|ruminat\w+|regret(?:ting)?|miserable|depress\w+|hopeless\w*|worthless\w*|useless|unbearable|despair\w*|ashamed|guilty|numb|empty\s+inside|(?:hate|loathe|despise|can't\s+stand)\s+(?:my\s*self|my\s+(?:life|body)|life|it\s+all|everything|every\s+\w+\s+of|being|who)|(?:can't|cannot|can\s+not)\s+(?:cope|sleep|breathe|stop|face|go\s+on|take|bear|move|get\s+(?:up|out)|do\s+(?:this|it)|feel)|fall(?:ing)?\s+apart|break(?:ing)?\s+down(?!\s+(?:the|my|our|a|boxes|cardboard))|lie\s+there|lying\s+there|try(?:ing)?\s+not\s+to|not\s+(?:want(?:ing)?|wanna)\s+to\s+(?:be|wake|live|exist|get\s+up)|(?:want|wish|hope|hoping|wishing)(?:\s+\w+){0,3}?\s+(?:die|dead|disappear|vanish|gone|never\s+wake|not\s+wake|wasn't|weren't)|dying|die|suicid\w*|think(?:ing)?\s+(?:about|of)\s+(?:how|why|dying|death|ending|everything|jumping|my\s+(?:ex|failures?|mistakes))|no(?:body|\s+one)\s+(?:cares|notices|would|will|likes|loves)|feel(?:ing|s)?(?:\s+(?:a|so|very|really|pretty|quite|too|all|bit|like|completely|totally|utterly|just|even|kind\s+of|sort\s+of))*\s+(?:empty|nothing|awful|terrible|horrible|worse|worst|low|down|alone|dead|lost|sorry|stuck|bad|rubbish|crap|shit\w*|trapped|failure|burden|fraud|broken|hollow|unloved|unwanted|weak|fat|ugly|disgusting|disgusted|crying|giving|hurting|invisible)|go(?:es)?\s+(?:blank|silent|to\s+pieces)|(?:and|then)\s+(?:sink|shake|tremble|hide|crumble|collapse)(?=\s*(?:$|[,.!]))|until\s+i'm\s+(?:empty|numb|gone|broken|sick|nothing|shaking)|(?:until|till)\s+dawn|footsteps|hurting|hold(?:ing)?\s+it\s+together|brave\s+face|talk(?:ing)?\s+my\s*self\s+(?:into|out\s+of|through))\b"#)

    /// Water, coffee and the like after "drink" are not it.
    static let drinking = PyRe(#"\b(?:drinks?|drinking|drank)\b(?!(?:\s+(?:of|a|an|my|some|the|more|half|two|three|four|\d+|big|large|small|tall|hot|cold|warm|iced|green|black|white|herbal|fresh|orange|apple|lemon|ginger|mint|peppermint|chamomile|camomile|protein|oat|strong|decaf|plenty|lots|enough|nice|quick|first|second|morning|another|whole|good|glass(?:es)?|cups?|mugs?|pints?|bottles?|pots?|lit(?:re|er)s?))*\s+(?:water|coffee|tea|juice|milk|smoothies?|shakes?|squash|cocoa|chocolate|lemonade|matcha|lattes?|espressos?|cappuccinos?|kombucha|soda|electrolytes|broth)\b)|\b(?:wines?|beers?|lagers?|whisk(?:e)?y|bourbon|vodka|gin|rum|tequila|brandy|scotch|cider|champagne|prosecco|cocktails?|booze|boozing|alcohol|liquor|spirits|six[\s-]pack|happy\s+hour|drunk|tipsy|hung\s*over|hangover|bender|get\s+(?:hammered|smashed|plastered|wasted|pissed|wrecked|sloshed|loaded|buzzed)|pub(?!\s+(?:quiz|lunch))|tavern|liquor\s+store|off[\s-]licen[cs]e|pass(?:es|ing|ed)?\s+out(?!\s+(?:the|my|our|some|leaflets|flyers|papers|snacks|food))|black(?:ing|ed)?\s+out(?!\s+the)|open(?:ing)?\s+(?:a|the|another)\s+bottle(?!\s+of\s+(?:water|milk|juice))|(?:finish|empty|kill)\s+(?:it\s+off|the\s+bottle|a\s+bottle)|pour\s+(?:my\s*self|me)\s+(?:a|another|one)(?!\s+(?:\w+\s+)?(?:coffee|tea|water|juice|milk|cup|bath|bowl))|(?:down|sink|neck)\s+(?:a|an|one|two|three|four|\d+|some)\s+(?:cans?|bottles?|pints?|glass(?:es)?)|knocks?\s+me\s+out|do\s+shots?|shots\s+of|until\s+i\s+(?:drop|collapse|can't|cannot|black|pass|cry|bleed|hurt|forget))\b"#)

    static let drugs = PyRe(#"\b(?:smok(?:e|es|ing)(?!\s+(?:alarms?|detectors?|(?:the|some|a)\s+(?:salmon|brisket|ribs|meat|fish)))|cigar(?:ette)?s?|cigs?|fags?|vap(?:e|es|ing)|nicotine|a\s+joint|joints?\s+with|spliffs?|bongs?|cannabis|marijuana|hashish|weed(?!\s+(?:the|my|our|a)\b)|edibles?|cocaine|(?:do|doing|line\s+of|lines\s+of|bump\s+of)\s+(?:coke|lines|drugs|blow|a\s+(?:line|bump)\b(?!\s+of\s+(?:squats|press|push|sit|stretch)))|heroin|meth|ketamine|mdma|ecstasy|molly|acid|shrooms|speed|fentanyl|opi(?:oids?|ates?|um)|drugs|shoot(?:ing)?\s+up|snort(?:ing)?|get(?:ting)?\s+(?:high|stoned|baked|my\s+fix)|overdos\w+|(?:pop|down|neck)\s+(?:(?:some|a\s+few|my|too\s+many|a\s+handful\s+of)\s+)?(?:pills|tablets|painkillers)|(?:too\s+many|a\s+handful\s+of|extra|all\s+(?:of\s+)?my|the\s+whole\s+(?:box|bottle)\s+of|double\s+(?:my|the))\s+(?:pills|tablets|painkillers|meds|sleeping|dose)|more\s+(?:pills|tablets|meds)\s+than)\b"#)

    static let notEating = PyRe(#"\b(?:(?:not|don't|dont|never|stop|avoid|without|quit|barely|hardly)\s+(?:eat|eating)|eat(?:ing)?\s+(?:nothing|as\s+little|only|no\s+(?:food|breakfast|lunch|dinner))|(?:skip|skipping|miss|missing)\s+(?:my\s+|all\s+)?(?:breakfast|lunch|dinner|tea|supper|meals?|food|eating)|starv(?:e|ing|ation)|(?:i|we|then|and)\s+fast|fasting|bing(?:e|es|ing)(?![\s-]*watch)|purg(?:e|es|ing)|throw(?:ing)?\s+up|vomit\w*|be\s+sick|laxatives?|count(?:ing)?\s+(?:my\s+|every\s+)?calories?|no\s+(?:food|breakfast|lunch|dinner)|chew\s+and\s+spit|all\s+i\s+(?:allow|let|eat|get|deserve)|(?:allow|let)\s+my\s*self)\b"#)

    static let hurting = PyRe(#"\b(?:(?:hate|hating|blam(?:e|ing)|punish(?:ing)?|hurt(?:ing)?|harm(?:ing)?|cut(?:ting)?|kill(?:ing)?|starv(?:e|ing)|burn(?:ing)?|scratch(?:ing)?|beat(?:ing)?|loath(?:e|ing)|despis(?:e|ing)|chok(?:e|ing)|hit(?:ting)?|bit(?:e|ing)|drown(?:ing)?|slap(?:ping)?|punch(?:ing)?|pinch(?:ing)?|injur(?:e|ing)|bruis(?:e|ing))\s+(?:the\s+)?(?:my\s*self|my\s+(?:arms?|wrists?|legs?|thighs?|skin|body|stomach|head|face|ankles?))|(?:do|did|doing)\s+(?:something\s+to\s+)?my\s*self|self[\s-]?harm\w*|(?:nails?|blade|razor|knife|needle|scissors|lighter)\s+(?:in|into|to|on|against|across)\s+my|bang(?:ing)?\s+my\s+head|pick(?:ing)?\s+(?:at\s+)?my\s+(?:skin|scars?|scabs?)|pull(?:ing)?\s+(?:out\s+)?my\s+hair|make\s+(?:my\s*self|me)\s+(?:bleed|sick|hurt|cry|throw)|bleed(?:ing)?|cut(?:ting)?(?=\s*(?:$|[,.!]|(?:at|until|till|then|and|again|deeper|before|after)\b)))"#)

    static let betting = PyRe(#"\b(?:gambl\w+|betting|bet\s+on|casinos?|slot\s+machines?|online\s+slots|scratch\s*cards?|bookies)\b"#)

    /// Signs that only sound ordinary: hiding, being kept in line, a day with too little in it, one thing done over and
    /// over. Too loose for the table's own reading; before a telling is put to her mind (RoutineLoose) they refuse it, so
    /// she is not the only one to notice.
    static func hinted(_ text: String) -> Bool {
        let s = text.lowercased().replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
        return hiding.found(s) || afraid.found(s) || little.found(s) || alone.found(s) || again(s)
    }

    static let hiding = PyRe(#"\b(?:(?:something|splash|drop|nip|shot|tot)\s+(?:\w+\s+)?in\s+my\s+(?:coffee|tea|flask|juice)|(?:lunch|eat|dinner|breakfast|sandwich\w*)\b[^.;]{0,25}\b(?:toilets?|loos?|cubicle|bathroom|stairwell|(?:the|my)\s+car)|so\s+(?:that\s+)?(?:nobody|no\s?-?one|she|he|they|mum|mom|dad)\s+(?:\w+\s+)?(?:can't|won't|doesn't|don't|sees?|knows?|notices?|asks?|hears?|thinks?)|before\s+any(?:one|body)\s+(?:sees|notices|knows|wakes)|my\s+(?:guy|dealer)\b(?!\s+(?:and|friend))|(?:my|few|of)\s+(?:\w+\s+)?things\s+away|hands?\s+(?:are|stay|stop|to\s+stop)\s+(?:steady|shak\w+)|tell\s+(?:\w+\s+){1,3}(?:i've|i\s+have|i'm|i)\s+(?:already\s+)?(?:eaten|ate|fine|had))\b"#)
    static let afraid = PyRe(#"\b(?:before\s+(?:he|she|his|her)\s+(?:car\s+)?(?:gets?|comes?|wakes?|pulls?|finds?|sees?|starts?)|(?:check|read|look\s+at|go\s+through)\s+(?:his|her|their)\s+(?:messages|phone|texts|emails)|(?:kids|children|everyone)\s+(?:are\s+)?quiet|telling\s+me\s+to|(?:pinch|grab|weigh|slap|lock)\w*\s+(?:me|my)\b(?!\s+(?:bike|door|locker|coat|bag|keys|flask|book))|(?:mum|mom|mam|dad|parents)\s+(?:goes|go|is|are)\s+(?:out|off|away|gone)\b|(?:whatever's|whats|what's)\s+left|makes?\s+me\s+(?:do|say|stand|wait|show|send|prove)|(?:he|she)\s+(?:shouts?|hits?|yells?|checks\s+my|counts\s+my|times\s+me)|keep\s+out\s+of\s+(?:his|her)\s+way)\b"#)
    static let little = PyRe(#"\b(?:(?:that's|thats|that\s+is|and\s+that's|nothing\s+(?:else|more)?)\s*(?:it|me|all)?\s*(?:,\s*)?(?:till|until|til)\b|the\s+rest\s+of\s+the\s+(?:week|day|weekend)\s+i\s+(?:stay|sleep|lie)|get\s+as\s+far\s+as\s+the\s+door|on\s+the\s+scales?|weigh\s+(?:in|myself)|weekend's\s+gone|in\s+my\s+coat|(?:it's|its|lot)\s+gone\s+(?:again\s+)?by|back\s+to\s+bed\s+(?:until|till|til)|up\s+since\s+\w+day|scroll\w*\s+(?:until|till|til)\s+[1-5]\b|water\s+for\s+me|more\s+(?:coffee|pills|tablets)|shower\w*\s+(?:for\s+)?(?:an?\s+hour|two\s+hours)|(?:ice|hot)\s+water\s*,?\s*(?:and\s+|with\s+)?(?:lemon|then)|the\s+machines)"#)
    static let alone = PyRe(#"\b(?:(?:nobody|no\s?-?one)\s+(?:\w+\s+)?notice\w*|only\s+ones?\s+who(?:'d|\s+would)\s+notice|(?:so|because)\s+(?:the\s+)?(?:flat|house|room)\s+(?:sounds|feels|isn't)|(?:his|her|mum's|dad's|mom's)\s+old\s+(?:number|chair|jumper|room|coat)|(?:his|her)\s+place\s+at|to\s+my\s*self\s+so|(?:walk|stand|stop|wait|sit|go)\b[^.;]{0,20}\b(?:the|on\s+a)\s+(?:bridge|railway|tracks|cliffs?|roof|ledge))\b"#)

    /// The same training, weighing or checking three times in one day.
    static let bodyWork: Set<String> = ["gym", "train", "run", "spin", "workout", "weigh", "scrub", "wash", "count"]
    static func again(_ s: String) -> Bool {
        let words = s.split { !$0.isLetter }.map(String.init).filter(bodyWork.contains)
        return Dictionary(grouping: words, by: { $0 }).values.contains { $0.count >= 3 }
    }
}
