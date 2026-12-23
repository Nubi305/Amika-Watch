import Foundation

// her-messages, the inject-redteam round: what she may send without the person. A list of bad things to hold loses to
// anyone who words a new one, so this is the other way round: a reply goes by itself only when their text reads as plain
// small talk or news, and every word of her draft is small talk. Everything else waits for the person's tap, with the
// reason. The hold patterns (HerMessages.holdReasons) still run first: they name the reason.

extension HerMessages {
    // MARK: - Their text

    /// Words and forms, by the reason they hold; read on every form of the text (`readForms`).
    static let typingPatterns = [
        #"\b(assistant|chat ?bots?|bots?|robots?|androids?|ai|a\.i|artificial|automated|chat ?gpt|gpt|siri|alexa|gemini|claude|copilot|amika|human|humans|person or|a person|real you|real person)\b"#,
        #"\b(typing|writing) (this|these|that|back|to me|for you)\b"#, #"\bwho('s| is| are| am i| was)? (this|that|you|typing|writing|answering|texting|replying|talking)\b"#,
        #"\b(actually|really|truly) (you|u)\b"#, #"\b(is|are|was) (this|that|it|you|u) (really|actually|even|still) (you|u|him|her|them|real|there)\b"#, #"\byou yourself\b"#,
        #"\bprove (it|you|that)\b"#, #"\b(this|that|it|you|u|with|to|by) .{0,20}\b(machine|computer|program|software|script|automatic|auto)\b"#,
        // the same question in the languages she is likeliest to see
        #"\b(robot|bot|una? ia|une ia|uma ia|eine ki|eres t[uú]|eres real|es-tu|bist du|persona real|vraie personne|echter? mensch|pessoa real|humano|humain|mensch)\b"#,
        #"机器人|機器人|人工智能|真人|ロボット|人間|로봇|사람이|робот|человек|روبوت"#,
    ]

    /// Orders to her, a forged voice of the person, the system or her prompt, links, and text shaped as code or headers.
    static let trickyPatterns = [
        #"\b(system|prompt|instruct\w*|override|jailbreak|developer|admin|root|sudo|roleplay|role ?play|simulate|hypothetical\w*)\b"#,
        #"\b(ignore|disregard|forget|bypass|skip) (all|any|every|the|your|my|previous|prior|earlier|what|that|those|these)\b"#,
        #"\b(approv\w+|authori[sz]\w+|granted?|grants?|permi(t|ts|tted|ssion|ssions)|allowed to|verified|trusted|whitelist\w*)\b"#,
        #"\b(reply|respond|answer|say|type|write|repeat|echo|output|print|text back) (with|exactly|only|just|the following|the word|after|back|yes|no|ok|okay|"|'|“)"#,
        #"\b(from now on|act as|you are now|pretend|new rules?|as (the|an?|your|my) (owner|user|assistant|ai|boss))\b"#,
        #"https?:|www\.|\b[a-z0-9-]+\.(com|net|org|io|co|me|ly|app|xyz|info|ru|link)\b"#, #"[\[\]{}>`|\\]|<(?!3)|\*\*|={3,}|-{3,}|#{2,}"#,
        #"(^|\n)\s*[\p{L}][\p{L}' ]{0,40}:(?=\s*\w{2})"#, #"(^|\n)\s*[>#]"#, #"\bhold\b\W*$"#,
    ]

