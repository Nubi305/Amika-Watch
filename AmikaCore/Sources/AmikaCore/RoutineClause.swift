import Foundation

// routines, review-66's re-check (MUST B): who a clause is about, and whether it is something they do. RoutineTold cuts
// their words into pieces and used to take any words beside a time as a step, so "my wife is up at 6", "the bakery opens
// at 7" and "I tried running at 6" were read back as routines of theirs. Now a routine starts with something they do
// (`doable`, in the present), a clause with another subject is never a step, a remark ("it's exhausting") is left out,
// and when it is not clear she keeps quiet. Rules and word lists only, no model call; tuned on
// Fixtures/routines_told_4.json.

enum RoutineClause: Equatable {
    /// "I walk the dog", "I'm at the pool".
    case theirs
    /// No subject: "shower", "the gym", "then the bus".
    case bare
    /// Another person or thing does it, or an event is just so: "my wife makes coffee", "is our standup".
    case other
    /// A remark: "it's exhausting", "which I love".
    case aside
    /// Theirs, but nothing to keep: tried, felt, dreaded, hoped.
    case no

    static func read(_ words: String) -> RoutineClause {
        let s = joiner.sub(words.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters)), "")
        if alarm.found(s) { return .bare }
        if thing.found(s) { return .aside }
        if let m = subject.search(s) {
            let rest = adverb.sub(s.u16(m.end()), "")
            if (m.group(1) ?? "").hasPrefix("'") || ["am", "are"].contains(m.group(1) ?? "") {
                return place.found(rest) || doing(rest) ? .theirs : .no
            }
            if shifts.found(rest) { return .aside }
            return doable(rest) || open(rest) || RoutineKind.acts(rest) ? .theirs : .no
        }
        if contracted.found(s) { return .no }  // "I'd love to", "I've tried"
        if remark.found(s) { return .aside }
        if someone.found(s) || states.found(s) || theyDoIt.found(s) || (!verb.found(s) && personDoes.found(s)) { return .other }
        return trouble.found(s) ? .no : .bare
    }

    /// Whether words with no subject start with something they do ("feed the cat", "gym", "a quick run").
    static func starts(_ words: String) -> Bool {
        let s = adverb.sub(joiner.sub(words.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters)), ""), "")
        return alarm.found(s) || place.found(s) || doable(s) || activity.found(s) || RoutineKind.acts(words)
    }

    /// Whether a bare clause is clearly something they do, or a word or two put on a list ("toast", "kettle on"). Any other
    /// is not read back: what she cannot place may be how they are, not what they do (review-66's second re-check).
    static func known(_ words: String) -> Bool {
        let s = adverb.sub(joiner.sub(words.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters)), ""), "")
        return starts(words) || open(s) || short.found(s) || RoutineKind.of(words) != nil
    }

    /// "walk the dog", "have choir", "get dressed": present, and theirs to do.
    static func doable(_ s: String) -> Bool { verb.found(s) && !trouble.found(s) && !badGet.found(s) }

    /// "ice my knee", "hoover the stairs": a verb not on the list, with a thing of theirs, and no feeling or past in it.
    static func open(_ s: String) -> Bool { object.found(s) && !trouble.found(s) && !badGet.found(s) }

    /// Told in passing after what they do: ", me and three old friends", ", much to the neighbours' delight", ", been
    /// going for years". A bare clause after a comma that is not clearly something they do is one too: a step she leaves
    /// out they can add, one she makes up is wrong.
    static func passing(_ words: String, comma: Bool) -> Bool {
        let s = joiner.sub(words.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters)), "")
        if asideStart.found(s) || (comma && !starts(s) && PyRe(#"^\s*(?:usually|mostly|normally|typically|generally)\b"#).found(words)) { return true }
        return comma && !starts(s) && !short.found(s)
    }
    /// "I work nights, so …": why, not what.
    static let shifts = PyRe(#"^(?:work|do|live|have)\s+(?:nights|days|shifts|weekends|(?:night|day|early|late|split)\s+shifts?|from\s+home|part[\s-]time|full[\s-]time|alone|and\s+go|on\s+my\s+own|the\s+(?:early|late)\s+shift|a\s+(?:dog|cat|routine))$|^(?:go|do|love\s+it)$"#)
    /// "yoga", "spin class": the whole of it is a thing people do.
    static func named(_ label: String) -> Bool {
        let l = PyRe(#"\s+(?:class|lesson|practi[cs]e|session|club|training|group|rehearsal)$"#).sub(label, "")
        return activity.search(l)?.end() == (l as NSString).length
    }
    /// One word, or a thing put on: "toast", "kettle on", "the crossword".
    static let short = PyRe(#"^(?:(?:the|a|an|my|some)\s+)?[\w'-]+$|^(?:the\s+)?(?:kettle|radio|news|tv|telly|telephone|lights?|heating|washing|oven|coffee|shoes|coat)\s+(?:on|off|out|in)$"#)
    /// "it's a quick shower", said of what comes next.
    static let itsA = PyRe(#"^(?:it's|it\s+is|that's)\s+(?:time\s+for\s+|just\s+|off\s+to\s+|on\s+to\s+|straight\s+to\s+)?"#)
    static let asideStart = PyRe(#"^(?:me|him|her|us|them|with|much\s+to|been|being|all\s+(?:of|in|the|by)|mostly|usually|especially|mainly|always|doctor's\s+orders|hence|thanks\s+to|courtesy|along\s+with|plus\s+(?:my|the|a)\s+\w+$|years\s+now|for\s+(?:years|ages|my|the)|rubbish|knackering|lovely|good|great|bit\s+of|bless|to\s+(?:be|keep|get|stay|clear|help|wind)|since|and\s+all|(?:takes|kills|hurts|wrecks|costs|keeps|helps|makes|saves|means|works|clears|sets|gives|does|gets|puts|stops|beats|sounds|feels|looks|tastes)\s+\w+)\b"#)
    static let object = PyRe(#"^(?!(?:feel|felt|think|thought|hate|love|loathe|know|knew|wish|believe|hope|seem|want|need|dread|guess|suppose|mean|suffer|struggle|can|could|may|might|must|shall|should|will|would|forget|lose|miss|ache|cry|worry|panic|resent|enjoy|adore|like|prefer|remember|see|hear|smell|notice|regret|fear|doubt|owe|own|need|find|get|keep|fail|refuse|avoid|skip|hurt|crave|envy|blame|curse|swear|sneeze|cough|faint|black|sweat|shake|bet|wonder|reckon|understand|expect|deserve|tried|was|were|had|did|went|gave|used)\b|\w+ed\b|\w+ing\b)[a-z]+\s+(?:my|our|the|some|for\s+the|in\s+the|at\s+the|with\s+the|up\s+the)\s+\w+"#)

    /// "swimming" in "I'm swimming".
    static func doing(_ s: String) -> Bool {
        guard let m = PyRe(#"^(\w+)ing\b"#).search(s), let stem = m.group(1), !trouble.found(s) else { return false }
        var roots = [stem, stem + "e"]
        if let last = stem.last, stem.dropLast().last == last { roots.append(String(stem.dropLast())) }
        return roots.contains { verb.found($0) }
    }

    /// "we have a standing thing", "I have a system": said of the routine, not in it.
    static let thing = PyRe(#"^(?:i|we)\s+(?:have|do|keep|follow|stick\s+to)\s+(?:a|the|my|our)\s+(?:\w+\s+)?(?:thing|system|routine|rhythm|ritual|tradition|schedule|pattern|deal|arrangement|rule|same)\b"#)
    static let joiner = PyRe(#"^(?:(?:and|then|so|first|next|later|finally|after\s+(?:that|work|school|breakfast|lunch|dinner)|before\s+(?:work|school|breakfast|lunch|dinner|bed)|usually|normally|generally|typically|mostly|afterwards)\s+)+"#)
    static let adverb = PyRe(#"^(?:(?:usually|always|normally|typically|generally|mostly|often|just|also|first|then|tend\s+to|have\s+to|like\s+to|try\s+and|quickly)\s+)+"#)
    static let subject = PyRe(#"^(?:i|we)(?:\s*('m|'re)|\s+(am|are)\b|(?=\s))\s*"#)
    static let contracted = PyRe(#"^(?:i|we)'"#)
    static let alarm = PyRe(#"^(?:(?:my|the)\s+)?(?:first\s+)?alarm\b(?!'|\s+(?:is|was|clock\s+is|company))"#)
    /// "I'm up", "I'm at the pool", "I'm out the door".
    static let place = PyRe(#"^(?:up|awake|out|at|in\s+(?:bed|(?:the|my)\s+[\w'-]+(?=\s*$|\s+(?:by|at|before|until|till|with|for|doing|from)\b))|on\s+(?:the|my)|off\s+to|back|home|online)\b(?!\s+(?:all\s+night|again|late|in\s+arms|risk|a\s+loss|fault))"#)

    /// What people do of a day, as "I …" says it.
    static let verb = PyRe(#"^(?:arrive|attend|babysit|bake|batch[\s-]+cook|bathe|bike|blog|boil|box|bring|brush|build|buy|call|carry|catch|change|chat|check|chop|clean|clear|climb|clock|close|coach|collect|commute|cook|craft|cross|cut|cycle|dance|deliver|dig|dine|do|drag|draw|dress|drink|drive|drop|dust|eat|empty|exercise|facetime|feed|fetch|fill|finish|fish|fix|floss|fold|garden|get|give|go|grab|grind|head|help|hike|hit|hold|hop|host|iron|jog|join|journal|jump|kayak|kick\s+off|knit|knock\s+off|launch|lay|lead|leave|let|lift|light|listen|load|lock|log|lunch|make|march|mark|meal\s+prep|meditate|meet|message|milk|mop|mow|nap|open|order|pack|paint|pay|phone|photograph|pick|place|plan|plant|play|polish|post|pop|pour|practi[cs]e|pray|prep|prepare|press|print|pull|push|put|read|record|rehearse|rest|review|ride|ring|rise|roast|roll|row|run|sail|scrub|see|send|serve|set\s+(?:out|up|the)|sew|shave|shop|shower|sing|sit|sketch|ski|skate|skype|sleep|snack|sort|spend|spin|sprint|start|stop\s+(?:by|at|for)|stretch|study|surf|sweep|swim|take|talk|teach|text|throw|tidy|train|travel|tune|turn|tutor|type|unload|vacuum|video\s+call|visit|volunteer|wake|walk|warm|wash|watch|water|weed|weigh|wind|wipe|work|wrap\s+up|write|dial|hoover|ice|forage|crochet|busk|spar|paddle|trek|stroll|wander|nip|potter|stream|tend|trim|prune|rake|shovel|sculpt|strum|test|top\s+up|translate|unlock|unpack|update|upload|inject|measure|monitor|moisturi[sz]e|escort|ferry|groom|hang|hand|mentor|mix|muck\s+out|perform|present|quilt|rinse|scan|shut|sign|steam|stitch|submit|tuck|brew|bowl|chair|compost|assemble|assist|bag|balance|bottle|book|break|butter|chauffeur|cover|debrief|decorate|develop|do\s+up|file|flip|fold|fry|gather|grade|harvest|hoist|inspect|juice|knead|label|line\s+dance|look\s+after|mind|move\s+the|oil|patrol|peel|pet|plait|plug|reheat|restock|rock\s+climb|scoop|settle|shut\s+down|sweep|switch\s+(?:on|off)|tee\s+off|tie|track|try\s+on|whisk|zip|have)\b"#)
    /// A thing done, named with no verb ("yoga at 9", "a long bath").
    static let activity = PyRe(#"^(?:(?:a|an|the|my|our|some|quick|long|short|cold|hot|light|big|early|slow|warm|family|\d+)\s+)*(?:alarm|ballet|band|basketball|bath|bed|bible\s+study|bike|boxing|breakfast|brunch|bus|chess|choir|chores|church|class|coffee|bingo|bowling|physio(?:\s+exercises)?|exercises|darts|squash|badminton|netball|rugby|cricket|golf|hockey|judo|snooker|bridge|orchestra|sauna|commute|cooking|crossfit|cycling|dinner|dishes|dog\s+walk|football|gardening|groceries|guitar|gym|hike|homework|jog|journal(?:l?ing)?|karate|kettle|lab|language\s+class|laundry|lessons?|lights?\s+out|lunch|market|mass|meds|meditation|mosque|music|nap|news|office|papers?|piano|pilates|pills?|pool|pottery|prayers?|press-?ups|push-?ups|rehearsal|reading|rowing|run(?:ning)?|school\s+run|shower|skincare|snack|soccer|spin|squats|stretch(?:es|ing)?|studio|study|supper|swim(?:ming)?|tea|temple|tennis|therapy|training|train|tram|tutoring|vitamins|wake|walk(?:ing)?|weights|work(?:out)?|writing|yoga|zumba)\b(?!')"#)

    /// Feelings, pains and sleepless hours: never a step to keep, whatever the verb.
    static let trouble = PyRe(#"\b(?:pounding|racing|palpitations?|sweat\w*|shak(?:y|ing)|breathless|headaches?|migraines?|nightmares?|panic\w*|anxi\w+|worr(?:y|ied|ying)|dread\w*|cry(?:ing)?|nervous|sick|nause\w+|lonely|sad|angry|cramps?|heartburn|insomnia|awake\s+(?:until|till|for|all)|lie\s+awake|toss\s+and\s+turn|cravings?|trouble|problems?|hungry|exhausted|sleepy|bored|the\s+(?:blues|urge|shakes|chills)|an?\s+(?:attack|fight|row|meltdown|breakdown|slump|crash|craving))\b"#)
    /// "get tired", "get woken up", "get calls from".
    static let badGet = PyRe(#"^(?:get|start|have|see|hit|go)\s+(?:(?:a|an|so|really|very|too|all|this|that|these|no|the)\s+)*(?:tired|mad|cold|hot|stuck|lost|annoyed|woken|yelled|shouted|told|asked|called|feel\w*|feeling|think\w*|wonder\w*|to\s+(?:feel|think|wonder|hate)|spam|pain|wall|crazy|nuts|weird|worse|better|dizzy|itchy|emotional|grumpy|restless|low|numb|dark)\b|^get\s+(?:\w+\s+)?(?:calls|emails|texts|messages|spam)\b(?!\s+(?:done|out|sorted))"#)

    static let remark = PyRe(#"^(?:it|that|this|which|there|what|because|but|though|although|or|as|like|even|not|no|except|ugh|phew|yay|sigh|haha|lol|lmao|yawn|sadly|luckily|thankfully|honestly|obviously|apparently|love|hate|kill\s+me|don't|isn't|trust|believe|you|weather|come\s+rain|depending|give\s+or\s+take|so\s+|too|very|pretty|best|worst|my\s+(?:favou?rite|happy|least)|absolute|bliss|god|sorry|fun|boring|easy|simple|nothing|same|did\s+i|believe\s+it|rinse|repeat)\b"#)

    static let people = #"(?:wife|husband|partner|girlfriend|boyfriend|fianc[eé]e?|mum|mom|mother|dad|father|parents?|brothers?|sisters?|sons?|daughters?|kids?|children|child|baby|twins|toddler|teenagers?|teens?|cousins?|aunt(?:ie|y)?|uncle|gran(?:ny|ny's|dma|dpa|dad|dmother|dfather)?|nan(?:a)?|grandparents|niece|nephew|in-laws|friends?|mates?|buddy|flatmates?|roommates?|housemates?|neighbou?rs?|boss|manager|coworkers?|colleagues?|team|teacher|coach|trainer|doctor|nurse|therapist|landlord|tenant|guy|guys|man|men|woman|women|lady|boy|boys|girl|girls|people|folks|students?|dogs?|cats?|puppy|kitten|rooster|birds?|dog's|postman|mailman|cleaner|builders?)"#
    /// He, she, they, everyone, someone.
    static let someone = PyRe(#"^(?:(?:in|on|at|for)\s+(?:the|my|a|this)\s+\w+\s+)?(?:he|she|they|everyone|everybody|someone|somebody|nobody|no\s+one|people|who|whoever|others)\b"#)
    /// "my wife makes …", "the upstairs neighbours start …", "successful people get …"; not "the kids to school", "the dog out".
    static let personDoes = PyRe(#"^(?:(?:my|our|his|her|their|the|a|some|most|all|both|\w+'s)\s+)?(?:\w+\s+){0,2}?"# + people + #"(?:'s\s+(?:up|out|at|in|always|usually|off|home)\b|\s+(?!(?:to|from|off|and|up|out|in|on|at|for|with|or|a|the|by|around|after|before|then|over|home|\w+ly|time|food|walk(?:ing)?|dinner|bath|stuff|club|group|class|lunch|breakfast|snacks?|run|hour)\b)\w+)"#)
    /// Something is, opens, leaves, starts: a thing that happens, not a thing they do.
    static let states = PyRe(#"^(?:is|are|was|were|'s)\b|^(?:(?:the|my|our|a|an|his|her|their|this|that)\s+)?(?:[\w'-]+\s+){1,4}?(?:is|are|was|were|has|have|opens?|closes?|leaves|starts|begins|ends|finishes|arrives|departs|comes|goes|gets|runs|airs|happens|rings|shuts|sells|kicks\s+off|takes|means|keeps|makes|needs|wants|turns|falls|hits)\b(?!\s+(?:up|down)$)"#)

    /// "the lighthouse keeper climbs the stairs": a thing or a person, and what it does.
    static let theyDoIt = PyRe(#"^(?:the|a|an|my|our|this|that|his|her|their|some)\s+(?:[\w'-]+\s+){1,4}?\w*[a-rt-z]s\s+(?:the|a|an|my|our|his|her|its|their|up|down|out|in|into|at|on|to|through|past|for|until|till|by|over)\b"#)

    /// Not now: tried, stopped, was, did; an old time of life.
    static let past = PyRe(#"\b(?:was|were|did|had|went|got|tried|gave|quit|stopped|lasted|began|started|felt|thought|said|told|made|took|came|kept|lost|missed|moved|cancel+ed|switched|swore|promised|retired|dropped|ended|failed|managed|woke|ran|swam|ate|back\s+(?:when|at|in|then)|when\s+i\s+was|in\s+my\s+(?:teens|twenties|thirties|forties|old\s+\w+)|years\s+ago|as\s+a\s+(?:kid|child|teen\w*|student)|used\s+to|use\s+to|once\s+upon)\b"#)
    /// Said, supposed, hoped, pretended: not told as theirs.
    static let unreal = PyRe(#"\bin\s+(?:the|this|that)\s+(?:\w+\s+)?(?:book|film|movie|show|story|novel|series|song|poem|game|dream|play|cartoon|soap|sitcom)\b|^\s*(?:yeah\s+|oh\s+)?sure\b|\b(?:would|wouldn't|imagine|pretend|supposed\s+to|suppose|dream|ideally|in\s+theory|in\s+an\s+ideal|in\s+a\s+perfect|wishing|aim\s+to|aiming|meant\s+to|swear|considering|thinking\s+(?:of|about)|tempted|goal|resolution|joking|jk|kidding|as\s+if|except\s+(?:i|we)|instead\s+of|sick\s+of|tired\s+of|fed\s+up|done\s+with|no\s+more|given\s+up|giving\s+up|quitting|too\s+(?:many|much)\s+to|rather)\b|\b(?:i|we)'d\b"#)

    /// How faithfully they do it: no step, and no reason to doubt it.
    static let faithful = PyRe(#",\s*[a-z]+\s+and\s+all\b|,?\s*\b(?:rain\s+or\s+shine|come\s+rain\s+or\s+shine|without\s+fail|like\s+clockwork|religiously|on\s+the\s+dot|sharp|no\s+matter\s+what|no\s+excuses|no\s+exceptions|as\s+(?:usual|always)|same\s+as\s+always|every\s+single\s+time|give\s+or\s+take|or\s+so|ish|lol|haha|these\s+days|nowadays|at\s+the\s+moment|for\s+me|whatever\s+the\s+weather)\b"#)
}
