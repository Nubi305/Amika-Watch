// What a question asks (memory.py's block "what a question asks"; memory-max, 2026-12-23): its topic, so "What do I do for a
// living?" finds "I drive buses"; the person it is about, by name or by what they are to them; its days; and which of two
// notes holds now, so an older word on a thing is given with its day when a later one is given too.

import Foundation

extension MemoryRules {
    // MARK: topics

    /// One side of a line of topics.txt: single words by their stems, more words as they stand, patterns.
    struct Terms {
        let stems: Set<String>
        let phrases: [String]
        let rules: [PyRegex]

        init(_ cell: String) {
            let found = cell.components(separatedBy: ", ").map { Py.strip($0) }.filter { !$0.isEmpty }
            let plain = found.filter { !$0.hasPrefix("~") }
            stems = Set(plain.filter { !$0.contains(" ") }.map { MemoryRules.stem($0) })
            phrases = plain.filter { $0.contains(" ") }.map { " \($0) " }
            rules = found.filter { $0.hasPrefix("~") }.map { PyRegex(String($0.dropFirst()), ignoreCase: true) }
        }

        func hits(_ text: String, _ words: PlainWords) -> Bool {
            !stems.isDisjoint(with: words.held) || phrases.contains { Py.contains(words.plain, $0) } || rules.contains { $0.test(text) }
        }
    }

