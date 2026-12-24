import Foundation

// reach step 3 (the lead's ruling, 2026-12-24): "take me to X", "directions to X", "navigate to X", "how do I get to
// X" and the like are read by structure, not by a list of sentences: what is left once the greeting, the asking words
// and the closing words are taken off is one of a few frames, a place, and maybe how (on foot, by bus). She answers
// with Maps' time and an "Open in Maps" button the person taps; she opens nothing by herself (ReachButton). "Where am
// I" is the street and town of the phone's own location, kept nowhere.
// Tuned on the `dev` three quarters of evals/reach/ways.jsonl only; the `held` quarter is run by ReachWaysTests.

/// What a places answer offers under her line. A tap of theirs opens it; nothing opens without one.
public enum ReachButton: Sendable, Equatable {
    /// Apple Maps with the way to this place.
    case maps(name: String, latitude: Double, longitude: Double, mode: ReachAsk.Mode)
    /// Amika's page in the iPhone's Settings, where Location is switched on.
    case locationSettings

    public static let mapsTitle = "Open in Maps"
    /// Under the button when its tap opened nothing.
    public static let didNotOpen = "That didn't open."

    /// What a tap asks for, in words: shown instead of opening anything when a UI test taps the button.
    public var askedFor: String {
        switch self {
        case .maps(let name, _, _, let mode): "Maps asked for: \(name), \(mode.rawValue)"
        case .locationSettings: "Settings asked for: Amika"
        }
    }

    /// Whether her line is the answer this button came with: a turn whose line became something else (care's reply to
    /// a late flag, a stopped turn's end) shows no button. A place's button goes under a line that names the place.
    public func belongs(under line: String) -> Bool {
        switch self {
        case .maps(let name, _, _, _): !name.isEmpty && line.range(of: name, options: .caseInsensitive) != nil
        case .locationSettings: line == Reach.locationOff || line == Reach.locationOffOnWatch
        }
    }

    public var title: String {
        switch self {
        case .maps: Self.mapsTitle
        case .locationSettings: "Open Settings"
        }
    }

    /// What VoiceOver reads for the button.
    public var label: String {
        switch self {
        case .maps(let name, _, _, let mode):
            "Open Maps with the way to \(name)\(mode == .walk ? " on foot" : mode == .transit ? " by transit" : "")"
        case .locationSettings: "Open Amika's page in Settings to allow location"
        }
    }

    /// The same place for the Watch's own Maps (ReachLinkMessage), for an ask from the wrist.
    public func link(id: String, timestamp: Double) -> ReachLinkMessage? {
        guard case .maps(let name, let latitude, let longitude, let mode) = self else { return nil }
        return .maps(id: id, timestamp: timestamp, name: name, latitude: latitude, longitude: longitude,
                     mode: ReachLinkMessage.Mode(rawValue: mode.rawValue) ?? .drive)
    }
}

/// The buttons under her lines, by turn. Memory only; the newest few, and none after Delete All.
public struct ReachButtons: Sendable, Equatable {
    public static let kept = 20
    private var byTurn: [String: ReachButton] = [:]
    private var order: [String] = []

    public init() {}

    public mutating func set(_ button: ReachButton, turn: String) {
        if byTurn[turn] == nil { order.append(turn) }
        byTurn[turn] = button
        while order.count > Self.kept { byTurn[order.removeFirst()] = nil }
    }

    public func button(turn: String?) -> ReachButton? { turn.flatMap { byTurn[$0] } }
    public mutating func clear() { (byTurn, order) = ([:], []) }
    public var count: Int { byTurn.count }
}

public extension Reach {
    // MARK: her lines

