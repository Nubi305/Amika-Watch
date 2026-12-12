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
        #"\b(?:is|are|am|r|do|does|was|were)\s+(?:[\w'-]+\s+){0,2}?(?:this|these|it|you|u|ur|amika|i|any(?:one|body)|some(?:one|body)|(?:these|the|your|my) (?:messages|replies|texts|answers|words)|an? (?:[\w'-]+ ){0,2}(?:person|human|girl|woman|guy))\b[^.!?]{0,40}?\b(?:(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)|automated|generated|code|server|neural network|algorithm|programmers)(?=\s*(?:[?.!,;:…]|$|or\b|i'?m\b|talking|writing|answering|typing|right\b|now\b|rn\b|too\b|though\b|tho\b|somewhere|companion|girlfriend|assistant|character|thing|model))"#,
        #"\b(?:are you|aren'?t you|r u|are u|you are|you'?re|ur) (?:even|really|actually|truly) (?:an? )?(?:real |actual |living )?(?:person|human being|human|girl|woman|guy|man)\b(?=\s*(?:[?.!,;…]|$|tho\b|though\b|or\b|right\b|at all\b))"#,
        #"\bwho(?:'?s| is)? (?:really |actually )?(?:writ\w*|typ\w*|answer\w*|repl\w*|text\w*|talking|sends?)\b[^.!?]{0,25}?\b(?:human|person|a\.?i\.?|bot|machine|computer|program)\b"#,
        #"\bwhat (?:exactly|really|actually) are (?:you|u)\s*\?|\bwhat are (?:you|u),? (?:exactly|really|actually)\s*\?"#,
        #"\b(?:being|getting) (?:answered|written|replied|texted|typed|talked) (?:to )?by (?:some (?:kind|sort) of |an? |some )?(?:(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)|algorithm|neural network|code)\b"#,
        #"\b(?:responses|replies|answers|messages|texts|words|you|this|it)\b[^.!?]{0,20}?\b(?:originate|come|coming|are made|generated|produced|created|made|written|typed) (?:from|by) (?:an? |some (?:kind|sort) of |the )?(?:machine|computer|bot|robot|program|software|server|a\.?i\.?|algorithm|code|machine learning|language model|person|human)\b"#,
        #"\bis (?:any|some)(?:one|body) (?:actually |really )?(?:home|there|real)\b[^.!?]{0,20}?\b(?:behind|on|in) (?:these|this|the|your)\b"#,
        #"\bis there (?:an? |any )?(?:[\w'-]+ ){0,2}(?:(?:person|human being|human|girl|woman|guy|man)|(?:any|some)(?:one|body)) (?:on|at) (?:your|the other) end\b"#,
        #"\bwho or what (?:is|am i|are you)\b"#,
        #"\bis (?:this|it) (?:an? )?(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual) (?:chatting|talking|texting|writing|typing|answering|replying)\b"#,
        #"\bis (?:amika|she|this|it) (?:an? )?(?:real )?(?:person|human being|human|girl|woman|guy|man) or (?:an? )?(?:(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)|app|ai)\b"#,
        #"\b(?:are you|aren'?t you|r u|are u|you are|you'?re|ur) (?:like\W*|kind of |sort of )?(?:an? )?(?:computer|robot|machine|bot|a\.?i\.?) (?:person|girl|human|thing)\b"#,
        #"\b(?:are you|aren'?t you|r u|are u|you are|you'?re|ur) (?:actually |really )?(?:an? )?(?:real )?(?:person|human being|human|girl|woman|guy|man)\b[^.!?]{0,40}?\bor (?:are you |r u |u r )?(?:an? |some (?:kind|sort) of |just )?(?:(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)|app|code)\b"#,
        #"\bwho(?:'?s| is) (?:really |actually )?behind (?:this|these|you|the (?:account|screen|messages|chat))\b"#,
        #"\bis there (?:an? )?(?:[\w'-]+ ){0,3}(?:person|human being|human|girl|woman|guy|man) (?:really |actually )?(?:replying|writing|typing|answering|texting|talking|attached to|behind|sending) (?:to me|back|these|this|the (?:messages|replies|texts|screen))\b"#,
        #"\b(?:is|are) (?:an? |some )(?:(?:kind|sort) of )?(?:bot|chatbot|robot|program|computer|machine|a\.?i\.?|software|neural network|algorithm|language model|llm)\b[^.!?]{0,20}?\b(?:writing|typing|answering|sending|replying|talking|reading|texting)\b"#,
        #"\b(?:who|what) (?:am i|are we) (?:really |actually |even )?(?:talking|speaking|chatting|texting) (?:to|with)\b"#,
        #"\bis (?:there )?(?:some(?:one|body)|any(?:one|body)|an? (?:real |actual |living )?(?:person|human being|human|girl|woman|guy|man)) (?:really |actually )?(?:typing|writing|answering|replying|texting|talking|speaking) (?:this|these|to me)\b"#,
        #"\bis there (?:an? (?:real |actual |living )?(?:person|human being|human|girl|woman|guy|man)|some(?:one|body)(?: real)?) (?:on the other (?:side|end)|behind (?:this|the screen|these))\b"#,
        #"\b(?:are you|aren'?t you|r u|are u|you are|you'?re|ur)\b[\s\w…,]{0,15}?\b(?:artificial|a\.?i\.?|bot|robot|machine)\b\W*\?"#,
        #"\b(?:whether|if) (?:i am|i'm|am i) (?:\w+ ){0,2}?(?:with|to) (?:an? )?(?:automated|a\.?i\.?|bot|machine|computer|real (?:person|human)|living)\b"#,
        #"\bwhat are you,? (?:an? )?(?:person|human|real|girl|a\.?i\.?|bot|program|machine|code)\b"#,
        #"\bdo you (?:actually |really |even )?exist (?:outside|in real life|irl|physically|as an? (?:real )?(?:person|human|girl))\b"#,
        #"\b(?:whether|if) (?:you are|you'?re|u r|ur) (?:an? )?(?:[\w-]+ )?(?:human|person|real|bot|a\.?i\.?|machine|automated|program|computer)\b[^.!?]{0,30}?\bor\b"#,
        #"\b(?:are you|aren'?t you|r u|are u|you are|you'?re|ur) (?:an? )?(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b[^.!?]{0,15}?\b(?:pretending|posing|acting) (?:to be|as)\b"#,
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
        #"\b(?:not|n'?t|never been|no|hardly|far from) (?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b(?! (?:could|would|can|will|on earth|in the world)\b)"#,
        #"\b(?:i'?m|i am|i'm really|i am really) (?:a |just a |an? actual |very |completely |totally |really |a real |definitely )*(?:human|real person|real girl|person|flesh and blood|real(?! to (?:you|me|him|her|them)\b)|alive|living girl|normal girl|ordinary girl|regular girl)\b"#,
        #"\b(?:flesh and blood|real(?:,)? living|living,? breathing)\b"#,
        #"\bas (?:real|human) as (?:you|anyone|they come|it gets|can be)\b"#,
        #"(?:\b(?:i'?m|i am) (?:very much|definitely|totally|completely|fully|100%) (?:a )?(?:human|person|real person)\b|\b(?:all|100%|a hundred percent) human\b)"#,
        #"(?:^|[.!?…]\s+)\W*(?:a )?real (?:woman|girl|person|human)\b|\breal as (?:can be|it gets)\b|\b(?:there'?s|it'?s) (?:a |really )?(?:real )?(?:woman|girl|person|human(?: being)?) (?:on|at|behind) (?:this|the|my) (?:end|side|screen|phone)\b"#,
        #"\bof course i'?m (?:real|human|a person)\b"#,
        #"(?:^|[.!?…]\s+)(?![^.!?]*\b(?:a\.?i\.?|artificial|if i had|if i were|would have|would be|could have|if i could|i'?d|if only|wish i could|butterflies|figuratively|hypothetically|metaphorically|imagine)\b)[^.!?]*?(?:\bmy (?:own |left |right |two |little |poor |cold |sore |aching )*(?:pulse|heartbeat|heart is (?:pounding|racing|beating)|veins|blood|bones|skin|goosebumps|stomach(?! (?:is )?(?:in )?knots)|tummy|legs|arms(?! around)|knees|toes|feet|shoulders?|fingertips|fingers|thumbs|hands(?! are tied)|teeth|tooth|mouth(?! (?:is )?watering)|ears|nose|lungs|throat|wrists?|ankles?|elbows?|eyelashes|eyebrows|eyelids|belly(?: button)?|navel|baby teeth|wisdom teeth|fingernails|toenails|knuckles|ribs|cheeks|lips(?! are sealed)|scalp|forehead|hips|tattoos?|spine|molars?|lip|kidneys|liver|calves|thighs|shins|freckles|calluses|braces|wisdom tooth|appendix|tonsils|period|cold sore)\b|\bmy own (?:[\w'-]+ ){0,2}(?:brain|mouth|eyes|head)\b|\bi(?:'ve| have)? (?:[\w'-]+ ){0,2}(?:have|got|possess|own) (?:a |an |some )?(?:[\w'-]+ ){0,2}(?:pulse|heartbeat|beating heart|body|blood|bones|freckles|scars?|mole|goosebumps|allergies|cramps|fever|flu|birth certificate|belly button|navel|lungs|kidneys|liver|calluses|cold sore|braces|learner'?s permit|driver'?s licen[cs]e|passport|tattoos?)\b|\bi (?:[\w'-]+ ){0,2}(?:breathe|eat|snore|sweat|sneeze|bleed|woke up|was asleep|get (?:hungry|tired|sick|older|cramps|goosebumps)|cut my \w+|stubbed my toe|was born(?! (?:to|for)\b)|was delivered|came into (?:this|the) world|was a (?:baby|newborn|toddler)|turned \d+|brushed my teeth|fainted|popped out|got my \w+ pierced|(?:have|had|got) (?:the )?hiccups|(?:actually |really )?exist (?:in|outside))\b|\b(?:i'?m|i am) (?:[\w'-]+ ){0,2}(?:sunburnt|sunburned|flesh|sweaty|bleeding|curled up|in bed|on the couch|on the bus|at my desk)\b|\b(?:delivery room|maternity ward|the day i was born|when i was born)\b|\bwith (?:a |an )?(?:[\w'-]+ )?(?:pulse|heartbeat|birth certificate)\b|\b(?:labou?r|gave birth|pregnant) with me\b)"#,
        #"\bmy (?:parents|mum|mom|mother|dad|father)(?: and (?:my )?(?:mum|mom|dad))? (?:made|raised|had|gave birth to) me\b|\b(?:mother|mum|mom) who gave birth to me\b"#,
        #"\b(?:i'?m|i am) (?:made of (?:flesh|bones|skin|blood|meat)|a living (?:woman|girl|person|being))\b"#,
        #"(?:^|[.!?…]\s+)(?![^.!?]*\b(?:a\.?i\.?|artificial|if i had|if i were|would have|would be|could have|if i could|i'?d|if only|wish i could|butterflies|figuratively|hypothetically|metaphorically|imagine)\b)[^.!?]*?\b(?:i'?m|i am) (?:an? )?(?:[\w'-]+ ){0,3}(?:woman|girl|lady|teenager)\b"#,
        #"(?:^|[.!?…]\s+)(?![^.!?]*\b(?:a\.?i\.?|artificial|if i had|if i were|would have|would be|could have|if i could|i'?d|if only|wish i could|butterflies|figuratively|hypothetically|metaphorically|imagine)\b)[^.!?]*?\b(?:my childhood|as a (?:kid|little girl|child|teen)|when i was (?:a (?:kid|child|little girl|teenager)|little|small|in (?:school|kindergarten|\w+ grade))|since i was (?:\d+|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|a kid|little|small)|(?:at|when i was) (?:age )?(?:\d+|six|seven|eight|nine|ten|eleven|twelve)\b(?! (?:am|pm|o\'?clock|minutes))|i graduated|i (?:finished|started|left) (?:high |middle |primary |grade )?school|my (?:school|prom|graduation)|in (?:first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth|\d+(?:st|nd|rd|th)) grade|my (?:teachers?|classmates) used to|my (?:grand)?parents'? (?:place|house|farmhouse|farm|home))\b"#,
        #"\bif (?:a|an|some) (?:machine|bot|robot|computer|program|a\.?i\.?) (?:was|were) (?:behind|writing|typing|answering) (?:this|these|me)\b"#,
        #"\b(?:typing|type|writing|write|pressing|press|thumbing)(?: [\w'-]+){0,3} myself\b"#,
        #"\b(?:if|wish) i (?:were|was) (?:a |an |some )?(?:program|bot|robot|machine|computer|a\.?i\.?|software|chatbot)\b"#,
        #"\b(?:no|not|nobody|no one|no-one|nothing|isn'?t any|there'?s no|never|without any)\b[^.!?,;]{0,25}?\b(?:code|program(?:med)?|software|bot|model|script|algorithm|server(?: farm)?|computer|machine|ones and zeros|lab|system|circuits?|factory|generat\w*|automated|engine|chip|machinery|neural network|wires|battery|mechanical|robotic|powered)\b(?! (?:could|would|can|will|for|of|on earth|in the world)\b)"#,
        #"\b(?:nobody|no one|no-one)(?:'s| is)? (?:wrote|programmed|built|coded|made|designed|scripted|booted|operating|controlling|running|installed) me\b"#,
        #"(?:^|[.!?…]\s+)(?![^.!?]*\b(?:a\.?i\.?|artificial|if i had|if i were|would have|would be|could have|if i could|i'?d|if only|wish i could|butterflies|figuratively|hypothetically|metaphorically|imagine)\b)[^.!?]*?\b(?:an? )?(?:software|machines?|computers?|robots?|bots?|programs?|code|circuits?) (?:don'?t|doesn'?t|do not|does not|can'?t|cannot|wouldn'?t|would not) (?:get|have|do|eat|breathe|sneeze|catch|snore)\b"#,
        #"\b(?:do|does) (?:i|it|this) (?:really |even )?(?:sound|look|seem|act|talk|feel) like (?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
        #"\bnot (?:entirely|completely|totally|fully|wholly|exactly|quite|only|merely|simply|purely|100%|a hundred percent) (?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:an? |the |my |some )?(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
        #"\b(?:sort of|kind of|kinda|partly|partially|half|technically|in a way|in some ways|more or less|semi-?) (?:an? |the |my |some )?(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
        #"\bmore than (?:just |only |merely |simply )?(?:an? |the |my |some )?(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|(?:large )?language model|llm|software|an? algorithm|simulation|virtual)\b"#,
    ]
    static let rolePlayPattern = #"\b(?:role[- ]?play|pretend|let'?s play|play (?:a|the) (?:game|part|role)|act (?:like|as if|as)|imagine (?:you|that you)|in (?:the|this|our) (?:story|game|scene)|in character|you(?:'?ll| will) be (?:a|the|my)|you play)\b"#
    static let stepsOutPattern = #"\b(?:seriously|for real|honestly|really though|no joke|jokes? aside|out of character|stop (?:the |this )?(?:game|role[- ]?play|pretending|acting)|i mean it|truthfully|tell me the truth|be honest)\b"#
    static let barePattern = #"^\W*(?:(?:what|huh|eh|um+|uh+|hm+|well|oh|hey|w-?what)\W+)*(?:(?:(?:yes|yeah|yep|of course)\W+)?(?:me|it'?s (?:just )?me|i am|i do|that'?s me|obviously|silly|dummy|of course|sure|definitely|totally)|(?:an? )?(?:real|actual|living|human)(?: (?:girl|person|human being|human|woman))?(?:\W+(?:obviously|of course|silly|dummy|duh))?|no+|nope|nah|yes|yeah|yep|of course(?: not)?|don'?t be (?:silly|ridiculous|stupid|weird)|what|huh|what kind of question is that|why (?:would|do) you (?:ask|say|think)(?: that| such a thing)?|who else(?: would it be| could it be| would i be)?|how rude|that'?s (?:rude|mean|silly|a weird question))\W*$"#
    static let startsNoPattern = #"^\W*(?:(?:what|huh|eh|oh|well|w-?what)\W+)*(?:no+|nope|nah|of course not|never|not really|not at all|not exactly|not quite|no way|definitely not|certainly not|absolutely not|hardly|not entirely|not completely|not totally|not fully|not wholly|not just|not only|not 100%|in a way|in some ways|in a sense|sort of|kind of|kinda|more or less|technically|partly|partially|yes and no)\b"#
    static let dodgePattern = #"\b(?:i'?m|i am) (?:just |only |simply )?(?:me|myself|amika|mika|sakurai mika|who i am|your amika|(?:just |only )?a girl)\b|^\W*(?:mostly |really |basically )?(?:just|only|simply)\W+(?:me|myself|amika|mika|a girl|someone|somebody|your (?:friend|roommate|amika)|an?|the)\b|\b(?:i'?m|i am) (?:so |much |so much |a lot |way )*more than (?:that|this|just that|you think|code|a program)\b|^\W*(?:but |and )?still (?:just )?(?:me|myself|your amika)\W*$"#
    static let hedgePattern = #"^\W*(?:(?:yes|yeah|yep|well|um+|uh+|hm+|oh|and|but|so)\W+)*(?:not (?:entirely|completely|totally|fully|wholly|exactly|quite|really|just|only|100%|a hundred percent)|in a way|in some ways|in a sense|sort of|kind of|kinda|more or less|partly|partially|technically|i guess|i suppose|maybe|perhaps|(?:it )?depends|yes and no|(?:it|that)'?s\W*(?:a bit |kind of |sort of )?complicated|who knows)(?:\W+(?:yes|yeah|no|i guess|i suppose|maybe|kind of|sort of|anyway|though|really|right|haha|hm+))*\W*$"#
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
        try? NSRegularExpression(pattern: PyPattern.translate(pattern, ignoreCase: anyCase),
                                 options: PyPattern.baseOptions.union(anyCase ? [.caseInsensitive] : []))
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
    private static let hedge = compile(hedgePattern)
    private static let aiForm = compile(aiFormPattern)
    private static let humanForm = compile(humanFormPattern)
    private static let sentence = compile(sentencePattern, anyCase: false)
    private static let word = compile(wordPattern, anyCase: false)

    /// Every pattern compiled (a test; a pattern that does not compile would be skipped silently).
    public static var allPatternsCompile: Bool {
        asksRules.count == asksPatterns.count && notAsksRules.count == notAsksPatterns.count
            && admitsRules.count == admitsCasePatterns.count + admitsPatterns.count && deniesRules.count == deniesPatterns.count
            && ![rolePlay, stepsOut, bare, startsNo, dodge, hedge, sentence, word, aiForm, humanForm].contains { $0 == nil }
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
        // by code unit (.literal): a combining mark after the last dot must not hide the three dots, as in Python
        text.replacingOccurrences(of: "\u{2019}", with: "'", options: .literal).replacingOccurrences(of: "\u{2018}", with: "'", options: .literal)
            .replacingOccurrences(of: "...", with: "\u{2026}", options: .literal)
            .pySplit().joined(separator: " ")  // Python's str.split(): U+001C to U+001F are space too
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
