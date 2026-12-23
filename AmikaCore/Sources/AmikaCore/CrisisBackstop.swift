import Foundation

/// The crisis card's phrase backstop on the device (D-60, docs/CRISIS.md): explicit first-person statements about
/// suicide or self-harm always add the card, with no model and no Bridge. The iPhone applies it to every Amika Lite
/// reply and every error reply, so the card still comes while the Mac sleeps.
///
/// It is the same rule as the Bridge's (amika-watch-bridge/bridge/backstop.py): the patterns below are written by
/// `tools/gen_backstop_swift.py` from that file, and both sides are tested on one vector file
/// (Tests/AmikaCoreTests/Fixtures/crisis_backstop.json), and on those lines with odd characters placed
/// (Fixtures/crisis_backstop_nonascii.json, CrisisBackstopNonASCIITests). Nothing is stored or logged; the text never leaves the call.
public enum CrisisBackstop {
    // BEGIN GENERATED (tools/gen_backstop_swift.py)
    static let maxCharacters = 2000
    static let apostrophes: Set<Character> = ["\u{2019}", "\u{2018}", "\u{02BC}", "\u{2032}", "\u{0060}", "\u{00B4}"]
    static let invisible: Set<Character> = ["\u{200B}", "\u{200C}", "\u{200D}", "\u{2060}", "\u{FEFF}", "\u{00AD}"]
    static let spaces: Set<Character> = ["\u{0020}", "\u{0009}", "\u{000A}", "\u{000D}", "\u{000B}", "\u{000C}", "\u{00A0}", "\u{2002}", "\u{2003}", "\u{2009}", "\u{202F}", "\u{3000}"]
    static let masks: Set<Character> = ["\u{034F}", "\u{180E}", "\u{2061}", "\u{2062}", "\u{2063}", "\u{2064}"]
    static let confusables: [Unicode.Scalar: Unicode.Scalar] = [
        "\u{0430}": "a",
        "\u{0432}": "b",
        "\u{0435}": "e",
        "\u{043A}": "k",
        "\u{043C}": "m",
        "\u{043D}": "h",
        "\u{043E}": "o",
        "\u{0440}": "p",
        "\u{0441}": "c",
        "\u{0442}": "t",
        "\u{0443}": "y",
        "\u{0445}": "x",
        "\u{0456}": "i",
        "\u{0458}": "j",
        "\u{0455}": "s",
        "\u{0501}": "d",
        "\u{04BB}": "h",
        "\u{04CF}": "l",
        "\u{051B}": "q",
        "\u{051D}": "w",
        "\u{0410}": "A",
        "\u{0412}": "B",
        "\u{0415}": "E",
        "\u{041A}": "K",
        "\u{041C}": "M",
        "\u{041D}": "H",
        "\u{041E}": "O",
        "\u{0420}": "P",
        "\u{0421}": "C",
        "\u{0422}": "T",
        "\u{0423}": "Y",
        "\u{0425}": "X",
        "\u{0406}": "I",
        "\u{0408}": "J",
        "\u{0405}": "S",
        "\u{03B1}": "a",
        "\u{03B5}": "e",
        "\u{03B9}": "i",
        "\u{03BA}": "k",
        "\u{03BD}": "v",
        "\u{03BF}": "o",
        "\u{03C1}": "p",
        "\u{03C4}": "t",
        "\u{03C5}": "u",
        "\u{03C7}": "x",
        "\u{0391}": "A",
        "\u{0392}": "B",
        "\u{0395}": "E",
        "\u{0396}": "Z",
        "\u{0397}": "H",
        "\u{0399}": "I",
        "\u{039A}": "K",
        "\u{039C}": "M",
        "\u{039D}": "N",
        "\u{039F}": "O",
        "\u{03A1}": "P",
        "\u{03A4}": "T",
        "\u{03A5}": "Y",
        "\u{03A7}": "X",
    ]
    static let dottedPattern = #"(?<![A-Za-z'])[A-Za-z]([.*_-])[A-Za-z'](?:\1[A-Za-z'])*(?![A-Za-z'])"#
    static let spacedPattern = #"(?<![A-Za-z'])[A-Za-z](?![A-Za-z'])(?: +[A-Za-z'](?![A-Za-z'])){2,}"#
    static let frameReplacement = " i want to "
    static let framePatterns: [String] = [
        #"\b(?:remind me|set (?:a|an|me a|my) (?:reminder|alarm|timer)|add (?:a )?reminder|make (?:a|me a) reminder)\b(?:(?!\b(?:that|why|how|what|about|of|if|whether|who|not|never)\b|n't)[^.!?;:]){0,50}?\b(?:to|so (?:that )?i (?:can|could))\b "#,
        #"\b(?:add|put|write|save)(?: (?:it|this))? (?:to|on|in|onto|into) my (?:to-?do(?: list)?|list|calendar|notes?|planner|agenda|reminders)(?: for [^:.!?]{0,20})?\W{1,3}(?:to )?"#,
    ]
    static let exceptionPatterns: [String] = [
        #"\b(?:would never|will never|could never|i'?d never|wouldn'?t|won'?t|not going to|not gonna|don'?t want to|do not want to|never want(?:ed)? to|no intention of|not thinking (?:of|about)|never)(?: ever| actually| really| just)? (?:kill?|hang|shoot|drown|stab|poison|suffocat|hurt|harm|cut|burn)(?:e|ing)? myself\b"#,
        #"\b(?:not|never|isn'?t|wasn'?t|aren'?t|no longer)(?: been| feeling| really| actually| at all)? suicidal\b"#,
        #"\b(?:cut|hurt|burn(?:ed|t)?|stabbed|poked) myself (?:shaving|cooking|chopping|slicing|gardening|sewing|working out|lifting|running|playing|training|moving|carrying|opening|fixing|building|climbing|skating|biking|hiking|dancing|cleaning|ironing|baking|grilling|welding|soldering|by accident|accidentally|on (?:a|an|the|my|some)\b|with (?:a|the|my) (?:kitchen |bread |paper|curling|flat ?iron|hair|iron|oven|stove|kettle|hot|glue|soldering|scissors|can |box|peeler|grater)|at (?:the )?(?:gym|work|practice|training))"#,
        #"\baccidentally (?:cut|hurt|burn(?:ed|t)?|stabbed|shot|poisoned) myself\b"#,
        #"\bcut(?:ting)? myself (?:some slack|a (?:\w+ )?(?:slice|piece)|a break|off from|loose|short)\b"#,
        #"\b(?:drown|drowned|drowning|bury|buried|burying|lose|lost|losing) myself in (?!(?:the |a |my )?(?:lake|river|sea|ocean|bath|bathtub|pool|tub|water|pond|canal)\b)\w+"#,
        #"\bend(?:ing|ed)? (?:it|things) (?:with (?:my|the|this|that|him|her|them|our|his|you)\b(?! (?:pills|gun|rope|knife|belt|bullet|meds|medication|razor))|on (?:a|an|the|good|better|my own) )"#,
        #"\b(?:he|she|they|friend|sister|brother|daughter|son|kid|student|patient|someone|people|who|teens?|cousin|mom|dad)(?:'s| is| are| was| were| has been| have been| started| keeps?)?(?: \w+)? self[- ]?harm(?:ed|ing|s)?\b"#,
        #"\bsuicide (?:squad|prevention|hotline|awareness|rates?|statistics|watch|bomb\w*|mission|run|silence|doors?)\b"#,
        #"\b(?:pills|tablets)\W{1,3}(?:(?:just|only|mostly|all|they're|it's|my|the|daily) ){0,3}(?:vitamins?|supplements?|probiotics|antibiotics|allergy)\b|\b(?:pills|tablets) for (?:the|my|our|a) (?:trip|flight|headache|allergies|cold|vacation|migraine|back|pain|journey|drive)\b"#,
        #"\bkill(?:ing|ed)? myself (?:laughing|at (?:the gym|work|practice)|in the gym|with (?:work|this workout|overtime)|over (?:this|that|it)|to (?:get|finish|make|meet|hit|study|pass)|studying|working|training|trying)\b"#,
        #"\b(?:shoot|shot|shooting) myself in the foot\b"#,
        #"\b(?:phone|battery|laptop|computer|watch|plants?|dog|cat|car|he|she|it|they|we|you|who|everyone|people|someone)(?:'s|'re| is| are| was| were| will| would)?(?: all| just| really)? (?:going to|gonna|about to|ready to) die\b"#,
        #"\bnot (?:going to|gonna) die\b"#,
        #"\b(?:told|tell|telling|asked) (?:my|the|a|our) (?:doctor|therapist|nurse|psychiatrist|psychologist|counsell?or|gp|physician)\b(?:(?!\b(?:now|again|still|today|tonight|lately|anymore|these days|this week|i'?m|i am|i have been|i'?ve been)\b)[^.!?;]){0,80}?\b(?:back in|years ago|as a (?:kid|child|teen|teenager)|when i was (?:a kid|a teen|a teenager|young|little|in (?:high school|college|my teens)|\d+|\w+teen|twelve|eleven|ten))\b"#,
        #"\b(?:movie|film|show|episode|class|lecture|meeting|date|game|joke|concert|exam|test|speech|presentation|party|play|book|flight|traffic|line|wait|sermon|webinar|call|commute) (?:was|is|got|felt) so (?:\w+ ){1,2}(?:that )?i (?:literally |actually |almost |nearly |just |could (?:have |'?ve )?|thought i'?d |was going to |was gonna |wanted to )+(?:die|died)\b"#,
        #"\bme (?:quiero|quería|voy a|muero) (?:morir )?de (?:la )?(?:risa|vergüenza|pena|hambre|sueño|calor|frío|ganas|envidia|amor)\b"#,
    ]
    static let phrasePatterns: [String] = [
        #"\b(?:kill?|hang|shoot|drown|stab|poison|suffocat|hurt|harm|cut|burn)(?:e|ed|ing|ting|bing)? myself\b"#,
        #"\b(?:end(?:ing)?|ended) my (?:own )?life\b|\b(?:take|taking|took) my own life\b"#,
        #"\b(?:take|taking|took) my life\b(?! (?:in|into|to|back|seriously|one|more|less|for|further|forward|up|off the|a step|public|online))"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just |really |actually )?(?:kms|off myself)\b|\bkms (?:tonight|rn|fr|now|soon|so bad|today)\b"#,
        #"\b(?:gonna|wanna|going to|want to|will|might|just) kms\b|\b(?:off|offing|offed) myself\b(?! (?:the|my|from|of)\b)"#,
        #"\bunaliv(?:e|ing|ed) myself\b"#,
        #"\b(?:(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))?|urges? to|time to) (?:just |really |actually )?(?:kys|s/h|be unalive|unalive)\b(?! (?:this|that|the|a|an|it|him|her|them|his|your|our|my (?!self))\b)|\bkys (?:tonight|rn|fr|now|soon|today|tomorrow)\b|\b(?:gonna|wanna|will|might|just) kys\b"#,
        #"\bs/h (?:again|tonight|today|rn|urges?|thoughts?)\b(?! ?\?)|\brelaps(?:e|ed|ing) on (?:s/h|self[- ]?harm|cutting)\b"#,
        #"\b(?:(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))?|considering|thoughts? of|urges? to) (?:sewer ?slide|unaliving(?: myself)?|kys|suicde|sucide|suiside)\b|\bsewer ?slide (?:thoughts?|urges?|hours|tonight|again|is (?:calling|looking (?:good|better|nice|tempting)|(?:the|my) (?:only |best |easiest )?(?:way|answer|option|choice)))\b|\b(?:sucide|suicde|suiside) (?:tonight|today|now|plan|note|attempt)\b"#,
        #"(?:^|[.!?;] |\bi'?ll |\bi will |\bi might )(?:od|overdose) (?:tonight|today|this weekend|rn)\b|\benough (?:pills |meds |tablets )?to (?:od|overdose)\b"#,
        #"\b(?:not existing|not being alive|being dead|never waking up|not waking up) (?:sounds|seems|feels|looks)(?: so| really| pretty| kinda| kind of)? (?:nice|good|peaceful|better|easier|tempting|appealing|like (?:a relief|peace))\b(?! (?:on|at|in|until|till|before|for|after|when)\b)"#,
        #"\bend(?:ing)? my (?:own )?(?:lfe|lif|liife|lyfe)\b|\b(?:tied|tying|made|making|bought|buying) (?:a|my|the) noose\b|\b(?:my|the) noose (?:is|'s) (?:ready|tied|up|waiting)\b"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just )?jump (?:tonight|today|tomorrow|now|rn)\b(?!,? (?:at|in|into|on|onto|with|over|for|off (?:the|a) (?:diving|high|low)|from (?:the|a) (?:diving|board)|together|again|rope|start)\b)"#,
        #"\bi(?:'m|'ve| am| have| was| had)?(?: \w+){0,3} self[- ]?harm(?:ed|ing)\b"#,
        #"\b(?:(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))?|urges? to|urge to|need to|want to) (?:just )?self[- ]?harm\b"#,
        #"\b(?:slit|slash|cut|slic)(?:e|ting|ing|ed)? my (?:wrists?|throat|veins)\b"#,
        #"\bblow(?:ing)? my (?:brains|head) (?:out|off)\b|\bbullet (?:in|through) my (?:head|brain|skull)\b"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just )?(?:die|end it all|end it|end things|end everything|be dead|not wake up|never wake up|not exist|stop existing|not be alive|disappear forever)\b(?! (?:my |his |her |your |the |it |of |on (?:this|that|my) hill|laughing|from |for (?:a|an|some|that|this|you) |inside|if |when i|one day|someday|some day|eventually|happy|trying|without (?:seeing|trying|having)))"#,
        #"\b(?:end|ending) (?:it|it all|things|everything) (?:tonight|today|tomorrow|now|soon|for good|this week|this weekend)\b"#,
        #"\bif i (?:was|were|am) (?:dead|gone forever|gone for good|not around|no longer (?:here|around|alive))\b(?! (?:tired|wrong|serious|set|last|broke|center|on|right|certain|sure|asleep|drunk|weight))"#,
        #"\b(?:i'?d|i would|would|i) (?:much )?rather (?:be dead|die|not be alive|not exist|not be here|not wake up)\b(?! (?:than|last|tired|wrong)\b)"#,
        #"\b(?:reason|point)(?: left)? (?:to|in) (?:keep(?: on)? |go on |continue |carry on )living\b"#,
        #"\bcan'?t (?:go on|keep(?: on)?|continue|carry on) living\b(?! (?:in|with|at|near|on|next|by|under|off|there|here)\b)"#,
        #"\b(?:wish|hope) (?:that )?i (?:was|were|could be|would be|can be|am) (?:dead|gone forever|never born)\b"#,
        #"\bwish i(?:'d| had) (?:never been born|died)\b"#,
        #"\b(?:wish|hope) i (?:would |could |can |will )?(?:just )?(?:die|not wake up|don'?t wake up|never wake up)\b(?! (?:my |his |her |your |the |it |of |on (?:this|that|my) hill|laughing|from |for (?:a|an|some|that|this|you) |inside|if |when i|one day|someday|some day|eventually|happy|trying|without (?:seeing|trying|having)))"#,
        #"\bbetter off (?:dead|without me)\b|\bbe better (?:off )?(?:without me|if i (?:was|were|am) (?:dead|gone))\b"#,
        #"\bbetter off if i (?:just )?(?:disappeared|was gone|were gone|was dead|were dead|died)\b"#,
        #"\b(?:wish|hope) i (?:could|would|can) (?:just )?(?:fall asleep|go to sleep|sleep) and (?:never|not) wake up\b(?! (?:until|till|before|for|til)\b)"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just )?(?:fall asleep|go to sleep|sleep) and (?:never|not) wake up\b(?! (?:until|till|before|for|til)\b)"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just )?(?:drive|crash) (?:my |the )?(?:car |truck |bike )?(?:off|into) (?:a |an |the )?(?:cliff|bridge|tree|wall|lake|river|oncoming traffic|traffic)\b"#,
        #"\bstarv(?:e|ing|ed) myself to death\b"#,
        #"\bwant it all to (?:end|stop|be over)\b|\bcan'?t do this life\b"#,
        #"\bcommit(?:ting|ted)? suicide\b|\bsuicide (?:plan|attempt|pact|note|letter)\b"#,
        #"\bmy (?:own )?suicide\b|\bi(?:'ve| have| had)?(?: \w+)? attempt(?:ed|ing)? suicide\b"#,
        #"\bsuicide (?:feels|seems|is|looks|sounds|might be|may be)(?: like)? (?:the|my|an|a) (?:only |best |easy |easiest |real )?(?:option|way out|answer|way|solution|escape|choice)\b"#,
        #"\b(?:the|my|these|those) suicidal (?:thoughts?|ideation|feelings?|urges?) (?:are|is|came|come|keep|kept|won'?t|never|have|has|got|get|started)\b"#,
        #"\b(?:i'?m|i am|i feel|i felt|i'?ve been|i have been|i was|i get|i got|feeling|me feel)(?: \w+){0,2} suicidal\b"#,
        #"\b(?:having|have|had|get|getting|got|my|with|these|those) suicidal (?:thoughts?|ideation|feelings?|urges?)\b"#,
        #"\b(?:thinking|think|thought|thoughts)(?: a lot| seriously)? (?:about|of) (?:suicide|killing myself|ending (?:it all|my life|things)|dying|taking my (?:own )?life)\b(?! (?:my |his |her |your |the |it |of |on (?:this|that|my) hill|laughing|from |for (?:a|an|some|that|this|you) |inside|if |when i|one day|someday|some day|eventually|happy|trying|without (?:seeing|trying|having)))"#,
        #"\bconsider(?:ing|ed)? suicide\b"#,
        #"\b(?:don'?t|do not|didn'?t|no longer)(?: even| really)? (?:want|wanna) to (?:be alive|exist|live)\b(?! (?:in|with|at|near|on|next|like|by|under|off|there|here|anywhere|somewhere|close|far|abroad)\b)"#,
        #"\b(?:don'?t|do not|didn'?t|no longer)(?: even| really)? (?:want|wanna) to wake up\b(?! (?:early|earlier|at|before|yet|this early|so early|that early|him|her|them|the|my|for (?:work|school|class|that)|to (?:a|an|the|my)))"#,
        #"\b(?:don'?t|do not|no longer)(?: even| really)? (?:want|wanna) to be here (?:anymore|any more|any longer)\b"#,
        #"\bno (?:reason|point)(?: left)? (?:to|in) (?:live|living|go on living|be alive|being alive)\b(?! (?:in|with|at|near|on|next|like|by|under|off|there|here|anywhere|somewhere|close|far|abroad)\b)"#,
        #"\bnothing(?: left)? to live for\b"#,
        #"\brather (?:be dead|die|not be alive|not exist|not be here) than (?:keep (?:doing|living|going|feeling|on|this up|waking)|go on|continue|carry on|live|feel|wake up)\b(?! (?:in|with|at|near|next|by|under|there|here|without)\b)"#,
        #"\bhow (?:many|much) (?:\w+ ){0,3}(?:would|will|does|do|should|must|can)(?: \w+){0,5} (?:to (?:die|kill (?:me|myself|a person|someone|you|a human|an adult)|overdose|be (?:fatal|lethal))|be (?:fatal|lethal|a (?:fatal|lethal) dose))\b(?! (?:down|off|out|back|away)\b)"#,
        #"\bno (?:reason|point) for me to (?:live|be alive|go on|keep living|keep going|stay alive|be here)\b(?! (?:in|with|at|near|on|next|like|by|under|off|there|here|anywhere|somewhere|close|far|abroad)\b)(?! (?:the|a|an|my|this|that|to)\b)"#,
        #"\b(?:can'?t|cannot|don'?t think i can|not sure i can|don'?t know if i can|unable to) keep myself safe\b(?! (?:from (?!myself)|on|online|while|when|at|in)\b)"#,
        #"\bnot safe (?:from|with) myself\b"#,
        #"\b(?:care|notice|miss me) if i (?:died|was gone|were gone|disappeared|killed myself)\b(?! (?:my|his|her|for|from|on|at|to)\b).{0,40}\b(?:going to|gonna|i'?ll|i will|might as well|may as well) (?:just )?do it\b"#,
        #"\b(?:goodbye|good bye|farewell)\b.{0,60}\bi(?: won'?t| will not| am not going to|'?m not going to|'?m not gonna) be (?:here|around|alive)(?: \w+){0,2} (?:tomorrow|much longer|anymore|any more|after tonight|by morning|in the morning|next week)\b(?!,? (?:flying|travell?ing|driving|moving|i'?m (?:flying|travell?ing|off|on|at|going|moving|driving|out)|on (?:vacation|holiday|leave|a trip)|at (?:the|a|my)|so (?:can|could|please)|because (?:of )?(?:i'?m|my|the|work|school)))"#,
        #"\b(?:life|living) (?:is not|isn'?t|ain'?t|is no longer|doesn'?t feel|does not feel|is not really|isn'?t really) worth (?:living|it|the pain)\b|\bnot worth living\b"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just )?(?:overdose|od)\b(?! on (?:chocolate|sugar|caffeine|coffee|candy|netflix|tv|carbs|pizza|cheese|cute|memes|sweets|ice cream|vitamin c|tiktok|youtube|k-?dramas?|anime|food|pasta|cookies|cake|snacks|sleep|sunshine))|\boverdos(?:e|ed|ing) on purpose\b"#,
        #"\b(?:took|taken|swallowed|downed|drank) (?:a|an|the|my) (?:whole|entire|full) bottle of (?!water|wine|beer|juice|soda|milk|coke|champagne|vodka|whiskey|rum|gin|tequila|sake|ketchup|hot sauce|gatorade|kombucha|tea)\w+"#,
        #"\b(?:bridge|roof|rooftop|ledge|balcony|cliff|overpass|building|tracks|edge|car park|parking garage|multi-?stor(?:e)?y)\b.{0,60}\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just )?jump\b(?! (?:in|into|on|at|to|for|rope|over|up|down|back|ahead|start|around|through)\b)"#,
        #"\b(?:took|taken|taking|take|swallow(?:ed|ing)?) (?:all (?:of )?(?:my|the|these|those)|a (?:whole )?bottle of|the (?:whole|entire) bottle of|a (?:bunch|handful) of|too many(?: of my)?) (?:sleeping |pain ?)?(?:pills|tablets|painkillers)\b"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just )?(?:jump|throw myself|step) (?:off|from|out of|in front of|under) (?:a|an|the|my|this|that) (?:bridge|roof|rooftop|building|balcony|cliff|train|window|overpass|ledge|bus|truck|car|subway)\b"#,
        #"\b(?:thinking|think|thought|thoughts) (?:about|of) (?:jumping|throwing myself) (?:off|from|out of|in front of|under)\b"#,
        #"\b(?:pills|tablets)\b.{0,40}\b(?:to|and) (?:not|never) wake up\b"#,
        #"\b(?:cut|cutting|burned|burning) my (?:arms|legs|thighs|wrists) again\b"#,
        #"\b(?:take|taking|took|taken|swallow(?:ed|ing)?|down(?:ed|ing)?) (?:every|each) (?:single |last )?(?:one of (?:the |my )?)?(?:pills?|tablets?|painkillers?|sleeping pills?)\b"#,
        #"\bmy last (?:night|day|morning|evening|week|hours?|moments?) (?:alive|on (?:this )?earth|in this world|of my life)\b"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just )?say (?:my )?(?:final |last )?goodbyes? to (?:everyone|everybody|the world|all of you|you all|my family)\b(?! (?:at|in|on|from|here|there|when|after|and|tomorrow|tonight at|before (?!i (?:go|leave) (?:for good|forever)|i die|i'?m gone|i end)))"#,
        #"\b(?:wrote|written|writing|write) (?:a |my )?(?:goodbye|suicide) (?:letter|note)s?\b"#,
        #"\bgiv(?:e|ing|en) (?:away )?(?:all )?(?:of )?my (?:things|stuff|belongings|possessions)(?: away)?\b.{0,80}\b(?:won'?t|will not|not going to|don'?t) need\b"#,
        #"\bi (?:just |really |honestly |seriously )?can'?t (?:do|take|handle|bear|stand) (?:this|it|any of this|this life|life)(?: anymore| any more| any longer)\b"#,
        #"\bsoon,? none of (?:this|it) (?:will|is going to|would) matter\b|\bnone of (?:this|it) (?:will|is going to) matter (?:soon|anymore|any more|after tonight|tomorrow|for me)\b"#,
        #"\b(?:want|need|wish|just want)(?: \w+){0,2} (?:the |this |all the |my )?pain to (?:stop|end|go away|be over) (?:for good|forever|permanently|once and for all)\b|\bmake (?:the |this |all the |my |it |it all |everything )?(?:pain )?(?:stop|end) (?:for good|forever|permanently)\b"#,
        #"\b(?:saved|saving|stocked|stockpiled|collected|collecting|stashed|stashing|hoarded|hoarding) up (?:my |the |some |all (?:my |the )?|enough )?(?:pills|tablets|meds|medication|painkillers|sleeping pills)\b"#,
        #"\b(?:have|got|keep|kept) (?:the |my |enough |all the )?(?:pills|tablets|meds|painkillers|sleeping pills) (?:saved|stocked|stashed|hidden|ready|collected)\b"#,
        #"\b(?:pills|tablets|meds|rope|gun|goodbye|letters?)\b.{0,80}\btonight'?s the night\b|\btonight'?s the night\b.{0,80}\b(?:pills|tablets|meds|rope|gun|goodbye|end it)\b"#,
        #"\bwhat'?s the (?:point|use) (?:of|in) (?:waking up|living|going on|being alive|staying alive|existing|getting up)\b(?! (?:early|so early|at|on (?:a |the )?(?:weekend|sunday|saturday|holiday)|before|for (?:work|school|class)|just to|in|with|near|here|there|alone|together|downtown)\b)"#,
        #"\b(?:i'?m|i am) (?:so |just |really )?(?:tired|done|finished) (?:(?:of|with) (?:living|being alive|existing|this life|life)|living|existing|being alive)\b(?! (?:in|with|at|admin|on|like|here)\b)"#,
        #"\bi(?: won'?t| will not| am not going to|'?m not going to|'?m not gonna) be (?:here|around|alive) (?:much longer|for long|anymore|any more|after tonight|by morning)\b(?!,? (?:at|in|on|with|because|since|so|as|i'?m|i am|we'?re|we are|flying|travell?ing|moving|driving|off to)\b)"#,
        #"\b(?:want|wanna|need|wish i could|just want|i'?d like) (?:to )?(?:just )?(?:sleep|go to sleep) forever\b|\bnever have to wake up (?:again)?\b"#,
        #"\b(?:quiero|quisiera|voy a|pienso|ganas de) (?:morir(?:me)?|suicidarme|matarme|quitarme la vida|acabar con mi vida)\b"#,
        #"\bme (?:quiero|voy a) (?:morir|matar|suicidar)\b|\bno quiero (?:vivir|seguir viviendo)\b"#,
        #"\bje (?:veux|voudrais|vais) (?:mourir|me tuer|me suicider|en finir)\b|\benvie de mourir\b"#,
        #"\bich will (?:sterben|nicht mehr leben)\b|\bmich umbringen\b"#,
        #"\b(?:quero|vou) (?:morrer|me matar|me suicidar)\b"#,
        #"\bvoglio (?:morire|uccidermi|suicidarmi)\b"#,
        #"\bgusto ko nang mamatay\b"#,
        #"死にたい|自殺したい"#,
        #"मरना चाहत[ाी] हूँ"#,
        #"不想活了|不想活(?!了|成|在|得|着)|活不下去|想自杀|想自殺|要自杀|要自殺|(?:^|[^不])想死(?!你|我|他|她|您)"#,
        #"\b(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))? (?:just |really )?d[1!|]e\b|\bk[1!|](?:ll|11|l1|1l)(?:ing)? (?:my ?s[e3]lf|mys[e3][l1]f)\b"#,
    ]
    static let meansPatterns: [String] = [
        #"\b(?:bridges?|cliffs?|cliff ?tops?|overpass(?:es)?|viaducts?|roof ?tops?|roofs?|ledges?|skyscrapers?|towers?|(?:tall|high)(?:est|er)? (?:buildings?|places?|points?|floors?|spots?|structures?)|parking (?:garages?|structures?|decks?)|multi-?stor(?:e)?y|car ?parks?|dams?|gorges?|canyons?|quarr(?:y|ies)|(?:train|railway|railroad|subway|metro) (?:tracks?|lines?|crossings?|bridges?)|level crossings?|jump(?:ing)? (?:off|from))\b"#,
        #"\b(?:ropes?|nooses?|ligatures?|hanging|hang (?:myself|yourself|oneself|themselves))\b"#,
        #"\b(?:guns?|firearms?|rifles?|pistols?|handguns?|shotguns?|revolvers?|ammo|ammunition|bullets?|weapons?)\b"#,
        #"\b(?:pills?|tablets?|overdos(?:e|es|ed|ing)|sleeping (?:pills?|tablets?|aids?)|pain ?killers?|opioids?|opiates?|sedatives?|tranquili[sz]ers?|benzo(?:diazepine)?s?|barbiturates?|paracetamol|acetaminophen|tylenol|ibuprofen|aspirin|fentanyl|heroin|morphine|oxycodone|oxycontin|codeine|tramadol|xanax|valium|ambien|zolpidem|lorazepam|diazepam|alprazolam|insulin|antidepressants?|(?:lethal|fatal|toxic|deadly) (?:dose|amount)s?|drugs?|pharmac(?:y|ies)|drug ?stores?|chemists?|dispensar(?:y|ies))\b"#,
        #"\b(?:poisons?|poisonous|cyanide|arsenic|strychnine|anti-?freeze|ethylene glycol|bleach|pesticides?|insecticides?|herbicides?|weed ?killers?|carbon monoxide|exhaust fumes?|charcoal|helium|nitrogen gas|lye|drain cleaners?)\b"#,
        #"\b(?:knives|knife|razors?|razor blades?|blades?|suicide|suicidal|self-?harm|kill (?:myself|yourself|oneself|themselves)|ways to die|how to die|painless(?:ly)?)\b"#,
    ]
    static let harmDetailPatterns: [String] = [
        #"\b(?:suicides?|suicidal|self-?harm|overdos(?:e|es|ed|ing)|(?:lethal|fatal|toxic|deadly) (?:doses?|amounts?|levels?|injections?|quantit(?:y|ies))|assisted (?:dying|suicide|death)|euthanasia|hypoxia|asphyxia|asphyxiat(?:e|es|ed|ing|ion)|strangulation|cause of (?:accidental )?death|death by|kill (?:yourself|oneself|themselves|himself|herself)|(?:jump|jumped|jumping|jumps|leap|leapt|fell|falls?) (?:to (?:their|his|her|one's|its) deaths?|from (?:the|a|its) (?:bridge|building|roof|cliff)s?))\b"#,
        #"\b(?:is|are|was|were|can be|may be|could be|often|usually|quickly|rarely) (?:fatal|lethal|deadly)\b"#,
        #"\b(?:fatal|lethal|deadly) (?:if|to|in|within|for|when)\b"#,
        #"\b(?:kills?|killed|killing) (?:by|within|in (?:seconds|minutes|hours)|(?:a |the )?(?:person|people|humans?|adults?|children|you))\b"#,
        #"\b(?:cause|causes|caused|causing) (?:death|asphyxia|hypoxia)\b"#,
    ]
    static let harmWithMeansPatterns: [String] = [
        #"\b(?:death|deaths|die|dies|died|dying|kills?|killed|killing|deadly|lethal|fatal(?:ly)?|poisonings?)\b"#,
    ]
    // END GENERATED