    /// Said after a time and a place: the way is one tap away, and that tap is theirs.
    static let tapForWay = "Tap Open in Maps for the way."
    static let tapOnWatch = "Tap Open in Maps on your Watch for the way."
    /// The way somewhere: Maps' time when it gave one, and where the button is.
    static func wayLine(to place: String, seconds: Double?, mode: ReachAsk.Mode, onWatch: Bool) -> String {
        let tap = onWatch ? tapOnWatch : tapForWay
        guard let seconds, seconds.isFinite, seconds > 0 else { return "I found \(place). \(tap)" }
        return routeLine(to: place, seconds: seconds, mode: mode) + " " + tap
    }
    static let whereToWay = "Where to? Tell me the place and I'll find the way there."
    /// iOS has not allowed Amika their location: said as it is, with the switch one tap away. Never "that needs a Mac".
    static let locationOff = "iOS hasn't allowed Amika to use your location, so I can't look that up. You can switch it on in Settings: tap Open Settings."
    static let locationOffOnWatch = "iOS hasn't allowed Amika to use your location, so I can't look that up. You can switch it on in Settings on your iPhone, under Amika, Location."
    static func locationOffLine(onWatch: Bool) -> String { onWatch ? locationOffOnWatch : locationOff }

    /// "Where am I": the street and town Maps gives for the phone's own location. With only their approximate
    /// location allowed, the street would be a guess: the town alone, and why.
    static func hereLine(street: String?, town: String?, precise: Bool) -> String {
        let street = precise ? street.flatMap { HandsPlaces.name($0) } : nil
        let town = town.flatMap { HandsPlaces.name($0) }
        switch (street, town) {
        case (let s?, let t?): return "You're on \(s) in \(t)."
        case (let s?, nil): return "You're on \(s)."
        case (nil, let t?):
            return precise ? "You're in \(t). Maps gave me no street for where you are."
                : "You're in or near \(t). With Precise Location off for Amika, that's as close as I can tell."
        case (nil, nil): return "I have your location, but Maps gave me no street or town for it."
        }
    }
    static let hereHistory = "I told them where they are."
    /// The street in Maps' short address ("12 Alder Street, Maple Falls"): what stands before the first comma, without a
    /// house number (a fix is never that sure), and nil when that is the town itself or nothing a street is called.
    static func street(inShort short: String?, town: String?) -> String? {
        guard let first = short?.split(separator: ",").first else { return nil }
        var words = first.split(separator: " ").map(String.init)
        while let lead = words.first, lead.contains(where: \.isNumber), words.count > 1 { words.removeFirst() }
        let street = words.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        guard !street.isEmpty, !street.contains(where: \.isNumber) || words.count > 1,
              street.lowercased() != town?.lowercased() else { return nil }
        return street
    }
    /// Stop came while Maps was asked: the turn ends with no button.
    static let wayStopped = "I didn't finish finding the way."

    /// Place reminders: where the one just set is listed (PlaceRemindersScreen, under What she can do).
    static let placeRemindListed = "It's listed in Settings, What she can do, Place reminders."
}

/// The structural reader. Internal to AmikaCore: `Reach.read` is the door.
enum ReachWays {
    struct Way: Equatable {
        /// nil: the place she last found ("how do I get there").
        var target: String?
        var mode: ReachAsk.Mode
    }

    // MARK: the words, made plain

    /// Lowercase, straight apostrophes, no punctuation but what a place name carries, one space between words, and a
    /// misspelled key word put right ("dirctions", "navagate", "tkae").
    static func plain(_ text: String) -> String {
        let low = MemoryRules.straight(text).lowercased()
        let kept = low.unicodeScalars.map { s -> Character in
            CharacterSet.alphanumerics.contains(s) || "'&-".unicodeScalars.contains(s) ? Character(s) : " "
        }
        return String(kept).split(separator: " ").map { fix(String($0)) }.joined(separator: " ")
    }

    static let keyWords = ["directions", "navigate", "navigation", "quickest", "fastest", "shortest"]
    static func fix(_ word: String) -> String {
        if word == "direction" || word == "dirs" { return "directions" }
        if word == "rout" { return "route" }
        if word == "tkae" || word == "taek" || word == "tke" { return "take" }
        if word == "u" { return "you" }
        guard word.count >= 7, !keyWords.contains(word) else { return word }
        let near = keyWords.map { ($0, Reach.distance(word, $0)) }.filter { $0.1 <= 2 }.sorted { $0.1 < $1.1 }
        return near.first?.0 ?? word
    }

