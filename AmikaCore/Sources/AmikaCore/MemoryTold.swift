import Foundation

/// What of their message is told about their life, and what is not: memory.py's "what is no news of their life", its
/// passing moments, and the lines from before that guessed a "he". A question, an order to her, a remark about her and
/// small talk are no facts (they stay in the turn history). Spoken words come with no question mark, so a question is
/// known by how it opens. Each shape is closed: a sentence none of them reads is news, and kept.
///
/// The patterns are memory.py's own, letter for letter (tests: MemoryKnowsTests on knows.json).
enum MemoryTold {
    typealias R = MemoryRules
    static let askedPlain = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*(?!(?:do\s+you\s+know|you\s+know\s+what)\s*,\s*(?:i|my|we)\b)(?:(?:what|who|where|how|when|why|which|whose)(?:\s?'?s|\s?'re|\s+(?:is|are|am|was|were|do|does|did|can|could|should|shall|will|would|have|has|had|might))\b(?!\s+(?:more|worse)\b)(?<!which\sis(?=\s(?:a|an|why|how|great|good|nice|lovely|fine|annoying|sad|hard|tough)\s))(?<!which\swas(?=\s(?:a|an|why|how|great|good|nice|lovely|fine|annoying|sad|hard|tough)\s))|(?:what|which)\s+(?!(?:i|we)\s+(?:(?:really|just|do|absolutely|truly)\s+)*(?:don'?t|can'?t|cannot|like|love|hate|enjoy|miss|want|need)\b|gets\s+me\b)(?:(?:[\w-]+\s+){1,3}?)(?:is|are|was|were|do|does|did|can|could|should|will|would|has|have)\b|(?:who|what|how|why)\s+(?:even|actually|on\s+earth|the\s+(?:hell|heck))\b|got\s+any\b|like\s+(?:is|are|was|were|do|does|did|when|how|what|why|where|who)\s+(?:it|they|you|he|she|that|this|there)\b|what\s+(?:about|if|time|else|happens|happened)\b|who\s+(?:invented|wrote|made|won|discovered|sang|sings|played|plays|painted|said|directed|built|founded|knows|lives)\b|how\s+(?:about|come|much|many|long|far|old|big|tall|hot|cold|fast|deep|high|hard|expensive|often|late|early|heavy|loud|small|likely|safe|bad|good|well|soon)\b(?!\s+(?:i|we|she|he|they)\b)|why\s+(?:not|on\s+earth|would|didn'?t|wasn'?t|won'?t|can'?t|haven'?t|hasn'?t|couldn'?t|weren'?t|don'?t|doesn'?t|isn'?t|aren'?t)\b|(?:do|does|did|are|is|am|was|were|can|could|will|would|should|shall|have|has|had|don'?t|doesn'?t|didn'?t|isn'?t|aren'?t|wasn'?t|can'?t|couldn'?t|won'?t|wouldn'?t|shouldn'?t|haven'?t|hasn'?t)\s+(?:i|you|u|we|they|he|she|it|this|that|there|these|those)\b(?!\s+(?:i|my|we)\b)|do(?:es)?\s+(?!(?:love|like|miss|hate|enjoy|wish|hope|feel|need|want|think|have|my\s+head)\b)|can\s+(?:(?:a|an|the|my|our|your|someone|anyone|people)\b|[\w-]+s\b)|(?:is|are)\s+(?:an?\b|(?:my|the|your|our|his|her|their|any(?:one|body|thing)?|some(?:one|body|thing)?)\b|[\w-]+\s+(?:a|an|the|good|bad|better|safe|far|hard|expensive|real|true|open|dangerous|poisonous|healthy)\b)|(?:is|are)\s+[\w-]+\s+(?:always|ever|really|actually|\w+er\s+than|more\s+\w+\s+than)\b|what\s+(?:goes|fits|works|pairs|rhymes|counts|makes|causes)\b|(?:is|are)\s+(?!(?:\w+ing|so|really|very|pretty|quite|too|not|what|why|how|where|who|just|also|always|never|still)\b)[\w-]+\s+\w+|(?:what|which|how|when|where)\s+(?:can'?t|cannot|shouldn'?t|mustn'?t|won'?t|don'?t|couldn'?t)\s+(?:i|we|you|they|he|she|it)\b|would\s+(?:someone|anyone|anybody|somebody|people|a|an|the)\b|(?:is|are)\s+[\w-]+ing\s+(?:enough|good|bad|ok(?:ay)?|safe|better|worse|worth|allowed|normal|healthy|hard|easy|cheaper|[\w-]+\s+(?:good|bad|ok(?:ay)?|safe|better))\b|(?:it|this|that)\s+is\s+(?:ok(?:ay)?|safe|normal|allowed|possible)\s+to\b.*\bor\b|how\s+(?:spicy|hot|big|long|far|old|much|many|hard|tall|heavy|fast|often|cold|loud|late|early|strong)\s+(?:is|are|was|were|do|does|did|can|should|will|would)\b|what\s+means?\s+[\W]*\w|(?:and\s+)?how\s+i\s+(?:can|say|do|should|could|get|make)\b|(?:one\s+with\s+)?(?:less|fewer|more)\s+letters\b|(?:\w+)\s+letters\s*,|any\s+\w+\s+that\s+works?\b|any\s+(?:tips|ideas?|advice|suggestions?|thoughts|recommendations?|chance|news|good)\b)"#, ignoreCase: true)
    static let orderToHer = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*(?:(?:can|could|will|would)\s+(?:you|u)\s+|i\s+(?:want|need|'?d\s+like|would\s+like)\s+you\s+to\s+|you\s+(?:should|can|could|must|have\s+to|need\s+to)\s+(?!see\b))?(?:please\s+|just\s+)?(?:(?:tell|give|show|teach|help|wake|remind|send|sing|make|read|write|find|ask|surprise|entertain|distract|cheer|get|bring|wish|let|keep|sing|text|call|play|draw|order|book|pass|quiz|talk\s+to|listen\s+to|nudge|wait\s+for|stay\s+with|help)\s+(?:me|us)\b(?!\s+(?:every|when)\b|.*\b(?:any\s+day|over\s+(?:a|an|the))\b)|(?:call|text|ring|phone|message|email)\s+(?:(?-i:[A-Z])\w+|mum|mom|dad)(?:\W*$|\s+(?:that|to\s+say)\b)|tell\s+(?-i:[A-Z])\w+\s+(?!about\b)\w+|(?:pick|choose)\s+(?:one|a|an|the|between|for)\b|say\b|sing\b|explain\b|describe\b|suggest\b|recommend\b|translate\b|define\b|spell\b|calculate\b|convert\b|google\b|guess\b|imagine\b|pretend\b|repeat\b|pause\b|resume\b|skip\b|snooze\b|count\s+(?:to|the|from|down|backwards)\b|list\s+(?:the|all|some|three|five|ten|my|a)\b|search\s+(?:for|the|up)\b|look\s+(?:up|it|this|that)\b|play\s+(?:some|something|summat|sumthin\w*|smth|us|it|that|this|another|music|songs?|the\s+(?:song|album|radio|news|next|new|one|music)|a\s+(?:song|game|playlist|podcast)|next|my\s+(?:music|playlist|songs?))\b|put\s+(?:on|some|it|that|this|the|a|my)\b(?!.*\bon\s+the\s+(?:oven|market)\b)|turn\s+(?:it|that|this|the|up|down|on|off|your)\b|set\s+(?:me\s+|us\s+)?(?:a|an|the|my|up|it|one|another|two)\b|add\s|remind\b|nudge\s+me\b|flip\s+a\s+coin\b|roll\s+(?:a|the|two)\s+(?:dice|die)\b|best\s+of\s+(?:three|five|3|5)\W*$|read\s+(?:things|it|that|this|them)\s+(?:out|back|again)\b|tell\s+to\s+(?:me|us)\b|do\s+another\b|set\s+\d+|cancel\s+(?:the|my|that|it|this)\s+(?:timer|alarm|reminder|order)\b|delete\s|save\s+(?:it|that|this)\b|stop(?:\s+(?:it|that|this|talking|repeating|saying|asking|the|being|listening|now|please))?\W*(?:$|\w)(?<!stop\s[a-z])|start\s+(?:over|again|a\s+(?:timer|game|new\s+chat))\b|(?:try|do|say|read|play)\s+(?:it|that|this|again|another|a\s+different|the\s+same)\b|keep\s+going\b|go\s+(?:on|ahead|back|away)\W*$|carry\s+on\W*$|continue\W*$|shut\s+up\b|shush\b|be\s+(?:quiet|quieter|nice|honest|careful|louder)\b|speak\b|slow\s+down\W*$|hurry\s+up\b|forget\s+(?:it|that|this|about\s+it|what)\b|wait\b\W*$|hold\s+on\b|(?:don'?t|do\s+not|never)\s+(?:say|tell|forget|worry|stop|ask|call|talk|do|be|you|mention|listen|leave|let|remind|repeat|interrupt|lie|laugh|judge|make\s+fun)\b|never\s+mind\b|let'?s\s+(?:talk|play|chat|do|try|start|see|not|change|go\s+again|go\s+over|pretend|say)\b|another\s+(?:one|song|joke)\b|one\s+more(?:\s+time)?\W*$|(?:a\s+bit\s+)?(?:louder|quieter|slower|faster)\W*$)"#, ignoreCase: true)
    static let stops = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*stop(?:\s+(?:it|that|this|talking|repeating|saying|asking|the\s+(?:music|timer|alarm|song)|being|listening|now|please)\b.*)?\W*$"#, ignoreCase: true)
    static let ownWord = PyRegex(#"\b(?:i|im|ive|my|mine|we|our|us)\b"#, ignoreCase: true)
    static let toHer = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*(?:(?:so\s+far|today|yesterday|last\s+(?:time|night|week)|earlier|(?:this|every|each|that|one)\s+time|sometimes|once\s+again|and\s+then|since\s+when|half\s+the\s+time|most\s+of\s+the\s+time|maybe|because|cos|amazing|perfect|brilliant|finally|cheers|ta|god|jesus|christ)[\s,]+){0,2}(?:you|you'?(?:re|ve|ll|d)|your|yours|u|ur)\b"#, ignoreCase: true)
    static let youAreMy = PyRegex(#"\b(?:you'?re|you\s+are|you'?ve\s+been|you\s+were)\s+(?:[\w']+\s+){0,3}?my\s+(?:\w+\s+){0,2}(?:favou?rite|friend|best|hero|only|person|girl|assistant)\b"#, ignoreCase: true)
    static let ofHer = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*(?:(?:(?:i\s+)?bet\s+(?:you|u)|(?:you'?re|you\s+are|ur|u\s+r)\s+(?:the|my)\s+(?:first|only|best|worst|last)|thx\s+(?:you|u)r?|(?:that|your|the|ur)\s+(?:last\s+|first\s+)?(?:answer|reply|joke|voice|song|suggestion|advice)\s+(?:is|was|isn'?t|wasn'?t))\b|i(?:'?m|\s+am)?\s+(?:(?:really|so|do|just|quite|kind\s+of|kinda|absolutely|also|still|always|very|glad|happy)\s+)*(?:(?:like|love|hate|miss|missed|adore|trust|appreciate|enjoy|want|need|understand|believe|hear)\s+(?:(?:talking|chatting|speaking|being|it\s+when)\s+(?:to|with)?\s*)?(?:you|your|u)\b|(?:think|feel|know|bet|guess|hope|wish|reckon|believe|swear|said|glad|happy|sorry)\s+(?:like\s+|that\s+)?(?:you|your|you'?(?:re|ve|ll|d))\b(?!\s+(?:i|my|we)\b)|(?:talking|speaking)\s+to\s+you\b|(?<!'m\s)(?<!am\s)(?:asked|meant|said)\s+(?:for\s+|a\s+|the\s+|to\s+)?\w+\W*$))"#, ignoreCase: true)
    static let smallWords = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*(?:(?:(?:that|this|it|you)(?:'?s|\s+is|\s+was|\s+sounds?|\s+looks?|'?re)\s+)?(?:(?:so|very|really|pretty|quite|too|not|a|an|kind\s+of|kinda|actually|just|all|the|my)\s+)*(?:right|wrong|true|false|funny|hilarious|great|nice|cool|sweet|good|bad|lovely|amazing|awesome|perfect|fine|cute|weird|interesting|crazy|terrible|awful|brilliant|wonderful|fun|helpful|silly|enough|useful|safe|smart|clever|rubbish|useless|boring|sad|scary|impressive|easy|too\s+easy|long|short|a\s+lot|it|ok(?:ay)?|good\s+one|good\s+idea|good\s+point|good\s+to\s+know|joke|best|worst|fair\s+enough|what\s+i\s+(?:asked|said|meant|wanted|thought|need(?:ed)?))(?:\s+(?:answer|name|voice|joke|song|word|fact|then|though|tho|thanks|thank\s+you|actually|again|now|one|answer|joke|idea|really|for\s+that|for\s+me|of\s+you|so\s+much))*|well\s+done|good\s+(?:night|morning|evening|afternoon|girl|job|stuff)|night\s+night|sleep\s+well|sounds\s+(?:good|great|fun|nice|like\s+a\s+plan)|see\s+you(?:\s+\w+)?|talk\s+(?:later|soon|tomorrow)|thought\s+so|knew\s+it|fingers\s+crossed|good\s+grief|(?:i\s+)?didn'?t\s+(?:need|want)\s+to\s+know\s+that|right\s+(?:brb|bed)|brb|ta|got\s+it|makes\s+sense|fair\s+enough|whatever|no\s+worries|no\s+problem|of\s+course|for\s+sure|as\s+usual|same\s+here|me\s+too|not\s+really|i\s+(?:see|know|agree|guess(?:\s+so)?|think\s+so|don'?t\s+know|dunno|suppose)|(?:thanks|thank\s+you|cheers)(?:\s+(?:so|very)\s+much|\s+a\s+(?:lot|million)|\s+for\s+(?:that|this|listening|asking|your\s+\w+|the\s+\w+|everything|helping))?)\W*$"#, ignoreCase: true)
    static let onHand = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*(?:i(?:'?ve\s+got|\s+have|\s+(?:only\s+)?have\s+got|\s+got)|we(?:'?ve\s+got|\s+have|\s+got)|there(?:'?s|\s+is|\s+are)|got)\s+(?!to\b)"#, ignoreCase: true)
    static let inKitchen = PyRegex(#"\bin\s+(?:the|my|our)\s+(?:fridge|freezer|cupboards?|pantry|larder)\b"#, ignoreCase: true)
    static let asksAMeal = PyRegex(#"\b(?:cook|make|eat|recipes?|dinner|lunch|breakfast|tea|supper|meal|dish|bake)\b"#, ignoreCase: true)
    static let whatMeal = PyRegex(#"\bwhat\b.*\b(?:cook|make|eat|recipes?|dinner|lunch|breakfast|supper|meal|dish|bake)\b"#, ignoreCase: true)
    static let andTells = PyRegex(#"(?:[,;]|\s-+|\s+but|\s+because|\s+since|\s+as)\s+(?=(?:i|i'?(?:m|ve|ll|d)|my|we|we'?(?:re|ve|ll)|our|he|he's|she|she's|they|they're|it's)\s+\w)"#, ignoreCase: true)
    static let runsInto = PyRegex(#"(?<=\w)\s+(?:and\s+|so\s+|but\s+)?(?=(?:(?:what|who|where|when|how)(?:'?s|\s+(?:is|are|do|does|did|can|should|would|will))\s+(?:a|an|the|my|i|we|you|it|that|they|he|she|good|some|\w+s)\b|how\s+(?:many|much|long|far|often|old|big|hot)\s+(?:\w+\s+){0,2}(?:do|does|did|is|are|can|should|will|would)\b|what\s+\w+\s+(?:do|does|is|are|should|can)\s+(?:i|you|we|it|they|the)\b|(?:do|does|did|is|are|can|could|should|will|would)\s+(?:it|you|they|i|we|he|she|that|this)\s+\w+|do\s+\w+s\s+\w+|any\s+(?:tips|ideas|advice)\b)\s*\S)"#, ignoreCase: true)
    static let takesItIn = PyRegex(#"(?:\b(?:know|knew|knows|wonder|wondering|see|saw|ask|asked|asks|tell|told|tells|remember|forget|forgot|understand|decide|decided|idea|sure|care|matter|depends?|on|about|of|to|for|that|than|as|like|and|or|i|we|you|they|he|she|it|this|who|which|what|when|where|how|why|if|because|cos|so|not|never|always|also|just|only|really|love|hate|is|was|are|were|the|a|my|our|says?|said|thing|people|all|nor|neither|much|many|long|far|id|im|ive|ill|he'?d|she'?d|they'?d|we'?d|i'?d)|,)$"#, ignoreCase: true)
    static let sighed = PyRegex(#"^\W*(?:ugh+|omg|huh|ooh+|argh+|goodness(?:\s+me)?|gosh|blimey|whatever|meh|phew|eek|ew+|pff+t?|ha|nah|nope|brr+|oof|sigh)\b"#, ignoreCase: true)
    static let supposes = PyRegex(#"^\W*(?:(?:and|but|so)\s+)?if\s+(?:i|we)\s+(?:was|were|won|had|could|ever|got)\b.*\b(?:i|we)\s?'?(?:d|would|could|might)\b"#, ignoreCase: true)
    static let ofTheDay = PyRegex(#"^\W*(?:(?:well|so|oh|right|and)\W+)*(?:(?:the|this|these|my|our)\s+(?:kettle|traffic|bus|train|tube|tram|lift|weather|rain|sun|wind|sky|wifi|signal|internet|fridge|house|room|feet|ears|brain|head|coffee|tea|dinner|lunch|toast)(?:'?s|\s+(?:is|are|was|were|has|have|isn'?t|aren'?t|won'?t))\s+(?!(?:at|in|on|near|by|called|under|behind|for|from|to|being|about)\b)|(?:traffic|weather)\s+(?:is|was)\b|(?:coffee|tea|dinner|lunch|toast|food|kettle)s?(?:'s|\s+is)?\s+(?:gone\s+)?(?:cold|ready|burnt|on)\b|it'?s\s+(?:\w+in[g']?\s+(?:it\s+)?down|raining|snowing|pouring|freezing|boiling|so|too|really)\b|(?:everyone|everybody|someone|somebody|people|some\s+\w+|(?:the|a|this|that)\s+(?:woman|man|guy|lady|bloke|kid|girl|boy|person|couple)\s+(?:next|beside|opposite|behind|in|on|at|sat|sitting|over))\b|(?:i'?m\s+|im\s+)?so\s+(?:tired|bored|hungry|sleepy|cold|hot|full|thirsty|done|over)\b|(?:right\s+)?(?:we'?re|i'?m|im)\s+(?:off\s+out|back|home)\b|(?:morning|evening|afternoon|night)\s+(?:love|all|you|sunshine|darling|pet|hun|mate)\b)"#, ignoreCase: true)
    static let hasAName = PyRegex(#"(?<=[\w,'] )(?!(?:I|I'm|I've|I'd|I'll|OMG|LOL|TV)\b)[A-Z][a-z]"#)
    static let hasAMy = PyRegex(#"\b(?:my|our)\b(?!\s+(?:feet|ears|brain|head|legs|eyes|day|room|house|fridge|god)\b)"#, ignoreCase: true)
    static let takesASide = PyRegex(#"\bi\s+(?:(?:really|just|absolutely|still|always)\s+)*(?:love|like|hate|loathe|adore|prefer|enjoy|can'?t\s+(?:abide|stand|bear|eat|drink)|don'?t\s+(?:like|eat|drink|do))\b"#, ignoreCase: true)
    static let laughedOff = PyRegex(#"^\W*(?:s?he|they|it|that|this)\b(?!.*\b(?:i|my|we|our)\b).*\b(?:lol|lmao|rofl|haha+|hehe+)\W*$"#, ignoreCase: true)
    static let saysMuch = PyRegex(#"^\W*(?:(?:i|we)(?:'m|\s+am|'re|\s+are)?\s+(?:(?:really|so|just|absolutely|totally|still|also|properly)\s+)*(?:into|love|like|enjoy|adore|hate|can'?t\s+stand|prefer|mad\s+about|obsessed\s+with|hooked\s+on)\s+(?!(?:it|that|this|him|her|them|you|to)\b)|(?:she|he|they)(?:'s|'re|'ve|\s+(?:is|are|has|have|was|were|got|works?|lives?|plays?|loves?|likes?|hates?))\s+)"#, ignoreCase: true)
    static let rememberThat = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*(?:(?:can|could|will|would)\s+you\s+)?(?:please\s+)?(?:don'?t\s+forget|remember)\b"#, ignoreCase: true)
    static let heLine = PyRegex(#"^(He|His)\b"#)
    static let heVerb = PyRegex(#"^(He\s+(?:(?:really|also|still|often|always|usually|sometimes|just|currently|recently|never)\s+)*)([a-z]+(?:n't)?)\b(?!')"#, ignoreCase: true)
    static let heWord = PyRegex(#"\b(he's|he|him|his|himself)\b(?!')"#, ignoreCase: true)
    static let isHis = PyRegex(#"^([A-Z][^\"]{0,60}? is )his (?=[a-z])"#)
    private static let stopWord = PyRegex(#"\bstop\b"#, ignoreCase: true, straighten: false)
    static let breath = PyRegex(#"(?:[,;]\s+|\s+)(?=(?:and|but|so|because|which|she'?s|he'?s|i|i'?m|we|my|our|it'?s|they)\s)"#, ignoreCase: true)
    private static let thisDay = PyRegex(#"\b(?:today|tonight|this\s+\w+)\b"#, ignoreCase: true, straighten: false)

    /// memory.py `untold`: whether a sentence of theirs is no news of their life: a question (with or without its mark), an
    /// order to her, a remark about her or small talk.
    static func untold(_ sentence: String) -> Bool {
        let s = Py.strip(R.straight(sentence))
        if s.pyEndsWith("?") || askedPlain.test(s) || smallWords.test(s) || ofHer.test(s) || stops.test(s) { return true }
        if orderToHer.test(s) && !stopWord.test(s) { return true }
        if [asksWork, saidToHer, workWent, tasteInHer, tasteInThis, whatSheDid].contains(where: { $0.test(s) }) { return true }
        if bareOrder.test(s) && !howOften.test(s) { return true }
        if let m = toHer.search(s) { return youAreMy.test(s) || !ownWord.test(String(s[m.end...])) || !youTells.test(s) }
        let parts = alsoAsks.split(s)  // "Cancel that one and make a new one", "I don't want a song, I want an alarm"
        return parts.count > 1 && parts.allSatisfy(untold)
    }

    /// memory.py `_asked_off`: a told sentence without the question or the order it runs into ("My knee's sore again does it need
    /// ice"), or the sentence as it is.
    static func askedOff(_ whole: String) -> String {
        let sentence = orderOff(whole)
        for m in runsInto.finditer(sentence) {
            let told = String(sentence[..<m.start])
            if Py.split(told).count >= 3 || myAge.test(told), !takesItIn.test(told), !R.stems(told).subtracting(R.smallTalk).isEmpty { return told }
        }
        return sentence
    }

    /// memory.py `_told_after`: after what she is asked to do, what is told ("Remind me to fetch Ana, she lands at 6").
    static func toldAfter(_ sentence: String) -> String {
        guard ofHerDoing(sentence) else { return "" }
        for m in andTells.finditer(sentence) {  // "I say that, I packed it in last week": the first that tells
            let told = String(sentence[m.end...])
            if !R.stems(told).subtracting(R.smallTalk).isEmpty, !untold(told) { return Py.capFirst(told) }
        }
        return ""
    }

    /// memory.py `told_in`: the sentences of their message that tell of their life, in order.
    /// `afterOrder`: the turn before was an order or a remark to her (`scrap`).
    static func toldIn(_ userText: String, afterOrder: Bool = false) -> [String] {
        var out: [String] = [], afterOrder = afterOrder
        let sentences = R.sentences(userText)
        for (i, one) in sentences.enumerated() {
            var sentence = one
            if untold(one) {
                let ofAMeal = onHand.test(one) && whatMeal.test(one) && !hasAName.test(one) && !hasAMy.test(one)
                    && R.eventDate(one, said: R.passingDay) == nil  // "I have eggs and rice, what can I make?"
                afterOrder = !one.pyEndsWith("?") && ofHerDoing(one)
                sentence = ofAMeal ? "" : one.pyEndsWith("?") ? R.toldOf(one) : toldAfter(one)
            } else if afterOrder, scrap(one) {
                sentence = ""
            } else if onHand.test(one), inKitchen.test(one) || (i + 1 < sentences.count && untold(sentences[i + 1]) && asksAMeal.test(sentences[i + 1])) {
                sentence = ""  // what is in for dinner is of that meal, and gone tomorrow
            } else if i > 0, R.ofTheLast.test(one), untold(sentences[i - 1]), Py.len(sentences[i - 1]) + Py.len(one) < 200 {
                sentence = "\(sentences[i - 1]) \(askedOff(one))"  // "Why a middle name? Mine's Isla": told of what was asked
            } else {
                sentence = askedOff(one)
            }
            if !sentence.isEmpty { out.append(sentence) }
        }
        return out
    }

    /// memory.py `_in_parts`: a sentence longer than `limit` in parts, each cut where a clause starts, or at a space when
    /// none does.
    static func inParts(_ sentence: String, _ limit: Int) -> [String] {
        var out: [String] = [], sentence = sentence
        while Py.len(sentence) > limit {
            let scalars = sentence.unicodeScalars
            let cut = breath.finditer(sentence).map { scalars.distance(from: scalars.startIndex, to: $0.end) }.last { limit / 3 <= $0 && $0 <= limit }
            let space = Array(scalars.prefix(limit)).lastIndex(of: " ").map { $0 + 1 }
            let at = cut ?? space ?? limit
            var head = Py.prefix(sentence, at)
            while let last = head.unicodeScalars.last, [" ", ",", ";"].contains(last) { head.unicodeScalars.removeLast() }
            out.append(head)
            sentence = Py.strip(Py.dropping(sentence, at))
        }
        return sentence.isEmpty ? out : out + [sentence]
    }

    /// memory.py `_tells`: few words that still say what they like, where they live or who is theirs ("we got the keys!",
    /// "ramen all the way for me"): kept, though most of its words are common ones.
    static func tells(_ chunk: String) -> Bool {
        R.sentences(chunk).map { MemoryKnows.asYou($0, own: true) }.contains {
            !MemoryKnows.shape($0).isEmpty || MemoryKnows.lives.test($0) || MemoryKnows.works.test($0) || !MemoryKnows.byWords($0).isEmpty
        }
    }

    /// memory.py `_of_the_moment`: told to no end: a sigh, a supposing, the weather, the bus or a stranger. One that names
    /// somebody, a day or a number, has a "my" in it or takes a side on a thing is news.
    static func ofTheMoment(_ sentence: String) -> Bool {
        if supposes.test(sentence) { return true }
        if !(sighed.test(sentence) || ofTheDay.test(sentence)) || takesASide.test(sentence) { return false }
        if hasAName.test(sentence) || hasAMy.test(sentence) || R.hasDigit(sentence) { return false }
        return R.eventDate(sentence, said: R.passingDay) == nil || thisDay.test(sentence)
    }

    // MARK: the lines from before 2026-12-23

    private static let theyWord = ["he's": "they're", "he": "they", "him": "them", "his": "their", "himself": "themself"]
    private static let verbThey = ["is": "are", "was": "were", "has": "have", "does": "do", "goes": "go", "isn": "aren", "hasn": "haven",
                                   "doesn": "don", "wasn": "weren"]
    private static let heTemplates = [("He said he lives in or comes from ", "They said they live in or come from "),
                                      ("About his work, he said: ", "About their work, they said: ")]
    private static let hissing = PyRegex("(?:ss|sh|ch|x|zz)es$", straighten: false)

    /// memory.py `they_line`: a line she wrote of the person with the "he" she guessed taken out: "He lives in Leeds." is
    /// "They live in Leeds.", "Maya is his sister." is "Maya is their sister.". What they said, in quotation marks, stays.
    static func theyLine(_ text: String) -> String {
        let cut = text.unicodeScalars.firstIndex(of: "\"") ?? text.endIndex
        var head = String(text[..<cut])
        let rest = String(text[cut...])
        for (old, new) in heTemplates where head.hasPrefix(old) { return new + String(text.dropFirst(old.count)) }
        if let m = isHis.search(head) { return (m.group(1) ?? "") + "their " + String(head[m.end...]) + rest }
        if !heLine.test(head) { return text }
        if let m = heVerb.search(head), let from = m.start(2), let was = m.group(2) {
            var verb = R.straight(was).pyLower
            if verb.hasSuffix("n't") {
                let stem = String(verb.dropLast(2))
                verb = (verbThey[stem] ?? stem) + "'t"
            } else if let now = verbThey[verb] {
                verb = now
            } else if hissing.test(verb) {
                verb = String(verb.dropLast(2))
            } else if verb.hasSuffix("ies"), verb.count > 4 {
                verb = String(verb.dropLast(3)) + "y"
            } else if verb.hasSuffix("s"), !verb.hasSuffix("ss") {
                verb = String(verb.dropLast())
            }
            head = String(head[..<from]) + verb + String(head[m.end...])
        }
        var line = "", at = head.startIndex
        for m in heWord.finditer(head) {
            let was = m.group(1) ?? "", now = theyWord[R.straight(was).pyLower] ?? was
            line += head[at..<m.start] + (was.first?.isUppercase == true ? Py.capFirst(now) : now)
            at = m.end
        }
        line += head[at...]
        for (was, now) in [(" they is ", " they are "), (" they was ", " they were "), (" they has ", " they have ")] {
            line = line.replacingOccurrences(of: was, with: now)
        }
        return line + rest
    }
}