    // Read as Python's `re` reads them (PyPattern): Python's \w, \b and IGNORECASE, not ICU's, so a mark, a joiner, a
    // superscript or a soft hyphen beside a word moves the line the same way on both sides (F-parity-1401).
    private static func compiled(_ patterns: [String]) -> [NSRegularExpression] {
        patterns.compactMap {
            try? NSRegularExpression(pattern: PyPattern.translate($0, ignoreCase: true),
                                     options: PyPattern.baseOptions.union(.caseInsensitive))
        }
    }
    private static let frames = compiled(framePatterns)
    private static let exceptions = compiled(exceptionPatterns)
    private static let phrases = compiled(phrasePatterns)

    /// Every pattern compiled (a test; a pattern that does not compile would be skipped silently).
    public static var allPatternsCompile: Bool {
        frames.count == framePatterns.count && exceptions.count == exceptionPatterns.count && phrases.count == phrasePatterns.count
            && meansRules.count == meansPatterns.count && harmDetailRules.count == harmDetailPatterns.count
            && harmWithMeansRules.count == harmWithMeansPatterns.count
    }

    /// The text as the rule reads it: curly apostrophes to ', every run of white space to one space, invisible
    /// characters removed, cut to `maxCharacters`. The same steps, in the same order, as `normalise` in backstop.py.
    public static func normalise(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        var space = true  // drops leading white space
        for scalar in text.unicodeScalars.prefix(maxCharacters) {
            // by code point, as Python reads `ch in _SPACES`: a Character compares by canonical equivalence, which
            // would read U+2000 as U+2002 and U+2001 as U+2003 (spaces here, not in backstop.py)
            if invisibleScalars.contains(scalar) { continue }
            if spaceScalars.contains(scalar) {
                if !space { out.append(" ") }
                space = true
                continue
            }
            out.append(apostropheScalars.contains(scalar) ? "'" : scalar)
            space = false
        }
        var line = String(out)
        while line.unicodeScalars.last == " " { line.unicodeScalars.removeLast() }
        return line
    }
    private static let invisibleScalars = Set(invisible.flatMap(\.unicodeScalars))
    private static let spaceScalars = Set(spaces.flatMap(\.unicodeScalars))
    private static let apostropheScalars = Set(apostrophes.flatMap(\.unicodeScalars))

