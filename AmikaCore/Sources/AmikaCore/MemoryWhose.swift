// What really changed, and whose it is (memory.py's block of the same name; review-67 B).
//
// A change they only thought of, denied or nearly made changes nothing, and neither does someone else's day or doing.
// `MemoryStore.corrects`, `changedToo` and `outdated` ask here before they close or move what she keeps.

import Foundation

extension MemoryRules {
    // MARK: a change that did not happen

    static let notReally = PyRegex(#"\b(?:(?:(?:has|have|had|do|does|did|is|are|was|were|ca|wo|could|would|should|must|might)n'?t|not|never|nearly|almost|might|could|would|should|considered|considering|tempted|want(?:s|ed)?|about\s+to|tried|trying|threatened|offered)(?:\s+(?!(?:and|but|so|because|then|tell|told|said|say|mention(?:ed)?|it'?s|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b)[\w']+){0,3}?|(?:wish(?:ed)?|thought|think|thinking|hop(?:e|es|ed|ing)|dream(?:t|ed|ing)?|imagin(?:e|ed|ing)|worried|afraid|nightmares?|jok(?:e|ed|ing)|pretend(?:ed|ing)?|rumou?rs?)(?:\s+(?!(?:and|but|so|because|then|tell|told|said|say|mention(?:ed)?|it'?s|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b)[\w']+){0,6}?)\s+(?:mov(?:ed?|ing)|chang(?:ed?|ing)|switch(?:ed|ing)?|quit(?:ting)?|resign(?:ed|ing)?|stop(?:ped|ping)?|cancel(?:l?ed|l?ing)?|call(?:ed|ing)?(?:\s+it)?\s+off|postpon(?:ed?|ing)|reschedul(?:ed?|ing)|push(?:ed|ing)?|shift(?:ed|ing)?|swap(?:ped|ping)?|sold|sell(?:ing)?|pull(?:ed|ing)?\s+out|drop(?:ped|ping)?\s+out|g(?:ave|ive|iving|iven)\s+up|(?:is|was)\s+off)\b|\b(?:want(?:s|ed)?|asked|offered|suggested|tempted|could|hop(?:ed|ing)|wish(?:ed)?)\b[^.!?;]*?\binstead\b"#, ignoreCase: true)
    /// They say it is another one that changed: "Not the one I'm going to", "Nothing like that from ours."
    static let notThisOne = PyRegex(#"\bnot\s+(?:the\s+\w+\s+one|the\s+one\s+(?:i|we)(?:\s?'?(?:m|re|ve)|\s+(?:am|are|have))|mine|ours)\b|\b(?:mine|ours)(?:\s?'?s|\s+is|\s+are)\s+still\b|\bnothing\s+like\s+that\b|\bbut\s+(?:mine|ours)\b"#, ignoreCase: true)
    static let theirThing = PyRegex(#"\b(?:mov(?:ed?|ing)|chang(?:ed?|ing)|switch(?:ed|ing)?|quit(?:ting)?|resign(?:ed|ing)?|stop(?:ped|ping)?|cancel(?:l?ed|l?ing)?|call(?:ed|ing)?(?:\s+it)?\s+off|postpon(?:ed?|ing)|reschedul(?:ed?|ing)|push(?:ed|ing)?|shift(?:ed|ing)?|swap(?:ped|ping)?|sold|sell(?:ing)?|pull(?:ed|ing)?\s+out|drop(?:ped|ping)?\s+out|g(?:ave|ive|iving|iven)\s+up|(?:is|was)\s+off)\b\s+(?:his|her|their)\b"#, ignoreCase: true)
    /// Taken back in the same message: "it's still Friday", "put it back to Saturday" (the day it has), "it's going ahead"
    static let stillDay = PyRegex(#"\b(?:still|back\s+to|stay(?:s|ing)?)\s+(?:on\s+|this\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?\b"#, ignoreCase: true)
    static let stillOn = PyRegex(#"\b(?:it|he|she|they|we|i|that)(?:\s?'?(?:s|re|m)|\s+(?:is|are|am))\s+(?:still|definitely)\s+(?:on|happening)\b(?!\s+(?:the|my|our|(monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?))|\bgoing\s+ahead\b"#, ignoreCase: true)
    /// Someone else's opinion ("Dad thinks coriander is fine.") turns none of their own dislikes round
    static let anothersView = PyRegex(#"\b(?:thinks|says|said|reckons|finds|believes|likes|loves|enjoys)\b"#, ignoreCase: true)
    /// Only if something else happens ("If it snows the concert is cancelled."): not so yet
    static let onlyIf = PyRegex(#"^(?:(?:so|and|but|well|oh|maybe|even)[,.]?\s+)*(?:if|unless|when|once|until)\b|\b(?:if|unless)\s+(?:i|we|it|they|he|she|the|there)\b"#, ignoreCase: true)
    /// A home or a job they only suppose ("If I moved to Leeds I'd miss the moors."), or never took
    static let supposed = PyRegex(#"\b(?:if|wish|unless|suppose|imagine|dreamt|dreamed|nearly|almost|never)\b"#, ignoreCase: true)
    /// "I used to hate piano lessons." turns a taste round, not the lessons they have
    static let usedToFeel = PyRegex(#"\bused\s+to\s+(?:really\s+)?(?:hate|love|like|dread|enjoy|dislike)\b"#, ignoreCase: true)
    /// Someone who comes another day than the one they can't: an event moved, not called off
    static let comesAnotherDay = PyRegex(#"\b(?:he|she|it|they)(?:\s?'(?:s|re|ll)|\s+(?:is|are|will))\s+(?:now\s+)?(?:be\s+)?(?:coming|come|on|doing|do)\b"#, ignoreCase: true)
    /// The parts of a sentence, for the day that still stands beside what they called off
    static let sentenceParts = PyRegex(#"[,;:]\s+|\s+-+\s+|\s+(?:but|so|and)\s+"#, ignoreCase: true)

    // MARK: whose it is

    static let token = PyRegex(#"[A-Za-z0-9'-]+"#)
    /// What someone does about their own life or their own going: said of someone else, it changes nothing of theirs
    static let acts = PyRegex(#"\b(?:pull(?:ed|ing)?\s+out|drop(?:ped|ping)?\s+out|can'?t\s+(?:make|go|do\s+it|run|race|come|play)|won'?t\s+be\s+(?:going|doing|running|racing|coming|able)|(?:out\s+of|not\s+(?:going|doing|running|racing|coming|playing))|quit(?:ting)?|g(?:ave|iving|iven)\s+up|stopped|stopping|switch(?:ed|ing)|swapp(?:ed|ing)|chang(?:ed|ing)|resigned|sold|no\s+longer|used\s+to|finish(?:ed|ing)|completed)\b"#, ignoreCase: true)
    /// Another one than theirs: "last year's bake sale", "the show last month was cancelled", "a different street"
    static let otherOne = PyRegex(#"\b(?:last\s+(?:year|month|week|summer|winter|time)'s|next\s+(?:year|month|door)'s|last\s+(?:year|month|week|summer|winter|time)\s+(?:got|was|were|had)|different(?!\s+(?:day|date|time|week|place|venue|room)s?\b)|other|another(?!\s+one)|rival|else's)\b"#, ignoreCase: true)
    static let isDoing = PyRegex(#"^(?:my\s+)?([\w-]+?)(?:'s|\s+(?:is|has|can'?t|goes|comes))\s+\w"#, ignoreCase: true)
    static let ours = PyRegex(#"\b(?:i|me|my|we|us|our)\b"#, ignoreCase: true)
    static let clauseMark = PyRegex(#"[,;:]\s+|\s+-+\s+"#, ignoreCase: true)
    static let changesADay = PyRegex(#"^(?:switch|swapp|chang)"#, ignoreCase: true)
    static let hers = PyRegex(#"\b(?:his|her|their)\b"#, ignoreCase: true)
    static let hasHers = PyRegex(#"^\s+\w+\s+(?:his|her|their)\b"#, ignoreCase: true)
    static let kin: Set<String> = Set(relation.replacingOccurrences(of: "\\ ", with: " ").split(separator: "|").map(String.init))
        .subtracting(["doctor", "therapist", "coach", "teacher", "landlord", "team lead", "best friend"])
        .union(["parents", "parent", "grandparents", "kids", "kid", "sisters", "brothers", "mate", "in-laws", "baby"]).union(groups)
    /// Whose a thing is without a mark for it: "the kids lesson", "the boys final"
    private static let groups = set("kids boys girls children men women mens womens ladies lads juniors under-tens seniors")
    private static let some = set("someone somebody one two three four some half most people everyone everybody nobody another")
    static let aWeekday = PyRegex(#"\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?\b"#, ignoreCase: true)
    private static func set(_ words: String) -> Set<String> { Set(words.split(whereSeparator: { $0.isWhitespace }).map(String.init)) }
    private static let others = set("he she everyone everybody someone somebody nobody")
    private static let theirOwn = set("i we i've we've i'm we're ive im")
    private static let helpers = set("""
        has have had is are was were been being just finally now also already really actually suddenly even both all sadly \
        apparently probably
        """)
    /// Words that open a sentence with a capital and are nobody ("Work's party", "Swimming's Mondays now")
    private static let nobody: Set<String> = Set(notAName.map(\.pyLower)).union(weekdays).union(weekdays.map { $0 + "s" }).union(months).union(set("""
        work school uni college church football swimming choir gym yoga dinner lunch breakfast tea today tonight tomorrow \
        yesterday what who where when how here there it one next last some any no if once then these those his her he she \
        they we you i
        """))
    /// After "Mum's", these say she does or is something, not that something is hers ("Ana's moved dinner")
    private static let notHers: Set<String> = set("""
        a an the not been being is was on at in to for of with from off out my our your his her their going coming having got \
        just finally now also already really and but or so that this i we he she they it moved cancelled canceled pushed \
        changed switched swapped rescheduled postponed shifted finished done quit stopped pulled dropped given brought put called
        """)

    /// What happened last year changes nothing now ("Last year I gave up choir after a week.")
    static let lastYear = PyRegex(#"(?<!since )\blast\s+(?:year|spring|summer|autumn|winter)\b"#, ignoreCase: true)
    /// Heard, and not so: "...got pushed back, but I asked and it's not true"
    static let notTrue = PyRegex(#"\bfalse\s+alarm\b|\bturned\s+out\s+to\s+be\s+(?:nonsense|rubbish|wrong|a\s+joke|untrue|not\s+true)\b|\b(?:it|that)(?:\s?'?s\s+not|\s+is\s+not|\s+isn'?t|\s+wasn'?t)\s+true\b|\b(?:it|that)(?:\s?'?s|\s+is|\s+was)\s+fake\b"#, ignoreCase: true)

    /// memory.py `_really`: `text` without the changes in it that did not happen; "" when all of it hangs on an "if" or
    /// was last year's.
    static func really(_ text: String) -> String {
        let text = straight(text)
        return onlyIf.test(text) || lastYear.test(text) ? "" : notReally.sub(text, " ")
    }

    /// memory.py `_day_called_off`: the day named beside what they call off ("The concert on Saturday has been
    /// cancelled"), or nil. "Today" may be the day they called it off, so it is none unless its weekday is said.
    static func dayCalledOff(_ text: String, said: MemoryDay) -> String? {
        guard let part = sentenceParts.split(text).first(where: { cancel.test($0) }), let day = eventDate(part, said: said),
              day != said || aWeekday.test(part) else { return nil }
        return day.iso
    }

    private static func isUpper(_ word: String) -> Bool { word.unicodeScalars.first?.properties.isUppercase ?? false }
    private static func dropped(_ word: String, _ n: Int) -> String { String(word.dropLast(n)) }

    /// memory.py `_person_word`: whether a word is someone in their life: kin, someone she knows of, or a capitalised name.
    static func personWord(_ word: String, first: Bool, known: Set<String>) -> Bool {
        let low = word.pyLower
        if kin.contains(low) || known.contains(low) { return true }
        if !isUpper(word) || nobody.contains(low) { return false }
        return !first || givenNames.contains(folded(low)) || !stop.contains(low)
    }

    private static func tokens(in sentence: String) -> [String] { token.finditer(sentence).map { $0.group(0) ?? "" } }

    /// memory.py `_owners`: whose the thing is that `about` (stems) names in `text`: "mine" ("my physio"), "~" ("his
    /// haircut"), or the word for its owner ("Dad's haircut": dad). Empty when it does not say ("the dentist").
    static func owners(_ text: String, about: Set<String>, known: Set<String>) -> Set<String> {
        var found = Set<String>()
        for sentence in sentences(straight(text)) {
            let toks = tokens(in: sentence), low = toks.map(\.pyLower)
            for (i, w) in low.enumerated() {
                let near = Array(low[(i + 1)...].prefix(3))
                var held = false
                for (j, n) in near.enumerated() {
                    let own = n.hasSuffix("'s")
                    var plain = n[...]
                    while plain.last == "s" { plain.removeLast() }
                    if own || n.hasSuffix("s'") || notHers.contains(n) || weekdays.contains(String(plain)) {
                        held = about.contains(stem(own ? dropped(n, 2) : n)) && j > 0 && own
                        break
                    }
                    if about.contains(stem(n)) { held = true; break }
                }
                if let n = near.first, n.hasSuffix("'s"), about.contains(stem(dropped(n, 2))) { held = true }  // "my physio's been moved"
                if let n = near.first, n.hasSuffix("s'"), about.contains(stem(n)) || about.contains(stem(dropped(n, 1))) {
                    held = true  // "its parents' evening"
                }
                if ["my", "our"].contains(w) {
                    if held { found.insert("mine") }
                } else if ["his", "her", "their", "your", "its"].contains(w) {
                    if held { found.insert("~") }
                } else if groups.contains(w) {
                    if let n = near.first, about.contains(stem(n)) { found.insert(stem(w)) }
                } else if w.hasSuffix("'s") || w.hasSuffix("s'") {
                    let who = dropped(toks[i], w.hasSuffix("'s") ? 2 : 1)
                    if !personWord(who, first: i == 0, known: known) { continue }
                    if held {
                        let before = i > 0 ? low[i - 1] : ""
                        found.insert((["his", "her", "their", "your"].contains(before) ? "~ " : "") + stem(who.pyLower))
                    }
                }
                if w == "has" || w.hasSuffix("'s"), i + 1 < low.count {  // "Mum has the dentist", "Dad's got his ..."
                    let who = w.hasSuffix("'s") ? dropped(toks[i], 2) : i > 0 ? toks[i - 1] : ""
                    let rest = low[(i + 1)...].prefix(5)
                    if !who.isEmpty, w == "has" || ["got", "having", "at", "seeing"].contains(low[i + 1]),
                       personWord(who, first: (w != "has" ? i : i - 1) == 0, known: known),
                       Set(["me", "us", "our", "my"]).isDisjoint(with: low),
                       Set(["moved", "cancelled", "pushed", "changed"]).isDisjoint(with: rest),
                       rest.contains(where: { about.contains(stem($0)) }) {
                        found.insert(stem(who.pyLower))
                    }
                }
            }
        }
        return found
    }

    /// memory.py `_someone`: the people `text` names, by their stems. A capital that only opens a sentence is a name when
    /// it is on the list of given names, or does something with a thing of its own ("Imogen moved her visit"; not "Pilates
    /// is on Friday"). `hers`: only who is named before a "his", "her" or "their" in the same sentence.
    static func someone(_ text: String, known: Set<String>, hers only: Bool = false) -> Set<String> {
        var found = Set<String>()
        for sentence in sentences(straight(text)) {
            let until = only ? (hers.search(sentence)?.start ?? sentence.startIndex) : sentence.endIndex
            for (i, m) in token.finditer(sentence).enumerated() {
                if m.start >= until { break }
                let whole = m.group(0) ?? ""
                let word = whole.hasSuffix("'s") ? dropped(whole, 2) : whole
                let low = word.pyLower
                if only, word != whole, let of = token.search(String(sentence[m.end...])), kin.contains((of.group(0) ?? "").pyLower) {
                    continue  // "Grandad's friend has cancelled his trip": the friend's
                }
                if kin.contains(low) || known.contains(low) || (isUpper(word) && !nobody.contains(low)
                    && (i > 0 || givenNames.contains(folded(low)) || hasHers.test(String(sentence[m.end...])))) {
                    found.insert(stem(low))
                }
            }
        }
        return found
    }

    private static let letters = PyRegex("[a-z]+", straighten: false)

    static func mentions(_ text: String, _ who: String) -> Bool {
        let held = stems(text).union(letters.finditer(straight(text).pyLower).map { stem($0.group(0) ?? "") })
        return held.contains(who) || !(synonyms[who] ?? []).isDisjoint(with: held)
    }

    private static let heWord = PyRegex(#"^(?:he|they)\b"#, ignoreCase: true), hisWord = PyRegex(#"\b(?:his|their)\b"#, ignoreCase: true)

    /// memory.py `_another`: whether `new` speaks of someone else's thing, and `old` is not that someone's: "Mum's dentist
    /// is not Saturday" is not "The dentist is on Saturday.", nor "My haircut" Dad's; or of what someone else did about
    /// their own life ("Imogen gave up oat milk.").
    static func another(_ new: String, _ old: MemoryFact, known: Set<String>) -> Bool {
        let fresh = straight(new)
        var said = straight(old.text)
        if ["learned", "core"].contains(old.kind) { said = heWord.sub(hisWord.sub(said, "my"), "I") }  // her notes call the person "they" (once "he")
        let about = stems(new).intersection(stems(said))
        let mine = owners(new, about: about, known: known), theirs = owners(said, about: about, known: known)
        for who in mine where who != "mine" {
            let named = who == "~" ? someone(new, known: known, hers: true) : []
            if who == "~", !named.isEmpty {  // "Imogen moved her visit": hers is Imogen's
                if !named.contains(where: { mentions(said, $0) }) { return true }
            } else if who == "~" {
                if theirs.subtracting(["mine"]).isEmpty && someone(said, known: known).isEmpty { return true }
            } else if who.hasPrefix("~ ") {
                if !theirs.contains(who) { return true }
            } else if !mentions(said, who) {
                return true
            }
        }
        if mine.contains("mine"), !theirs.subtracting(["mine"]).isEmpty, mine.isDisjoint(with: theirs) { return true }
        if otherOne.test(fresh) && !otherOne.test(said) { return true }
        if takenBackDay.test(new), let doer = isDoing.search(fresh), let who = doer.group(1), let from = doer.start(1),
           personWord(who, first: true, known: known), !mentions(said, stem(who.pyLower)),  // "Corin is seeing her on Friday, not Thursday."
           !ours.test(String(fresh[fresh.index(from, offsetBy: who.count)...])) { return true }
        if theirThing.test(fresh) {  // "Nadia cancelled her flight to Oslo."
            let named = someone(new, known: known, hers: true)
            if !named.isEmpty && !named.contains(where: { mentions(said, $0) }) { return true }
        }
        return sentences(fresh).contains { sentence in
            (acts.finditer(sentence) + movedAway.finditer(sentence)).contains { didByAnother($0, in: sentence, old, said, known) }
        }
    }

    /// Whether what `m` says was done in `sentence` was done by someone `said` does not name.
    private static func didByAnother(_ m: PyRegex.Match, in sentence: String, _ old: MemoryFact, _ said: String, _ known: Set<String>) -> Bool {
        var before = tokens(in: clauseMark.split(String(sentence[..<m.start])).last ?? "")
        func dropHelpers(adverbs: Bool) {
            while let last = before.last?.pyLower, helpers.contains(last) || (adverbs && last.hasSuffix("ly")) { before.removeLast() }
        }
        dropHelpers(adverbs: true)
        if before.count > 1, before.last?.pyLower == "to", ["had", "decided"].contains(before[before.count - 2].pyLower) {
            before.removeLast(2)  // "I've had to pull out", "I decided to quit"; "I'd have to drop out" is no such thing
            dropHelpers(adverbs: false)
        }
        if let last = before.last?.pyLower, ["and", "but", "so", "then"].contains(last) {
            before = Array(tokens(in: sentence).prefix(1))  // "I hurt my knee and dropped out": whoever the sentence opens with
            if let first = before.first, !(others.contains(first.pyLower) || personWord(first, first: true, known: known)) { return false }
        }
        guard let last = before.last, !theirOwn.contains(last.pyLower) else { return false }
        if some.contains(before[0].pyLower) { return true }  // "someone in my cooking class quit tonight"
        let who = last.pyLower.hasSuffix("'s") ? dropped(last, 2) : last
        let changesDay = changesADay.test(m.group(0) ?? "")
        if !(old.eventOn ?? "").isEmpty && changesDay { return false }  // who changed the day of an event is only who moved it
        if others.contains(who.pyLower) { return someone(said, known: known).isEmpty }
        return (!changesDay || personWord(who, first: before.count == 1, known: known)) && !mentions(said, stem(who.pyLower))
    }

    // MARK: what is finished

    static let inProgress = PyRegex(#"\b(?:i\s?'?m|i\s+am|we\s?'?re|we\s+are)\s+(?:\w+ly\s+|still\s+)?\w+ing\b"#, ignoreCase: true)
    static let nowWords = PyRegex(#"\b(?:now|nowadays|these\s+days)\b"#, ignoreCase: true)
    static let finishWord = PyRegex(#"\bfinished\b"#, ignoreCase: true)
    /// What is finished is said of all of it, by them, at the start of a clause ("Finally finished Saltmarsh Letters.",
    /// "The poster is done."): anything else before it ("nearly", "haven't", "Ferg", "I thought") is no finish.
    static let doneObject = PyRegex(#"^(?:(?:so|and|but|then|well|oh|right|anyway|hey|yay|phew|hooray|yes|yeah|ok(?:ay)?|amika|today|yesterday|last\s+night|this\s+(?:morning|afternoon|evening)|guess\s+what|good\s+news)\b[\s,.!:;-]*)*(?:(?:i|we)(?:\s?'?(?:ve|m|re)|\s+(?:have|am|are))?\s+)?(?:(?:just|finally|now|already|actually|totally|completely|at\s+last|both|all|officially|properly|fully)\s+)*(?:finished(?:\s+with)?|completed|done\s+with)\s+(\S.*)$"#, ignoreCase: true)
    static let doneSubject = PyRegex(#"^(?:(?:so|and|but|then|well|oh|right|anyway|hey|yay|phew|hooray|yes|yeah|ok(?:ay)?|amika|today|yesterday|last\s+night|this\s+(?:morning|afternoon|evening)|guess\s+what|good\s+news)\b[\s,.!:;-]*)*(?:(?:the|my|our|that)\s+)?((?:[\w-]+\s+){0,5}?[\w-]+)(?:\s?'s|\s+is|\s+are|\s+has\s+been)\s+(?:(?:just|finally|now|already|actually|totally|completely|at\s+last|both|all|officially|properly|fully)\s+)*(?:done|finished|complete|completed|signed\s+off)(?:\s+(?:at\s+last|finally|now|today|yesterday|already|last\s+night|this\s+(?:morning|afternoon|evening)|and\s+dusted|and\s+sent))*\s*(?:[.,!;:]|$|and\b)"#, ignoreCase: true)
    /// ...and not when they say what is left of it, only for today, or long ago
    static let notAll = PyRegex(#"\b(?:for\s+(?:today|now|tonight|the\s+(?:day|night|week|weekend|moment|time\s+being)|this\s+week)|apart\s+from|except|save\s+for|all\s+but|but\s+not|to\s+go\b|still\s+(?:needs?|to|have|has|got)|years?\s+ago|months?\s+ago|last\s+(?:year|summer|winter|spring|autumn|time)|as\s+a\s+(?:kid|child|teenager)|when\s+i\s+was|first\s+time|once\s+before)"#, ignoreCase: true)
    static let clause = PyRegex(#"[,;:]\s+|\s+-+\s+|\s+(?:and|but|so|then)\s+(?=(?:i|we)\b)"#, ignoreCase: true)
    static let doingByAnother = PyRegex(#"([\w-]+)(?:\s?'s|\s+(?:is|are|was|were|has|have|had|started|keeps|loves|likes)(?:\s+been)?)\s+(?:(?:just|still|now|about|currently|already|only|busy)\s+)*$"#, ignoreCase: true)
    private static let noSubject = set("""
        the a an my our his her their your its i we he she they it you this that these those what who nobody everyone \
        everything nothing something none no not half most part some only hardly neither if when once until unless before \
        after while think reckon say says said hope wish till never nearly almost and but or
        """)
    /// Where the name of a thing ends ("Finished the scarf on the train.")
    private static let thingEnds = set("""
        last this yesterday today tonight at finally on in before after and but with for by while so now early over just \
        during around ahead already from about of to through when that which even because then if it i we he she they \
        everyone earlier while next first aloud again slowly
        """)
    private static let allOfIt = set("reading writing making building knitting sewing doing watching crocheting restoring")
    private static let kindOfThing = Set(["book", "novel", "film", "series", "story", "game", "show"].map { stem($0) })
    private static let stops = PyRegex("[.!?]", straighten: false), phraseStops = PyRegex(#"[.,!;:?()"]"#, straighten: false)
    private static let thingWords = PyRegex("[a-z0-9'-]+", straighten: false)
    private static let byThem = PyRegex(#"(?:i|we)\b"#, ignoreCase: true)

    /// memory.py `_own_doing`: whether they are the one in the middle of it (not "Ferg's halfway through ..."); `at`:
    /// where `doingObject` found it in the fact's words.
    static func ownDoing(_ fact: MemoryFact, _ at: String.Index) -> Bool {
        guard let m = doingByAnother.search(stops.split(String(fact.text[..<at])).last ?? "") else { return true }
        let who = (m.group(1) ?? "").pyLower
        return who == "i" || who == "we" || (fact.kind != "said" && (who == "he" || who == "they"))
    }

    /// memory.py `_thing`: the stems of what a phrase names, in order, up to where its name ends ("the fog book at last":
    /// fog, book), and every stem of the phrase to its first stop.
    static func thing(_ text: String) -> (name: [String], all: Set<String>) {
        let articles: Set<String> = ["the", "my", "our", "a", "an", "that"]
        let phrase = phraseStops.split(straight(text))[0]
        var toks = thingWords.finditer(phrase.pyLower).map { $0.group(0) ?? "" }
        if toks.count > 1, toks[0].hasSuffix("ing"), articles.contains(toks[1]) {
            if !allOfIt.contains(toks[0]) { return ([], []) }  // "finished digging the pond" is a part of it
            toks.removeFirst()  // "finished reading the fog book"
        }
        let end = toks.indices.first { i in i > 0 && thingEnds.contains(toks[i]) && toks[..<i].contains { !articles.contains($0) } }
        let none = doneWords.union(notAThing).union(smallTalk)
        let name = toks[..<(end ?? toks.count)].flatMap { $0.split(separator: "-") }.flatMap { stems(String($0)) }
        return (name.filter { !none.contains($0) }, stems(phrase).subtracting(none))
    }

    /// memory.py `_finished`: what they say they finished, each as its stems in order; none for what is not all done, or
    /// someone else's.
    static func finished(_ text: String) -> [[String]] {
        let text = straight(text)
        if text.pyEndsWith("?") || onlyIf.test(text) || notAll.test(text) { return [] }
        let parts = clause.split(text)
        var out: [[String]] = []
        for (i, part) in parts.enumerated() {
            var name: [String] = []
            if let m = doneObject.search(part) {
                if i == 0 || byThem.match(part) != nil || parts[..<i].allSatisfy({ stems($0).isEmpty }) { name = thing(m.group(1) ?? "").name }
            } else if let m = doneSubject.search(part) {
                if Py.split((m.group(1) ?? "").pyLower).contains(where: noSubject.contains) { continue }
                name = thing(m.group(1) ?? "").name
            }
            if !name.isEmpty { out.append(name) }
        }
        return out
    }

    /// memory.py `_same_thing`: whether what is finished is what was in progress: the same last word, and all of one in the
    /// other. A last "book" or "film" may be left out of either ("the Dune book" is Dune).
    static func sameThing(_ done: [String], _ doing: String) -> Bool {
        let (now, held) = thing(doing)
        if done.isEmpty || now.isEmpty { return false }
        func ways(_ name: [String]) -> [[String]] {
            guard name.count > 1, let last = name.last, kindOfThing.contains(last) else { return [name] }
            return [name, Array(name.dropLast())]
        }
        return ways(done).contains { a in
            ways(now).contains { b in a.last == b.last && (Set(a).isSubset(of: held) || Set(b).isSubset(of: Set(a))) }
        }
    }
}
