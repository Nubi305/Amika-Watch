import Foundation

/// One thing she knows of them (knows.py `Known`). `kind`: one of `MemoryKnows.kinds`. `text`: the line, written to them
/// ("You love jazz."). `person`: whose it is, a name or a relation ("Maya", "dad"). `key`: the fact it is read from. `at`:
/// when they said it. `eventOn`: its day (ISO), if any. `told`: the same line for her own notes ("They love jazz.").
public struct MemoryKnown: Equatable, Sendable {
    public let kind: String
    public let text: String
    public let person: String?
    public let key: String
    public let at: Double
    public let eventOn: String?
    public let source: String
    public let told: String
}

/// What she knows of them, by kind, read from what she keeps (memory-max, "knowledge, not sentences"): knows.py, line for
/// line. Nothing here is stored: each line is read from a fact she holds and carries that fact's key, so Forget, Fix and a
/// flagged turn take the knowledge with the fact it came from. The line is their own words turned to them: it says nothing
/// they did not say, and guesses no he or she. The patterns are knows.py's own, letter for letter.
public enum MemoryKnows {
    typealias R = MemoryRules
    public static let kinds = ["person", "pet", "like", "dislike", "plan", "goal", "work", "home", "about"]

    static let byRule = PyRegex(#"^(?:name|home|birthday|work|favorite|named)\b"#, ignoreCase: true)
    static let amWas = PyRegex(#"\b(i(?:\s+(?:\w+ly|also|still|just|never|always))?)\s+(am|was)\b"#, ignoreCase: true)
    static let wasI = PyRegex(#"\b(am|was)\s+i\b"#, ignoreCase: true)
    static let andI = PyRegex(#"^((?:my|our)\s+(?:brother\-in\-law|physiotherapist|mother\-in\-law|father\-in\-law|sister\-in\-law|social\ worker|best\ friend|headmistress|stepdaughter|chiropractor|grandmother|grandfather|electrician|hairdresser|childminder|headteacher|goddaughter|stepbrother|choirmaster|girlfriend|team\ lead|stepfather|stepmother|counsellor|supervisor|accountant|instructor|babysitter|consultant|headmaster|stepsister|apprentice|pharmacist|podiatrist|boyfriend|neighbour|colleague|housemate|therapist|counselor|solicitor|conductor|decorator|carpenter|plasterer|locksmith|caretaker|godmother|godfather|assistant|osteopath|hygienist|daughter|neighbor|flatmate|roommate|granddad|landlord|landlady|mechanic|gardener|optician|brother|husband|partner|manager|grandma|grandpa|stepdad|stepmum|stepmom|grandad|teacher|plumber|builder|dentist|midwife|cleaner|surgeon|postman|milkman|trainer|stepson|fiancee|butcher|florist|sister|mother|father|friend|cousin|nephew|doctor|physio|barber|lawyer|postie|roofer|joiner|tenant|lodger|priest|godson|fiance|auntie|intern|farmer|tailor|uncle|niece|coach|tutor|nurse|nanny|vicar|aunty|baker|carer|wife|boss|aunt|gran|chef|mum|mom|dad|son|nan|vet|ex|gp|best\ friend|grandmother|grandfather|girlfriend|team\ lead|stepfather|stepmother|boyfriend|neighbour|colleague|housemate|therapist|daughter|neighbor|flatmate|roommate|granddad|landlord|brother|husband|partner|manager|grandma|grandpa|stepdad|stepmum|stepmom|grandad|teacher|sister|mother|father|friend|cousin|nephew|doctor|uncle|niece|coach|wife|boss|aunt|gran|mum|mom|dad|son|nan|ex|mates?|friends?|kids?|parents|family|mum|mom|dad|gran|nan)(?:\s+(?-i:[A-Z])[a-z]+)?)\s+and\s+i\b(?!')"#, ignoreCase: true)
    static let meAnd = PyRegex(#"^(?:me|myself)\s+and\s+"#, ignoreCase: true)
    static let word = PyRegex(#"[A-Za-z][A-Za-z']*"#)
    static let opening = PyRegex(#"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so(?!\s+far\b)|and|but|ok(?:ay)?|well|right|anyway|also|actually|lol|haha+|hm+|u[mh]+|wow|yeah|yes|nah|no(?!\s+\w+[!.]*\W*$)|random(?=\s+but\b)|honestly|seriously|alright|amika|btw|by\s+the\s+way|you\s+know|guess\s+what|fyi)\b[\s,.!:;-]*)+(?=\S)"#, ignoreCase: true)
    static let dislikes = PyRegex(#"\byou(?:\s+and\s+[^,.;]{2,40}?)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*(?:\s+(?:hate|dislike|detest|loathe|despise)\b(?!\s+(?:to\s+(?:say|ask|admit)|it|that|this|him|her|them|you)\b)|(?:\s+(?:don'?t|do\s+not|can'?t|cannot|never|won'?t|didn'?t)(?:\s+(?:really|even|much))?)\s+(?:like|love|enjoy|stand|bear|abide|fancy|care\s+for|get\s+on\s+with|eat|drink)\b(?!\s+(?:it|that|this|him|her|them|you|to\s+(?:say|be))\b))|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:not(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:a\s+)?(?:(?:big|huge|great)\s+)?(?:fan\s+of|into|keen\s+on|fond\s+of)|sick\s+of|tired\s+of|scared\s+of|terrified\s+of|afraid\s+of|put\s+off\s+by)\b|\byour\s+(?:least\s+favou?rite|worst\s+nightmare|pet\s+hate)\b|\b(?:makes?|made)\s+you\s+(?:gag|sick|heave|cringe|want\s+to\s+(?:scream|cry|heave))\b|\b(?:drives?)\s+you\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)\b|\bnot\s+(?:a|your)\s+(?:(?:big|huge|great)\s+)?(?:fan\s+of|thing|cup\s+of\s+tea)\b|\b(?:gives?)\s+you\s+the\s+(?:creeps|ick)\b|^hates?\b|^can'?t\s+stand\b|^not\s+(?:a\s+)?(?:big\s+)?(?:fan|keen)\b"#, ignoreCase: true)
    static let dislikesToo = PyRegex(#"\b(?:can'?t|cannot|can\s+not)\s+(?:be\s+doing\s+with|see\s+the\s+(?:appeal|point)\s+(?:of|in)|do\s+with|get\s+(?:on\s+with|into))\s+(?!(?:it|that|this|you|him|her|them)\b)\w|\byou\s+(?:don'?t|can'?t|cannot|never|won'?t)\s+(?:really\s+|ever\s+)?(?:do|touch|go\s+near)\s+(?!(?:it|that|this|much|anything|well|enough|so|what|any|the|my|your|a)\b)\w|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+not(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:on|(?:a|an)\s+(?!(?:bad|good|happy|kid|child)\b)(?:[\w-]+\s+){1,2}(?:person|man|woman|girl|guy|bloke|fan))\b|\b(?!(?:it|that|this|he|she|they|you|there|what|who|which|life|today|work|everything|nothing|something|one|and|but|so)\b)[\w'-]+(?:\s+(?!(?:is|are|was|and|but|so)\b)[\w'-]+){0,5}?(?:'s|'re|\s+(?:is|are))(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:the\s+(?:actual\s+)?worst|your\s+(?:nemesis|idea\s+of\s+(?:hell|torture|a\s+nightmare))|rank|vile|minging|gross|overrated|not\s+for\s+you|torture\s+to\s+you)\b|\b(?:do|does|doing)\s+your\s+head\s+in\b|\b(?:do|does|did)\s+nothing\s+for\s+you\b|\byou\s+(?:can'?t|cannot)\s+stick\b|\b(?:give|gives)\s+you\s+the\s+(?:creeps|ick|shivers|willies|heebie\s?jeebies)\b|\bmakes?\s+you\s+(?:shake|ill|itch|shudder|queasy|want\s+to\s+\w+)\b|\byou(?:'d|\s+would)\s+rather\s+(?:[\w']+\s+){1,8}than\b|\bdon'?t\s+(?:talk\s+to|start|get)\s+you\s+(?:about|on|started\s+on)\s+\w|\bnever\s+again\b.*\bnever\b|\bnever\s+again\b\W*$|\benough\s+[\w-]+\s+for\s+(?:a|one)\s+lifetime\b|\b(?!(?:it|that|this|he|she|they|you|there|what|who|which|life|today|work|everything|nothing|something|one|and|but|so)\b)[\w'-]+(?:\s+(?!(?:is|are|was|and|but|so)\b)[\w'-]+){0,5}?\s+you\s+find\s+(?:\w+ly\s+)?(?:terrible|awful|boring|dull|unbearable|tedious|exhausting|horrible)\b|\byou\s+find\s+(?!(?:it|that|this|he|she|they|you|there|what|who|which|life|today|work|everything|nothing|something|one|and|but|so)\b)[\w'-]+(?:\s+(?!(?:is|are|was|and|but|so)\b)[\w'-]+){0,5}?\s+(?:\w+ly\s+)?(?:terrible|awful|boring|dull|unbearable|tedious|exhausting|horrible|disgusting)\b|^(?!(?:it|that|this|he|she|they|you|there|what|who|which|life|today|work|everything|nothing|something|one|and|but|so)\b)[\w'-]+(?:\s+(?!(?:is|are|was|and|but|so)\b)[\w'-]+){0,5}?\s*,\s*(?:hate|can'?t\s+(?:stand|bear|abide)|despise|loathe)\s+(?:it|'?em|them)\b|^(?:never|no)\s+(?!(?:again|mind|idea|thanks|worries|way|problem|more|one|doubt|wonder|surprise|rush|need|clue|luck|sleep|time|money|been|had|did|once|space|lift|salt|sugar|regrets?|offen[cs]e|pressure|hurry|comment|kidding|joke|matter|biggie|fear|pain|rest|reply|answer|bother|change|news|point|excuses?)\b)[\w-]+\W*$|^[\w'-]+(?:\s+[\w'-]+)?\s*[,.:]\s*(?:no|nope|yuck|ew+|bleurgh|never|shudder)\b[^\w]*(?:just\s+no\b|thanks?\b|ta\b|never\b|$)|\b(?:especially|specially)\s*[.,]\s*shudder\b|\byou(?:'re|\s+are|'ve|\s+have)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:done\s+with|had\s+enough\s+of|(?:gave|given)\s+up\s+on)\s+(?!(?:it|that|this|you|him|her|them)\b)\w"#, ignoreCase: true)
    static let offIt = PyRegex(#"\byou(?:'ve)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:gone|went)\s+(?:right\s+|totally\s+|completely\s+)?off\s+your\s+\w|\bcan'?t\s+(?:even\s+)?(?:look\s+at|face|stomach)\s+(?!(?:it|that|this|him|her|them|you|work|today|tomorrow|the\s+day)\b)\w"#, ignoreCase: true)
    static let likesToo = PyRegex(#"\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:getting\s+into|taken\s+to|a\s+(?!(?:bad|good|happy|people|night|busy|grown)\b)(?:[\w-]+\s+){1,2}(?:person|bloke|guy|girl|man|gal|lad)\b|happiest\s+(?:when|with|in|on|at))\b|\b(?:really|quite|properly)\s+taken\s+to\s+\w|\byou(?:'ve|\s+have)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:taken\s+to|(?:grown|got|gotten)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:fond|into|hooked|to\s+(?:like|love)))\b|\b(?:is|are|'s|'re)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:your\s+(?:(?:whole|entire)\s+)?(?:blood\s+type|personality|weakness|life|religion|love\s+language|timepass|obsession|comfort\s+\w+|happy\s+place|(?:\w+\s+)?favou?rites?))\b|\b(?:love|adore)\s+(?:it|'?em|them)\b(?!\s+(?:when|if|that))|\ball\s+the\s+way\s+for\s+you\b|\b(?:could|can|will|would|'ll|'d)\s+(?:watch|eat|listen\s+to|read|drink|play|do|live\s+(?:on|off)|talk\s+about)\s+[^.;]{0,40}?\b(?:till|until|all\s+(?:day|night)|for\s+(?:ever|hours|days|every\s+meal)|forever|every\s+day|from\s+the\s+(?:tin|jar|tub|packet))\b|\byou(?:'d|\s+would)\s+live\s+(?:on|off|in)\s+\w|\byou(?:'ll|\s+will)\s+(?:watch|eat|read|listen\s+to|drink)\s+any(?:thing)?\b|\bbest\s+(?:bit|part|thing)\s+(?:of|about)\s+your\s+(?:day|week|month|year)\b|\bbest\s+[\w-]+(?:\s+[\w-]+)?\s+in\s+the\s+(?:whole\s+)?world\b|\b(?:nothing|not\s+much)\s+you\s+(?:like|love|enjoy)\s+(?:better|more)\b|\bgive\s+you\s+[^.;?]{2,60}?\bany\s+day\b|\b(?:is|are|'s)\s+where\s+it'?s\s+at\b|\bnow\s+(?:that'?s|that\s+is)\s+the\s+one\b|^team\s+(?!(?:meeting|leader|work|building|call)\b)[\w-]+|\bcan'?t\s+get\s+enough\b|\b(?:would|'d)\s+be\s+lost\s+without\b|\byou\s+(?:can'?t|cannot)\s+(?:sleep|start\s+(?:the|your)\s+(?:day|morning)|function|live|get\s+going)\s+without\b|\bwithout\s+(?:that|it)\s+your\s+head\b|\byou\s+go\s+(?:mad|crazy|wild|nuts|weak)\s+for\b|\bnobody\s+gets\s+between\s+you\s+and\b|\bgets\s+you\s+every\s+time\b|\byou(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+find\s+(?!(?:it|that|this|he|she|they|you|there|what|who|which|life|today|work|everything|nothing|something|one|and|but|so)\b)[\w'-]+(?:\s+(?!(?:is|are|was|and|but|so)\b)[\w'-]+){0,5}?\s+(?:\w+ly\s+)?(?:soothing|relaxing|calming|fascinating|brilliant|therapeutic|satisfying|comforting|great|fun)\b|\bthe\s+[\w-]+\s+you\s+go\s+for\b|\bconverted\s+you\s+(?:on|to)\b|\byou\s+wouldn'?t\s+(?:swap|change|trade)\s+(?:it|them)\b|^(?:proper(?:ly)?\s+|totally\s+)?(?:hooked|obsessed)\b|\byou\s+do\s+(?:love|like|enjoy)\s+(?:a|an|the|your)\b"#, ignoreCase: true)
    static let likes = PyRegex(#"\byou(?:\s+and\s+[^,.;]{2,40}?)?(?:'ve)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:like(?!\s+(?:\d|one|two|three|four|five|six|ten|half|twice)\b)(?!\s+an?\s+(?:normal|real|proper|human|bear|child|kid|baby|king|queen|fool|idiot|grown)\b)|love|loved|enjoy|enjoyed|adore|prefer|dig|fancy|live\s+for|swear\s+by|get\s+a\s+kick\s+out\s+of|can'?t\s+get\s+enough\s+of|have\s+a\s+soft\s+spot\s+for|grew\s+to\s+love|got\s+into|gotten\s+into|have\s+got\s+into)\b(?!\s+(?:it|that|this|him|her|them|you|the\s+(?:idea|sound|look)\s+of\s+(?:it|that|this)|your\s+(?:best\ friend|grandmother|grandfather|girlfriend|team\ lead|stepfather|stepmother|boyfriend|neighbour|colleague|housemate|therapist|daughter|neighbor|flatmate|roommate|granddad|landlord|brother|husband|partner|manager|grandma|grandpa|stepdad|stepmum|stepmom|grandad|teacher|sister|mother|father|friend|cousin|nephew|doctor|uncle|niece|coach|wife|boss|aunt|gran|mum|mom|dad|son|nan|ex|family|kids?|job))\b(?!\s+when))|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:(?:a|an)\s+)?(?:(?:big|huge|massive|total|real|proper|lifelong|great)\s+)*(?:fan\s+of|into(?!\s+(?:the|work|a)\b)|keen\s+on|fond\s+of|obsessed\s+with|mad\s+(?:about|on|for)|crazy\s+about|passionate\s+about|hooked\s+on|addicted\s+to|partial\s+to|a?\s*sucker\s+for)\b|\b[\w-]+(?:'s|'re|\s+is|\s+are)\s+your\s+(?:favou?rites?|thing|jam|passion|happy\s+place|guilty\s+pleasure)\b|\byour\s+(?:all[\s-]time\s+)?(?:favou?rites?|fave?|guilty\s+pleasure|happy\s+place|passion)\b|\bnothing\s+beats\b|\b(?:makes?)\s+you\s+(?:so\s+|really\s+)?happy\b|\bcheers?\s+you\s+up\b|^(?:big|huge|massive|total)?\s*fan\s+of\b|^(?:love|loving|really\s+into|obsessed\s+with)\b"#, ignoreCase: true)
    static let hollow = PyRegex(#"^you(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:bloody\s+|flipping\s+)?(?:love|like|hate|enjoy|want|need)\s+(?:it|them|that|this|him|her|one)\W*$"#, ignoreCase: true)
    static let likesNow = PyRegex(#"\S.{5,}\byou(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:like|love|enjoy|don'?t\s+mind)\s+(?:it|them)\s+(?:now|these\s+days|after\s+all)\b|\byou(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:like|love|enjoy)\s+(?!(?:it|them|that|this)\b)(?:[\w'-]+\s+){1,3}(?:now|these\s+days|after\s+all)\b"#, ignoreCase: true)
    static let goodKind = PyRegex(#"^(?!(?:the|your|his|her|this|these|those|some|all|no|things|days|mornings|evenings|nights|weekends|\w*days|kids|parents|friends|people|you|working|being|getting|feeling|everything|nothing|something|anything|having|going)\b)(?:[\w'-]+\s+){0,2}?(?:[\w-]+(?<!s)s\s+are|[\w-]+ing(?:\s+[\w-]+)?\s+is)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:the\s+|such\s+(?:a\s+|an\s+)?|so\s+|very\s+|super\s+)*(?:best|amazing|brilliant|lovely|great|awesome|unreal|gorgeous|magic|wonderful|delicious|lush|class|underrated|fascinating|beautiful|unbeatable|everything|fun|relaxing|calming)\b|\b(?:there'?s\s+)?nothing\s+(?:quite\s+)?like\s+(?:a|an)\s+\w|\b(?:can'?t|cannot)\s+(?:beat|go\s+wrong\s+with)\s+(?!(?:it|that|this|you|them|him|her)\b)\w|\byou(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+look\s+forward\s+to\s+(?:your|a|the)\b.*\b(?:every|each|all)\b|\b(?:relaxes\s+you|calms\s+you(?:\s+down)?|makes\s+your\s+(?:day|week)|cheers\s+you\s+up|keeps\s+you\s+sane)\b|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:in\s+love\s+with|crazy\s+for)\s+(?!(?:him|her|them|someone|you)\b)\w"#, ignoreCase: true)
    static let badKind = PyRegex(#"^(?!(?:the|your|his|her|this|these|those|some|all|no|things|days|mornings|evenings|nights|weekends|\w*days|kids|parents|friends|people|you|working|being|getting|feeling|everything|nothing|something|anything|having|going)\b)(?:[\w'-]+\s+){0,2}?(?:[\w-]+(?<!s)s\s+are|[\w-]+ing(?:\s+[\w-]+)?\s+is)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:the\s+|such\s+(?:a\s+|an\s+)?|so\s+|very\s+|super\s+)*(?:worst|awful|terrible|horrible|disgusting|boring|exhausting|pointless|evil|gross|creepy|annoying|unbearable|dull|stressful|not\s+your\s+\w+)\b|\b(?:freaks?|stresses?|creeps?|grosses?)\s+you\s+out\b|\b(?:winds?|messes)\s+you\s+up\b|\b(?:gets?|getting)\s+on\s+your\s+(?:nerves|wick|last\s+nerve)\b|\b(?:bores?|annoys?|irritates?|terrif(?:y|ies)|scares?)\s+you\b|\b(?:puts?)\s+you\s+off\b|\byou(?:'ve)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:avoid|dread)\s+(?!(?:it|that|this|him|her|them)\b)\w|\byou\s+(?:don'?t|can'?t)\s+(?:get|see|understand)\s+(?:the\s+(?:fuss|hype|point)|what\s+(?:people|everyone))\b"#, ignoreCase: true)
    static let ifTheydLet = PyRegex(#"\b(?:if\s+(?:they|you|someone|anyone)(?:'d|\s+would)?\s+(?:let|allowed)\s+you|no\s+idea\s+what\s+that\s+says\s+about\s+you)\b"#, ignoreCase: true)
    static let would = PyRegex(#"\byou(?:'d|\s+would)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:like|love|prefer|hate)\b"#, ignoreCase: true)
    static let wants = PyRegex(#"(?:\byou(?:\s+and\s+[^,.;]{2,40}?)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:want|hope|plan|intend|mean|aim|need|have\s+(?:always\s+)?wanted|always\s+wanted)\s+to(?:\s+be\s+able\s+to)?|\byou(?:'ve|\s+have)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:always\s+)?(?:wanted|decided|promised\s+yourself|resolved|vowed)\s+to|\byou(?:'d|\s+would)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:love|like)\s+to|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:hoping|planning|aiming|trying|determined|dying|saving\s+up|looking|learning(?:\s+how)?)\s+to|\byour\s+(?:(?:big|main|new|life'?s?)\s+)?(?:dream|goal|aim|plan|ambition|resolution|new\s+year'?s\s+resolution)\s+is(?:\s+to)?|\bone\s+day\s+you(?:'ll|'d|\s+will|\s+want\s+to|\s+hope\s+to)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*)\s+(?!(?:go\s+(?:to\s+(?:bed|sleep)|home|back|out|now)|sleep|cry|scream|know|see\s+(?:it|that|you|if)|talk|chat|eat|have\s+(?:a\s+)?(?:nap|bath|shower|drink|coffee|tea|lunch|dinner|chat|look)|be\s+(?:alone|left|honest|sick)|say|ask|tell|hear|die|disappear|hide|curl|lie\s+down|sit|stay\s+(?:in|home)|leave|get\s+(?:up|out|home|back|some\s+sleep)|do\s+(?:it|that|this|nothing|anything|something)|make\s+sure|order|watch|check|call|text|thank|apologi[sz]e|believe|think|punch|throw|give\s+up|end|hurt|kill|stop\s+(?:talking|thinking|feeling|being))\b)\w+"#, ignoreCase: true)
    static let workingOn = PyRegex(#"\byou(?:'re|\s+are|'ve\s+been|\s+have\s+been|'ve\s+(?:just\s+)?(?:started|begun|signed\s+up)|\s+(?:just\s+)?(?:started|began|signed\s+up))(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:learning|teaching\s+yourself|training\s+(?:for|to)|practi[sc]ing|saving(?:\s+up)?(?:\s+for|\s+to)|working\s+(?:on|towards?)|cutting\s+(?:down|back|out)|giving\s+up|quitting|packing\s+in|revising\s+for|trying\s+for|going\s+to\s+(?:learn|start|try|quit|stop|give\s+up|write|build|run|teach)|for\s+(?:a|the|an))\b|\byou\s+keep\s+meaning\s+to\b|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:thinking|dreaming)\s+(?:of|about)\s+(?!(?:being|going\s+(?:home|out|to\s+bed)|having|leaving)\b)\w+ing\b|\byou(?:'ve)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:started|begun|began)\s+(?!(?:feeling|getting|crying|being|having|thinking|working|raining)\b)\w+ing\b|\byou\s+need\s+to\s+(?:start|stop|get\s+better|cut|practi[sc]e|finish)\b|\byou(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+want\s+(?:your\s+own|a|an)\b.*\b(?:one\s+day|some\s?day|this\s+year|before\s+you)\b|\bapplying\s+(?:for|to)\b|\byou(?:'ve|\s+have|'re)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:taken|took|taking)\s+up\s+(?!(?:space|time|too|the\s+whole)\b)\w|\bthe\s+(?:aim|goal|plan|dream|target)\s+is\b|\ball\s+you(?:'re|\s+are)\s+after\b|\bthis\s+is\s+the\s+dream\b|\b(?:promised|told)\s+yourself\b|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:(?:having|giving\s+it)\s+a\s+(?:crack|go|bash)\s+at|applying\s+(?:for|to)|not\s+(?:resting|stopping)\s+(?:till?|until)|thinking\s+of\s+(?:learning|starting|becoming))\b|\bgoing\s+to\s+get\s+through\b|\b(?:stone|pounds|kilos|kg|lbs?)\s+to\s+lose\b|\b(?:is|are)\s+next\b.*\btill?\b|\b(?:one\s+thing|what)\s+you\s+want\s+(?:done|to\s+\w+)\b|\byou(?:'ve|\s+have)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:quit|given\s+up|gave\s+up|stopped)\s+(?:smoking|drinking|vaping|sugar|alcohol|coffee|caffeine|meat|gambling)\b|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+doing\s+(?:a|an|the)\s+(?:[\w-]+\s+){0,2}(?:marathon|triathlon|10k|5k|half|course|challenge|climb|swim|ride)\b|\byou\s+(?:need|have)\s+to\s+(?:save|learn|get\s+fit|lose\s+weight)\b"#, ignoreCase: true)
    static let works = PyRegex(#"\byou(?:'ve|'re|\s+have|\s+are)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:work(?:ed|ing)?\s+(?:as|at|in|for|on|with|from|nights|days|shifts|part|full|freelance)\b(?!\s+(?:it|this|that|your|the\s+(?:garden|house|car))\b)|teach\b(?!\s+yourself)|studying\b|study\b|training\s+(?:as|to\s+be)\b|retired\b|self[\s-]employed\b|unemployed\b|between\s+jobs\b|freelanc\w+\b|run\s+(?:a|an|the|your\s+own)\s+(?:[\w-]+\s+){0,3}(?:shop|business|company|caf[eé]|bakery|studio|farm|pub|salon|restaurant|team|stall|firm)\b|(?:drive|drove)\s+(?:a\s+|the\s+)?(?:\w+\s+)?(?:bus(?:es)?|taxi|cab|lorry|lorries|van|trucks?|train|trams?)\b)|\byou(?:'re|\s+are|\s+were|'ve\s+been)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:(?:a|an|the)\s+)?(?:[\w-]+\s+){0,2}(?:accountant|actor|actress|analyst|architect|artist|baker|barber|barista|bartender|bricklayer|builder|butcher|carer|carpenter|cashier|chef|cleaner|coach|consultant|cook|copywriter|courier|dentist|designer|developer|doctor|driver|editor|electrician|engineer|farmer|firefighter|florist|gardener|hairdresser|illustrator|joiner|journalist|judge|lawyer|lecturer|librarian|lifeguard|manager|mechanic|midwife|miner|musician|nanny|nurse|optician|painter|paramedic|pharmacist|photographer|physio|physiotherapist|pilot|plasterer|plumber|postie|postman|potter|programmer|psychologist|receptionist|reporter|researcher|roofer|sailor|scientist|secretary|solicitor|student|surgeon|surveyor|tailor|teacher|technician|therapist|translator|tutor|vet|waiter|waitress|welder|writer)\b(?!\s+(?:of|for\s+punishment))|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:a|an|the)\s+(?:[\w-]+\s+){1,3}(?:at|for)\s+(?:the|a|an|(?-i:[A-Z]))|\byour\s+(?:(?:new|old|day|current|last)\s+)?(?:job|work|boss|shifts?|degree|course|career|office|business|company)\b(?=.*\b(?:is|are|'s|at|in|starts?|called)\b)|\bstart(?:ing|ed)?\s+(?:a|your|the)\s+new\s+job\b|\bgot\s+(?:a|the)\s+(?:new\s+)?job\b|\bon\s+(?:the\s+)?(?:(?:day|night|early|late|\w+)\s+)?(?:shifts?|tills?|wards?|rota|placement|checkouts?|night\s?shifts?|nights|days\s+since)\b|\bput\s+you\s+on\s+(?:days|nights|earl(?:y|ies)|lates?)\b|\bout\s+of\s+work\b|\byou\s+(?:do|did)\s+(?:[\w-]+\s+){1,3}(?:for|at)\s+(?:a|an|the)\s+(?:[\w-]+\s+){0,3}(?:company|firm|school|hospital|council|shop|factory|charity|hotel|bank)\b|\byear\s+of\s+(?:a|an|your|my)\s+(?:[\w-]+\s+){0,3}(?:degree|course|apprenticeship|phd|masters?|training)\b|\bfor\s+your\s+(?:masters?|degree|phd|apprenticeship|studies|residency|internship)\b|\bmade\s+you\s+(?:permanent|redundant|manager|partner|supervisor|team\s+leader)\b|\byears\s+(?:of|in|on|as)\s+(?:a\s+|the\s+)?[\w-]+(?:\s+(?:fitting|driving|teaching|nursing|building|cleaning))\b|\b(?:warehouse|factory|shop|office|plant|cannery|branch|restaurant|site)\s+(?:is|has|'s)\s+(?:shutting|closing|shut|closed)\b|\b(?:the\s+)?(?:garage|shop|business|caf[eé]|salon|bakery|pub|stall)\s+is\s+(?:yours|all\s+yours)\b|\byou\s+start(?:ed)?\s+(?:at|as)\s+(?:a|the)\b(?!\s+(?:new\s+)?(?:gym|class))|\byou(?:'re|\s+are|\s+were)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:a|an|the)\s+(?:[\w-]+\s+){0,2}?(?!(?:number|corner|quarter|summer|winter|sister|brother|mother|father|daughter|stranger|loser|member|monster|bother|lover|believer|beginner|sufferer|survivor|runner|swimmer|walker|sleeper|eater|drinker|reader|gamer|smoker|listener|worrier|newcomer|teenager|pensioner|owner|other|over|under|after|later|never|better|bigger|human|woman|german|roman|for|or|nor|hoarder|outsider|foreigner|goner|talker|joiner-in|twitcher)\b)[\w-]{2,}(?:er|or|ist|eer|ician|arian|smith|wright|(?<!wo)man|keeper)\b(?!\s+(?:of|than|person|fan|in\s+the\s+making))|\bgot\s+(?:promoted|laid\s+off|made\s+redundant|fired|sacked)\b"#, ignoreCase: true)
    static let ofItself = PyRegex(#"\b(?:warehouse|factory|shop|office|plant|cannery|branch|restaurant|site)\s+(?:is|has|'s)\s+(?:shutting|closing|shut|closed)\b|^\d+[a-z]?\s+(?-i:[A-Z])[a-z]+\s+(?-i:[A-Z])|\bit'?s\s+a\s+(?:studio|bedsit|houseboat|bungalow)\b"#, ignoreCase: true)
    static let lives = PyRegex(#"\byou(?:'ve|\s+have|'re|\s+are)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:shar(?:e|ing)|rent(?:ing)?|bought|got|found|have|own|buying|getting)\s+(?:a|an|the|your|your\s+own)\s+(?:[\w-]+\s+){0,3}?(?:house|flat|apartment|studio|place|cottage|bungalow|room|bedsit|houseboat|farm)\b|\byou(?:'ve|'re|\s+have|\s+are)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:live|living|moved|moving|move|come\s+from|from|based|grew\s+up|were\s+born|born)\b(?:\s+(?:house|here|out))?\s*(?:in|to|from|at|near|on|with|by|into|just)?\b|\byou(?:'re|\s+are)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:out\s+)?in\s+(?:the\s+sticks|the\s+country(?:side)?|town|(?-i:[A-Z][a-z]+))\b(?!\s+(?:for|on|until|till|this|next|today|tomorrow))|\bgot\s+(?:the|your|our)\s+keys\b(?!\s+(?:to\s+(?:the|your)\s+(?:car|office|van)))|\bsigned\s+for\s+(?:a|the)\s+(?:new\s+)?(?:place|flat|house|apartment)\b|\bsold\s+(?:the|your)\s+(?:house|farm|flat|bungalow|apartment)\b|^\d+[a-z]?\s+(?-i:[A-Z][a-z]+\s+(?:[A-Z][a-z]+\s+)?)(?:close|road|street|avenue|lane|drive|terrace|crescent|gardens|court|way|row|place)\b|\bfirst\s+(?:house|home|flat|place)\b.*\bowned\b|\bit'?s\s+a\s+(?:studio|bedsit|houseboat|bungalow|one\s+bed\w*|two\s+bed\w*)\b|\bfrom\s+your\s+(?:place|window|balcony|garden)\b|\byou\s+rent\b|\byour\s+(?:(?:new|old|little|tiny)\s+)?(?:flat|house|home|apartment|place|hometown|cottage|street|road|village|town|city|address)\s*(?:'s|is|are|has)\b"#, ignoreCase: true)
    static let pet = PyRegex(#"\byour\s+(?:[\w-]+\s+){0,3}?(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)\b(?!\s+(?:food|person|shop|sitter|tree))|\byou've\s+(?:a|an|one|two|three|four|five|six|\d+|some)\s+(?:[\w-]+\s+){0,3}?(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)\b(?!\s+(?:food|person|shop|sitter|costume))|\byou(?:'ve|\s+have|'re|\s+are)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:got|have|had|own|keep|adopted|adopting|rescued|picked\s+up|bought|getting|get|brought\s+home|foster(?:ed|ing)?)\s+(?:[\w,'-]+\s+){0,5}?(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)\b(?!\s+(?:food|person|shop|sitter|costume))"#, ignoreCase: true)
    static let ofYouToo = PyRegex(#"\byou(?:'re|'ve|\s+(?:are|have|were|get|don'?t|can'?t|turn\w*))\b|\byour\s+(?:name|birthday)\b|\bcalls?\s+you\b"#, ignoreCase: true)
    static let thePet = PyRegex(#"^(?:and\s+|so\s+)?(?:the|shop)\s+(?:shop\s+|old\s+)?(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)(?:'s|'ve|\s+(?:has|have|had|is|are|keeps?|escaped|came|ate|won'?t|got))\b|^(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)(?:'s)\s+(?:called|named|\w+ing)\b|^the\s+(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)\s+not\b"#, ignoreCase: true)
    static let aBreed = PyRegex(#"\b(?:he|she)(?:'s|\s+(?:is|was))\s+(?:a|an)\s+(?:[\w-]+\s+){0,2}?(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)\b|\blost\s+(?-i:[A-Z])[a-z]+\b.*\b(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)\b"#, ignoreCase: true)
    static let anyName = PyRegex(#"(?<=[\w,'] )((?-i:[A-Z])[a-z]{2,})\b"#)
    static let opensNamed = PyRegex(#"^((?-i:[A-Z])[\w'-]+(?:\s+(?-i:[A-Z])[\w'-]+)?)\s*(?:,\s*(?=(?:he|she|they|found|missing|aged?|\d|who|the)\b|he'?s|she'?s)|\.\s*(?=he|she)|\s+(?=(?:who|from\s+(?:work|school|church|next\s+door|the\s+\w+))\b)|\s+can\s+do\s+a\b|\s+is\s+the\b|\.$)"#, ignoreCase: true)
    static let otherOne = PyRegex(#"^(?:your\s+other\s+one|name\s+of)\b"#, ignoreCase: true)
    static let petNames = PyRegex(#"\b(?:called|named|name\s+is|name's|name\s+of)\s+((?-i:[A-Z])[\w'-]+(?:(?:,\s*|\s+and\s+|,\s*and\s+)(?-i:[A-Z])[\w'-]+)*)|\b(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)\b(?:\s+is|,|:|\s+-)?\s+((?-i:[A-Z])[\w'-]+(?:(?:,\s*|\s+and\s+|,\s*and\s+)(?-i:[A-Z])[\w'-]+)*)|^((?-i:[A-Z])[\w'-]+)\s+(?:is\s+)?your\s+(?:[\w-]+\s+){0,2}(?:dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?)\b"#, ignoreCase: true)
    static let soon = PyRegex(#"\b(?:in|this|next|over|for|early|late|by)\s+(?:the\s+)?(?:early\s+|late\s+)?(?:january|february|march|april|may|june|july|august|september|october|november|december|spring|summer|autumn|winter|new\s+year|week|month|year|weekend|christmas|easter|term|half\s+term)\b|\bin\s+(?:a|\d+|two|three|four|five|six|seven|a\s+few|a\s+couple\s+of)\s+(?:days?|weeks?|months?)\b"#, ignoreCase: true)
    static let days = PyRegex(#"\b\d{1,2}(?:st|nd|rd|th)?\s*(?:to|-|till?|until)\s+(?:the\s+)?\d{1,2}(?:st|nd|rd|th)\b"#, ignoreCase: true)
    static let instead = PyRegex(#"\byou're\s+(?:doing|going|having|meeting|seeing|visiting|flying|driving|staying)\b.*\binstead\b"#, ignoreCase: true)
    static let theNth = PyRegex(#"\b(?:the|on)\s+\d{1,2}(?:st|nd|rd|th)\b|\b\d{1,2}(?:st|nd|rd|th)\s+to\s+the\b|\b(?:on|til|till|by|this|next|date|gig|party|match|interview|exam|appointment|start)\s+(?:mon|tues?|weds?|thurs?|fri|sat|sun)\b|\bin\s+(?:jan|feb|mar|apr|aug|sept?|oct|nov|dec)\b"#, ignoreCase: true)
    static let ahead = PyRegex(#"\b(?:date|flight|interviews?|appointment|exam|party|wedding|gig|match|booked|rebooked|start|begin|retiring|opening|putting|keys|off\s+to|flying|travelling|traveling|getting|having|have|got|moving|starting|start|visiting|coming|comes|doing|running|seeing|meeting|will|'ll|due|booked|planned|is\s+on|are\s+on|you're\s+\w+ing|expecting|hosting|taking|sitting|joining|leaving|\w+ing)\b"#, ignoreCase: true)
    static let gone = PyRegex(#"\b(?:yesterday|last\s+(?:night|week|month|year|summer|winter|spring|autumn|weekend|time)|ago|used\s+to|back\s+in|was|were|went|had|did|died|passed\s+away|came|started|made|adopted|(?:you|they)\s+lost)\b"#, ignoreCase: true)
    static let habit = PyRegex(#"\byou(?:'re|\s+are)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*(?:\s+(?:usually|often|mostly|sometimes|normally))?\s+(?:play|sing|collect|keep|swim|cycle|walk|bake|cook|paint|draw|knit|sew|crochet|garden|fish|climb|dance|volunteer|coach|hike|surf|ski|skate|box|row|sail|brew|write|act|juggle|restore|build|make|grow|do\s+(?:yoga|pilates|karate|judo|crosswords|pottery|improv|photography)|go\s+(?:for\s+(?:a|my)\s+(?:\w+\s+)?(?:run|walk|swim|jog|ride)|running|swimming|climbing|dancing|fishing|to\s+(?:the\s+gym|church|choir|yoga|mosque|temple)))\b(?!\s+(?:sure|it|that|this|sense|me)\b)|\byou(?:'ve\s+been|\s+have\s+been)\s+(?:running|swimming|cycling|walking|painting|playing|doing|going\s+to)\b"#, ignoreCase: true)
    static let every = PyRegex(#"^you\b.*\b(?:every|most|each)\s+(?:single\s+)?(?:morning|night|evening|day|week|weekend|month|(?:mon|tues|wednes|thurs|fri|satur|sun)day)s?\b"#, ignoreCase: true)
    static let nameOrBirthday = PyRegex(#"^your\s+name(?:\s+is|'s)\b|\b(?:calls?|call)\s+you\s+(?-i:[A-Z])[a-z]+|^yourself\s+(?-i:[A-Z])[a-z]+|\b\d{2}\s+years\s+of\s+age\b|\bat\s+[1-9]\d(?=\W*$)|\byou(?:'re|\s+are)\s+(?:\w+ty|\w+teen)(?:[\s-]\w+)?\s+years\s+old\b|\byour\s+birthday\b|(?<!before\s)(?<!until\s)(?<!when\s)(?<!till\s)\byou\s+turn(?:ed)?\s+(?:\d+|\w+teen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)\b|(?<!before\s)(?<!until\s)(?<!when\s)(?<!till\s)\byou'?(?:re|ll\s+be|\s+are|\s+will\s+be)\s+(?:\d{2}|(?:twenty|thirty|forty|fifty|sixty|seventy|eighty)(?:[\s-]\w+)?)(?:\s+(?:years\s+old|now|on|in|this|next|tomorrow))?(?:\W*$|,|\s+and\b)"#, ignoreCase: true)
    static let health = PyRegex(#"\b(?:allerg\w*|intoleran\w*|vegetarian|vegan|pescatarian|eat(?:ing)?\s+meat|coeliac|celiac|diabet\w*|chemo\w*|radiotherapy|dialysis|tinnitus|eczema|psoriasis|hay\s?fever|scoliosis|stammer|stutter|hip\s+replacement|knee\s+replacement|asthma\w*|epilep\w*|migraines?|dyslexi\w*|adhd|autis\w*|low\s+iron|an(?:a)?emi[ac]|high\s+blood\s+pressure|cholesterol|sober|teetotal|insomnia\w*|arthriti\w*|dairy[\s-]free|gluten[\s-]free|colou?r[\s-]blind|left[\s-]handed|deaf|wear\s+(?:glasses|hearing\s+aids?)|you\s+don'?t\s+(?:drink|smoke|vape|drive))\b"#, ignoreCase: true)
    static let hurts = PyRegex(#"\byour\s+(?:\w+\s+)?(?:knees?|back|hips?|shoulders?|heart|ankles?|wrists?|eyes(?:ight)?|hearing)(?:'s|'re|\s+(?:is|are))\s+(?:\w+\s+)?(?:shot|bad|arthrit\w*|knackered|dodgy|going|failing|weak)\b|\byou(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:failed|passed)\s+(?:your|the)\s|^(?:high\s+|low\s+)blood\s+pressure\b|\btablets?\s+every\b|\breplacement\s+on\s+the\b|\byou(?:'ve|\s+have)?(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+never\s+been\s+(?:on|to|abroad)\b|\bnever\s+been\s+on\s+(?:a|an)\b|\byou\s+(?:sleep|get\s+up|wake\s+up|go\s+to\s+bed)\s+(?:till?|until|at|around|like)\b|\bsober\b|\boff\s+the\s+(?:drink|booze|fags|cigarettes|weed)\b|\bthe\s+divorce\b"#, ignoreCase: true)
    static let anothersHealth = PyRegex(#"\b(?:he|she|they)(?:'s|'re|\s+(?:is|are|has|have|was))\s+(?:(?:a|an|also|really|very|now|been)\s+)*[\w-]+"#, ignoreCase: true)
    static let heOpens = PyRegex(#"^(?:and\s+|but\s+)?(?:she|he)(?=\s|'s\b|'ll\b|'d\b)"#, ignoreCase: true)
    static let theyOpen = PyRegex(#"^(?:and\s+|but\s+)?(?:she|he|they|her|his|their|it|its)(?:'s|'re|'ve|'ll|'d)?\b"#, ignoreCase: true)
    static let mood = PyRegex(#"\byou(?:'re|\s+are|\s+feel|\s+felt|\s+were)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:nervous|worried|scared|sad|happy|tired|stressed|excited|anxious|lonely|angry|upset|proud|exhausted|knackered|bored|fine|ok(?:ay)?|good|great|down|low|sick|ill|hungry|cold|hot|late|busy)\b"#, ignoreCase: true)
    static let yourSomeone = PyRegex(#"\byour\s+(?:(?:little|big|older|younger|elder|old|new|lovely|best|ex|late|twin|great|dear|good|oldest|closest)\s+)*(brother\-in\-law|physiotherapist|mother\-in\-law|father\-in\-law|sister\-in\-law|social\ worker|best\ friend|headmistress|stepdaughter|chiropractor|grandmother|grandfather|electrician|hairdresser|childminder|headteacher|goddaughter|stepbrother|choirmaster|girlfriend|team\ lead|stepfather|stepmother|counsellor|supervisor|accountant|instructor|babysitter|consultant|headmaster|stepsister|apprentice|pharmacist|podiatrist|boyfriend|neighbour|colleague|housemate|therapist|counselor|solicitor|conductor|decorator|carpenter|plasterer|locksmith|caretaker|godmother|godfather|assistant|osteopath|hygienist|daughter|neighbor|flatmate|roommate|granddad|landlord|landlady|mechanic|gardener|optician|brother|husband|partner|manager|grandma|grandpa|stepdad|stepmum|stepmom|grandad|teacher|plumber|builder|dentist|midwife|cleaner|surgeon|postman|milkman|trainer|stepson|fiancee|butcher|florist|sister|mother|father|friend|cousin|nephew|doctor|physio|barber|lawyer|postie|roofer|joiner|tenant|lodger|priest|godson|fiance|auntie|intern|farmer|tailor|uncle|niece|coach|tutor|nurse|nanny|vicar|aunty|baker|carer|wife|boss|aunt|gran|chef|mum|mom|dad|son|nan|vet|ex|gp|best\ friend|grandmother|grandfather|girlfriend|team\ lead|stepfather|stepmother|boyfriend|neighbour|colleague|housemate|therapist|daughter|neighbor|flatmate|roommate|granddad|landlord|brother|husband|partner|manager|grandma|grandpa|stepdad|stepmum|stepmom|grandad|teacher|sister|mother|father|friend|cousin|nephew|doctor|uncle|niece|coach|wife|boss|aunt|gran|mum|mom|dad|son|nan|ex|hubby|missus|other\s+half|housemate|co-?worker|bloke|fella|mam|nani|granddaughter|grandson|tutor|grandad|granddad|gran|nan|nana|grandma|grandpa|mum|mom|dad|mate|kids?|children|parents|family)\b(?:'s)?(?:,)?(?:\s+((?-i:(?:Mr|Mrs|Ms|Dr|Miss)\.?\s+)?(?-i:[A-Z])[a-z][\w-]*))?"#, ignoreCase: true)
    static let folk = PyRegex(#"\byou(?:'ve|\s+have)(?:\s+(?:only|also|just|got))*\s+(?:\d+|a|an|one|two|three|four|five|six|seven|eight|no|twin)\s+(?:[\w-]+\s+){0,3}?(?:little\s+ones|kids?|children|child|sons?|daughters?|brothers?|sisters?|siblings?|grandkids?|grandchildren|grandsons?|granddaughters?|step\w+|boys|girls|twins|nephews?|nieces?|cousins?)\b"#, ignoreCase: true)
    static let youAreOne = PyRegex(#"^you(?:'re|\s+are|\s+were)(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*\s+(?:a|an)\s+(?!(?:bit|little|mess|wreck|state|idiot|fool|disaster|genius|star|zombie|failure|lot|few|couple|bad|terrible|horrible|good|great|nice|lucky|happy|sad)\b)(?!.*\b(?:today|tonight|right\s+now|at\s+the\s+moment|this\s+(?:morning|week|evening)|if)\b)\w"#, ignoreCase: true)
    static let longSince = PyRegex(#"\byou\b.*\b(?:for\s+(?:about\s+|nearly\s+|over\s+)?(?:\w+\s+){0,2}years|years\s+ago|since\s+(?:19|20)\d\d|since\s+you\s+were|when\s+you\s+were\s+(?:a\s+(?:kid|child|boy|girl|teenager)|little|young|\w+))\b|^you(?:'ve|\s+have)?\s+(?:always|never)\s+(?:been|had|learn\w+|could|liked)\b"#, ignoreCase: true)
    static let youOpen = PyRegex(#"^you\b"#, ignoreCase: true)
    static let yourNamed = PyRegex(#"\byour\s+(?:[a-z][\w-]*\s+){0,2}?(?!(?:is|are|was|name|car|van|bike|boat|truck|local|house|flat|phone|laptop|band|team|school|company|street|road|village|town|city|shop|favou?rite|last|first|next|new|old|usual|at|on|in|of|to|for|from|with|by|and|or|but|as|than|like|only|second|third|fourth|fifth|beloved|dear|own|trusty|little|big|name|birthday|surname|whole|entire|weekly|daily|sunday|saturday|friday)\b)((?-i:[a-z])[a-z-]+)\s+((?-i:[A-Z][a-z]+))\b"#, ignoreCase: true)
    static let kinFirst = PyRegex(#"^(?:the\s+)?(mum|mom|mam|dad|gran|nan|nana|nani|grandad|granddad|grandma|grandpa|granny|grandson|granddaughter|son|daughter|hubby|husband|wife|sister|brother|nephew|niece|housemate|flatmate|roommate|missus)(?:'s|'ll|'d)?\b(?:\s+(?:[a-z]+\s+){0,6}?[a-z]+,)?(?:\s+((?-i:[A-Z][a-z]+))\b(?!\s+(?:and|or)\b))?"#, ignoreCase: true)
    static let thatsMy = PyRegex(#"((?-i:[A-Z])[a-z]+)\b[^.!?]*\bthat'?s\s+your\s+(?:mum|mom|mam|dad|gran|nan|nana|nani|grandad|granddad|grandma|grandpa|granny|grandson|granddaughter|son|daughter|hubby|husband|wife|sister|brother|nephew|niece|housemate|flatmate|roommate|youngest|oldest|eldest|boy|girl|boss|mate|friend|sister\s+in\s+law|brother\s+in\s+law)\b"#, ignoreCase: true)
    static let called = PyRegex(#"\b(?:(?:she|he|they)(?:'s|'re|\s+is|\s+are)\s+(?:called|named)|(?:her|his|their)\s+name(?:'s|\s+is))\s+((?-i:[A-Z])[a-z]+)\b"#, ignoreCase: true)
    static let nameOpens = PyRegex(#"^(?:her|his|their)\s+name(?:'s|\s+is)\s+\w+"#, ignoreCase: true)
    static let someoneNamed = PyRegex(#"^((?-i:[A-Z])[a-z]+)\s*(?:,\s*(?:she|he)(?:'s|\s)|\s+(?:who\b|from\s+(?:work|school|church|next\s+door)))"#, ignoreCase: true)
    static let oneName = PyRegex(#"^((?-i:[A-Z])[a-z]{2,}(?<!ed)(?<!ing))[.!]\s*$"#, ignoreCase: true)
    static let namedInPassing = PyRegex(#"\b(?:there(?:'s|\s+is)\s+(?:a|this)\s+(?:man|woman|guy|girl|lad|bloke|lady|boy)\b[^.!?]*?,\s*|\bwith\s+(?=(?-i:[A-Z])[a-z]+\s+(?:from|and\s+the)\b))((?-i:[A-Z])[a-z]+)\b"#, ignoreCase: true)
    static let clauseAt = PyRegex(#"(?:\s*[,;]\s+(?:(?:and|but|so|cos|because|then|though)\s+)?|\s+-+\s+|\s+(?:and|but|so|n)\s+)(?=(?:i|i'm|im|i've|ive|i'd|we|we're|we've|my|our|live|living|love|hate|got|can'?t|cannot|don'?t|never|saw|still|two|his\s+name|her\s+name)\b)"#, ignoreCase: true)
    static let onlyIt = PyRegex(#"\b(?:it|that|this|them|him|her|em|one)\b\W*$"#, ignoreCase: true)
    static let needsTheFirst = PyRegex(#"^(?:never|got|saw|still|two|don'?t|can'?t|cannot|love|hate)\b.*\b(?:it|that|them|him|her|em)\b"#, ignoreCase: true)
    static let anothersDo = PyRegex(#"^(?:he|she|they|his|her|their)\b|^(?-i:[A-Z])[\w-]+\b(?<!s)(?:\s+and\s+(?-i:[A-Z])[\w-]+)?\s*(?:'s\s|(?:is|was|are|were|has|have|had|will|won'?t|can'?t|got|and)\b|[a-z]+(?:s|ed)\b)|^(?:wants|works|lives|drives|loves|hates|likes|plays|goes|does|has|thinks|says|teaches|runs|studies|keeps|makes)\b"#, ignoreCase: true)
    static let theirsOpens = PyRegex(#"^(?:he|she|his|her)\b"#, ignoreCase: true)
    static let youIn = PyRegex(#"\byou(?:r|rs|rself|'\w+)?\b"#, ignoreCase: true)
    static let allOfMe = PyRegex(#"\b(?:what|everything|all|anything|tell\s+me|how\s+much|how\s+well)\b[^.?!]{0,30}\b(?:know|remember|learn(?:ed|t)?|got|noticed)\s+(?:(?:so\s+far\s+)?(?:about|on)\s+)?me\b(?!\s+\w+ing\b)|\bwhat\s+(?:have|did)\s+(?:you|u)\s+(?:learn(?:ed|t)?|pick(?:ed)?\s+up)\s+about\s+me\b|\btell\s+me\s+(?:about\s+(?:me|myself)|who\s+i\s+am)\b|\bdescribe\s+me\b|\bwho\s+am\s+i(?:\s+(?:then|again|so\s+far|now|these\s+days|really|already|amika|actually|exactly|most|the\s+most|best|by\s+now))*\W*$"#, ignoreCase: true)
    static let asksAnother = PyRegex(#"\bdo\s+(?:they|people|others)\b|\bdoes\b"#, ignoreCase: true)
    static let typed: [(PyRegex, String)] = [
        (PyRegex(#"\bwhos\b"#, ignoreCase: true), #"who's"#),
        (PyRegex(#"\b(that|there|what|here)s\b(?=\s+\w)"#, ignoreCase: true), #"\1's"#),
        (PyRegex(#"\b(?:gotta)\b"#, ignoreCase: true), #"got to"#),
        (PyRegex(#"\bw\s+(?=(?:my|the|a|our)\b)"#, ignoreCase: true), #"with "#),
        (PyRegex(#"^(?:my\s+)?names\s+(?=\w)"#, ignoreCase: true), #"my name's "#),
        (PyRegex(#"\b(her|his)\s+names\b(?=\s+\w)"#, ignoreCase: true), #"\1 name's"#),
        (PyRegex(#"^((?:the\s+|my\s+|our\s+)?(?:cat|dog|horse|parrot|rabbit|hamster))s\s+(?=(?:called|named)\b)"#, ignoreCase: true), #"\1's "#),
        (PyRegex(#"\bill\b(?=\s+(?:watch|eat|read|go|be|do|have|get|take|try|see|probably|never|always|just|drink|play|tell|give)\b)"#, ignoreCase: true), #"I'll"#),
        (PyRegex(#"(?<=, )were\s+(?=\w+ing\b)"#, ignoreCase: true), #"we're "#),
        (PyRegex(#"\b(my\s+(?:girlfriend|boyfriend|sister|brother|mum|mom|dad|wife|husband|partner|mate|friend|boss|son|daughter|nan|gran|cousin))s\s+(?=(?:family|mum|mom|dad|house|job|car|dog|cat|kids?|place|bloke|partner|new|old|wedding|got|getting|coming|having|moving|been|not|a|the|on|in)\b)"#, ignoreCase: true), #"\1's "#),
        (PyRegex(#"\brly\b"#, ignoreCase: true), #"really"#),
        (PyRegex(#"\bb-?day\b"#, ignoreCase: true), #"birthday"#),
        (PyRegex(#"^((?:(?:in|on|next|this)\s+[\w ]{2,14}?,?\s+)?)were\s+(?=\w+ing\b)"#, ignoreCase: true), #"\1we're "#),
        (PyRegex(#"\bim\b"#, ignoreCase: true), #"I'm"#),
        (PyRegex(#"\bive\b"#, ignoreCase: true), #"I've"#),
        (PyRegex(#"\b(ca|do|wo|did|is|was|does|have|has|could|would|should|are)nt\b"#, ignoreCase: true), #"\1n't"#),
        (PyRegex(#"\b(s?he)s\b(?=\s+\w)"#, ignoreCase: true), #"\1's"#),
        (PyRegex(#"\btheyre\b"#, ignoreCase: true), #"they're"#),
        (PyRegex(#"\bwanna\b"#, ignoreCase: true), #"want to"#),
        (PyRegex(#"\bgonna\b"#, ignoreCase: true), #"going to"#),
        (PyRegex(#"\bfixing\s+to\b"#, ignoreCase: true), #"planning to"#),
        (PyRegex(#"\btho\b"#, ignoreCase: true), #"though"#),
        (PyRegex(#"\bn\b(?=\s+\w)"#, ignoreCase: true), #"and"#),
        (PyRegex(#"\bits\s+(?=(?:a|an|the|in|on|at|so|really|been|called|not|my|just|all|got|for|like|only)\b)"#, ignoreCase: true), #"it's "#),
        (PyRegex(#"\s*,?\s+(?:if\s+(?:i'?m\s+(?:being\s+)?honest|you\s+ask\s+me|you\s+can\s+believe\s+it|you\s+must\s+know|you\s+like|that\s+makes\s+sense|anything|i\s+may\s+say\s+so))\b"#, ignoreCase: true), #""#),
        (PyRegex(#"\b(birthday)s\s+(?=(?:in|on|the|next|this|tomorrow)\b)"#, ignoreCase: true), #"\1's "#),
        (PyRegex(#",\s*me\s+i\b"#, ignoreCase: true), #", I"#),
        (PyRegex(#"^((?:(?:i|we)\s+)?(?:love|like|hate|enjoy|can'?t\s+(?:stand|abide|bear))\s[^,.!?]*?\w)\s+me(?=[,.!]|$)"#, ignoreCase: true), #"\1"#),
        (PyRegex(#"\s*,\s*me(?=[.!]|$)"#, ignoreCase: true), #""#),
        (PyRegex(#"^me\s*,\s+(?=i\b)"#, ignoreCase: true), #""#),
    ]
    static let noI: [(PyRegex, String)] = [
        (PyRegex(#"^(?=(?:been|got|gotten|always\s+wanted|(?:only\s+)?just\s+(?:been|got|started|moved|finished|bought))\s)(?!got\s+(?:any|you|it)\b)"#, ignoreCase: true), #"I've "#),
        (PyRegex(#"^(?=(?:having|going|seeing|taking|moving|learning|saving|starting|working|training|trying|hoping|planning|allergic|vegetarian|vegan|retired\s+now|not\s+(?:a\s+)?(?:big\s+|huge\s+)?(?:fan|keen|into|on)|obsessed|(?:really\s+)?into|terrified|still\s+\w+ing|(?:proper\s+|well\s+|totally\s+)?hooked\s+on|teaching\s+myself|applying|studying|retiring|expecting|flying|heading|getting|doing|out\s+of\s+work|allowed|due|scared\s+of(?!.*\bbless\b))\b)"#, ignoreCase: true), #"I'm "#),
        (PyRegex(#"^(?=(?:big|huge|massive|total)\s+fan\b)"#, ignoreCase: true), #"I'm a "#),
        (PyRegex(#"^(?=fan\s+of\b)"#, ignoreCase: true), #"I'm a "#),
        (PyRegex(#"^(?=(?:want\s+to|wanna|used\s+to\s+(?:be|love|like|hate|do|have|work|live|play|go)|cannot\s+(?:stand|abide|bear|eat|do)|can'?t\s+(?:be\s+doing|do|go|get|see)|(?:went|gone)\s+(?:right\s+)?off|gave\s+up|packed\s+(?:it\s+)?in|failed|rebooked|booked|turned\s+(?:vegetarian|vegan)|still\s+won'?t|got\s+(?:diagnosed|made)|won'?t\s+(?:eat|touch)|do\s+(?:a|the|my))\b)"#, ignoreCase: true), #"I "#),
        (PyRegex(#"^(?=(?:can'?t\s+(?:stand|abide|bear|eat|drink|wait|swim|drive)|don'?t\s+(?:like|eat|drink|smoke|drive)|(?:really\s+|absolutely\s+|just\s+)?(?:love(?!\s+(?:is|was|to\s+you)\b)|hate|prefer|enjoy|adore|loathe|retired|moved|quit|started|finished|passed|bought|adopted|signed\s+up|grew\s+up|work|live|play|used\s+to))\s)"#, ignoreCase: true), #"I "#),
    ]
    static let oneOfMe: [(PyRegex, [String])] = [
        (PyRegex(#"\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?(?:do(?:n'?t|\s+not)|am\s+i\s+not|can'?t)\s+(?:i\s+)?(?:like|love|enjoy|into|stand|bear)(?:\s+(?:then|again|so\s+far|now|these\s+days|really|already|amika|actually|exactly|most|the\s+most|best|by\s+now))*\W*$|\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?do\s+i\s+(?:hate|dislike|not\s+like|not\s+stand)(?:\s+(?:then|again|so\s+far|now|these\s+days|really|already|amika|actually|exactly|most|the\s+most|best|by\s+now))*\W*$|\bmy\s+dislikes\b"#, ignoreCase: true), ["dislike"]),
        (PyRegex(#"\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?(?:else\s+)?(?:do\s+i\s+(?:like|love|enjoy)|am\s+i\s+(?:into|keen\s+on|fond\s+of))(?:\s+(?:doing|to\s+do))?(?:\s+(?:then|again|so\s+far|now|these\s+days|really|already|amika|actually|exactly|most|the\s+most|best|by\s+now))*\W*$|\bmy\s+(?:likes|hobbies|interests|favou?rite\s+things)\b"#, ignoreCase: true), ["like", "about"]),
        (PyRegex(#"\bwho(?:'?s|\s+is)\s+(?:in\s+my\s+(?:life|family)|important\s+to\s+me)|\bwho\s+(?:do\s+i\s+(?:know|have)|are\s+(?:my\s+(?:people|friends|family)|the\s+people\s+in\s+my\s+life))|\b(?:people|everyone)\s+in\s+my\s+life\b|\bwho\s+have\s+i\s+told\s+you\s+about\b"#, ignoreCase: true), ["person", "pet"]),
        (PyRegex(#"\bwhat\s+(?:are|were)\s+my\s+(?:goals|dreams|ambitions|resolutions)\b|\bwhat\s+(?:am\s+i\s+(?:working\s+(?:on|towards?)|learning|trying\s+to\s+(?:do|learn))|do\s+i\s+want\s+to\s+(?:do|learn|achieve))(?:\s+(?:in|with|this)\s+(?:life|my\s+life|year))?(?:\s+(?:then|again|so\s+far|now|these\s+days|really|already|amika|actually|exactly|most|the\s+most|best|by\s+now))*\W*$"#, ignoreCase: true), ["goal"]),
    ]
    static let pets = #"dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|pets?"#

    // MARK: their words, to them

    static let you: [String: String] = [
        "i": "you", "i'm": "you're", "im": "you're", "i've": "you've", "ive": "you've", "i'll": "you'll", "i'd": "you'd", "me": "you",
        "my": "your", "mine": "yours", "myself": "yourself", "we": "you", "we're": "you're", "we've": "you've", "we'll": "you'll",
        "we'd": "you'd", "us": "you", "our": "your", "ours": "yours", "ourselves": "yourselves", "they": "you", "their": "your",
    ]
    /// In their own words "they" is somebody else ("they put me on days").
    static let youOwn = you.filter { $0.key != "they" && $0.key != "their" }
    static let they: [String: String] = [
        "i": "they", "i'm": "they're", "im": "they're", "i've": "they've", "ive": "they've", "i'll": "they'll", "i'd": "they'd",
        "me": "them", "my": "their", "mine": "theirs", "myself": "themself", "we": "they", "we're": "they're", "we've": "they've",
        "we'll": "they'll", "we'd": "they'd", "us": "them", "our": "their", "ours": "theirs", "ourselves": "themselves",
    ]

    /// `rx` in `text` written as `to`, where \1 is what its first group holds.
    private static func swap(_ rx: PyRegex, _ to: String, _ text: String) -> String {
        var out = "", at = text.startIndex
        for m in rx.finditer(text) {
            out += text[at..<m.start]
            out += to.hasPrefix(#"\1"#) ? (m.group(1) ?? "") + to.dropFirst(2) : to
            at = m.end
        }
        return out + text[at...]
    }

    /// The marks and the "I" people leave out ("cant abide karaoke", "got a tortoise called Admiral"), put back.
    static func writtenOut(_ text: String) -> String {
        var text = text
        for (rx, to) in typed { text = swap(rx, to, text) }
        for (rx, to) in noI where rx.test(text) {
            guard let first = text.unicodeScalars.first else { return to }
            return to + String(first).lowercased() + Py.dropping(text, 1)
        }
        return text
    }

    /// "I am" and "I was" as "I are" and "I were": you and they take one verb.
    private static func were(_ text: String) -> String {
        var out = "", at = text.startIndex
        for m in amWas.finditer(text) {
            guard let from = m.start(2) else { continue }
            out += text[at..<from] + ((m.group(2) ?? "").pyLower == "am" ? "are" : "were")
            at = m.end
        }
        return out + text[at...]
    }

    private static func turned(_ text: String, _ table: [String: String]) -> String {
        let opened = Py.strip(opening.sub(text, ""))
        var text = writtenOut(opened.isEmpty ? Py.strip(text) : opened)
        if let m = andI.search(text) {
            text = "I and " + (m.group(1) ?? "") + text[m.end...]
        } else if let m = meAnd.search(text) {
            text = "I and " + text[m.end...]
        }
        text = were(text)
        var out = "", at = text.startIndex
        let scalars = text.unicodeScalars
        for m in word.finditer(text) {
            let was = m.group(0) ?? ""
            guard let to = table[R.straight(was).pyLower], was != "US" else { continue }
            if m.start > text.startIndex, ["'", "\u{2019}"].contains(scalars[scalars.index(before: m.start)]) { continue }
            out += text[at..<m.start] + to
            at = m.end
        }
        out = Py.capFirst(Py.strip(out + text[at...]))
        let ends: Set<Unicode.Scalar> = [".", "!", "?", "\"", "\u{201D}"]
        return out.unicodeScalars.last.map { ends.contains($0) } == true ? out : out + "."
    }

    /// Their words, or a line kept of them ("They like jazz."), said to them: "You like jazz.".
    /// `own`: their own words, where "they" is somebody else.
    public static func asYou(_ text: String, own: Bool = false) -> String { turned(text, own ? youOwn : you) }
    /// Their words told of them, with no he or she guessed: "I love jazz" is "They love jazz.".
    static func asThey(_ text: String) -> String { turned(text, they) }

    // MARK: which kind it is

    private static let ofYou = PyRegex(#"\byou(?:'\w+)?\b"#, ignoreCase: true, straighten: false)
    private static let youUsedTo = PyRegex(#"\byou\s+used\s+to\b"#, ignoreCase: true, straighten: false)
    private static let youAlone = PyRegex(#"\byou\b"#, ignoreCase: true, straighten: false)
    private static let capital = PyRegex(#"[A-Z][\w-]+"#, straighten: false)
    private static let capitalWord = PyRegex(#"[A-Z][a-z]{2,}"#, straighten: false)
    private static let nameEnds = PyRegex(#",\s*and\s+|,\s*|\s+and\s+"#, straighten: false)
    private static let petRole = PyRegex("(?:" + pets + ")$", ignoreCase: true, straighten: false)
    private static let petOfYours = PyRegex(#"\byour\s+((?:[\w-]+\s+){0,2}?(?:"# + pets + #"))\b"#, ignoreCase: true, straighten: false)
    private static let notWord = PyRegex(#"\W+"#, straighten: false)
    private static let relationOf = PyRegex(#"^.*? is (?:(?:his|her|their) )?(.+?)\.?$"#, straighten: false)

    static func petNames(_ line: String) -> [String] {
        guard let m = petNames.search(line), let names = (1...3).lazy.compactMap({ m.group($0) }).first(where: { !$0.isEmpty }) else { return [] }
        return nameEnds.split(names).filter { !R.notAName.contains($0) && $0 != "You" && $0 != "Your" }
    }

    private static let shapes = Shapes()
    /// `shape` by line: her knowledge is read again on each question about themself, and her facts are mostly the same ones.
    private final class Shapes: @unchecked Sendable {
        private let lock = NSLock()
        private var known: [String: String] = [:]
        func of(_ line: String, _ read: (String) -> String) -> String {
            if let found = lock.withLock({ known[line] }) { return found }
            let found = read(line)
            lock.withLock {
                guard MemoryRules.mayKeep() else { return }
                if known.count > 20_000 { known.removeAll(keepingCapacity: true) }
                known[line] = found
            }
            return found
        }
        func forget() { lock.withLock { known = [:] } }
    }
    private static let sortedLines = Shapes()
    /// Delete All, Forget and a memory warning: no line of theirs stays behind here.
    static func forgetLines() { shapes.forget(); sortedLines.forget() }

    /// The kind of a line written to them, by its own words alone; "" for none. Whose it is comes after (`knowledge`).
    static func shape(_ line: String) -> String { shapes.of(line, readShape) }

    private static func readShape(_ line: String) -> String {
        let bare = R.quoted.sub(R.straight(line), " ")
        func theirs(_ s: String) -> Bool { !R.notHisSentence.test(youAlone.sub(s, "i")) }
        if nameOrBirthday.test(bare) { return "about" }
        if wants.test(bare) || workingOn.test(bare) { return "goal" }
        if ofYou.test(bare), health.test(anothersHealth.sub(bare, " ")) { return "about" }
        if hurts.test(bare) { return "about" }
        if offIt.test(bare) { return "dislike" }
        if R.goneOff.test(bare) { return !youUsedTo.test(bare) || R.disliked.test(bare) ? "dislike" : "" }  // "You've gone off jazz."
        if likesNow.test(bare), !R.disliked.test(R.usedToFeel.sub(bare, " ")) { return "like" }  // "... you actually like it now."
        let plain = !would.test(bare) && theirs(bare)
        if plain, dislikes.test(bare) { return "dislike" }
        if theirs(ifTheydLet.sub(bare, " ")) {
            if dislikesToo.test(bare) || badKind.test(bare) { return "dislike" }
            if likesToo.test(bare) || goodKind.test(bare) { return "like" }
        }
        return plain && likes.test(bare) ? "like" : ""
    }

    // MARK: what no rule reads

    /// knows.py `_sorter`: Resources/kind_words.txt, how much each word, word pair and word start speaks for each kind
    /// (tools/kind_words.py made it from made-up lines), in hundredths. Missing, no line is sorted this way.
    struct Sorter: Sendable {
        var kinds: [String] = [], start: [Int] = [], at: [String: Int] = [:], weights: [Int16] = []

        init(_ url: URL?) {
            guard let url, let text = try? String(contentsOf: url, encoding: .utf8) else { return }
            let lines = text.split(separator: "\n").filter { !$0.hasPrefix("#") }
            guard lines.count > 2 else { return }
            kinds = lines[0].split(separator: "\t").map(String.init)
            start = lines[1].split(separator: "\t").compactMap { Int($0) }
            at.reserveCapacity(lines.count)
            weights.reserveCapacity(lines.count * kinds.count)
            for line in lines.dropFirst(2) {
                guard let tab = line.firstIndex(of: "\t") else { continue }
                let row = line[line.index(after: tab)...].split(separator: " ").compactMap { Int16($0) }
                guard row.count == kinds.count else { continue }
                at[String(line[..<tab])] = weights.count
                weights += row
            }
            if start.count != kinds.count { kinds = [] }
        }

        /// (the kind its words speak for most, how sure: 0 to 1) of a line written to them; ("", 0) for none of them.
        func kind(_ line: String) -> (kind: String, sure: Double) {
            let found = lineFeatures(line).compactMap { at[$0] }
            if kinds.isEmpty || found.isEmpty { return ("", 0) }
            let sums = kinds.indices.map { k in
                Double(start[k]) / 100 + Double(found.reduce(0) { $0 + Int(weights[$1 + k]) }) / 100 / Double(found.count).squareRoot()
            }
            var top = 0
            for k in sums.indices where sums[k] > sums[top] { top = k }
            if kinds[top] == "none" { return ("", 0) }
            return (kinds[top], 1 / sums.reduce(0) { $0 + exp($1 - sums[top]) })
        }
    }
    static let sorter = Sorter(R.resourceURL("kind_words"))
    static let sure = 0.35
    static let sureOfFew = 0.6    // three words or fewer ("No regrets.") say little
    static let sureOfTaste = 0.6  // a liking is never drawn from one mention: only words that all but say it
    private static let token = PyRegex(#"[a-z']+|[0-9]+"#, straighten: false)

    /// What the sorter reads a line by: its words, the first five letters of a longer one, and each two in a row.
    static func lineFeatures(_ line: String) -> [String] {
        let words = token.finditer(R.straight(line).pyLower).map { m -> String in
            let w = m.group(0) ?? ""
            return w.utf8.first.map { $0 >= 48 && $0 <= 57 } == true ? "#" : w
        }
        let pairs = ["^"] + words + ["$"]
        var seen = Set<String>()
        return (words + words.filter { $0.utf8.count > 5 }.map { String($0.prefix(5)) + "~" } + zip(pairs, pairs.dropFirst()).map { "\($0) \($1)" })
            .filter { seen.insert($0).inserted }
    }

    /// The kind of a line no rule reads, by its words alone; "" when they do not say.
    static func byWords(_ line: String) -> String { sortedLines.of(line) { sorted($0, sorter) } }

    static func sorted(_ line: String, _ sorter: Sorter) -> String {
        let (kind, sure) = sorter.kind(line)
        if sure < (Py.split(line).count <= 3 ? sureOfFew : kind == "like" || kind == "dislike" ? sureOfTaste : Self.sure) { return "" }
        let s = R.straight(line)
        if kind == "like" || kind == "dislike", would.test(s) { return "" }  // "I'd love a coffee": a wish
        if !["person", "pet", "plan"].contains(kind), !youIn.test(s), anothersDo.test(s) {
            return theirsOpens.test(s) ? "person" : ""  // never another's thing as theirs
        }
        return kind
    }

    private static func startsWithCapital(_ s: String) -> Bool { s.unicodeScalars.first?.properties.isUppercase ?? false }
    private static func startsLower(_ s: String) -> Bool { s.unicodeScalars.first?.properties.isLowercase ?? false }

    /// (who the line is about, whether it opens on them): someone of theirs named in it, or a relation of theirs.
    private static func whose(_ line: String, _ names: [String: String]) -> (who: String, opens: Bool) {
        let s = R.straight(line)
        for m in capital.finditer(s) {
            let word = m.group(0) ?? ""
            guard let name = names[word.pyLower] else { continue }
            return (name, m.start == s.startIndex || [yourSomeone, yourNamed, kinFirst].contains {
                $0.search(s).map { $0.start == s.startIndex && ($0.group(0) ?? "").pyHas(word) } == true
            })
        }
        if let m = yourSomeone.search(s) { return (m.group(2) ?? (m.group(1) ?? "").pyLower, m.start == s.startIndex) }
        if let m = yourNamed.search(s), let role = m.group(1), let name = m.group(2), !R.notAName.contains(name), !petRole.test(role) {
            return (name, m.start == s.startIndex)
        }
        if let m = kinFirst.search(s) { return (m.group(2) ?? (m.group(1) ?? "").pyLower, true) }
        if let m = thatsMy.search(s) { return (m.group(1) ?? "", m.start == s.startIndex) }
        return ("", false)
    }

    /// What someone named in the line is to them: "Your mate Callum is moving out" gives "mate".
    private static func roleOf(_ who: String, _ line: String) -> String {
        let s = R.straight(line)
        for rx in [yourSomeone, yourNamed] {
            if let m = rx.search(s), let role = m.group(1), m.group(2) == who { return startsLower(role) ? role.pyLower : "" }
        }
        return ""
    }

    private static func kindAlone(_ line: String) -> String {
        let kind = shape(line)
        return !kind.isEmpty ? kind : whose(line, [:]).opens ? "person" : pet.test(line) ? "pet" : works.test(line) ? "work" : lives.test(line) ? "home" : ""
    }

    /// One sentence that tells several things of several kinds, a part each ("I work at a garden centre but I want to be a
    /// vet"); any other as it is. A clause of no kind of its own stays with the one before it.
    private static func parts(_ sentence: String, own: Bool) -> [String] {
        let cuts = clauseAt.finditer(sentence).map { ($0.start, $0.end) }
        if cuts.isEmpty { return [sentence] }
        var out: [(from: String.Index, to: String.Index, kind: String)] = []
        for i in 0...cuts.count {
            let from = i == 0 ? sentence.startIndex : cuts[i - 1].1, to = i == cuts.count ? sentence.endIndex : cuts[i].0
            let clause = from < to ? Py.strip(String(sentence[from..<to])) : ""
            let kind = onlyIt.test(clause) || needsTheFirst.test(clause) ? "" : kindAlone(asYou(clause, own: own))
            if let last = out.last, kind.isEmpty || last.kind.isEmpty || kind == last.kind {
                out[out.count - 1] = (last.from, to, last.kind.isEmpty ? kind : last.kind)
            } else {
                out.append((from, to, kind))
            }
        }
        return out.map { Py.strip(String(sentence[$0.from..<$0.to])) }
    }

    /// What the facts say of them, oldest first, each line once. `dayOf`: the day a time falls on where they are (a plan's
    /// day is read from the day they said it).
    static func knowledge(_ facts: [MemoryFact], dayOf: (Double) -> MemoryDay) -> [MemoryKnown] {
        var out: [MemoryKnown] = []
        var whoIs = Set<String>()            // the named people whose line "Callum is your mate." is in
        var people: [String: String] = [:]   // each name, lower case: the name as she writes it
        var petsNamed: [String: String] = [:]
        var last: (kind: String, who: String, at: Double) = ("", "", 0)  // what "she" or "it" in the next sentence is
        var said = Set<String>()

        func add(_ kind: String, _ line: String, _ who: String, _ f: MemoryFact, _ day: String? = nil, _ told: String = "") {
            guard said.insert(Py.strip(notWord.sub(R.straight(line).pyLower, " "))).inserted else { return }
            var theirs = told
            if theirs.isEmpty {
                theirs = line
                if let at = line.range(of: " is your ") { theirs.replaceSubrange(at, with: " is their ") }
            }
            out.append(MemoryKnown(kind: kind, text: line, person: who.isEmpty ? nil : who, key: f.key, at: f.at, eventOn: day,
                                   source: f.kind, told: theirs))
        }

        for f in facts where f.kind != "list" && f.kind != "learned" {  // what her mind drew is a guess, not something they told her
            if f.kind == "person", let name = f.person, !name.isEmpty {
                let plain = R.straight(f.text), relation = relationOf.match(plain)?.group(1) ?? plain
                people[R.straight(name).pyLower] = name
                if let lastName = Py.split(R.straight(name)).last?.pyLower, people[lastName] == nil { people[lastName] = name }
                add("person", relation.pyHas("'") ? "\(name) is \(relation)." : "\(name) is your \(relation).", name, f)
                whoIs.insert(name.pyLower)
                last = ("person", name, f.at)
                continue
            }
            var text = R.unwrapped(f.text)
            let own = !byRule.test(f.key) || !Py.eq(text, f.text)
            if !own, text.hasPrefix("They said they ") { text = "They " + Py.dropping(text, 15) }
            for sentence in R.sentences(text).filter({ !MemoryTold.untold($0) }).flatMap({ parts($0, own: own) }) {
                var line = asYou(sentence, own: own), told = asThey(sentence)
                if hollow.test(line) { continue }
                var (who, opens) = whose(line, people)
                let on = R.eventDay(sentence, said: dayOf(f.at))?.iso
                var kind = shape(line)
                let ofYou = Self.youIn.test(R.straight(line))
                var itsPet = capital.finditer(R.straight(line)).lazy.compactMap { petsNamed[($0.group(0) ?? "").pyLower] }.first ?? ""
                let near = !last.who.isEmpty && f.at - last.at <= R.pronounMinutes * 60
                if near, theyOpen.test(line) {
                    if last.kind == "pet" {
                        if itsPet.isEmpty { itsPet = last.who }
                        let named = petNames(line)
                        for n in named { petsNamed[n.pyLower] = n }
                        if let first = named.first { itsPet = first }
                    } else {
                        if who.isEmpty { who = last.who }
                        opens = true
                        if who == last.who, let m = heOpens.search(line) {  // shown with who it is: "He's home now" is "Anselm's home now"
                            line = (startsWithCapital(who) ? who : "Your " + who) + line[m.end...]
                            if let m = heOpens.search(told) { told = (startsWithCapital(who) ? who : "Their " + who) + told[m.end...] }
                        }
                    }
                }
                var isPet = pet.test(line) || thePet.test(line) || aBreed.test(line)
                if !isPet, near, last.kind == "pet" {
                    isPet = otherOne.test(line) || (!opens && opensNamed.search(line).map { people[($0.group(1) ?? "").pyLower] == nil } == true)
                }
                var names = isPet ? petNames(line) : []
                if isPet, names.isEmpty {
                    let words = opensNamed.search(line).map { [$0.group(1) ?? ""] } ?? anyName.finditer(line).map { $0.group(1) ?? "" }
                    names = Array(words.filter { !R.notAName.contains($0) && people[$0.pyLower] == nil }.prefix(1))
                }
                if !isPet, itsPet.isEmpty, let name = called.search(line)?.group(1), !R.notAName.contains(name) {
                    if startsLower(who), !whoIs.contains(name.pyLower), R.straight(line).pyLower.pyHas(who) {  // "my wife says ..., she's called Noreen"
                        add("person", "\(name) is your \(who).", name, f)
                        whoIs.insert(name.pyLower)
                    }
                    if people[name.pyLower] == nil { people[name.pyLower] = name }
                    who = name
                    opens = true
                    func named(_ text: String) -> String? {  // "Her name's Juniper you met at the climbing wall": no she at its head
                        guard let m = nameOpens.search(text) else { return nil }
                        let rest = String(text[m.end...])
                        let bare = rest.unicodeScalars.allSatisfy { " .!,".unicodeScalars.contains($0) }
                        let said = rest.unicodeScalars.drop { " ,".unicodeScalars.contains($0) }
                        return bare ? name + "." : name + ", " + String(String.UnicodeScalarView(said))
                    }
                    if let now = named(line) {
                        line = now
                        told = named(told) ?? told
                    }
                } else if !isPet, itsPet.isEmpty, who.isEmpty {
                    let waits = near && last.kind == "person" && startsLower(last.who)
                    let one = oneName.search(line)
                    if let m = someoneNamed.search(line) ?? namedInPassing.search(line) ?? (waits ? one : nil), let name = m.group(1),
                       !R.notAName.contains(name), R.stems(name).isDisjoint(with: R.smallTalk) {
                        if waits, one != nil {  // "My son isn't speaking to me. Hamish."
                            add("person", "\(name) is your \(last.who).", name, f)
                            whoIs.insert(name.pyLower)
                            if people[name.pyLower] == nil { people[name.pyLower] = name }
                            last = ("person", name, f.at)
                            continue
                        }
                        if people[name.pyLower] == nil { people[name.pyLower] = name }
                        who = name
                        opens = m.start == line.startIndex
                    }
                }
                for n in names { petsNamed[n.pyLower] = n }
                if !isPet, folk.test(line) {  // "You've got twins, Saoirse and Finn": the names of theirs
                    for name in anyName.finditer(line).compactMap({ $0.group(1) }) where !R.notAName.contains(name) { people[name.pyLower] = name }
                }
                if isPet || !itsPet.isEmpty, !["goal", "like", "dislike"].contains(kind) {
                    let its = names.first ?? (itsPet.isEmpty ? "pet" : itsPet)
                    last = ("pet", its, f.at)
                    if on == nil || gone.test(line) {
                        add("pet", line, its, f, nil, told)
                        continue
                    }
                    if let first = names.first, let what = petOfYours.search(R.straight(line))?.group(1) {
                        add("pet", "\(first) is your \(what).", first, f)  // "My dog Rufus is at the vet tomorrow": both
                    }
                    add("plan", line, its, f, on, told)
                    continue
                }
                if !who.isEmpty, !opens, kind.isEmpty, ofYou, youOpen.test(line) {  // "You play five a side with your cousin Ravi": yours
                    kind = works.test(line) ? "work" : lives.test(line) ? "home" : habit.test(line) ? "about" : ""
                }
                if !who.isEmpty, opens, ["like", "dislike", "goal", ""].contains(kind) { kind = "person" }  // "Your mum loves gardening": hers
                if !who.isEmpty, opens, kind == "about", !ofYouToo.test(line) { kind = "" }  // "Your housemate's vegan": hers
                let comes = soon.test(line) || theNth.test(line)
                if kind.isEmpty, on != nil || (comes && ahead.test(line)) || days.test(line) || instead.test(line), !gone.test(line) {
                    kind = "plan"
                } else if kind == "person", on != nil || comes, ahead.test(line), !gone.test(line) {
                    kind = "plan"
                } else if kind.isEmpty {
                    let ofIt = ofYou || ofItself.test(line)
                    kind = !who.isEmpty && (opens || !mood.test(line)) ? "person" : ofIt && works.test(line) ? "work"
                        : ofIt && lives.test(line) ? "home" : folk.test(line) ? "person"
                        : ofYou && (habit.test(line) || every.test(line) || youAreOne.test(line) || longSince.test(line)) ? "about" : ""
                }
                if kind.isEmpty {
                    kind = byWords(line)
                    if who.isEmpty, kind == "person" || kind == "pet" {
                        let s = R.straight(line)
                        who = capitalWord.finditer(s).first { $0.start > s.startIndex && !R.notAName.contains($0.group(0) ?? "") }?.group(0) ?? ""
                    }
                }
                if !who.isEmpty {
                    last = ("person", who, f.at)
                    if !whoIs.contains(who.pyLower), case let role = roleOf(who, line), !role.isEmpty {
                        whoIs.insert(who.pyLower)
                        if people[who.pyLower] == nil { people[who.pyLower] = who }
                        add("person", "\(who) is your \(role).", who, f)
                    }
                }
                if !kind.isEmpty { add(kind, line, who, f, on, told) }
            }
        }
        return out
    }

    // MARK: "What do you know about me?"

    static let profileTokens = 260  // her notes' share of the prompt on this one question: what she knows is the answer
    static let planDays = 45        // a plan with no day is not one to bring up after this long
    static let few = 4
    private static let group = ["person": "Their people", "pet": "Their pets", "like": "What they like", "dislike": "What they don't like",
                                "plan": "What is coming up", "goal": "What they want to do or learn", "work": "Their work",
                                "home": "Where they live", "about": "About them"]
    static let askedOrder = ["about", "person", "pet", "work", "home", "like", "dislike", "goal", "plan"]
    static let tellAll = "They ask what you know about them. Tell them in your own words, warm and short, a sentence or two on each thing above. "
        + "Say only what is above."
    static let tellFew = "They ask what you know about them, and this is all of it. Tell them that much, say you don't know much yet, and ask one "
        + "thing you'd like to know. Guess nothing."
    static let tellNone = "They ask what you know about them ({what}), and they have not told you yet. Say so plainly, guess nothing, and ask them."
    private static let what = ["like": "what they like", "dislike": "what they don't like", "person": "who is in their life",
                               "goal": "what they want to do or learn"]

    /// The kinds a question about themself asks for ("What do you know about me?": all of them; "What do I like?"), or nil
    /// when it asks something else ("What do I like on my pizza?" has its own answer in her notes).
    static func askedOfMe(_ message: String) -> [String]? {
        if asksAnother.test(message) { return nil }
        if allOfMe.test(message) { return kinds }
        return oneOfMe.first { $0.0.test(message) }?.1
    }

    /// Her lines, one a kind; what she is told to do with them; the facts they came from, for a question about themself. The
    /// newest of each kind come first, one of each before a second of any, as far as the budget goes. A plan whose day has
    /// gone by is out.
    static func profile(_ known: [MemoryKnown], _ kinds: [String], today: MemoryDay, budget: Int = profileTokens,
                        dayOf: (Double) -> MemoryDay) -> (lines: [String], tell: String, keys: [String]) {
        let old = today.adding(days: -planDays), order = askedOrder.filter { kinds.contains($0) }
        var groups: [String: [MemoryKnown]] = [:]
        typealias Row = (i: Int, k: MemoryKnown, love: Bool)
        let rows: [Row] = known.enumerated().map { (i, k) in (i, k, R.theirLove.test(k.told)) }
        let sorted = rows.sorted { (a: Row, b: Row) -> Bool in  // their partner before the others, then the newest
            if a.love != b.love { return a.love }
            if a.k.at != b.k.at { return a.k.at > b.k.at }
            return a.i < b.i
        }
        for (_, k, _) in sorted where order.contains(k.kind) {
            if k.kind == "plan", k.eventOn.map({ $0 < today.iso }) ?? (dayOf(k.at) < old) { continue }
            groups[k.kind, default: []].append(k)
        }
        var picked: [String: [MemoryKnown]] = [:], used = 0
        for i in 0..<(groups.values.map(\.count).max() ?? 0) {
            for kind in order {
                guard let group = groups[kind], i < group.count else { continue }
                let cost = R.tokens(group[i].told) + (picked[kind] == nil ? 4 : 0)
                if used + cost <= budget {
                    picked[kind, default: []].append(group[i])
                    used += cost
                }
            }
        }
        let shown = order.compactMap { kind in picked[kind].map { (kind, $0) } }
        if shown.isEmpty {
            let asked = kinds.count < Self.kinds.count ? what[kinds.first ?? ""] ?? "anything" : "anything"
            return ([], tellNone.replacingOccurrences(of: "{what}", with: asked), [])
        }
        var keys: [String] = []
        for k in shown.flatMap(\.1) where !keys.contains(k.key) { keys.append(k.key) }
        return (shown.map { "\(group[$0.0] ?? ""): \($0.1.map(\.told).joined(separator: " "))" },
                shown.reduce(0) { $0 + $1.1.count } < few ? tellFew : tellAll, keys)
    }
}