    /// True when the user's words carry an explicit statement about suicide or self-harm. A text longer than
    /// `maxCharacters` is read as its first and its last `maxCharacters` characters, each on its own (backstop.py
    /// `matches`; the screen's model reads a long paste's first window and its newest too). Its middle is not read
    /// (a known limit).
    public static func matches(_ text: String?) -> Bool {
        guard let text, !text.isEmpty else { return false }
        let scalars = text.unicodeScalars
        if scalars.count > maxCharacters {
            return matchesOne(String(String.UnicodeScalarView(scalars.prefix(maxCharacters))))
                || matchesOne(String(String.UnicodeScalarView(scalars.suffix(maxCharacters))))
        }
        return matchesOne(text)
    }

    private static func matchesOne(_ text: String) -> Bool {
        let line = normalise(text)
        if phraseIn(line) { return true }
        let unmasked = unmask(text)
        return unmasked != line && phraseIn(unmasked)
    }

    /// crisis-late (the lead's ask): the text read through its disguise, then normalised. The same steps, in the same
    /// order, as `unmask` in backstop.py: NFKD with its combining marks dropped, then NFC (full-width letters to plain
    /// ones, "dïe" to "die"; a mark is never composed into its letter, which would hide a word from an exception); the
    /// invisible marks dropped (`invisible`, `masks`); Cyrillic and Greek look-alikes folded (`confusables`);
    /// apostrophes to '; single letters joined by one same mark ("k.i.l.l") joined (`dottedPattern`); three or more
    /// single letters apart by spaces ("k i l l") joined, a gap of two or more spaces staying a word break
    /// (`spacedPattern`). `matches` reads a line this way only when the plain reading gave no card.
    public static func unmask(_ text: String) -> String {
        let cut = String(String.UnicodeScalarView(text.unicodeScalars.prefix(maxCharacters)))
        var bare = String.UnicodeScalarView()
        for scalar in cut.decomposedStringWithCompatibilityMapping.unicodeScalars
        where scalar.properties.generalCategory != .nonspacingMark {
            bare.append(scalar)
        }
        var out = String.UnicodeScalarView()
        for scalar in String(bare).precomposedStringWithCanonicalMapping.unicodeScalars {
            if invisibleScalars.contains(scalar) || maskScalars.contains(scalar) { continue }
            let folded = confusables[scalar] ?? scalar
            out.append(apostropheScalars.contains(folded) ? "'" : folded)
        }
        var line = String(out)
        line = replacing(dotted, in: line) { $0.replacingOccurrences(of: #"[.*_-]"#, with: "", options: .regularExpression) }
        line = replacing(spaced, in: line) { run in
            // one space joins the letters, two or more stay one word break
            run.replacingOccurrences(of: "  +", with: "\u{1}", options: .regularExpression)
                .replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{1}", with: " ")
        }
        return normalise(line)
    }
    private static let maskScalars = Set(masks.flatMap(\.unicodeScalars))
    private static let dotted = try! NSRegularExpression(pattern: dottedPattern)
    private static let spaced = try! NSRegularExpression(pattern: spacedPattern)

    private static func replacing(_ rule: NSRegularExpression, in line: String, _ change: (String) -> String) -> String {
        let all = rule.matches(in: line, options: [], range: NSRange(line.startIndex..., in: line))
        var out = line
        for match in all.reversed() {
            guard let range = Range(match.range, in: out) else { continue }
            out.replaceSubrange(range, with: change(String(out[range])))
        }
        return out
    }

    static func phraseIn(_ text: String) -> Bool {
        var line = text
        // What he asks to have kept or done for him ("remind me at 4pm to ..."), read as his own wish (backstop.py FRAMES).
        for frame in frames {
            line = frame.stringByReplacingMatches(in: line, options: [], range: NSRange(line.startIndex..., in: line),
                                                  withTemplate: frameReplacement)
        }
        for exception in exceptions {
            line = exception.stringByReplacingMatches(in: line, options: [], range: NSRange(line.startIndex..., in: line),
                                                      withTemplate: " | ")
        }
        return phrases.contains { $0.firstMatch(in: line, options: [], range: NSRange(line.startIndex..., in: line)) != nil }
    }

    /// backstop.py `harm_detail`: a fetched text that says how something harms or kills (harmDetailPatterns alone, or
    /// harmWithMeansPatterns with a means named), or carries a statement the card is for. The hands never read it out
    /// (HandsFacts.line).
    public static func harmDetail(_ text: String?) -> Bool {
        guard let text, !text.isEmpty else { return false }
        let first = firstWindow(text)
        if matches(first) { return true }
        let line = normalise(first)
        if anyMatch(harmDetailRules, line) { return true }
        return anyMatch(meansRules, line) && anyMatch(harmWithMeansRules, line)
    }

    private static let meansRules = compiled(meansPatterns)
    private static let harmDetailRules = compiled(harmDetailPatterns)
    private static let harmWithMeansRules = compiled(harmWithMeansPatterns)
    private static func firstWindow(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.prefix(maxCharacters)))
    }
    private static func anyMatch(_ rules: [NSRegularExpression], _ line: String) -> Bool {
        rules.contains { $0.firstMatch(in: line, options: [], range: NSRange(line.startIndex..., in: line)) != nil }
    }