    /// topics.txt, the words of a question and of a note for each topic. A file that cannot be read is no topics.
    static let topics: [(name: String, asked: Terms, said: Terms)] = {
        guard let url = resourceURL("topics"), let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            let row = line.hasPrefix("#") ? [] : String(line).components(separatedBy: " | ")
            return row.count == 3 ? ("#" + Py.strip(row[0]), Terms(row[1]), Terms(row[2])) : nil
        }
    }()

    /// The words of a text as they stand, one space around each, and the stems of all of them, small words too.
    struct PlainWords {
        let plain: String
        let held: Set<String>

        init(_ text: String) {
            let found = lowerWords.finditer(straight(text).pyLower).map { $0.group(0) ?? "" }
            plain = " \(found.joined(separator: " ")) "
            held = Set(found.map { stem($0) })
        }
    }

    /// The topics a question of theirs asks about.
    static func topicsAsked(_ message: String) -> Set<String> {
        let words = PlainWords(message)
        return Set(topics.filter { $0.asked.hits(message, words) }.map(\.name))
    }

    // MARK: people

    /// The people known by what they do, or are to them, beside `relation`.
    private static let moreRoles = """
        plumber|electrician|builder|vet|dentist|landlady|physio|physiotherapist|midwife|counsellor|counselor|\
        supervisor|mechanic|hairdresser|barber|cleaner|gardener|solicitor|lawyer|accountant|tutor|instructor|\
        conductor|surgeon|nurse|postman|postie|milkman|roofer|decorator|joiner|carpenter|plasterer|locksmith|\
        nanny|childminder|babysitter|tenant|lodger|caretaker|vicar|priest|optician|gp|consultant|trainer|\
        headteacher|headmaster|headmistress|godmother|godfather|godson|goddaughter|stepson|stepdaughter|\
        stepsister|stepbrother|fiance|fiancee|auntie|aunty|mother-in-law|father-in-law|sister-in-law|\
        brother-in-law|apprentice|intern|assistant|chef|baker|butcher|farmer|florist|tailor|pharmacist|osteopath|\
        chiropractor|podiatrist|hygienist|social worker|carer|choirmaster
        """
    private static let relations = relation.replacingOccurrences(of: "\\ ", with: " ").split(separator: "|").map(String.init)
    private static let roles = relations + moreRoles.split(separator: "|").map(String.init)
    private static let role = roles.sorted { $0.count > $1.count }.map { PyRegex.escape($0) }.joined(separator: "|")
    private static let roleSet = Set(roles)
    private static func lastStem(_ words: String) -> String { stem(Py.split(words).last ?? "") }
    static let roleStems = Set(roles.map { lastStem($0) })
    static let kinStems = Set(relations.map { lastStem($0) })
        .subtracting(["doctor", "therapist", "coach", "teacher", "landlord", "lead"].map { stem($0) })
    private static let roleNames: [(rule: PyRegex, role: Int, name: Int)] = [
        (PyRegex(#"\b(?i:("# + role + #"))(?:'s\s+(?i:called|named)|\s+(?i:is|was)(?:\s+(?i:called|named))?|'s\s+name\s+(?i:is)|'s|\s*,|\s*\()?\s+("# + nameWord + #"(?:\s+[A-Z][a-z'\-]+)?)"#), 1, 2),
        (PyRegex(#"\b(?i:("# + role + #"))\b[^.?!]{0,60}?\b(?i:he|she|they)(?:'s|'re|\s+(?i:is|are))\s+(?i:called|named)\s+("# + nameWord + #"(?:\s+[A-Z][a-z'\-]+)?)"#), 1, 2),
        (PyRegex(#"\b("# + nameWord + #")(?:\s*,\s*|\s*\(\s*|\s+)(?:(?i:that's|who's|who\s+is|he's|she's|is|was)\s+)?(?:(?i:my|our|the|a|an)\s+)(?:(?i:new|old|lovely|big|little|older|younger)\s+)?(?i:("# + role + #"))\b(?!')"#), 2, 1),
        (PyRegex(#"\b("# + nameWord + #")\s*,\s*(?i:("# + role + #"))\b(?!')"#), 2, 1),
        (PyRegex(#"\b("# + nameWord + #")'s\s+(?i:my|our|the)\s+(?:(?i:new|old|lovely|big|little|older|younger)\s+)?(?i:("# + role + #"))\b(?!')"#), 2, 1),
        // "miss pelham, that's Wren's teacher": after what they are called by, a name in small letters is one
        (PyRegex(#"\b(?i:(?:miss|mr|mrs|ms|dr)\.?\s+([a-z][\w-]+))\s*,\s*(?i:that's|who's|who\s+is|he's|she's)\s+(?:(?i:my|our|the|a|an)|[A-Z][\w-]+'s)\s+(?i:("# + role + #"))\b(?!')"#), 2, 1),
        (PyRegex(#"\b("# + nameWord + #")\b[^.?!,]{0,50},\s*(?i:my|our|the)\s+(?i:("# + role + #"))\b(?=\s*(?:(?i:that\s+is|he\s+is|she\s+is|btw))?\s*(?:[.,!?)]|$))"#), 2, 1),
    ]
    /// A word of their own.
    static let firstPerson = PyRegex(#"\b(?:i|i'm|i've|i'll|i'd|im|ive|me|my|mine|myself|we|we're|we've|we'll|our|ours|us)\b"#, ignoreCase: true)
    static let mySomeone = PyRegex(#"\b(?:my|our)\s+(?:(?:little|big|older|younger|old|new|lovely|best|ex)\s+)?(?:"# + role + #")\b(?:\s+[A-Z][\w-]+)?"#, ignoreCase: true)
    static let someoneByRole = PyRegex(#"\b(?:"# + role + #"|granddad|grandad|gran|nan|nana)\b"#, ignoreCase: true)
    /// "Posy's birthday is 3 April": a name nobody listed opens it, with a thing only someone has.
    static let opensWith = PyRegex(#"^\W*(?!(?i:they|it)\b)(?!(?i:that|there|what|who|he|she|here|let|how|when|where|everything|everyone|everybody|nothing|something|someone|nobody|work|dinner|lunch|tea|today|tomorrow|tonight|weather|traffic|car|house|boiler|head|life|washing|dog|cat|kettle|phone|laptop|internet|wifi|oven|bus|train|alarm|roof|door|heating|fridge|shower|school|bike|van|telly|back|knee|summer|winter|spring|autumn|christmas|easter)'s)[A-Z][\w-]+(?:'s\s+(?:\w+ing|\w+ed|been|gone|given|taken|left|quit|lost|broken|bought|found)\b|'s\s+(?:(?:new|old|big)\s+)?(?:birthday|exam|appointment|operation|surgery|wedding|party|job|car|house|flat|mum|mam|dad|sister|brother|scared|afraid|allergic|volunteering|training|studying|learning|pregnant|expecting|moving|leaving|retiring|got\s+(?:the|an?|his|her|their)\b)|\s+(?:turns|lives|works|likes|loves|hates|wants|moved|said|says|told|thinks|got\s+(?:an?|the|his|her|their|promoted|engaged|married))\b)"#)
    /// "gave Marguerite my key", "took Posy up the lighthouse": who did it is them.
    static let impliedMe = PyRegex(#"^\W*(?:(?:so|and|just|finally|oh|then)\s+)*(?:gave|took|got|made|went|saw|met|told|rang|phoned|texted|had|picked|bought|lent|walked|helped|paid|fixed|drove|finished|started|found|lost|left|put|sent|booked|visited|dropped|ran|played|cooked|watched|sold)\b(?!\s+(?:is|was|called)\b)"#, ignoreCase: true)
    /// "my dentist's on 14 April" is an appointment of theirs.
    static let seenThere = PyRegex(#"(?<=\bmy )(?:dentist|doctor|gp|vet|optician|physio|hygienist|hairdresser|barber|osteopath|chiropractor|podiatrist|midwife|consultant)\b(?!'s\s+(?:a|called|name)\b)"#, ignoreCase: true)
    /// "thea's putting 200 a month away": a given name in small letters, that is no other word.
    static let smallName = PyRegex(#"^\W*(?:(?:so|and|oh|but)\s+)*([a-z][\w-]+)'s\b"#, ignoreCase: true)
    static let alsoAWord = Set("""
        basil daisy dale dean drew gene ginger glen heath heather holly iris ivy jade jay lily max miles olive pearl prince princess \
        reed robin ruby sage sandy sunny victor violet
        """.split(separator: " ").map(String.init))
    /// "it's Wren's birthday on the 5th": a thing only someone has, and whose it is.
    static let thingOf = PyRegex(#"\b(?!(?:car|van|bike|motorbike|house|flat|dog|cat|boat|boss|it|that|there|what|who|he|she|here|let|how|when|where|today|tomorrow|tonight|yesterday|week|month|year|summer|winter|spring|autumn|weekend|everyone|everybody|someone|somebody|nobody|one|else|work|school|company|world|day)'s)([a-z][\w-]+)'s\s+(?:(?!(?:a|an|the|my|our|not|no|got|in|on|at)\b)[\w-]+\s+)?(?:birthday|exam|appointment|operation|surgery|wedding|baby|car|bike|house|flat|storage\s+unit|mot)\b"#, ignoreCase: true)
    /// Comes first of the people.
    static let theirLove = PyRegex(#"\bis (?:his|her|their) (?:partner|husband|wife|girlfriend|boyfriend|spouse|fianc[eé]e?)\b"#, ignoreCase: true)
    /// "vet put him on the scales" is of him.
    static let seenBy = PyRegex(#"^\W*(?:(?:so|and|the)\s+)*(?:vet|doctor|doc|gp|nurse|dentist|midwife|groomer|teacher)\b(?!')"#, ignoreCase: true)
    static let andMe = PyRegex(#"\b[A-Z][\w-]+\s+and\s+(?:i|me)\b|\b(?:me|i)\s+and\b"#, ignoreCase: true)
    static let placed = PyRegex(#"\b(?:i|we)(?:'m|'re|\s+am|\s+are)?\s+(?:(?:now|still|just)\s+)?(?:work(?:ing)?|live|living)\s+(?:at|in|on|for|with|above)\b"#, ignoreCase: true)
    static let weWord = PyRegex(#"\b(?:we|we're|we've|we'll|us|our)\b"#, ignoreCase: true)
    static let himOrHer = PyRegex(#"\b(?:him|her|she|he)\b"#, ignoreCase: true)
    static let doneSaid = PyRegex(#"\b(?:done|finished|over|complete(?:d)?|sorted)\b"#, ignoreCase: true)
    static let calledName = PyRegex(#"\b(?:called|named)\s+([A-Z][\w-]+)"#)
    /// How a later note says a thing is another way now, beside `news`: for good, put right, or a new one of it.
    static let forGood = PyRegex(#"\b(?:for\s+good|no\s+\w+ing\b(?=\s+(?:for|until|till|this))|no\s+more|as\s+of\s+(?:today|now|this|next))\b"#, ignoreCase: true)
    static let putsRight = PyRegex(#"^\W*(?:(?:oh|no|ah)\W+)*(?:wait|sorry|oops|scratch\s+that|i\s+meant?)\b|\bnot\s+(?:at\s+)?\d"#, ignoreCase: true)
    static let newNow = PyRegex(#"\b(?:gave|given|left)\b[^.?!]*\b(?:my|the|our)\b|\b(?:i'm|we're|i\s+am|we\s+are|im)\s+(?:going|off|staying|flying|driving)\s+to\b|\b(?:got|bought|picked\s+up|found|chose|booked)\s+(?:a|an|myself|ourselves|another)\b|\ba\s+new\b|\b(?:sold|scrap(?:ped)?)\b"#, ignoreCase: true)
    static let ofThem = PyRegex(#"\W*(?:(?:and|oh|so|btw|by\s+the\s+way)\W+)?(?:he|she|they|his|her|their)(?:'s|'re|'ve|'ll|'d)?\b"#, ignoreCase: true)
    /// "What night do I sing?": not looked for.
    static let slotAsked = PyRegex(#"\b(?:what|which)\s+(?:night|day|days|nights|evening|morning|afternoon|time|date|month|weekday)s?\b"#, ignoreCase: true)
    /// "... when I'm not at work?": less than what is asked.
    static let whenPart = PyRegex(#"\b(?:when|while|if|after|before)\s+(?:i|i'm|im|i've|we|we're)\b[^?.!,]*"#, ignoreCase: true)
    static let whoAsked = PyRegex(#"\b(?:who(?:'s|\s+is|\s+was|\s+are)?|called|name)\b"#, ignoreCase: true)
    /// "What's the latest with Sal?", "How's my aunt doing?": the newest word on someone.
    static let latestAsked = PyRegex(#"\b(?:latest|the\s+state\s+of|last|lately|recent(?:ly)?|any\s+news|news|new\s+with|how(?:'s|\s+is|\s+are|\s+has|\s+did)|heard\s+(?:from|about)|(?<!get\s)(?<!getting\s)up\s+to|getting\s+on|(?:going\s+on|happen(?:ing|ed)|the\s+story)\s+(?:with|to)|did\s+i\s+(?:say|tell|mention))\b"#, ignoreCase: true)
    static let tellMe = PyRegex(#"^\W*(?:(?:hey|ok|okay|so|amika|please)\W+)*(?:tell|remind)\s+me\s+(?:again\s+)?(?:what|who|when|where|which|how|about|everything|all)\b"#, ignoreCase: true)
    static let thisWeek = PyRegex(#"\bthis\s+week\b(?!\s*end)|\brest\s+of\s+the\s+week\b"#, ignoreCase: true)
    static let nextWeek = PyRegex(#"\bnext\s+week\b(?!\s*end)"#, ignoreCase: true)
    static let weekendAsked = PyRegex(#"\b(next\s+)?(?:(?:this|the|at|over\s+the)\s+)?weekend\b"#, ignoreCase: true)
    static let nextMonth = PyRegex(#"\bnext\s+month\b"#, ignoreCase: true)
    static let thisMonth = PyRegex(#"\bthis\s+month\b"#, ignoreCase: true)
    static let inMonth = PyRegex(#"\b(?:in|for|during|this|next)\s+(january|february|march|april|may|june|july|august|september|october|november|december)\b"#, ignoreCase: true)
    static let todayAsked = PyRegex(#"\b(?:today|tonight|this\s+(?:morning|afternoon|evening))\b"#, ignoreCase: true)
    /// "What's on tomorrow?", "Am I busy on Friday?": the day is what is asked, not a word beside it.
    static let dayAsked = PyRegex(#"\b(?:who(?:'s|\s+is|\s+am\s+i|\s+are)|what(?:'s|\s+is|\s+have|\s+do|\s+are|\s+am)|anything|am\s+i|are\s+we|do\s+i|do\s+we|have\s+i|have\s+we|got|plans?|busy|free|on)\b"#, ignoreCase: true)
    static let nextQuestion = PyRegex(#"\?\s+|,?\s+(?:and|also|plus)\s+(?=(?:what|which|when|where|who|how|do|does|did|is|are|am|have|has|can)\b)"#, ignoreCase: true)
    static let allAboutMe = PyRegex(#"\b(?:what|everything|all|anything|tell\s+me)\b[^.?!]{0,30}\b(?:know|remember|learn(?:ed|t)?|got)\s+(?:about|on)\s+me\b"#, ignoreCase: true)
    static let holidays = Set("easter christmas xmas halloween diwali eid ramadan hanukkah passover hogmanay thanksgiving valentine valentines".split(separator: " ").map { stem(String($0)) })
    static let latestWords = stems("latest last lately recent recently news heard hear happening happened happen doing get getting story mention mentioned say said tell told keeping holding hold keep feeling feel these days")
    static let placedStems = stems("work works working live lives living home job new now flat house street road")
    static let pronounMinutes = 180.0
    static let capitals = PyRegex(#"\b[A-Z]{2,5}s?\b"#)
    /// "Wren's teacher" is whoever a note says that is, not Wren.
    static let roleOf = PyRegex(#"\b(?!(?i:what|who|where|when|how|it|that|there|here)'s)([A-Z][\w-]+)'s\s+(?:(?i:new|old)\s+)?(?i:("# + role + #"))\b(?!')"#)
    static let titleStems = Set(["mr", "mrs", "ms", "dr"].map { stem($0) })  // "Mrs Bell" is not Mrs Hale
    /// "Who's Pim?": the note that says what someone is to them; "Where does my gran live?": the one that names a place.
    static let whoIsAsked = PyRegex(#"^\W*(?i:(?:(?:hey|ok|okay|so|remind\s+me|amika)\W+)*who(?:'s|\s+is|\s+was)?)\s+[A-Z][\w-]+(?i:\s+is|\s+was|\W*$|\s+to\s+me)"#)
    static let whereAsked = PyRegex(#"\bwhere\b|\bwhich\s+(?:town|city|village|place|street)\b"#, ignoreCase: true)
    static let placeNamed = PyRegex(#"\b(?:in|at|on|to|into|from|near|of|by)\s+(?:the\s+)?(?!(?:Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day|(?:January|February|March|April|May|June|July|August|September|October|November|December|Christmas|Easter)\b)[A-Z][a-z]"#)
    /// On these one thing is true at a time: the later note is how it is now.
    static let oneTrue: Set<String> = ["#bedroom", "#commute", "#hours"]
    /// Topics on which many things are true at once: a later note on one does not make an older one old.
    static let manyTrue: Set<String> = ["#allergy", "#dislike", "#like", "#food", "#fear", "#hobby", "#health", "#pet", "#dog", "#cat", "#sibling",
                                        "#child", "#herb", "#medicine", "#learning", "#debt", "#present", "#language", "#travel", "#weight", "#back"]
    /// "The baths are shut till winter": what a later note ends is what the older one says they do there.
    static let endedSaid = PyRegex(#"\b(?:shut|shuts|closed|closing|shutting|folded|gone\s+bust|cancelled|canceled|scrapped|packed\s+(?:it\s+)?in|disbanded|no\s+longer|stopped)\b"#, ignoreCase: true)
    static let moneySaid = PyRegex(#"[£$€]\s?\d|\b\d[\d,.]*\s*(?:quid|pounds?|euros?|dollars?|grand|k)\b"#, ignoreCase: true)
    static let howMuchAsked = PyRegex(#"\bhow\s+much\b|\b(?:cost|costs|costing|price)\b"#, ignoreCase: true)
    static let noTrace = PyRegex(#"\b(?:not\s+a\s+(?:trace|sign)\s+of|no\s+(?:sign|trace)\s+of|no\s+more|cured\s+of|rid\s+of|over)\s+(?:that|the|her|his|my|their)\s+([\w-]+)"#, ignoreCase: true)
    static let anHour = PyRegex(#"\b(?:at|to|till|until|for)\s+(?:about\s+)?(?:\d|half|quarter|noon|midday)"#, ignoreCase: true)
    static let theThing = PyRegex(#"\bthe\s+([\w-]+)"#, ignoreCase: true)
    static let putThere = PyRegex(#"\b(?:in|at|on|under|behind|inside|by|with|borrowed|lent|moved|took)\b"#, ignoreCase: true)
    static let leftNow = PyRegex(#"\b(?:chucked|ditched|binned|jacked\s+in|packed\s+in|quit|left)\b"#, ignoreCase: true)
    static let aNew = PyRegex(#"^\W*new\b"#, ignoreCase: true)
    static let rareIn = 5  // a word in at most this many notes says which thing a note is of
    static let answers = 1.4  // how much better a note fits when it has the kind of answer asked for

    /// memory.py `_differ`: whether two notes give another day, or another number: "thursdays" and "25 metres" are two
    /// kinds of thing.
    static func differ(_ was: Set<String>, _ now: Set<String>) -> Bool {
        func isNumber(_ v: String) -> Bool { v.allSatisfy { $0.isASCII && $0.isNumber } }
        let days = was.filter { !isNumber($0) }, later = now.filter { !isNumber($0) }
        let count = was.subtracting(days), then = now.subtracting(later)
        return (!days.isEmpty && !later.isEmpty && days != later) || (!count.isEmpty && !then.isEmpty && count != then)
    }
    /// What a friend would say first, asked what they know of someone: one note of each, the newest, in this order.
    static let aboutMeTopics = ["#job", "#home", "#partner", "#pet", "#child", "#sibling", "#travel", "#hobby", "#exercise", "#allergy", "#like", "#project"]
    static let strongShare = 0.6  // of the best fit: what answers a question about as well as the best
    static let maxStrong = 5
    static let near = 1e-9  // two sums of the same words in another order are equal
    static let changedAmong = 48  // the notes that fit best, looked through for one a later one changed: each against each
    static let compared = 24  // the notes that fit best, compared for an older word beside a later one

    private static let possessive = PyRegex("'s$")
    static func ownless(_ word: String) -> String { possessive.sub(word, "") }
    private static let titles: Set<String> = ["Mr", "Mrs", "Ms", "Miss", "Dr"]

    /// memory.py `names_of_roles`: (what they are, their name) for each person a note names by both, by their stems:
    /// "aunt Philippa's got shingles": (aunt, philippa).
    static func namesOfRoles(_ text: String) -> [(role: String, name: String)] {
        var found: [(role: String, name: String)] = []
        for (rule, role, name) in roleNames {
            for m in rule.finditer(text) {
                let called = Py.split(m.group(name) ?? "").filter { word in
                    var plain = word[...]
                    while plain.last == "." { plain.removeLast() }
                    return !titles.contains(String(plain))
                }
                guard let first = called.first, !notAName.contains(first), !roleSet.contains(ownless(first.pyLower)) else { continue }
                let pair = (role: lastStem((m.group(role) ?? "").pyLower), name: stem(first))
                if !found.contains(where: { $0 == pair }) { found.append(pair) }
            }
        }
        return found
    }

    private static func isCapital(_ word: String) -> Bool { word.unicodeScalars.first?.properties.isUppercase ?? false }

    /// memory.py `is_anothers`: whether a note speaks of someone else only: "Ines turns 36 on the 19th", "my sister's got a
    /// red estate". Not one with a word of their own in it ("Ines and I ..."), nor one that names nobody.
    static func isAnothers(_ text: String) -> Bool {
        let said = straight(text)
        let own = mySomeone.sub(said, " ")
        if firstPerson.test(own) { return false }
        if own != said || someoneByRole.test(own) { return true }
        // a capital inside a sentence may be a place or a day: only a given name counts, or who opens it with a thing of theirs
        let names = token.finditer(own).map { ownless($0.group(0) ?? "") }.filter { isCapital($0) }
        return names.contains { kin.contains($0.pyLower) || givenNames.contains(folded($0.pyLower)) } || opensWith.test(own)
    }

    /// memory.py `whose`: who a note is about first: "mine" ("my dentist's on 14 April", "Mia and I ..."), the stem of a
    /// name or of what someone is to them ("Ines turns 36 ..., so I'm always skint": ines), "" when it does not say.
    static func whose(_ text: String) -> String {
        var said = straight(text)
        if andMe.test(said) || impliedMe.test(said) { return "mine" }
        if opensWith.test(said) { return stem(ownless(token.search(said)?.group(0) ?? "").pyLower) }
        if let low = smallName.search(said)?.group(1)?.pyLower, givenNames.contains(low), !alsoAWord.contains(low) { return stem(low) }
        said = seenThere.sub(said, " ")
        let someone = mySomeone.search(said) ?? someoneByRole.search(said), me = firstPerson.search(said)
        let name = token.finditer(said).first {
            let word = $0.group(0) ?? ""
            return isCapital(word) && givenNames.contains(folded(ownless(word)).pyLower)
        }
        // the first of them in the text; of two that start together, in this order
        let starts = [someone, me, name, thingOf.search(said)].enumerated().compactMap { i, m in m.map { (at: $0.result.range.location, which: i, match: $0) } }
        guard let first = starts.min(by: { $0.at != $1.at ? $0.at < $1.at : $0.which < $1.which }) else { return "" }
        let word = first.match.group(0) ?? ""
        switch first.which {
        case 0:
            let role = someoneByRole.search(word)?.group(0) ?? word
            return Py.split(stem(ownless(role).pyLower)).last ?? ""
        case 1: return "mine"
        case 3: return stem((first.match.group(1) ?? "").pyLower)
        default: return stem(ownless(word).pyLower)
        }
    }

    // MARK: the days it asks about

    /// memory.py `days_asked`: the days a question asks about, first and last: "this weekend", "next week", "in June".
    /// Nil when it names none, or is no question.
    static func daysAsked(_ message: String, today: MemoryDay) -> (first: MemoryDay, last: MemoryDay)? {
        if !asking.test(message) || !dayAsked.test(message) || toldWhen.test(message) { return nil }
        let monday = today.adding(days: -today.weekday)
        if let m = weekendAsked.search(message) {
            let saturday = monday.adding(days: 5 + (m.group(1) == nil ? 0 : 7))
            return (max(saturday, today), saturday.adding(days: 1))
        }
        if nextWeek.test(message) { return (monday.adding(days: 7), monday.adding(days: 13)) }
        if thisWeek.test(message) {  // asked on a Sunday, the week is the one that starts
            return (today, monday.adding(days: today.weekday == 6 ? 13 : 6))
        }
        let named = inMonth.search(message).flatMap { months.firstIndex(of: ($0.group(1) ?? "").pyLower) }
        let next = nextMonth.test(message)
        if named != nil || next || thisMonth.test(message) {
            let month = named.map { $0 + 1 } ?? (next ? today.month % 12 + 1 : today.month)
            let year = today.year + (month < today.month ? 1 : 0)
            guard let first = MemoryDay(year: year, month: month, day: 1),
                  let after = MemoryDay(year: year + month / 12, month: month % 12 + 1, day: 1) else { return nil }
            return (max(first, today), after.adding(days: -1))
        }
        if todayAsked.test(message) { return (today, today) }
        return eventDate(message, said: today).map { ($0, $0) }
    }

    /// memory.py `_on_a_day`: whether a note is of something they do on a weekday of these days ("choir's Mondays now").
    static func onADay(_ text: String, _ first: MemoryDay, _ last: MemoryDay) -> Bool {
        let low = straight(text).pyLower
        return (0...max(0, last - first)).contains { Py.contains(low, weekdays[first.adding(days: $0).weekday]) }
    }

    /// memory.py `_asked_apart`: the questions of a message that asks more than one, in turn; none for one that asks one.
    static func askedApart(_ message: String) -> [String] {
        let parts = nextQuestion.split(message).filter { !$0.allSatisfy { " ?.!".contains($0) } }
        return parts.count > 1 ? parts : []
    }

    /// memory.py `EARLIER`: an older word of theirs, given beside a later one on the same thing.
    static func earlierLine(_ text: String, told: MemoryDay) -> String { "Earlier, on \(told.day) \(told.monthName), he said: \"\(text)\"" }
}
