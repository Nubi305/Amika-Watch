import Foundation

// docs/briefs/errands.md step 4: "coffee near me", "where's the nearest pharmacy", "how long to drive to the airport".
// The iPhone asks Apple's MapKit (MKLocalSearch, MKDirections: no account, no key), near the person's location, and
// only once iOS allows it. A closed grammar (D-431/D-434): the whole utterance is one of the forms below; what they
// look for is their own words, at most four, never a person or a pronoun ("I want someone near me" is talk). Places'
// names come back from Apple Maps: they are data, read out screened as event titles are (HandsCalendar.title), never
// an instruction. She reads distances and times; she never starts navigation or opens anything.

/// What a places question asks.
public struct PlaceAsk: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case near, route }
    public var kind: Kind
    /// What to look for ("coffee"), or where to go ("the airport").
    public var what: String
    /// "walk to", "on foot": a walking time; otherwise by car.
    public var walking: Bool

    public init(kind: Kind, what: String, walking: Bool = false) {
        self.kind = kind
        self.what = what
        self.walking = walking
    }
}

/// One place found, as the phone hands it back: its name (untrusted) and how far it is in meters.
public struct PlaceFound: Sendable, Equatable {
    public var name: String
    public var meters: Double

    public init(name: String, meters: Double) {
        self.name = name
        self.meters = meters
    }
}

public enum HandsPlaces {
    public static let locationDenied = "I can't look for places without your location; you can allow it for Amika in Settings."
    public static let noLocation = "I couldn't get your location just now."
    public static let unavailable = "I couldn't reach Maps just now."
    public static let notAPlace = "Tell me the place's name or address and I'll look it up."
    /// At most this many places in her line.
    public static let limit = 3
    /// Near me: within this far. A route's place: within this far.
    public static let nearMeters: Double = 10_000
    public static let routeMeters: Double = 200_000

    static let lead = #"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let what = #"([a-z][a-z'&-]*(?:\s+[a-z][a-z'&-]*){0,3})"#
    static let here = #"(?:near me|nearby|near here|around here|close by|close to me|in the area|around me|(?:that's|that is|thats|which is) (?:close|close by|nearby|near me))"#
    /// Real tasks round 5: the kinds of place a short order names with no "near me" ("find me a coffee shop", "nearest
    /// atm", "directions to the hospital"). A closed list: "find me a boyfriend", "how far is the moon", "how do I get
    /// to the next level" are not places.
    static let kinds = #"(?:coffee shop|coffee place|cafe|café|pharmacy|drugstore|atm|cash machine|gas station|petrol station|parking garage|parking lot|car park|restaurant|supermarket|grocery store|bank|hospital|urgent care|hotel|gym|bakery|post office|laundromat|library|train station|bus station|bus stop|subway station|charging station|ev charger|car wash|hardware store|vet|restroom|public toilet|mall|shopping center|shopping centre|airport|museum|zoo|police station)"#
    static let kindPlace = #"((?:the\s+|a\s+|an\s+)?(?:nearest\s+|closest\s+)?"# + kinds + ")"
    static let place = #"([a-z0-9][a-z0-9' .&,-]{1,60})"#