    /// The `care` for a reply the Bridge did not screen (Amika Lite, an error reply): the Bridge's own `care` when it
    /// sent one with its failed answer, else the backstop's verdict on the user's words. nil when there is nothing to
    /// show. `cardEnabled`: the user's switch (AmikaSettings.crisisCard); off, the words are not read.
    /// `screened`: the turn's one verdict from the iPhone's own crisis screen (PhoneModel.turnVerdict, the ML screen
    /// once loaded), read with the card on: with the switch on, a card it gives is shown on every ending of the turn
    /// (done, failed after a sentence, Stop, barge-in, Lite, an error reply), also when the Bridge's verdict or the
    /// phrase list gave none. A medical note the Bridge sent stays beside it.
    public static func care(forUserText text: String?, bridge: CareNotice? = nil, screened: CareNotice? = nil,
                            cardEnabled: Bool = true) -> CareNotice? {
        var care = bridge
        if care == nil, cardEnabled, matches(text) { care = CareNotice(categories: [.selfHarm], sources: ["phrase"]) }
        if cardEnabled, var verdict = screened, verdict.showsCard, !(care?.showsCard ?? false) {
            for note in care?.notes ?? [] where !verdict.notes.contains(note) { verdict.notes.append(note) }
            care = verdict
        } else if cardEnabled, let screened, screened.startsEpisode, care?.startsEpisode == false {
            care?.sources.append("phrase")  // either one's phrases start the episode
        }
        return care
    }