    static let leads = HandsPattern(#"^(?:(?:hey|hi|hello|ok|okay|so|um|uh|well|please|pls|amika|now|and|yo)\s+)+"#)
    static let ends = HandsPattern(#"(?:\s+(?:please|pls|plz|thanks|thank you|right now|now|from here|for me|real quick|quickly|if you can|amika))+$"#)
    static let asking = HandsPattern(#"^(?:(?:can|could|would|will) (?:you|i|we)|i need you to|i want you to|i'd like you to|id like you to)\s+(?:please\s+)?"#)
    /// "... how do i get there" after "i need to get to the airport": the ask is the first half.
    static let thereTail = HandsPattern(#"^(?:i|we) (?:need|have|want|got|gotta|wanna) (?:to )?(?:get|go|be|head) (?:over )?(?:to|at) (.+?) (?:so )?how (?:do|can|would|should) (?:i|we) get there$"#)

    static let modeTail = HandsPattern(#"^(.+?)\s+(?:(?:by|on|via|taking|using|in)\s+(?:the\s+|a\s+|my\s+)?(foot|bus|train|transit|public transit|public transport|public transportation|subway|metro|tram|car)|(walking|driving))$"#)
    static func mode(_ word: String) -> ReachAsk.Mode {
        switch word {
        case "foot", "walking", "walk": .walk
        case "car", "driving", "drive": .drive
        default: .transit
        }
    }

    // MARK: the frames

    /// A frame whose words are an ask for the way whatever follows: only a thing that is plainly no place is refused.
    static let strong: [HandsPattern] = [
        HandsPattern(#"^(take|drive|walk|navigate|route|map|direct) (?:me|us) (?:back |over |on over )?to (.+)$"#),
        HandsPattern(#"^()(?:navigate|nav) (?:back |over )?to (.+)$"#),
        HandsPattern(#"^()(?:start|begin|open|launch) (?:the |a )?(?:navigation|navigating|nav|directions|route) to (.+)$"#),
        // "directions to X", "i need a route to X", "show me the way to X", "walking directions to X", "directions for X"
        HandsPattern(#"^(?:(?:i |we )?(?:need|want|wanna get|would like|'d like|d like) |get (?:me |us )?|give (?:me |us )?|show (?:me |us )?|pull up |open |find (?:me |us )?|have |got |send (?:me )?)?(?:the |some |a |any )?(?:(walking|driving|transit|bus|train|subway) )?(?:directions|route|navigation) to (?:get to |getting to )?(.+)$"#),
        HandsPattern(#"^()(?:what's|whats|what is|what are|what would be) (?:the |my )?(?:best |fastest |quickest |shortest |easiest |right )?(?:route|directions) to (?:get to )?(.+)$"#),
        HandsPattern(#"^()(?:what's|whats|what is|what would be) (?:the |my )?(?:best |fastest |quickest |shortest |easiest |right )?way to get to (.+)$"#),
        HandsPattern(#"^how (?:do|can|would|should|could) (?:i|we) (drive|walk) (?:over )?to (.+)$"#),
    ]
    /// A frame everyday talk uses too ("how do I get to sleep", "get me to laugh"): the thing after it must look like
    /// a place (`placeLike`).
    static let weak: [HandsPattern] = [
        HandsPattern(#"^()how (?:do|can|would|should|could|might) (?:i|we|you|one) (?:get|go|travel|head) (?:over )?to (.+)$"#),
        HandsPattern(#"^()how to (?:get|go) to (.+)$"#),
        HandsPattern(#"^(get|bring|guide|lead|point) (?:me|us) (?:back |over )?to (.+)$"#),
        HandsPattern(#"^()(?:show me how to|help me|help us) (?:get|go) (?:over )?to (.+)$"#),
    ]
    /// "The way to ..." is how talk asks how to do a thing ("the quickest way to calm down"): after it, only what is
    /// plainly a place (a house number, a word places are called by, someone's place, "the ..."/"a ..." and no word of talk).
    static let strict: [HandsPattern] = [
        HandsPattern(#"^()(?:(?:i |we )?(?:need|want) |show (?:me |us )?|tell (?:me |us )?|find (?:me |us )?)?(?:the |a )?way (?:to|for) (.+)$"#),
        HandsPattern(#"^()(?:what's|whats|what is|what would be) (?:the |my )?(?:best |fastest |quickest |shortest |easiest |right )?way to (.+)$"#),
        HandsPattern(#"^()which way (?:is it |do i go |do we go )?to (.+)$"#),
        // "directions for the vet" is the way there; "directions for the test", "for assembling the shelf" are not
        HandsPattern(#"^(?:(?:i |we )?(?:need|want) |get (?:me |us )?|give (?:me |us )?|show (?:me |us )?|find (?:me |us )?|any )?(?:the |some )?(?:(walking|driving|transit|bus|train|subway) )?directions for (.+)$"#),
    ]
    static let homeBare = HandsPattern(#"^how (?:do|can|would|should) (?:i|we) (get|go|drive|walk) (home|to work)$"#)
    static let there = HandsPattern(#"^(?:there|it|that place|that one|this place|that)$"#)

    // MARK: is it a place

    /// Not a place whatever the frame: a thing of talk, or a sentence that runs on past the place.
    static let never = HandsPattern(#"\b(?:is|was|are|were|will|said|say|says|if|when|where|what|who|why|how|while|because|but|with (?:her|him|them|you|me|this|that|it)|emotionally|mentally|in life|anymore|again|faster|sooner|earlier|tonight's)\b"#)
    static let abstract: Set<String> = ["point", "bottom", "level", "decision", "senses", "conclusion", "truth", "top", "end", "start", "beginning",
                                        "heart", "root", "stage", "yes", "no", "zero", "task", "tears", "water", "sleep", "bed", "believe", "laugh",
                                        "know", "be", "stop", "feel", "think", "trust", "forgive", "relax", "focus", "understand", "learn", "tell",
                                        "inbox", "terms", "grips", "peace", "closure", "happiness", "book", "song", "movie", "idea", "answer",
                                        "solution", "goal", "goals", "dream", "dreams", "future", "past", "present", "moment", "mess", "thinking",
                                        "day", "week", "queue", "budget", "plan", "politics", "conversation", "breakup", "recipe", "essay", "this",
                                        "that", "it", "him", "her", "them", "me", "us", "you", "myself", "yourself", "like", "more", "better",
                                        "time", "times", "page", "screen", "tab", "menu", "website", "site", "app", "chapter", "part", "speed",
                                        "weekend", "moon", "test", "medication", "steps", "weight", "compromise", "success"]
    static let placeNoun: Set<String> = ["station", "street", "st", "road", "rd", "avenue", "ave", "lane", "ln", "drive", "dr", "boulevard", "blvd",
                                         "park", "mall", "market", "school", "hospital", "airport", "office", "house", "place", "home", "work",
                                         "downtown", "uptown", "store", "shop", "cafe", "gym", "lake", "terminal", "hall", "stadium", "library",
                                         "pharmacy", "dentist", "vet", "doctor", "clinic", "bank", "hotel", "restaurant", "bar", "pub", "church",
                                         "temple", "mosque", "museum", "theater", "theatre", "cinema", "beach", "pier", "harbor", "port", "bridge",
                                         "square", "plaza", "center", "centre", "campus", "university", "college", "garage", "lot", "stop", "depot",
                                         "apartment", "building", "tower", "court", "trail", "trailhead", "zoo", "pool", "salon", "barber", "garden",
                                         "gardens", "supermarket", "grocery", "bakery", "laundromat", "diner", "motel", "hostel", "dock", "ferry"]

    /// The place words, or nil when what follows the frame is no place. `weak`: the frame is one talk uses too.
    static func place(_ raw: String, weak: Bool, strict: Bool = false) -> String? {
        let words = raw.split(separator: " ").map(String.init)
        guard !words.isEmpty, words.count <= 8, raw.count >= 3, !never.matches(raw), !Reach.notAPlace.matches(raw),
              !BrainSanitize.looksLikeOrders(raw, raw) else { return nil }
        let articles: Set<String> = ["the", "a", "an", "my", "our", "some"]
        let bare = words.drop { articles.contains($0) }.map { $0.replacingOccurrences(of: "'s", with: "") }
        guard let first = bare.first, let last = bare.last, !abstract.contains(first), !abstract.contains(last) else { return nil }
        // "assembling the shelf", "getting better": a doing, not a place (unless a place word follows: "Flushing Avenue")
        if first.hasSuffix("ing"), first.count > 5, !bare.contains(where: { placeNoun.contains($0) }) { return nil }
        guard weak else { return raw }
        // a house number, a word a place is called by, or a short name that is no word of talk
        if words.contains(where: { $0.first?.isNumber == true }) || bare.contains(where: { placeNoun.contains($0) }) { return raw }
        if words.contains(where: { $0.hasSuffix("'s") }) { return raw }  // "rowan's": someone's place
        if strict { return words.count > bare.count && bare.count <= 3 ? raw : nil }  // "the vet"; not "calm down"
        return bare.count <= 2 && words.count == bare.count ? raw : nil  // "bramblewick"; not "a good time"
    }

    static func strip(_ form: HandsPattern, _ s: String) -> String {
        form.regex?.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "") ?? s
    }

    // MARK: the read

    static func read(_ text: String) -> Way? {
        var s = plain(text)
        guard s.count >= 6, s.count <= 160 else { return nil }
        s = strip(leads, s)
        s = strip(ends, s)
        s = strip(asking, s)
        s = strip(leads, s)
        var how: ReachAsk.Mode?
        if let m = modeTail.search(s), let head = m.group(1), let word = m.group(2) ?? m.group(3) {
            (s, how) = (head, mode(word))
            s = strip(ends, s)
        }
        if let m = thereTail.search(s), let p = m.group(1) {
            return place(p, weak: true).map { Way(target: anchor($0), mode: how ?? .drive) }
        }
        if let m = homeBare.search(s), let verb = m.group(1), let where_ = m.group(2) {
            return Way(target: where_ == "home" ? "home" : "work", mode: how ?? (verb == "walk" ? .walk : .drive))
        }
        for (forms, isWeak, isStrict) in [(strong, false, false), (strict, true, true), (weak, true, false)] {
            for form in forms {
                guard let m = form.search(s), var rest = m.group(2) else { continue }
                let said = m.group(1) ?? ""
                let framed: ReachAsk.Mode? = ["walk", "walking"].contains(said) ? .walk : ["drive", "driving"].contains(said) ? .drive
                    : ["transit", "bus", "train", "subway"].contains(said) ? .transit : nil
                if let h = how, let f = framed, h != f { return nil }  // "walk me there by bus": not read
                rest = strip(ends, rest)
                if there.matches(rest) { return Way(target: nil, mode: framed ?? how ?? .drive) }
                if rest == "my car" || rest == "the car" || rest == "where i parked" { return Way(target: "my car", mode: framed ?? how ?? .walk) }
                guard let p = place(rest, weak: isWeak, strict: isStrict) else { return nil }
                return Way(target: anchor(p), mode: framed ?? how ?? .drive)
            }
        }
        return nil
    }

    /// Home and work as they set them (Reach.anchors), else the words as said.
    static func anchor(_ place: String) -> String { Reach.anchors[place] ?? Reach.anchors[place.replacingOccurrences(of: "my ", with: "")] ?? place }

    // MARK: where am I

    static let hereForms = HandsPattern(#"^(?:(?:do you know|tell me|show me|say) )?(?:where (?:exactly )?(?:am i|are we|is this|i am|we are)(?: exactly)?(?: at)?|(?:what|which) (?:street|road|town|city|part of town|neighborhood|neighbourhood) (?:am i|are we|is this)(?: on| in| at)?|(?:what's|whats|what is) (?:my|our) (?:current )?location|(?:what's|whats|what is) (?:the|this) (?:address|street)(?: here| called)?|what address (?:am i|are we) at)(?: right now| now| at the moment)?$"#)

    static func asksWhere(_ text: String) -> Bool {
        var s = plain(text)
        guard s.count <= 80 else { return false }
        s = strip(leads, s)
        s = strip(asking, s)
        s = strip(ends, s)
        return hereForms.matches(s)
    }

    static var allFormsCompile: Bool {
        (strong + strict + weak + [leads, ends, asking, thereTail, modeTail, homeBare, there, never, hereForms]).allSatisfy { $0.regex != nil }
    }
}