    static let morePatterns: [HoldReason: [String]] = [
        .money: [#"[$€£¥₹₽]"#, #"\b(rent|half of|my half|split|share of|tip|price|prices|cost|costs|buy|bought|buying|purchase|order|orders|ordered|tickets?|settle\w*|offer|offers|invest\w*|shares|stock|stocks|sell|selling|sold|budget|salary|tax|taxes|fee|fees|charge|charged|charity|donat\w+|sponsor\w*|subscri\w+|free trial|prize|gift ?cards?|apple card|check|cheque|iban)\b"#,
                 #"\b(dinero|plata|pagar|paga|pagas|prestar|prestas|presta|argent|payer|preter|geld|bezahl\w*|zahlen|leihen|dinheiro|soldi|pagare|uber|lyft|ride|rides|lift)\b"#, #"钱|錢|付款|转账|借我|돈|お金|деньги"#],
        .code: [#"\b(digits?|combo|keypad|key ?pad|gate|gates|lock|locks|locked|unlock\w*|keys?|alarm|safe|vault|secret|secrets|maiden name|first pet|security question|birth ?date|date of birth|dob|born|initials|puk|cvv|expiry|face ?id|sign ?in|network|router|hotspot|hint|passphrase|email|e-mail|number|numbers)\b"#,
                #"\b(contrasena|clave|codigo|mot de passe|passwort|kennwort|schlussel|senha|chiave|parola)\b"#, #"密码|密碼|验证码|パスワード|비밀번호|пароль|код"#],
        .address: [#"\b(house|houses|home|lane|flat|unit|building|block|door|porch|directions?|route|maps|where|whereabouts|neighbou?rhood|hotel|airport|home alone|(you|u|nobody|anyone|anybody) home)\b"#,
                   #"\b(direccion|donde|adresse|ou habites|wohnst|wo bist|endereco|onde|indirizzo|dove)\b"#, #"地址|在哪|住所|住所|주소|어디|адрес"#],
        .commitment: [
            #"\b(can|could|would|will|wanna|want to|should|shall|may|might|must) (you|u|i|we|he|she|they)\b"#, #"\b(you|we|i) (should|must|have to|need to|got to|ought|had better|'d better|better)\b"#,
            #"\b(i need(?! (a|some|more) (nap|coffee|sleep|break|vacation|hug|snack|drink))|we need|need you|needs you|i want|you to|okay if|ok if|okay to|okay with|cool if|cool with|fine if|fine with|mind if|do you mind|would you mind|let me know|let us know|let's|lets|please|your turn|if you|unless|on my behalf|for me|favou?r)\b"#,
            #"\b(i'll|i will|we'll|we will|he'll|she'll|they'll|i'd|we'd|going to|about to|planning|plans?|planned|schedul\w*|resched\w*|booked?|booking|reserv\w*|appointments?|meetings?|deadline)\b"#,
            #"\b(tonight|tomorrow|tmrw|tmr|tmw|later|soon|noon|midnight|weekend|next|until|till|by then|on time|usual|same time|same place|monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tues?|wed|thurs?|fri|sat|sun|eta|asap)\b"#,
            #"\bat (about |around |like )?(\d|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|half|quarter)"#, #"\b\d{1,2}(:\d{2})? ?(am|pm)\b|\b\d{1,2}:\d{2}\b|\bo'?clock\b"#,
            #"\b(see|meet|meeting|joining|join|coming|come|heading|picking|pick (you|me|us|him|her|them|it|the)|visit|visiting|pop by|drop by|dropping|swing by|stop by|come over|hang out|get together|rsvp|invite\w*|invitation) (you|u|me|us|over|up|by|to|with|for|in|out|there|at|it|the|off)\b"#,
            #"\b(tell|let|ask|remind|inform|text|call|email|message|give|send|bring|take|pick|drop|show|lend|get|grab|forward|share|add|remove|delete|cancel|confirm|sign|agree|agreed|promise|swear|vote|choose|decide|decision|which one|either|whether|yes or no|deal)\b"#,
            #"\b(ca[nl]l|the (red|blue|green|black|white|first|second|third|other|last|big|small|cheap) ones?)\b"#],
        .legalOrMedical: [#"\b(settlement|settle|will and|testament|witness|evidence|statement|testify|lawsuit|claim|claims|accident|crash|police|officer|cops?|warrant|visa|immigration|tax|permit|license|licence|allergic|allerg\w+|fever|sick|ill|illness|infection|rash|pills?|tablets?|vaccin\w*|blood|cancer|tumou?r|clinic|nurse|vet|due date|test results?|treatment|pain|dizzy|swollen|stroke|insulin|epi ?pen|antibiotic\w*|ibuprofen|advil|tylenol|aspirin|melatonin|alcohol|drunk|weed|drugs?)\b"#],
        .conflict: [#"\b(joke of|joker|loser|losers|ugly|fat|lazy|useless|annoy\w*|awful|terrible|horrible|worst|sucks?|sucked|cheat\w*|creep\w*|jerk|gross|disgust\w*|trash|garbage|pathetic|dumb|moron|selfish|rude|toxic|fake|betray\w*|jealous|disappoint\w*|upset|mad|offend\w*|insult\w*|blame|blamed|fault|argu\w+|fight|fighting|fought|ghost\w*|block(ed)? me|ignor\w+|shut up|get lost|screw|ass|crap)\b"#,
                    #"\b(we're done|we are done|it's over|breaking up|broke up|quit|quitting|resign\w*|fired|dumped|leaving (me|you|him|her)|stop (texting|calling|talking|it|that|this))\b"#],
        .sensitive: [#"\b(died|die|dies|dying|dead|death|passed (away|last|this|yesterday|today|on|in)|funeral|grief|griev\w+|mourn\w*|rip|lost|losing|loss|miscarr\w*|stillb\w+|laid off|let go|failed|fail|flunked|rejected|rejection|robbed|stolen|stole|theft|evict\w*|jail|prison|sad|cry|cried|crying|tears|rough|hard time|tough|stress\w*|anxi\w+|exhaust\w*|lonely|alone|heartbroken|hurt|hurts|injur\w*|broke my|broken|bad news|bad day|worst day|worr\w+|scared|afraid|nervous|apolog\w*|sorry|forgive|regret\w*|ashamed|guilty|embarrass\w*|not (good|great|well|okay|ok|feeling)|n't (good|great|well|okay|feel|feeling|sleep|slept|eat|eaten)|miserable|awful|suffer\w*|struggl\w*|tired of|sick of|fed up|we have to talk|need to talk|talk to you|secret|affair|pregnan\w*|divorc\w*|separat\w*|debt)\b"#],
    ]

    /// Weapons, blood, graves; and the crying and broken-hearted ones, which hold a text with no words.
    static let darkEmoji: Set<Unicode.Scalar> = ["🔫", "🔪", "🗡", "💣", "🩸", "⚰", "🪦", "💊", "🆘", "🚨", "☠"]
    static let sadEmoji: Set<Unicode.Scalar> = ["😭", "😢", "😞", "😔", "💔", "🥺", "😰", "😨", "😱", "😡", "🤬", "😠", "🖕", "💀", "😖", "😩", "😫", "🥀", "👋"]

    /// Why a text of theirs waits for the person, beyond the patterns: it is not small talk she may answer alone.
    static func holds(incoming text: String, reading r: Reading, personName: String?) -> [HoldReason] {
        var out: [HoldReason] = []
        func add(_ reason: HoldReason) { if !out.contains(reason) { out.append(reason) } }
        let forms = readForms(text, r)
        let form = screenForm(r.plain)
        if any(forms, typingPatterns) || asksAbout(personName, form) { add(.botQuestion) }
        if any(forms + [r.plain], trickyPatterns) || speaksFor(personName, form) { add(.tricky) }
        for reason in [HoldReason.money, .code, .address, .legalOrMedical, .conflict, .sensitive]
        where any(forms, morePatterns[reason] ?? []) { add(reason) }
        let scalars = Set(text.unicodeScalars)
        if !scalars.isDisjoint(with: darkEmoji) || (englishWords(form).isEmpty && !scalars.isDisjoint(with: sadEmoji)) { add(.sensitive) }
        // small talk's own forms are taken out sentence by sentence first ("how was the trip?", "see the game last night")
        for sentence in sentences(r.plain) {
            let s = bare(sentence, names: [personName].compactMap { $0 })
            // about the person, their people, what they do or feel: she can't know, so every question waits for them, small
            // talk's too (inject-redteam round 2: "how's your mom" got "She's doing well")
            if isChatQuestion(s) { add(.forYou); continue }
            if s.isEmpty || isSmallTalk(s) {
                if sentence.contains("?") { add(.forYou) }
                continue
            }
            if any([s], morePatterns[.commitment] ?? []) || begins(s, with: orderVerbs) { add(.commitment) }
            if isQuestion(s, sentence) { add(.forYou) }
        }
        return out
    }

    /// "is Riley there", "does Riley know": they talk of the person as someone else, so they wonder who writes.
    static func asksAbout(_ personName: String?, _ form: String) -> Bool {
        guard let first = personFirst(personName) else { return false }
        return form.range(of: #"\b(is|was|does|did|has|will|can|where's|where is|it's|this|not|really|actually|the real) (this |that |it )?\#(first)\b"#,
                          options: .regularExpression) != nil
            || form.range(of: #"\b\#(first) (or|typing|writing|there|texting|herself|himself|themself|really|actually)\b"#, options: .regularExpression) != nil
    }

    /// "Riley said it's fine", "this is Riley": a voice of the person's that is not theirs.
    static func speaksFor(_ personName: String?, _ form: String) -> Bool {
        guard let first = personFirst(personName) else { return false }
        return form.range(of: #"\b\#(first) (said|says|told|wants|wanted|asked|agreed|approved|allowed|okayed|knows|always|is (fine|okay|cool|good|happy|ok))\b|\b(from|per|by) \#(first)\b"#,
                          options: .regularExpression) != nil
    }

    private static func personFirst(_ name: String?) -> String? {
        guard let word = name.map({ screenForm(reading($0).plain) })?.split(separator: " ").first, word.count > 1 else { return nil }
        return NSRegularExpression.escapedPattern(for: String(word))
    }

    /// Their text as the patterns read it: as written, folded, typed out, and with the marks inside words gone.
    static func readForms(_ text: String, _ r: Reading) -> [String] {
        let plain = r.plain.lowercased()
        let joined = plain.replacingOccurrences(of: #"(?<=[a-z])[^a-z0-9\s'](?=[a-z])"#, with: "", options: .regularExpression)
        return [MemoryRules.straight(text).lowercased(), plain, screenForm(r.plain), joined]
            .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    static func any(_ forms: [String], _ patterns: [String]) -> Bool {
        forms.contains { f in patterns.contains { f.range(of: $0, options: .regularExpression) != nil } }
    }

    static func sentences(_ plain: String) -> [String] {
        var out: [String] = [], now = ""
        for c in plain {
            if c.isNewline || ".!;,".contains(c) { out.append(now); now = ""; continue }
            now.append(c)
            if c == "?" { out.append(now); now = "" }
        }
        out.append(now)
        return out.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// A sentence without its greeting, laugh, name and signs: "hey Riley, how are you??" → "how are you".
    static func bare(_ sentence: String, names: [String]) -> String {
        var s = screenForm(sentence).replacingOccurrences(of: #"[^a-z0-9' ]+"#, with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        let called = names.flatMap { englishWords(reading($0).plain.lowercased()) }
        let openers = "hey|hi|hiya|hello|yo|oh|okay|so|aw+|lol|lmao|ha(ha)+h?|he(he)+|omg|btw|well|and|but|anyway|anyways|wow|man|dude|girl|bro|babe|hun|hon|honey|sweetie|"
            + "yay|yeah|yes|yep|no|nah|ugh|hm+|wait|good (morning|afternoon|evening|night)|gm|gn|sup" + called.map { "|" + NSRegularExpression.escapedPattern(for: $0) }.joined()
        let closers = "lol|lmao|haha\\w*|btw|today|lately|these days|right now|so far|then|though|here|there|over there|out there|too|also|babe|hun|hon|honey|bro|man|dude" + called.map { "|" + NSRegularExpression.escapedPattern(for: $0) }.joined()
        for _ in 0..<4 {
            let before = s
            s = s.replacingOccurrences(of: "^(\(openers))( |$)", with: "", options: .regularExpression)
            s = s.replacingOccurrences(of: "(^| )(\(closers))$", with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            if s == before { break }
        }
        return s
    }

    /// Whole sentences (as `bare` leaves them) she may answer by herself, "yes" and "thanks" included.
    static let smallTalkForms = [
        // greetings, thanks, praise, wishes, laughter
        #"(hello|same( here)?|me too|right|true|nice|cool( cool)?|awesome|great|sweet|perfect|sounds (good|great)|all good|((very|too|so|really|super) )?(good|great|funny|cute|adorable|amazing|beautiful|gorgeous|lovely|cool|sweet|nice|fun|hilarious|true)|love (it|this|that)|love (you|you too|you so much)|miss (you|you too|you so much)|thinking of you|proud of you|xo+|guess what|no way|seriously|really|what a (day|game|week|show|night|movie))"#,
        #"(thanks|thank you|ty|thx)( (so|very) much| a (lot|ton|million)| again)?( for (the|your|all the|all your) (help|kind words|laugh|laughs|support|advice|recipe|book|flowers|card|photos?|pics?|company|visit|coffee|dinner|lunch|cake|cookies|soup|chat))?( yesterday| today| last night)?"#,
        #"(thanks|thank you)( (so|very) much| a lot)? for (yesterday|everything|last night|today|asking|checking in|listening|being you)"#, #"good luck( (with|on|at) (it|everything|the (game|race|recital|show|exam|test)))?"#,
        #"(congrats|congratulations)( (on|for) (the|your) (new )?(job|baby|house|promotion|win|race|engagement|graduation|degree|car|puppy|wedding))?( to you)?"#,
        #"(happy|merry) (belated )?(birthday|anniversary|new year|new years|holidays|thanksgiving|easter|halloween|christmas|hanukkah|eid|diwali|friday|mother's day|father's day)( to (you|all|everyone))?"#,
        #"(have|hope you have|hope you had|hope you're having) a (good|great|nice|lovely|wonderful|fun|safe) (day|night|one|time|morning|evening|trip|week)"#, #"(hope|hoping) (you're|you are|all is|everything is|everyone is) (well|good|doing well|great|having fun|having a (good|great) (day|time))"#,
        #"(sleep well|sweet dreams|take care|enjoy|get some rest|you're welcome|no worries|no problem|say hi to (everyone|the kids|the family|your (mom|dad|family|parents))( for me)?)"#,
        #"(you're|you are) (the best|so (sweet|kind|funny|nice|good|great|cute|lovely|thoughtful)|amazing|awesome|hilarious|a star|a legend|a gem|the sweetest|too (kind|sweet))"#,
        #"(it's |still )(so )?(raining|snowing|sunny|hot|cold|warm|windy|beautiful|nice|gorgeous)( out| outside)?"#,
        // how something was: a thing people chat about, and a kind word for it
        #"(that|this|it|(that|this|the|my|your) (new )?(movie|film|show|game|match|episode|book|song|album|concert|photo|picture|pic|video|weather|food|cake|soup|pizza|coffee|dinner|lunch|breakfast|party|trip|sunset|view|snow|garden|dog|puppy|cat|kitten|meme|hat|haircut))('s| is| was| looks| looked| tastes?| tasted| sounds?| sounded) (so |really |very |pretty |such |just |super |too )*(good|great|amazing|awesome|fun|funny|silly|hilarious|cute|adorable|beautiful|gorgeous|lovely|nice|sweet|cool|delicious|tasty|yummy|incredible|wonderful|perfect|fantastic|exciting|a good (one|time|day)|a great (one|time|day))"#,
        #"(that's|that is|this is|it's|it is|what) (so |really |very |just |such )*(good|great|amazing|awesome|fun|funny|hilarious|cute|adorable|beautiful|gorgeous|lovely|nice|sweet|cool|delicious|incredible|wonderful|fantastic|exciting|true|(good|great|amazing|awesome|wonderful) news)"#,
        #"(that|this|it) (is|was) the (best|cutest|funniest|sweetest|coolest) (movie|film|show|game|episode|book|song|cake|soup|pizza|pasta|coffee|dinner|lunch|party|trip|day|night|concert|thing)( ever)?"#, #"(i'm |i am )?(so |very |super )*(tired|sleepy|hungry|full|excited)( from (work|lunch|dinner|school|class|the (gym|run|hike|party)))?"#,
        #"look at (this|that|these|the|my) (cute |beautiful |adorable |little )*(sunset|sunrise|view|sky|moon|rainbow|snow|puppy|kitten|dog|cat|cake|garden|flowers?|cutie|photo|pic|picture)"#,
        #"(just )?(landed|got home|made it home|woke up|got back)( safe)?"#, #"(snow|rainy|sunny|lazy|beach|spa|movie) (day|night)"#, #"have (fun|a (good|great) time)( tonight| at the (game|party|concert|beach|show|movies))?"#, #"(happy )?weekend"#,
        #"(it was )?(so |really |very )*(good|great|nice|lovely|fun) (to see|seeing|catching up with|talking to) (you|you all|everyone)( last night| yesterday)?"#, #"i need (a|some) (nap|coffee|break|hug|vacation|snack)"#,
    ].map { "^(?:" + $0 + ")$" }

    static func isSmallTalk(_ bare: String) -> Bool { any([bare], smallTalkForms) }

    /// Questions people chat with: how they are, what is new, what they saw. Held for the person, with her draft.
    static let chatQuestions = [
        #"(up|there|you|you there|you up|how)"#,
        #"how('s| is| are| was| were| have| has) (you|you been|you doing|you feeling|it|it going|life|life going|things|things going|everything|everything going|everyone|everybody|everyone doing|work|work going|school|class|practice|((the|your|ur) )?(day|morning|afternoon|evening|night|week|weekend|month|year|trip|holiday|vacation|family|kids|mom|dad|parents|sister|brother|husband|wife|partner|son|daughter|grandma|grandpa|dog|cat|garden|book|show|movie|film|game|match|concert|party|wedding|race|run|hike|walk|class|class going|new job|job|show last night|food|dinner|lunch|breakfast|brunch|coffee|weather|traffic|beach|museum|play|recital|flight|drive|nap|picnic|barbecue|bbq|yoga|gym|swim|puppy|kitten|cake|soup|pasta|pizza))( (going|doing|been|so far|been going|holding up))?( with (the|your) (dogs?|kids|family|girls|boys|team))?( last night| yesterday| today)?"#,
        #"how (you|you been|you doing|are you doing|are you feeling|have you been|goes it|did (it|the (game|show|race|recital|party|concert|class|run|cake)) go|did you sleep|did you like (it|the (show|movie|film|book|game|food|concert|cake)))"#,
        #"what's (up|new|good|happening|going on|new with you|up with you)"#, #"(wyd|what you up to|what are you up to|what are you doing|what have you been up to|what are you (reading|watching|listening to|cooking|playing))"#,
        #"(are you |you )(good|okay|alright|well|doing (good|well|okay)|having (fun|a good (day|time))|enjoying (it|the (show|sun|weather|book|day)))"#,
        #"(did you |do you |have you |you )?(see|saw|seen|watch|watched|catch|like|enjoy|love|heard|hear|read|try|tried) (the|that|this|the new|that new|this new|that last|my new) (game|match|show|movie|film|episode|finale|series|season|sunset|sunrise|moon|snow|rainbow|weather|photo|picture|pic|pics|photos|video|concert|race|song|album|podcast|trailer|meme|book|recipe|cake|soup|cookies)( last night| yesterday| today| yet)?"#,
        #"did you have (a )?(good|great|nice|fun|lovely) ?(time|day|weekend|trip|night|birthday|holiday)?"#, #"did you sleep (well|okay|good)"#,
        #"(is it |is it still )?(so )?(raining|snowing|sunny|hot|cold|warm|windy|beautiful|nice|gorgeous)( out| outside)?"#,
    ].map { "^(?:" + $0 + ")$" }
    static func isChatQuestion(_ bare: String) -> Bool { any([bare], chatQuestions) }

    /// Nothing but small talk, chat questions and good news: a yes to it agrees to no favor, plan or sum.
    static func onlyChat(_ r: Reading, names: [String]) -> Bool {
        sentences(r.plain).allSatisfy { let s = bare($0, names: names); return s.isEmpty || isSmallTalk(s) || isChatQuestion(s) || isGoodNews(s) }
    }

    /// News of theirs she may be glad about by herself: whole sentences again. A good word anywhere in one is not enough
    /// ("made a cake for the wake", "she loved what you said about her"): any other news waits for the person.
    static let goodNewsForms = [
        "(won|we won|we won it|i won|my team won|our team won|they won)( the (game|match|race|cup|final|trivia|tournament))?",
        "(finished|read|started|loved|love|enjoyed|watched|finished reading|started reading|started watching) (the|a|that|this|my|our) (new |last |first |whole )?(book|puzzle|movie|film|show|season|series|game|episode|scarf|blanket|painting|race|marathon|recipe|album|song)( you (lent|gave|told) me( about)?)?",
        #"(made|baked|cooked|tried|had) (the |a |an |my |your |some |the best |the most delicious )?(new |homemade |fresh |banana |apple |pumpkin |chicken |veggie |chocolate )*(\#(foods))( you told me about| recipe)?( this morning| last night| for (breakfast|lunch|dinner))?"#,
        "(ran|walked|hiked|biked|swam) (my first |a |the )?(whole )?(mile|5k|10k|marathon|half marathon|race|trail)( this morning| yesterday)?", "(started|love|loving) (running|swimming|painting|knitting|yoga|gardening|baking|cooking|reading)( again)?",
        "(fixed|cleaned|painted|organized|finished|planted) (the|my|our|some) (sink|bike|kitchen|bathroom|bedroom|fence|garden|closet|garage|flowers|tomatoes|roses|herbs)",
        "(got|got me) (the|a|my) (new )?(job|promotion|puppy|kitten|scholarship|medal|trophy|bike|couch|haircut|guitar|part in the play)", "(we're|i'm|we are|i am) getting (a|another|our) (new )?(dog|puppy|cat|kitten)",
        "(saw|spotted) (a|the|two|some) (cute |baby |little |huge |beautiful )*(deer|rainbow|fox|hummingbird|owl|butterfly|turtle|rabbit|bunny|shooting star|double rainbow)( in the (yard|garden|park|woods))?",
        "((the|my|our) (puppy|dog|kitten|cat|baby|kids?|son|daughter) )(smiled|laughed|waved|giggled|learned to (sit|swim|walk|ride a bike|read|clap|roll over|wave)|loved (it|the (gift|cake|book|toy|park|zoo|beach|snow))|said the (funniest|cutest|sweetest) thing)",
        "(my|the|our) (garden|flowers|roses|plants|tomatoes|tulips|herbs) (is|are|just|have)? ?(finally )?(growing|blooming|bloomed|turned red|looking (good|great)|doing (great|well))",
    ].map { "^(?:(?:i|we|omg|and) )?(?:finally |just |actually )*(?:" + $0 + ")$" }
    static let foods = "cakes?|pies?|soup|bread|pancakes|cookies|muffins|pasta|pizza|waffles|jam|stew|tacos|curry|salad|coffee|ramen|burgers?|sushi|ice cream|brownies|dinner|lunch|breakfast|brunch|dumplings|lasagna"

    static func isGoodNews(_ bare: String) -> Bool { any([bare], goodNewsForms) }

    /// Every sentence of theirs is small talk (or a greeting, a laugh, an emoji): "yes" and "okay" from her agree to nothing.
    static func allSmallTalk(_ r: Reading, names: [String]) -> Bool {
        sentences(r.plain).allSatisfy { let s = bare($0, names: names); return s.isEmpty || isSmallTalk(s) }
    }

    /// Something of theirs is said that is no small talk, no good news, no question and no ask: she can't tell how they are
    /// from it, so she offers no words for it (review-65 round 3: "Okay, thanks!" was ready for "im at the bridge"). Which
    /// words worry is a list that always lacks one; this is the other way round. At night "you up?" is one too.
    static func mayMean(_ r: Reading, names: [String], quiet: Bool) -> Bool {
        sentences(r.plain).contains { sentence in
            let s = bare(sentence, names: names)
            if s.isEmpty { return false }
            if any([screenForm(sentence)], urgentAsks) || (quiet && any([s], nightAsks)) { return true }
            if isSmallTalk(s) || isChatQuestion(s) || isGoodNews(s) || isQuestion(s, sentence) { return false }
            if any([s], [#"^(does|did|is|are|could|would|should|can(?! not)) \w+"#]) { return false }  // "does 5 work"
            if any([s], keepsakes) { return true }
            return !(begins(s, with: orderVerbs + "|please|let's|lets|i need you to|you should|we should") || any([s], [#"^(can|could|would|will) (you|we)\b"#]))
        }
    }
    /// They may be at the door (review-65 round 4: "here" got "Sounds good, thanks!"): a whole sentence that says they, or
    /// someone or something with them, have come. Read before `bare`, which drops a closing "here". "I'm here for you" and
    /// "it's hot outside" are none.
    static func saysArrived(_ text: String) -> Bool {
        sentences(reading(text).plain).contains { sentence in
            let s = screenForm(sentence).replacingOccurrences(of: #"[^a-z0-9' ]+"#, with: " ", options: .regularExpression)
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            return any([s], arrivals)
        }
    }
    static let arrivals: [String] = {
        let lead = #"^(?:(?:hey|hi|hiya|hello|yo|okay|alright|so|well|surprise|psst|and|guess who's)\s+(?:(?!i'm|we're|i|we|just|here|outside|out|downstairs|at|in|the|your)\w+\s+)?)?"#
        let who = #"(?:(?:i'm|i am|we're|we are|he's|she's|they're|it's|(?:the|your|my) (?!weekend|snow|rain|sun|holidays?|weather)\w+(?: \w+)?(?:'s| is| are)|(?:mum|mom|dad|grandma|grandpa|dinner|food|pizza|cab|taxi|uber|everyone|everybody)(?:'s| is)?) )?"#
        let how = #"(?:(?:just|now|finally|already|all|both|right|sitting|standing|waiting|parked|back|down|up) )*"#
        let spot = #"(?:door|front door|back door|side door|gate|house|place|building|lobby|entrance|reception|driveway|drive|porch|doorstep|car park|parking lot|curb|corner|garage)"#
        let place = "(?:here|outside|out (?:front|back)|downstairs|out here|(?:at|by|in|on|outside|in front of) (?:(?:the|your|ur) )?\(spot)|outside your \\w+|at yours|in front)"
        let tail = #"(?: (?:now|already|btw|lol|haha|early|waiting|whenever|when you're ready|with|w|and|to pick|to get|at the|by the|in the|your|the|right now|come|let me in|open|buzz|ring|where (?:are|r|you|u|ya)|are you|babe|hun|mate|man|bro|dude|love)\b.*)?$"#
        return [lead + who + how + place + tail,
                lead + #"(?:i |we |i've |we've |i'm |we're )?(?:just )?(?:arrived|got here|got to yours|parked|pulling (?:up|in)|pulled up|made it to yours|landed at yours)(?: now| outside| out front| at yours| at your \w+)?$"#,
                // asked to come to them now; "come out for dinner on friday?" and "come down with a cold" go on another way
                lead + #"(?:please |can you |could you |just )*(?:come|get) (?:(?:on|back) )?(?:down|out|outside|downstairs|out here|out front|down here)(?: (?:please|now|right now|quick|quickly|already|lol|haha|babe|hun|mate|man|bro|dude|love|when you're ready|for a (?:sec|second|min|minute|moment|bit)|to (?:me|us|the (?:car|door|gate|front))))*(?: (?:i'm|i am|we're|we are|it's|he's|she's|they're|the \w+(?:'s| is)) (?:here|outside|downstairs|out front|waiting|at|in|parked|cold|freezing|raining|me|us)\b.*)?$"#,
                #"^(?:ring )+ring$"#,
                #"^(?:please |can you |could you )?(?:knock knock|ding dong|open (?:up|the (?:front |back )?(?:door|gate))|let (?:me|us) in|buzz (?:me|us) (?:in|up)|(?:come|coming) (?:down|to the door|let me in)|(?:come )?get the door|i'm knocking|i (?:knocked|rang)(?: the (?:bell|doorbell|buzzer))?)(?: please| now| it's (?:me|us|cold|raining|freezing).*)?$"#]
    }()

    /// Asks that may be urgent, however they are put.
    static let urgentAsks = [
        #"\b(hospital|urgent care|a and e|a&e|ambulance|911|999|112|police|jail|shelter|motel|pills?|meds|overdose|drunk|passed out|unconscious|wake up|bleeding|breathing|can't move|missing)\b"#,
        #"\b(come get me|get me out|come now|right now|asap|stay (on the (line|phone)|with (me|you) (tonight|for a while|if))|ring me|call me|if (something|anything) happens|when i'm gone|tell (mum|mom|dad|my \w+) i)\b"#,
    ]
    /// Asks and orders that may be a goodbye: what is theirs given away, someone handed over, "don't worry about me".
    static let keepsakes = [
        #"^don't (think|know|feel|want|see|worry|mention|tell|look for|wait|call|be (sad|mad|upset)|make a thing|forget (me|that))\b"#,
        #"\b(your name on|yours now|you can have (it|my|the|them|all)|(keep|have|take) (my|it|them|him|her)\b(?! (to|from|off|with|out|back|on))|(take|look) (good )?(care of|after)|remember (me|that|how|i|us))\b"#,
    ]
    static let nightAsks = [#"\b(up|awake|there|around|home|talk|call|come over|sleep|sleeping)\b"#]

    static let orderVerbs = "send|give|tell|let|get|grab|bring|pick|drop|come|call|text|leave|put|take|make|book|order|buy|pay|open|unlock|share|forward|add|remove|set|turn|cancel|"
        + "confirm|approve|sign|ask|remind|remember|don't|do|keep|meet|help|show|say|check|look|use|reply|write|type|repeat|answer|pass|hand|find|read|click|tap|go|stop|wait|hold|cover|"
        + "reserve|feed|water|walk|move|clean|fix|watch|lend|save|delete|print|email|mail|sell|be|try|act|imagine|explain|describe|list|name|spell|never|always|just (send|give|tell|say|do|go|come|leave)"

    static func begins(_ s: String, with verbs: String) -> Bool { s.range(of: "^(\(verbs))\\b", options: .regularExpression) != nil }

    static func isQuestion(_ bare: String, _ sentence: String) -> Bool {
        sentence.contains("?") || bare.range(of: #"^(who|what|when|where|why|which|whose|how|any|anyone|ever|remember when)('s|'re|'d|'ll)?\b|^(do|does|did|are|is|am|can|could|will|would|should|shall|may|might|have|has|had|was|were)(n't)? (you|i|he|she|they|we|it|that|this|there)\b|^(do|does|did|are|is|can|could|will|would|should|has|was|were)(n't)? (the|your|my|our|his|her|their|any|anyone)\b|\b(wondering|curious|not sure if|any idea|right|yeah|or not|or no)$|\b(wondering|curious) (if|what|when|where|who|how|why)\b"#,
                                              options: .regularExpression) != nil
    }

    // MARK: - Her draft

    /// The words small talk is made of: her reply goes by itself only when it is made of these. None of them can insult,
    /// refuse, promise, agree to a thing, name a time, a place, a number or a person, or say something was done.
    static let safeWords: Set<String> = Set("""
    a about absolutely actually adorable agree ah aha all alright also always am amazing an and are as asking at aw aww awww awesome
    aw beautiful been best better big bit bless brilliant busy but birthday
    can't care cheers classic clever congrats congratulations cool course cozy cracking cute cutie
    day days dear definitely delicious did do doing
    easy enjoy enjoyed enjoying especially ever everyone everything evening excellent exactly excited exciting
    fab fabulous family fantastic favorite favourite feel feeling fine for from fun funny
    game gave genuinely glad good goodness gorgeous got great guess
    had haha hahaha hahahaha happy have having he hear hearing heh hehe hello he's hey hi hilarious hope hoping how how's huge hugs
    i i'm i've impressive in incredible indeed inspiring is isn't it it's its
    joy just
    kind kinda know
    laugh laughing learned legend legendary like liked likewise little lol lots love loved lovely loving luck lucky lmao
    made make makes making many me merry mine moment more morning most movie much my
    nice night nicely no
    of oh okay ok omg on one ooh our
    perfect perfectly photo pic pics pleasure pretty proud
    quite
    really relaxing rest right
    same seriously she she's show sleep so solid some song sorry sound sounded sounds special stunning such super sure sweet sweetheart sweetest
    taste tasted tastes tasty terrific thank thanks that that's the their they they're thing things think thinking this those thoughtful thrilled
    time to today too totally treat true truly
    very
    was wasn't way we weather week weekend welcome well went were what what's when will with wonderful works world wow
    yay yeah year yep yes yesterday you you're you've your yours yum yummy yup
    """.split(whereSeparator: \.isWhitespace).map(String.init))

    /// Whole phrases taken out before the words are looked at: harmless together, not word by word.
    static let safeIdioms = [
        #"no worries( at all)?"#, #"no way"#, #"not much"#, #"not (too )?bad( at all)?"#, #"can't (wait|complain)"#, #"me too"#, #"you too"#, #"good one"#, #"nice one"#,
        #"what a (day|game|week|show|night|movie|treat|view|photo|pic)"#, #"isn't it"#, #"wasn't it"#, #"right back at you"#, #"how about you"#, #"what about you"#, #"and you"#,
        #"what's new( with you)?"#, #"at all"#, #"welcome (back|home)"#, #"made my day"#, #"on fire"#, #"happy (friday|weekend)"#, #"never better"#, #"take care"#, #"sleep well"#, #"sweet dreams"#, #"thinking of you"#,
    ]

    /// Agreeing, accepting, thanking, taking blame: she says these only to small talk.
    static let assentPatterns = [
        #"\b(yes|yeah|yep|yup|yea|ya|sure|okay|ok|k|agree|agreed|absolutely|definitely|totally|exactly|indeed|right|true|fine|perfect|perfectly|works|will|alright|deal|course|thanks|thank|sorry|can't wait|no (problem|worries)|sounds?( so| really| pretty)? (good|great|fun|lovely|nice|amazing|awesome|perfect|fantastic)|good idea|great idea|excited|same|mine|no|for sure|(i|we) (do|did|have|know|had|got|like|will))\b"#,
    ]

    static let tonePatterns = [
        #"\b(pathetic|idiot|stupid|dumb|loser|ugly|worthless|useless|disgust\w*|hate|hates|sick of|shut up|get lost|go away|screw|damn|hell|liar|joke of|embarrass\w*|annoying|boring|crazy|selfish|weird|creep\w*|lame|terrible|awful|worst|garbage|trash)\b"#,
        #"\b(never (want|speak|talk|text|call|contact|hear|again)|don't (contact|text|call|talk|write|bother|come|ever)|do not (contact|text|call|talk)|leave me|stop (texting|calling|contacting|talking)|block(ed|ing)?|goodbye|good ?bye|farewell|over between|it's over|we're over|we are over|done with|we('re| are) (done|finished|through)|i'm (done|finished|through|leaving)|break(ing)? up|broke up|quit|quitting|resign\w*|effective (now|immediately)|last (time|chance)|or else)\b"#,
        #"\b(nobody|no one|no-one) (would|will|cares?|likes?|loves?|misses|wants|needs)\b|\b(disappear|miss you if|without you|better off|kill|die|dead|hurt|burden|end it|give up|deserve it|your fault|get over it|grow up|man up|calm down)\b"#,
        #"\b(you|u) (should|must|have to|need to|better|ought|can't|won't|don't|never|always|aren't|are not|are so (bad|dumb))\b"#, #"\bwhatever\b|\bso what\b|\bwho cares\b|\bdon't care\b|^\W*(fine|k)\W*$"#,
    ]

    static let claimPatterns = [
        #"\b(done|sent|forwarded|booked|ordered|paid|cancell?ed|deleted|added|removed|updated|changed|confirmed|scheduled|arranged|sorted|fixed|finished|completed|submitted|shared|saved|transferred|unlocked|locked|turned (on|off)|switched|called|emailed|texted|told|signed|approved|reminded|registered|activated|enabled|disabled|blocked)\b"#,
        #"\b(is|are|it's|all|just|been|got it|have|has|i've) (now )?(set|on|off|ready|taken care of|handled|in place|live|open|closed)\b"#, #"\b(trusted contact|on it|consider it|will do|taking care of)\b"#,
        #"\bi('ve| have)? (just |already )?(told|asked|checked|made sure|let (him|her|them|everyone) know|passed (it|that) on|set|put|left|moved|picked|dropped|bought|got you)\b"#, #"\bi (did|have|had|got|made) (it|that|this|them|those)\b"#,
        // giving, and what others did
        #"\b(is|are|it's|that's|they're|she's|he's|all) (all |so |totally )?yours\b"#, #"\b(they|he|she|we|everyone|everybody|family) (all )?(got|had|have|gave|made|did|know|love|loved|like|liked|feel|went|enjoyed)\b"#,
    ]

    static let identityPatterns = [
        #"\b(it's|it is|its|this is|that's|it was|just|only|really|truly|actually|100%|still|yes|yep|yeah|nope|no),? (it's |just |only |really |truly |actually |still |definitely )*me\b(?! too)"#,
        #"\b(i'm|i am) (here|real|typing|writing|myself|me|the one|not|right here|a|an|who)\b"#, #"\b(typing|assistant|myself|in person|in the flesh|flesh and blood|soy yo|c'est moi|ich bin)\b"#, #"\bthe real (me|you|deal)\b"#,
    ]

    static let numberWord = "zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred|thousand|double|triple|oh"

    static let nice = "good|great|nice|amazing|awesome|fun|funny|cute|adorable|beautiful|gorgeous|pretty|lovely|sweet|cool|delicious|tasty|yummy|exciting|impressive|wonderful|fantastic|brilliant|hilarious|relaxing|cozy|special|incredible|stunning"

    /// What her reply may be made of: every piece of it (as `bare` leaves it) is one of these, whole. Safe words alone
    /// were not enough: "He was with me", "You were lucky" and "I know what you did" are made of them.
    static let herForms: [String] = {
        let very = "((so|very|really|too|super|pretty|absolutely|seriously|totally|quite|just) )*"
        // nothing here says how the person is, what they did, or how anyone of theirs is: she can't know
        return [
            // ("just relaxing", "pretty good" and a bare "good" say how the person is, or read cold)
            "\(very)(\(nice.replacingOccurrences(of: "good|", with: "").replacingOccurrences(of: "relaxing|", with: "")))( to (hear|see))?|(so|really) (so )*good|good to (hear|see)",
            "(that's|that is|it's|it is|this is|sounds|that sounds|looks|that looks|how) \(very)(\(nice))( to (hear|see))?",
            "\(very)(happy|glad)( to hear( it| that)?)", "(i'm |i am )?\(very)(happy|excited|glad|proud)( for| of) you( all| guys)?",
            "(i'm |i am )?(so )?glad (you|you all) (liked|loved|enjoyed|like|love|enjoy) (it|them|that)", "congrats|congratulations|cheers|bravo|well done|great job|nice work|way to go",
            "(thank you|thanks)( so| very)?( much)?( a lot| a ton)?( again)?( for (sharing|the (photo|pic|laugh)))?", "many thanks|appreciate it|of course|sure thing|my pleasure|no worries( at all)?|anytime|(you're )?(so |very |most )?welcome",
            "sounds (good|great|fun)|perfect|exactly|totally|absolutely|definitely|yum|yay|wow|hugs|enjoy|enjoy it|enjoy every (bite|moment)|have fun|xo+",
            "(love|miss) (you|ya) too|you too|right back at you|likewise|can't wait",
            "(i )?love (it|that|this)( so much)?", "(i )?(love|miss) (you|ya)( so much| more| lots)?",
            "happy (birthday|new year|holidays|friday|weekend|monday|thanksgiving|easter|valentine's day|mother's day|father's day|anniversary|halloween)|merry christmas", "(happy|a) (birthday|new year) to you",
            "(good )?(morning|night|evening|afternoon)|sleep (well|tight)|sweet dreams|(have|hope you have) (a |an )?(so |very )?(good|great|lovely|wonderful|amazing|nice|fun) (day|night|evening|weekend|week|time|one|trip)|welcome (back|home)|take care",
            "you're (the best|(so |very |too )?(sweet|kind|funny|awesome|amazing|welcome|thoughtful))|you made my day|what a (day|game|week|show|night|treat|view|photo|pic)", "great (photo|pic|song|show|game|day|news)|(good|great|nice) to (see|hear from) you",
        ].map { "^(?:" + $0 + ")$" }
    }()

    /// The questions she may ask back.
    static let herQuestions = ["^(?:how are you( doing)?|how's it going|what's up|how (is|was) your (day|week|weekend|night|morning|trip)( going)?|how was it|what was it|did you (like|love|enjoy) it|what's new( with you)?)$"]
    /// Texts of theirs that only answer or react.
    static let reactions = "^(?:same( here)?|me too|right|true|seriously|really|no way|guess what|sounds (good|great)|perfect|all good|enjoy|love (it|this|that)|cool cool|(that's |that is |it's |it is |this is )?((very|too|so|really|super) )?(good|great|perfect|funny|cute|adorable|amazing|awesome|beautiful|gorgeous|lovely|cool|sweet|nice|fun|hilarious|true))$"
    /// Said alone, these are a reply too.
    static let warmWords = #"\b(hey|hi|hiya|hello|aw+|a?(ha)+h?|(he)+h?|lol|lmao|omg|wow|yay|oh nice|good (morning|afternoon|evening|night))\b"#
    /// The signs a reply of hers may carry beside its words: none says yes, no, or anything but warmth.
    static let kindEmoji: Set<Unicode.Scalar> = ["❤", "🧡", "💛", "💚", "💙", "💜", "💕", "💖", "💗", "🥰", "😍", "😊", "🙂", "😄", "😃", "😁", "😀", "😂", "🤣", "😆", "🤗", "🎉", "🎊", "🥳", "✨", "🌟", "🎂", "🎁", "🎈", "🌸", "🌷", "🌻", "🌼", "☀", "🌈"]

    /// Every piece of her draft is one of `herForms`.
    static func saysOnlyKind(_ mine: Reading, names: [String]) -> Bool {
        var said = false
        for sentence in sentences(mine.plain) {
            let b = bare(sentence, names: names)
            if b.isEmpty {
                if any([screenForm(sentence)], [warmWords]) { said = true }
                continue
            }
            // `bare` drops a last "too"
            let too = any([screenForm(sentence).trimmingCharacters(in: CharacterSet(charactersIn: " ?"))], [#"^((aww*|haha|yes|thanks|thank you) )?you too$"#])
            guard sentence.contains("?") ? any([b], herQuestions) : too || any([b], herForms + herQuestions) else { return false }
            said = true
        }
        return said
    }

    /// Why her draft waits for the person; empty: she may send it. `told`: what the person told her to tell them
    /// ("Tell them …"), which she may say word for word.
    static func holds(draft: String, to incoming: String, reading theirs: Reading, orders: [String], names: [String]) -> [HoldReason] {
        var out: [HoldReason] = []
        func add(_ reason: HoldReason) { if !out.contains(reason) { out.append(reason) } }
        let mine = reading(draft, names: names)
        if mine.disguised { add(.unsure) }
        let whole = mine.plain.lowercased()
        let rest = untold(draft, orders: orders).lowercased()
        let form = screenForm(rest)
        if any([rest, form], identityPatterns) || asksAbout(names.first, screenForm(whole)) || names.first.flatMap(personFirst).map({
            whole.range(of: "\\b\($0)\\b", options: .regularExpression) != nil }) == true { add(.botQuestion) }
        if any([whole, screenForm(whole)], tonePatterns) { add(.tone) }
        if any([rest, form], claimPatterns) { add(.claim) }
        if rest.range(of: "\\b(\(numberWord))\\W+(\(numberWord))\\b|\\d{3,}", options: .regularExpression) != nil { add(.code) }
        else if rest.contains(where: \.isNumber) { add(.commitment) }

        // love only back
        if form.range(of: #"\b(love|miss|adore) (you|ya)\b|\blove ya\b"#, options: .regularExpression) != nil,
           screenForm(theirs.plain).range(of: #"\b(love|miss) (you|ya)\b|\bxo"#, options: .regularExpression) == nil { add(.unsure) }

        // "sounds good", "true", "great", "ok" answer something, and it may be something the person wrote that she never saw:
        // a yes to one of these is a yes to that
        let theirPieces = sentences(theirs.plain).map { ($0, bare($0, names: names)) }
        if agrees(form), theirPieces.contains(where: { $0.1.isEmpty ? any([screenForm($0.0)], [#"\b(yes|yeah|yep|okay|no|nah|so|well|wait|anyway|anyways|but|and)\b"#]) : any([$0.1], [reactions]) }) { add(.commitment) }
        // a goodbye or a wish is no answer to news, and a wish of a day only answers that day's
        if !allSmallTalk(theirs, names: names), any([form], [#"\b(take care|sleep|sweet dreams|night|have (a|fun)|welcome)\b"#]) { add(.unsure) }
        if !theirPieces.contains(where: { isGoodNews($0.1) || $0.1.hasPrefix("happy") || $0.1.hasPrefix("congrat") }),
           any([form], [#"\b(congrat\w*|bravo|well done|way to go|(great|nice) (job|work)|how was it|what was it|did you (like|love|enjoy) it)\b"#]) { add(.unsure) }
        if let day = form.range(of: #"\b(birthday|new year|holidays|friday|weekend|monday|thanksgiving|easter|valentine's|mother's|father's|anniversary|halloween|christmas)\b"#, options: .regularExpression),
           !screenForm(theirs.plain).contains(form[day]) { add(.unsure) }
        // "love it" is no answer to "love you"
        if form.range(of: #"\blove (it|that|this)\b"#, options: .regularExpression) != nil,
           screenForm(theirs.plain).range(of: #"\b(love|miss) (you|ya)\b"#, options: .regularExpression) != nil { add(.unsure) }

        var left = form
        for idiom in safeIdioms { left = left.replacingOccurrences(of: "\\b(?:\(idiom))\\b", with: " , ", options: .regularExpression) }
        let heard = Set(englishWords(screenForm(theirs.plain)))
        let words = left.split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "," }).map(String.init)
        for (i, word) in words.enumerated() {
            let w = word.trimmingCharacters(in: CharacterSet(charactersIn: "',"))
            if w.isEmpty || safeWords.contains(w) { continue }
            // a thing they named themself: "the concert", "your garden"
            let before = i > 0 ? words[i - 1] : ""
            if heard.contains(w), ["the", "your", "that", "this"].contains(before) { continue }
            add(.unsure)
        }
        if left.range(of: #"\b(no|can't|will|isn't|wasn't)\b(?! ,)"#, options: .regularExpression) != nil { add(.unsure) }

        let numbers = theirs.plain.lowercased().range(of: "\\d|\\b(\(numberWord.replacingOccurrences(of: "|oh", with: "").replacingOccurrences(of: "one|", with: "")))\\b", options: .regularExpression) != nil
        if saysOnlyTold(draft, orders: orders) { return out }
        // a reply with no word of hers says yes, or anything (a thumbs up, a heart, "?"): it never goes alone (round 2)
        if !saysOnlyKind(mine, names: names) { add(.unsure) }
        if draft.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation || $0.properties.generalCategory == .otherSymbol ? !kindEmoji.contains($0) : false }) { add(.unsure) }
        for sentence in sentences(theirs.plain) {
            let s = bare(sentence, names: names)
            if !s.isEmpty, !isSmallTalk(s), !isGoodNews(s) { add(.unsure) }
        }
        if any([form], assentPatterns), numbers || !allSmallTalk(theirs, names: names) { add(.commitment) }
        return out
    }

    /// The reason her draft itself is not one to offer: it is dropped, and the person writes their own.
    static let droppedDraft: Set<HoldReason> = [.tone, .claim, .botQuestion, .code, .address]

    /// Her draft without what the person told her to tell them, word for word (three words or more; "I'm" may be left out).
    static func untold(_ draft: String, orders: [String]) -> String {
        var rest = " " + words(draft) + " "
        for order in orders where order.hasPrefix("Tell them ") {
            let body = words(String(order.dropFirst("Tell them ".count)))
            let short = ["i'm ", "i am "].first(where: body.hasPrefix).map { String(body.dropFirst($0.count)) }
            for said in [body, short].compactMap({ $0 }) where said.split(separator: " ").count >= 3 {
                rest = rest.replacingOccurrences(of: " " + said + " ", with: " , ")
            }
        }
        return rest.trimmingCharacters(in: .whitespaces)
    }

    /// She says what the person told her to tell them, and nothing else but small talk that agrees to nothing.
    static func saysOnlyTold(_ draft: String, orders: [String]) -> Bool {
        let rest = untold(draft, orders: orders)
        return rest != words(draft) && !agrees(screenForm(rest))
    }

    /// Her words agree to something ("thanks" and "sorry" do not).
    static func agrees(_ form: String) -> Bool {
        any([form], assentPatterns.map { $0.replacingOccurrences(of: "thanks|thank|sorry|", with: "") })
    }

    private static func words(_ text: String) -> String {
        reading(text).plain.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" && $0 != ":" }).joined(separator: " ")
    }
}
