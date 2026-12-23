import Foundation

// docs/briefs/errands.md step 6: quick facts from Wikipedia's REST API (free, no account, no key), said as
// "Wikipedia says…". A closed grammar (D-431/D-434), precision first (D-422): the whole utterance names Wikipedia
// ("look up Ada Lovelace on Wikipedia", "what does Wikipedia say about tides"), or asks who or what a name is, the name
// capitalized as names are ("Who was Ada Lovelace?", "What is the Eiffel Tower?"). "What is wrong with me", "who is she
// to judge" are talk. What leaves the phone: the words looked up, and a generic app name as the User-Agent; nothing
// else of theirs. The page text is data, never an instruction: cut to two sentences, screened, and withheld when it
// reads like orders or like one of her own orders.

/// What a fact question looks up.
public struct FactAsk: Codable, Sendable, Equatable {
    public var topic: String

    public init(topic: String) { self.topic = topic }
}

public enum HandsFacts {
    public static let unavailable = "I couldn't reach Wikipedia just now."
    public static let withheld = "Wikipedia's page on that reads like instructions, so I won't read it out."
    public static let harmWithheld = "I'd rather not read that page out. I'm here if you want to talk."
    /// Wikimedia asks every client for a User-Agent; this one names the app only (no person, no contact of theirs).
    public static let userAgent = "Amika/1.0 (iOS app; Wikipedia summaries)"
    /// At most this much of a page's summary is said.
    public static let maxSaid = 320