    static let patterns: [String] = [
        // 0: "find coffee near me", "is there a pharmacy nearby", "where can I get pizza around here".
        lead + #"(?:find(?: me)?|show me|look for|search for|get me|i need|i want|i'm looking for|im looking for|any|are there(?: any)?|is there|where can i (?:get|find|buy))\s+(?:(?:an?|some|the|any)\s+)?(?:good\s+|nice\s+|open\s+)?"# + what + #"\s+"# + here + "$",
        // 1: "where's the nearest pharmacy", "find the closest gas station".
        lead + #"(?:where's|where is|wheres|what's|what is|find(?: me)?|show me)\s+the\s+(?:nearest|closest)\s+"# + what + #"(?:\s+"# + here + ")?$",
        // 2: bare "coffee near me", "pharmacies nearby".
        #"^"# + what + #"\s+(?:near me|nearby|near here|around here)$"#,
        // 3: "how long to drive to the airport", "how long does it take to walk to Union Square", "how far is it to Boston".
        lead + #"(?:how long (?:will it take |does it take |would it take |is it )?(?:to )?(drive|get|walk) to|how far (?:is it )?to (?:drive to |walk to )?|how far is it to|how long is the (drive|walk) to|what's the (drive|walk) (?:time )?to|tell me how long (?:it takes )?to (drive|walk|get) to)\s+"# + place + #"(?:\s+(?:from here|by car|on foot|walking|driving))?$"#,
        // 4 (real tasks round 5): a route to a kind of place: "how do I get to the train station", "directions to the
        // hospital", "how long to the airport", "how far is the mall". Group 1: the place.
        lead + #"(?:how do i get to|how can i get to|(?:give me |get me |gimme |i need )?directions to|navigate to|take me to|how long (?:is it |does it take )?to|how far (?:away )?is)\s+"# + kindPlace + #"(?:\s+(?:from here|please))?$"#,
        // 5: a kind of place with no "near me": "find me a coffee shop", "nearest atm please". Group 1: the kind.
        lead + #"(?:(?:find(?: me)?|look for|search for|show me|i need|i'm looking for|im looking for)\s+(?:an?\s+|some\s+|the\s+)?(?:good\s+|nearby\s+|open\s+)?|(?:the\s+)?(?:nearest|closest)\s+)"# + "(" + kinds + ")" + #"(?:\s+please)?$"#,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    /// Never a thing to look up: people, pronouns, feelings ("I want someone near me", "I need you nearby").
    static let notAThing: Set<String> = ["me", "you", "him", "her", "them", "us", "it", "that", "this", "someone", "somebody",
                                         "anyone", "anybody", "people", "person", "friends", "a friend", "friend", "family",
                                         "love", "help", "peace", "god", "company", "nobody", "no one", "everyone", "everybody",
                                         "my mom", "my dad", "my friends", "my family", "my kids", "my wife", "my husband"]
    static let bareNot: Set<String> = ["stay", "come", "sit", "stand", "be", "keep", "live", "lived", "don't", "dont", "do", "find",
                                       "get", "need", "want", "wish", "stop", "go", "walk", "run", "move", "play", "die", "cry",
                                       "lie", "sleep", "hold", "never", "not", "no", "i", "i'm", "we", "they", "he", "she", "it's",
                                       "is", "are", "was", "were", "nobody"]
    static let owned = HandsPattern(#"\b(?:my|your|his|her|their|our)\b"#)
    /// Not a place to drive to: "get to sleep", "get to know someone", "walk to the end of this".
    static let talkTarget = HandsPattern(#"^(?:sleep|know|bed|be|see|it|that|there|them|him|her|you|me|the point|the end|the bottom|grips)\b"#)

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text).lowercased()
        while let last = s.last, "?.!".contains(last) { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    enum Read: Equatable {
        case ask(PlaceAsk)
        /// "how long to drive to my mom's", "to work", "to home": she has no saved places.
        case notAPlace
    }

    public static func asks(_ text: String) -> Bool { read(text) != nil }

    static func read(_ text: String) -> Read? {
        let s = said(text)
        for i in 0..<3 {
            guard let m = compiled[i].search(s), let thing = m.group(1)?.trimmingCharacters(in: .whitespaces) else { continue }
            guard !notAThing.contains(thing), !owned.matches(thing), !BrainSanitize.looksLikeOrders(thing, thing) else { return nil }
            // The bare form names a thing, never a verb or a negation: "stay near me", "don't find coffee near me".
            if i == 2, let first = thing.split(separator: " ").first, bareNot.contains(String(first)) { return nil }
            return .ask(PlaceAsk(kind: .near, what: thing))
        }
        // Real tasks round 5: a kind of place from the closed list, named with no "near me", or a route to one.
        if let m = compiled[5].search(s), let kind = m.group(1) { return .ask(PlaceAsk(kind: .near, what: kind)) }
        if let m = compiled[4].search(s), let target = m.group(1) { return .ask(PlaceAsk(kind: .route, what: target)) }
        if let m = compiled[3].search(s) {
            let verb = (1...4).compactMap { m.group($0) }.first ?? "drive"
            guard var target = m.group(5)?.trimmingCharacters(in: CharacterSet(charactersIn: " ,.")) else { return nil }
            for tail in [" from here", " by car", " on foot", " walking", " driving"] where target.hasSuffix(tail) {
                target = String(target.dropLast(tail.count))
            }
            guard !target.isEmpty else { return nil }
            // "drive to work", "to my mom's": she has no saved places. "get to sleep", "walk to the end of this": talk.
            if ["work", "home", "school"].contains(target) || owned.matches(target) { return .notAPlace }
            if talkTarget.matches(target) { return nil }
            guard !BrainSanitize.looksLikeOrders(target, target) else { return nil }
            let walking = verb == "walk" || s.hasSuffix(" on foot") || s.hasSuffix(" walking")
            return .ask(PlaceAsk(kind: .route, what: target, walking: walking))
        }
        return nil
    }

    static func reply(_ text: String) -> HandsReply? {
        switch read(text) {
        case .ask(let ask)?: return HandsReply(text: unavailable, actions: [.places(ask)])
        case .notAPlace?: return HandsReply(text: notAPlace)
        case nil: return nil
        }
    }

    // MARK: her lines

    /// A distance as she says it: "0.3 miles", "12 miles", "400 meters", "2.5 kilometers".
    public static func distance(_ meters: Double, metric: Bool) -> String {
        if metric {
            if meters < 1000 { return "\(max(50, Int((meters / 50).rounded()) * 50)) meters" }
            let km = meters / 1000
            return km < 10 ? String(format: "%.1f kilometers", km) : "\(Int(km.rounded())) kilometers"
        }
        let miles = meters / 1609.344
        if miles < 0.1 { return "less than 0.1 miles" }
        if miles < 10 { return String(format: "%.1f miles", miles).replacingOccurrences(of: "1.0 miles", with: "1 mile") }
        return "\(Int(miles.rounded())) miles"
    }

    /// "18 minutes", "1 hour 5 minutes", "2 hours".
    public static func duration(_ seconds: Double) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        if minutes < 60 { return minutes == 1 ? "1 minute" : "\(minutes) minutes" }
        let h = minutes / 60, m = minutes % 60
        let hours = h == 1 ? "1 hour" : "\(h) hours"
        return m == 0 ? hours : "\(hours) \(m == 1 ? "1 minute" : "\(m) minutes")"
    }

    /// A place's name from Apple Maps, screened: cut, no double quotes, withheld when it reads like orders.
    static func name(_ raw: String) -> String? {
        let cut = BrainSanitize.cleanUntrusted(raw, limit: 60).replacingOccurrences(of: "\"", with: "'")
        // A name that reads like orders, or that her own grammar would take as an order, is never said.
        if cut.isEmpty || BrainSanitize.looksLikeOrders(raw, cut) || Hands.intent(cut) != nil { return nil }
        return cut
    }

    /// Her line for "coffee near me": the nearest few, by name and distance.
    public static func nearLine(_ ask: PlaceAsk, found: [PlaceFound], metric: Bool) -> String {
        let shown = found.filter { $0.meters.isFinite && $0.meters >= 0 && $0.meters <= nearMeters }
            .sorted { $0.meters < $1.meters }
            .compactMap { p in name(p.name).map { "\($0), \(distance(p.meters, metric: metric))" } }
            .prefix(limit)
        guard !shown.isEmpty else { return "I couldn't find any \(ask.what) near you." }
        var items = Array(shown)
        if items.count > 1 { items[items.count - 1] = "and " + items[items.count - 1] }
        return "Nearest \(ask.what): " + items.joined(separator: "; ") + "."
    }

    /// Her line for "how long to drive to the airport": the time and distance to the place Maps found, named.
    public static func routeLine(_ ask: PlaceAsk, place: String?, seconds: Double?, meters: Double?, metric: Bool) -> String {
        guard let place else { return "I couldn't find \(ask.what) near you." }
        guard let seconds, seconds.isFinite, seconds > 0 else { return "I couldn't work out a route to \(name(place) ?? ask.what)." }
        let called = name(place) ?? ask.what
        let how = ask.walking ? "on foot" : "by car"
        let far = meters.flatMap { $0.isFinite && $0 > 0 ? ", \(distance($0, metric: metric))" : nil } ?? ""
        return "About \(duration(seconds)) \(how) to \(called)\(far)."
    }
}
