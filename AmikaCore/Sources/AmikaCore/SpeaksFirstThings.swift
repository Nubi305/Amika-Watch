import Foundation

// docs/briefs/her-sense.md part 2: her own lines are on by default again, so the line builder says only real sentences.
// The rounds before cut a thing out of any words and refused the shapes that had gone wrong; each new set found another
// ("with the i'm switching the gym"). Here it is the other way round: a thing is named only when its head is a word for
// something that happens on a day (a closed list), and written the way it is written (MRI, Spanish). Anything else is
// not named. Silence costs nothing; a broken line costs their trust. Made-up words only.

extension SpeaksFirstOpening {
    /// What a thing of theirs may be, by its last word (or the word before "of"): something that happens on a day.
    static let eventHeads: Set<String> = Set("""
        appointment interview exam test quiz exams finals midterm midterms assessment audition tryout tryouts trial hearing \
        inspection inductions induction orientation checkup check-up follow-up scan mri x-ray ultrasound biopsy surgery operation \
        procedure screening physio physiotherapy therapy consultation dentist doctor vet orthodontist optician haircut massage \
        facial meeting meetings review reviews standup presentation pitch demo talk lecture seminar workshop webinar conference \
        summit panel briefing sentencing training course class classes lesson lessons tutorial session shift shifts deadline launch release \
        handover viewing viewings fitting fittings tasting wedding ceremony graduation commencement prom ball gala party reception \
        shower christening baptism confirmation anniversary birthday reunion dinner lunch brunch breakfast supper barbecue bbq \
        picnic potluck date dates concert gig recital performance show play musical opera ballet rehearsal rehearsals soundcheck \
        festival fair fete carnival parade exhibition expo convention premiere screening match game final semifinal semi-final playoff \
        tournament competition contest championship race marathon half-marathon triathlon 5k 10k run regatta meet practice tryout \
        hike climb swim ride walk trip flight journey tour cruise retreat vacation holiday camp campout visit move moving-day \
        open-day house-warming housewarming fundraiser auction raffle sale market sleepover playdate night evening day call \
        zoom checkin check-in catch-up catchup defence defense viva dissertation-defence oral debate election vote audit \
        blood-test vaccination vaccine jab injection transplant delivery repair installation service services mass baptisms \
        bbqs christmas easter halloween thanksgiving diwali eid hanukkah passover
        """.split(separator: " ").map(String.init))

    /// These are such a thing only after a word that says which ("new job", "book club", "root canal"). Empty: any word.
    static let pairedHeads: [String: Set<String>] = [
        "job": ["new"], "up": ["check", "follow"], "do": ["christmas", "work", "office"], "screen": ["phone"], "santa": ["secret"], "duty": ["jury"], "side": ["a"],
        "club": [], "canal": ["root"], "case": ["court"], "round": ["final", "first", "second", "third", "next", "last"], "formal": [],
        "break": [], "finals": [],
    ]
    /// What may still follow the head ("school ski trip overnight", "dress rehearsal proper").
    static let trailing: Set<String> = ["overnight", "proper", "again"]
    /// "start of my new job", "last week of placement": the part of it is what falls on the day.
    static let parts: Set<String> = ["start", "end", "kickoff", "kick-off", "beginning", "opening", "closing", "week", "round", "half", "launch", "final", "part"]

    /// Words that may stand first in a row that opens with a capital ("Dentist on friday"): plain words, so the capital
    /// is only the sentence's. Any other capital word there may be a name, and she does not write a name small.
    static let plainFirst: Set<String> = eventHeads.union(Set("""
        first second third final last big job work school college uni university team board staff parent parents driving driver's \
        blood eye hair skin hearing dental medical doctor's dentist's hospital clinic physical band choir orchestra piano guitar \
        violin drum drums singing dance dancing yoga pilates gym swim swimming football soccer tennis basketball baseball hockey \
        rugby cricket netball volleyball golf chess running cycling climbing boxing karate judo math maths history biology \
        chemistry physics geography science art music book film movie theatre theater birthday dinner lunch coffee house flat \
        apartment phone video client customer project product thesis half charity pub quiz trivia bingo karaoke office company \
        annual summer winter spring autumn fall garden street food wine cooking baking pottery painting writing reading language \
        citizenship theory practical mock entrance court jury parole visa passport bank mortgage tax new follow-up pre-op post-op \
        root knee hip back dress cake wedding engagement baby bridal hen stag bachelor bachelorette family school's kids \
        moving tutoring volunteering opening closing training meeting mentoring networking swearing coaching counselling \
        counseling grooming camping fishing hiking skiing sailing road boat train bus parking
        """.split(separator: " ").map(String.init)))