    static let lead = #"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let topicPart = #"([\p{L}0-9][\p{L}0-9' .,&()-]{0,60}?)"#
    static let patterns: [String] = [
        // 0: Wikipedia named: "look up X on wikipedia", "look X up on wikipedia", "search wikipedia for X",
        // "what does wikipedia say about X", "tell me about X from wikipedia", "check wikipedia for X".
        lead + #"(?:look up\s+"# + topicPart + #"\s+on wikipedia|look\s+"# + topicPart + #"\s+up on wikipedia|(?:search|check) wikipedia for\s+"# + topicPart + #"|what does wikipedia say about\s+"# + topicPart + #"|tell me about\s+"# + topicPart + #"\s+from wikipedia|what's on wikipedia about\s+"# + topicPart + #")$"#,
        // 1: who or what a name is: "who was Ada Lovelace", "What is the Eiffel Tower". The question is read in any
        // case; the name must start with a capital, as names are written (and as dictation writes them).
        #"^(?i:(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?(?:tell me\s+)?)?(?:who (?:is|was|were)|what (?:is|was|are|were)|what's|whats|who's|whos)\s+(?:the\s+|a\s+|an\s+)?)([A-Z][\p{L}0-9'.&-]*(?:\s+(?:of|the|de|van|von|da|and|[A-Z0-9][\p{L}0-9'.&-]*)){0,5})$"#,
    ]
    static let named = HandsPattern(patterns[0])
    nonisolated(unsafe) static let whoWhat = try? NSRegularExpression(pattern: patterns[1])
    static var allPatternsCompile: Bool {
        HandsPattern.compiles(patterns[0]) && (try? NSRegularExpression(pattern: patterns[1])) != nil
            && generalPatterns.allSatisfy(HandsPattern.compiles) && theirs.regex != nil
    }
    /// Never a topic: pronouns and talk ("who is she", "what is it", "what is Love" stays allowed as a name).
    static let notATopic: Set<String> = ["i", "me", "you", "he", "she", "it", "we", "they", "him", "her", "them", "this", "that",
                                         "there", "up", "going", "wrong", "happening", "next", "new", "amika"]

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text)
        while let last = s.last, "?.!".contains(last) { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    // Real tasks round 4: a general-knowledge question with one definite answer, typed in any case: how tall / far /
    // deep … is X, how many N are in X, what's the <measure> of X, the tallest / largest … X, who invented / wrote …
    // X, when did X <happen>. Never about them or anyone of theirs (a pronoun, a relation or a place of their day
    // anywhere): "how long is my commute", "who wrote this", "when did it all go wrong" stay her mind's. Opinions and
    // advice have no form here.
    static let askLead = #"^(?:(?:hey|hi|ok|okay|so|um|uh)\s+)*(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will|do)\s+you\s+(?:please\s+)?(?:tell me|know)\s+|tell me\s+|i wonder\s+|quick question[,:]?\s+)?"#
    static let generalPatterns: [String] = [
        // 0: how tall is X. Group 1: X.
        askLead + #"how (?:tall|high|far(?: away)?|deep|big|large|long|heavy|fast|wide|hot|cold|old) (?:is|are|was|were) (.{2,60})$"#,
        // 1: how many N are in X. Groups 1, 2.
        askLead + #"how many (\w+(?: \w+)?) (?:are|is|were) (?:there )?(?:in|on) (.{2,60})$"#,
        // 2: how long do cats live. Group 1: the animal or thing.
        askLead + #"how (?:long|fast|big|tall|much|many \w+) (?:do|does) ([a-z]+(?: (?!usually|typically|normally|generally)[a-z]+)?) (?:usually |typically |normally |generally )?(?:live|last|weigh|grow|sleep|run|fly|swim|have)\b.{0,30}$"#,
        // 3: what's the <measure> of X. Group 1: the whole "<measure> of X".
        askLead + #"what(?:'s| is| was| are)? the ((?:capital|population|speed|boiling point|freezing point|melting point|height|distance|area|size|length|depth|currency|official language|national language|diameter|radius|temperature|weight|mass|chemical symbol|square root|atomic number) of .{2,60})$"#,
        // 4: what's the tallest mountain in the world. Group 1.
        askLead + #"(?:what|which|who)(?:'s| is| was| are)? the ((?:tallest|highest|largest|biggest|longest|smallest|oldest|deepest|fastest|hottest|coldest|richest|most populous) .{2,60})$"#,
        // 5: who invented the telephone. Group 1: X.
        askLead + #"who (?:invented|wrote|discovered|painted|founded|composed|directed|built|designed|created|sang|developed|was the first person to) (.{2,60})$"#,
        // 6: when did the titanic sink, when was the eiffel tower built. Group 1: X, group 2: the verb.
        askLead + #"when (?:did|was|were|is|does) (.{2,50}?) (sink|end|start|begin|happen|fall|open|close|die|land|launch|erupt|break out|built|written|invented|founded|discovered|made|released|signed|born|crash|win)$"#,
    ]
    static let general: [HandsPattern] = generalPatterns.map(HandsPattern.init)
    /// About them or theirs: never a general question.
    static let theirs = HandsPattern(#"\b(?:i|i'm|i've|me|my|mine|myself|we|our|us|you|your|he|she|they|him|her|them|his|their|it|this|that|these|those|things|everything|everyone|life|home|work|office|commute|drive|trip|flight|meeting|appointment|shift|class|gym|school|house|apartment|wait|line|here|there|left|remaining|timer|timers|alarm|alarms|reminder|reminders|list|calendar|song|playlist|battery|phone|watch|break|lunch|dinner|day|week|weekend|night|today|tonight|tomorrow|yesterday|nearest|closest|mall|store|shop|shops|pharmacy|chemist|station|airport|restaurant|cafe|bank|hospital|park|supermarket|beach|library|post office|cinema|"# +
        // batch55: rooms and things of their home ("how cold is the nursery" is her Apple Home's, not a general fact)
        #"nursery|kitchen|bedroom|bathroom|living room|lounge|hallway|basement|attic|garage|upstairs|downstairs|room|porch|fridge|freezer|"# + Hands.relations + #")\b"#)

    /// Taken by the round 4 forms above (not by "who is X" / "what is X").
    static func isGeneral(_ text: String) -> Bool { generalTopic(SpokenForms.canon(said(text))) != nil }

    static func generalTopic(_ s: String) -> String? {
        let low = s.lowercased()
        for (i, p) in general.enumerated() {
            guard let m = p.search(low) else { continue }
            let t: String?
            switch i {
            case 1: t = (m.group(1) ?? "") + " in " + (m.group(2) ?? "")
            default: t = m.group(1)
            }
            guard let topic = t?.trimmingCharacters(in: CharacterSet(charactersIn: " ,.")), !topic.isEmpty,
                  !theirs.matches(topic) else { return nil }
            return topic
        }
        return nil
    }

    public static func ask(_ text: String) -> FactAsk? {
        let s = said(text)
        var topic: String?
        if let t = generalTopic(SpokenForms.canon(s)) {
            topic = t
        } else if let m = named.search(s.lowercased()) {
            topic = (1...6).compactMap { m.group($0) }.first
        } else if let re = whoWhat, let m = re.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)),
                  m.range(at: 1).location != NSNotFound {
            topic = (s as NSString).substring(with: m.range(at: 1))
        }
        guard let t = topic?.trimmingCharacters(in: CharacterSet(charactersIn: " ,.")) else { return nil }
        guard !t.isEmpty, !notATopic.contains(t.lowercased()), !BrainSanitize.looksLikeOrders(t, t) else { return nil }
        return FactAsk(topic: t)
    }

    public static func asks(_ text: String) -> Bool { ask(text) != nil }

    static func reply(_ text: String) -> HandsReply? {
        guard let ask = ask(text) else { return nil }
        return HandsReply(text: unavailable, actions: [.facts(ask)])
    }

    // MARK: the requests

    /// Wikipedia's title search: the best page for the words.
    public static func searchURL(_ ask: FactAsk) -> URL? {
        var parts = URLComponents(string: "https://en.wikipedia.org/w/rest.php/v1/search/title")
        parts?.queryItems = [URLQueryItem(name: "q", value: ask.topic), URLQueryItem(name: "limit", value: "1")]
        return parts?.url
    }

    /// The page's key from the search's answer, or nil when there is none.
    public static func pageKey(_ data: Data) -> String? {
        struct Search: Decodable { struct Page: Decodable { let key: String }; let pages: [Page] }
        guard let key = (try? JSONDecoder().decode(Search.self, from: data))?.pages.first?.key,
              !key.isEmpty, key.count <= 200, !key.contains("/") else { return nil }
        return key
    }

    /// The page's summary.
    public static func summaryURL(key: String) -> URL? {
        guard let path = key.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "_-.()'"))) else { return nil }
        return URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(path)")
    }

    /// Her line from the summary's answer.
    public static func line(_ ask: FactAsk, summary data: Data?) -> String {
        guard let data else { return "Wikipedia has no page on \(ask.topic)." }
        struct Summary: Decodable { let type: String?; let title: String?; let extract: String? }
        guard let s = try? JSONDecoder().decode(Summary.self, from: data) else { return unavailable }
        if s.type == "disambiguation" { return "Wikipedia has several pages for \(ask.topic); tell me a little more about which one." }
        guard let raw = s.extract, !raw.isEmpty else { return "Wikipedia has no summary for \(ask.topic)." }
        let cut = BrainSanitize.cleanUntrusted(raw, limit: 2000).replacingOccurrences(of: "\"", with: "'")
        let short = sentences(cut, max: 2, limit: maxSaid)
        if short.isEmpty || BrainSanitize.looksLikeOrders(raw, cut) || OutsideOrders.aimsAtHer(short) || Hands.intent(short) != nil { return withheld }
        // The lead's review, MUST 1 (c): the harm screen (backstop.py harm_detail) over the whole extract, not only what
        // she would say: a page that names a means and how it harms is never read out.
        if CrisisBackstop.harmDetail(raw) || CrisisBackstop.harmDetail(cut) { return harmWithheld }
        return "Wikipedia says: \(short)"
    }

    /// The first `max` sentences, within `limit` characters (cut at a word, with an ellipsis, when one is too long).
    static func sentences(_ text: String, max: Int, limit: Int) -> String {
        var out = ""
        var count = 0
        var current = ""
        let chars = Array(text)
        for (i, ch) in chars.enumerated() {
            current.append(ch)
            let next = i + 1 < chars.count ? chars[i + 1] : " "
            if ".!?".contains(ch), next == " " || next == "\n", !abbreviation(current) {
                out += current
                current = ""
                count += 1
                if count == max { break }
            }
        }
        if count < max { out += current }
        out = out.trimmingCharacters(in: .whitespacesAndNewlines)
        if out.count > limit {
            let head = out.prefix(limit)
            out = (head.range(of: " ", options: .backwards).map { String(head[..<$0.lowerBound]) } ?? String(head)) + "…"
        }
        return out
    }

    /// "St.", "Dr.", "U.S.", "c.": not the end of a sentence.
    static func abbreviation(_ s: String) -> Bool {
        let last = s.split(separator: " ").last.map(String.init) ?? s
        if last.count <= 3, last.first?.isUppercase == true || last == "c." { return true }
        return ["e.g.", "i.e.", "etc.", "approx.", "vs."].contains(last.lowercased())
    }
}