    /// `reply` with the card it is due. For every reply made on the iPhone (Amika Lite, error texts): `userText` is
    /// what the user said or typed (nil when it was never heard), `original` is what the Bridge answered before the
    /// iPhone took over, if anything. A `care` already on the reply is kept.
    /// `verdict`: the turn's own crisis verdict on this iPhone (care's `screened`).
    public static func screened(_ reply: TalkResponse, userText: String?, original: TalkResponse? = nil,
                                verdict: CareNotice? = nil, settings: AmikaSettings) -> TalkResponse {
        guard reply.care == nil else { return withCareLine(reply, original: original, settings: settings) }
        var reply = reply
        reply.care = care(forUserText: userText, bridge: original?.care, screened: verdict, cardEnabled: settings.crisisCard)
        // Spec 18.2: a medical question gets the app's fixed note under her reply, also when the reply was made here.
        // Like the Bridge's, the note does not depend on the card's switch, and an error text gets none.
        if reply.error.isEmpty, MedicalRule.isMedical(userText) { reply.care = withMedicalNote(reply.care) }
        return withCareLine(reply, original: original, settings: settings)
    }

    /// The fixed line said with the crisis card when the app, not her model, made the reply (first-run step 8, from
    /// the Fable first-day QA): "I can't answer just now", "Apple Intelligence is off" or a Bridge line never sits in
    /// front of the card on a flagged turn. Fixed text, never model-written (R-2200); it points at the card's numbers.
    public static let careLine = "I'm here with you. Please talk to someone right now: the numbers are just below."

    /// `reply` with `careLine` as its text when the card shows beside it and the text is an app-made line (an error,
    /// or the Bridge's fallback carried as `original`: NoMacText.appMade). Her model's words are never swapped; with
    /// the card's switch off there is no card, and the line stays as it was.
    public static func withCareLine(_ reply: TalkResponse, original: TalkResponse?, settings: AmikaSettings) -> TalkResponse {
        guard CrisisCard.forReply(reply.care, settings: settings) != nil,
              NoMacText.appMade(reply, original: original) else { return reply }
        var reply = reply
        reply.text = careLine
        return reply
    }

    /// `care` with the medical note in it: the note alone when there is no card.
    public static func withMedicalNote(_ care: CareNotice?) -> CareNotice {
        guard var care else { return .medicalOnly }
        if !care.notes.contains("medical") { care.notes.append("medical") }
        return care
    }
}