    /// How a word they type small is written.
    static let written: [String: String] = {
        var out = ["mri": "MRI", "ct": "CT", "gp": "GP", "ecg": "ECG", "eeg": "EEG", "phd": "PhD", "gcse": "GCSE", "gcses": "GCSEs",
                   "dmv": "DMV", "hr": "HR", "dj": "DJ", "tv": "TV", "bbq": "BBQ", "ielts": "IELTS", "toefl": "TOEFL", "lsat": "LSAT",
                   "gmat": "GMAT", "mcat": "MCAT", "ceo": "CEO", "bbqs": "BBQs"]
        for w in """
            spanish french german italian english japanese chinese mandarin portuguese arabic korean russian dutch latin greek \
            polish turkish hindi swedish norwegian danish finnish hebrew welsh irish scottish easter christmas halloween \
            thanksgiving diwali eid ramadan hanukkah passover
            """.split(separator: " ").map(String.init) { out[w] = w.capitalized }
        return out
    }()

    /// "i'm", "he's", "it'll", "let's": a clause begins, never part of a thing's name.
    static let contraction = SpeaksFirstGate.re(#"^(?:i|he|she|it|that|this|there|here|what|who|where|how|when|we|you|they|let|everyone|someone|nobody)'(?:m|ve|s|re|d|ll)$"#)
    static let innerDeterminers: Set<String> = ["a", "an", "the", "some", "any", "each", "every", "no", "another"]
    /// A thing of theirs that runs over days ("a conference thursday to saturday"): no morning is its day alone, and an
    /// evening in the middle of it is not its end.
    static let spansDays = SpeaksFirstGate.re(#"\b(?:mon|tues|wednes|thurs|fri|satur|sun)day\s*(?:-|–|to|through|thru|until|till|and)\s*(?:the\s+)?(?:mon|tues|wednes|thurs|fri|satur|sun)day\b|\bfrom\s+(?:mon|tues|wednes|thurs|fri|satur|sun)day\s+(?:to|on|through)\b|\ball\s+(?:week|weekend|month|summer)\b|\b(?:for|over)\s+(?:the\s+)?(?:\w+\s+)?(?:days|weeks|weekend|week)\b|\b(?:two|three|four|five|six|\d+)[- ]days?\b|\b(?:this|next|the)\s+(?:whole\s+)?weekend\b|\bweek-?long\b"#)

    /// Whether the cut words name something that happens on a day: the head is on the list and no word of it begins a
    /// clause. `first` words with a capital of the sentence are read by `plainFirst` before the cut.
    static func names(_ words: [String]) -> Bool {
        let low = words.map { $0.lowercased() }
        guard !low.isEmpty, !low.contains(where: { SpeaksFirstGate.found(contraction, $0) }) else { return false }
        for (i, w) in low.enumerated() where i > 0 && innerDeterminers.contains(w) && low[i - 1] != "of" { return false }
        func head(_ w: String) -> Bool { eventHeads.contains(w) || (w.hasSuffix("s") && eventHeads.contains(String(w.dropLast()))) }
        var body = low
        while body.count > 1, let end = body.last, trailing.contains(end) { body.removeLast() }
        guard let last = body.last else { return false }
        func paired(_ i: Int) -> Bool {
            guard i > 0, let after = pairedHeads[body[i]] else { return false }
            return after.isEmpty || after.contains(body[i - 1])
        }
        if let of = body.firstIndex(of: "of"), of > 0 {
            return head(body[of - 1]) || parts.contains(body[of - 1]) || ["first", "last", "second", "third"].contains(body[of - 1]) && head(last) || head(last)
        }
        // "last shift before christmas": the thing is before the little word.
        let stop = body.firstIndex(where: { ["before", "after", "with", "at", "for", "in", "as"].contains($0) }) ?? body.count
        guard stop > 0, head(last) || paired(body.count - 1) || (stop < body.count && (head(body[stop - 1]) || paired(stop - 1))) else { return false }
        // "quitting class", "missing lunch", "skipping practice": a doing-word in front is their verb, unless it names
        // the kind of thing ("driving test").
        if low.count > 1, let f = low.first, f.hasSuffix("ing") || f.hasSuffix("ed"), !plainFirst.contains(f), !eventHeads.contains(f) { return false }
        return true
    }

    /// The words as they are written: acronyms, languages and feasts with their capitals, the rest small.
    static func spelled(_ words: [String]) -> String { words.map { written[$0.lowercased()] ?? $0 }.joined(separator: " ") }

    // MARK: over, or no longer theirs to do

    /// They will not do it after all, in words that are no call-off of the thing itself.
    static let quit = SpeaksFirstGate.re(#"\b(?:pull(?:ed|ing)? out|drop(?:ped|ping)? out|back(?:ed|ing)? out|bail(?:ed|ing)?|withdr(?:ew|awn|awing)|not (?:going|doing|happening|taking|having)|isn'?t (?:going|on)|won'?t (?:be )?(?:going|go|make it|do|be there)|can'?t (?:go|make it|do it)|cannot (?:go|make it)|couldn'?t make it|skip(?:ped|ping)?|quit|gave up|giving up|given up|changed my mind|decided (?:not|against)|no longer|don'?t (?:have|need) (?:to|the|a|my|it|that)|turned (?:it|them) down|missed (?:it|the|my)|off the hook)\b"#)

    /// They finished it, before its day or after ("The poster is done.", "Got my exam out of the way").
    static let over = SpeaksFirstGate.re(#"\b(?:(?:is|are|was|were|it'?s|that'?s|all|got|finally|just|i'?m|i'?ve) (?:\w+ )?(?:done|over|finished|completed|submitted|sorted|behind me|signed off)|done with|finished|wrapped up|handed (?:it )?in|turned (?:it )?in|sent it|out of the way|over with|already (?:had|did|done|went|been|took)|went (?:well|great|fine|okay|ok|badly|alright)|came back (?:clear|fine|negative))\b"#)

    /// Whether their later words end it: finished, or they are not doing it. Read at any time after they told her of it.
    static func ends(_ source: SpeaksFirstSource, later: [SpeaksFirstHeard]) -> Bool {
        if SpeaksFirstGate.found(quit, source.text) || SpeaksFirstGate.found(over, source.text) { return true }
        if later.contains(where: { (SpeaksFirstGate.found(quit, $0.text) || SpeaksFirstGate.found(over, $0.text)) && shares($0.text, source.text) }) {
            return true
        }
        // The next thing they say with no word of it ("I pulled out."): read as about it.
        return later.first.map { SpeaksFirstGate.found(quit, $0.text) && MemoryRules.topic($0.text).count <= 3 } ?? false
    }

    /// A move to the day her memory now has it on ("My dentist moved it to Friday at 10am", held for Friday) is no
    /// call-off: the thing stands, on that day.
    static func movedHere(_ text: String, at: Double, _ source: SpeaksFirstSource, _ calendar: Calendar) -> Bool {
        guard let on = source.eventOn, !on.isEmpty, SpeaksFirstGate.found(moveTo, text), SpeaksFirstGate.found(namesDay, text), !SpeaksFirstGate.found(calledOffWords, text),
              let said = MemoryDay.fromISO(iso(at, calendar)) else { return false }
        return MemoryRules.eventDay(text, said: said)?.iso == on
    }
    static let moveTo = SpeaksFirstGate.re(#"\b(?:moved|rescheduled|pushed back|pushed|switched|changed|brought forward|postponed)\b.{0,60}?\b(?:to|till|until|for)\b"#)
    /// The new day named, not only "next week".
    static let namesDay = SpeaksFirstGate.re(#"\b(?:(?:mon|tues|wednes|thurs|fri|satur|sun)day|today|tomorrow|tonight|\d{1,2}(?:st|nd|rd|th))\b"#)
    static let calledOffWords = SpeaksFirstGate.re(#"\b(?:cancell?ed|cancell?ing|called (?:it )?off|scrapped|not happening|fell through|won'?t happen)\b"#)
}

extension SpeaksFirstOpening {
    // MARK: what a locked screen may show (review-69)

    /// Her line rings as a notification, and "Keep her words off the locked screen" is off unless they turn it on: so
    /// she names a thing only when every word of it is on these lists, with an everyday activity among them. Health, law,
    /// money, faith, work trouble and what nobody thought of are not: "Thinking of you today." A word missing here costs
    /// a name, never someone's news. The kind of table her-morning's PlainPlan holds.
    static let everydayHeads: Set<String> = words("""
        dentist orthodontist optician haircut interview exam exams midterm midterms finals quiz audition recital rehearsal \
        rehearsals concert gig musical ballet opera match game final semifinal semi-final tournament championship race \
        marathon half-marathon triathlon 5k 10k parkrun run hike climb swim ride walk trip flight cruise holiday vacation birthday wedding \
        graduation prom reunion party dinner lunch brunch breakfast supper picnic potluck barbecue bbq festival fair fete \
        carnival parade class lesson lessons practice lecture seminar tutorial workshop webinar presentation demo playdate \
        sleepover housewarming shift launch catch-up catchup standup
        """)
    /// Heads that say something private with the wrong word before them, or none: only after one of these.
    static let everydayPairs: [String: Set<String>] = [
        "appointment": words("dentist dental orthodontist optician haircut hair nail nails"),
        "test": words("driving theory spelling maths math science history biology chemistry physics geography english spanish french german italian eye"),
        "meeting": words("team staff weekly monthly kickoff project client board teacher"), "session": words("study practice training jam gym tutoring"),
        "review": words("design code sprint product"), "training": words("football soccer rugby hockey swim gym first-aid"),
        "club": words("book chess film running"), "night": words("quiz movie film game games board date"), "day": words("sports moving open first last field beach"),
        "course": words("pottery painting cooking baking photography sewing gardening writing drawing language spanish french german italian japanese"),
        "job": words("new"), "viewing": words("house flat apartment"), "fitting": words("dress suit"), "show": words("school talent light magic"),
        "play": words("school"), "sale": words("bake garage yard"), "round": words("final first second third next last"), "competition": words("dance chess baking swimming"),
        "performance": words("dance choir band school"), "conference": words("teacher work"), "move": words("house flat big"), "meet": words("swim track"),
    ]
    /// What may stand beside a head: which one, or what of.
    static let everydayBeside: Set<String> = words("""
        first second third fourth final last next big new annual long of four three two five my start end beginning week half year school college uni university \
        job driving theory practical mock maths math history biology chemistry physics geography science art music english \
        spanish french german italian japanese chinese korean portuguese latin piano guitar violin cello drum drums choir \
        orchestra band singing dance dancing dress yoga pilates gym swim swimming football soccer tennis basketball baseball hockey rugby \
        cricket netball volleyball badminton golf chess running cycling climbing karate judo ski skiing book film movie theatre theater \
        birthday christmas halloween thanksgiving team work office project product charity pub quiz trivia karaoke county street food \
        cooking baking pottery painting writing language family kids engagement summer winter spring autumn road boat train beach camping \
        fishing hiking sailing bike tutoring volunteering parent teacher house overnight proper night day dinner lunch party
        """)
    /// Whose it may be, when the thing is another's: no doctor, landlord, boss or ex.
    static let everydayWhose: Set<String> = words("""
        grandmother grandfather girlfriend boyfriend stepfather stepmother neighbour neighbor colleague housemate flatmate roommate \
        daughter brother husband partner grandma grandpa granddad grandad stepdad stepmum stepmom sister mother father friend cousin \
        nephew uncle niece wife aunt gran mum mom dad son nan
        """)
    private static func words(_ list: String) -> Set<String> { Set(list.split(separator: " ").map(String.init)) }

    /// Whether `thing` (as `cut` gives it, "sister's " before another's) may stand on a locked screen.
    static func everyday(_ thing: String) -> Bool {
        var said = thing.lowercased()
        if let whose = said.range(of: "'s ") {
            let who = String(said[..<whose.lowerBound])
            guard everydayWhose.contains(who) || who == "best friend" else { return false }
            said = String(said[whose.upperBound...])
        }
        let all = said.split(separator: " ").map(String.init)
        var headed = false
        for (i, w) in all.enumerated() {
            if everydayHeads.contains(w) { headed = true; continue }
            if i > 0, let after = everydayPairs[w], after.contains(all[i - 1]) { headed = true; continue }
            if i + 1 < all.count, everydayPairs[all[i + 1]]?.contains(w) == true { continue }
            guard everydayBeside.contains(w) || SpeaksFirstGate.found(number, w) else { return false }
        }
        return headed
    }
}
