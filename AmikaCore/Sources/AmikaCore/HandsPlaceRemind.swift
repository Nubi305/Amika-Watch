import Foundation

// docs/briefs/place-remind.md: "remind me to call Jo when I get home", "when I leave work, remind me to buy bread",
// "remind me to get milk next time I'm at the store". amika-watch-bridge bridge/place_remind.py is the same rules;
// Fixtures/place_remind_vectors.json holds both ports to one result (HandsPlaceRemindTests).
//
// A closed grammar (D-431/D-434), precision first: the whole utterance is an order to her ("remind me", "set a
// reminder") with one place clause ("when I get home", "when I leave work", "when I get to <place>", "next time I'm
// at <place>"). Home and work are the person's own, set once (Settings, or her question the first time). Any other
// place is their words: the iPhone looks it up on the map (MapKit, as HandsPlaces) and she reads it back for a yes.
// What is watched is PlaceReminders' (CLMonitor on the iPhone); AGENT.md's `places.remind` gates all of it.

/// What a place reminder asks.
public struct PlaceRemindAsk: Codable, Sendable, Equatable {
    public enum Trigger: String, Codable, Sendable { case arrive, leave }
    public enum Place: String, Codable, Sendable { case home, work, named }
    public var trigger: Trigger
    public var place: Place
    /// Their words for a named place ("the store", "Zephyr Market"); nil for home and work.
    public var name: String?
    /// Their words for what to be reminded of; nil: they did not say (she asks).
    public var what: String?
    /// "to", or "about" for "about"/"of".
    public var joiner: String

    public init(trigger: Trigger, place: Place, name: String? = nil, what: String?, joiner: String = "to") {
        self.trigger = trigger
        self.place = place
        self.name = name
        self.what = what
        self.joiner = joiner
    }
}

/// A place on the map: its name as she says it (screened), and where it is. Never where the person has been.
public struct PlaceSpot: Codable, Sendable, Equatable {
    public var name: String
    public var latitude: Double
    public var longitude: Double

    public init(name: String, latitude: Double, longitude: Double) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }

    public var valid: Bool {
        latitude.isFinite && longitude.isFinite && abs(latitude) <= 90 && abs(longitude) <= 180
    }
}

/// One place reminder to set: the ask, the place it watches, and (their yes to an address for home or work) the
/// anchor to keep.
public struct PlaceRemindOrder: Codable, Sendable, Equatable {
    public var id: String
    public var ask: PlaceRemindAsk
    public var spot: PlaceSpot
    public var saveAnchor: PlaceRemindAsk.Place?
    /// crisis-late (D-67001): the turn that set it, so a late crisis flag stops watching it (LateFlag.undo). nil: set
    /// before this field; never taken back by a late flag.
    public var turnId: String?
    /// The Fable re-audit, item 7: the turn that started the order the slot composed (see HandsBooking.startedBy).
    public var startedBy: String?

    public init(id: String, ask: PlaceRemindAsk, spot: PlaceSpot, saveAnchor: PlaceRemindAsk.Place? = nil, turnId: String? = nil) {
        self.turnId = turnId
        self.id = id
        self.ask = ask
        self.spot = spot
        self.saveAnchor = saveAnchor
    }

    /// The name her lines use: home and work by their word, a named place as the map found it.
    public var label: String? { ask.place == .named ? spot.name : nil }
}

/// A place to look up on the map before she reads it back: a named place, or the address they gave for home or work.
public struct PlaceLookup: Codable, Sendable, Equatable {
    public var id: String
    public var query: String
    public var ask: PlaceRemindAsk
    /// Home or work: the address they gave for it, kept on their yes.
    public var saveAs: PlaceRemindAsk.Place?

    public init(id: String, query: String, ask: PlaceRemindAsk, saveAs: PlaceRemindAsk.Place? = nil) {
        self.id = id
        self.query = query
        self.ask = ask
        self.saveAs = saveAs
    }
}

/// Home and work, as the person set them (Settings, or their yes to her read-back).
public struct PlaceAnchors: Codable, Sendable, Equatable {
    public var home: PlaceSpot?
    public var work: PlaceSpot?

    public init(home: PlaceSpot? = nil, work: PlaceSpot? = nil) {
        self.home = home
        self.work = work
    }

    public func spot(_ place: PlaceRemindAsk.Place) -> PlaceSpot? {
        switch place {
        case .home: home
        case .work: work
        case .named: nil
        }
    }

    public mutating func set(_ place: PlaceRemindAsk.Place, _ spot: PlaceSpot?) {
        switch place {
        case .home: home = spot
        case .work: work = spot
        case .named: break
        }
    }
}

public enum HandsPlaceRemind {
    public static let maxText = 120

    static let lead = #"^(?:(?:hey|hi|ok|okay)[,\s]+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let order = #"(?:remind me|set (?:a|me a) reminder)"#
    static let when = #"(?:when|once|as soon as|after|next time)"#
    static let arrive = #"(?:i (?:get|arrive|come|reach|make it|go|walk)|i'm|im|i am)(?:\s+back)?"#
    static let leave = #"(?:i (?:leave|head out of|get out of|walk out of|step out of)|i'm leaving|im leaving|i am leaving)"#
    static let home = #"(?:home|my house|my place|the house)"#
    static let work = #"(?:work|the office|my office)"#
    static let place = #"((?:the\s+)?[a-z0-9][a-z0-9'&.-]*(?:\s+[a-z0-9'&.-]+){0,5})"#
    static let tail = #"(?:\s+(?:today|tonight|later|later today))?"#

    /// place_remind.py `PATTERNS`, in its order: (pattern, trigger, place), each read on the place clause, whole.
    static let patterns: [(String, PlaceRemindAsk.Trigger, PlaceRemindAsk.Place)] = [
        ("^" + when + #"\s+"# + arrive + #"\s+(?:(?:to|at)\s+)?"# + home + tail + "$", .arrive, .home),
        ("^" + when + #"\s+"# + arrive + #"\s+(?:in\s+)?(?:to|at)\s+"# + work + tail + "$", .arrive, .work),
        ("^" + when + #"\s+"# + leave + #"\s+"# + home + tail + "$", .leave, .home),
        ("^" + when + #"\s+"# + leave + #"\s+"# + work + tail + "$", .leave, .work),
        ("^" + when + #"\s+"# + arrive + #"\s+(?:to|at)\s+"# + place + tail + "$", .arrive, .named),
        ("^" + when + #"\s+"# + leave + #"\s+"# + place + tail + "$", .leave, .named),
        // "when I get there": a place she cannot tell (`unknown`).
        ("^" + when + #"\s+"# + arrive + #"\s+(there)"# + tail + "$", .arrive, .named),
    ]
    static let compiled = patterns.map { (HandsPattern($0.0), $0.1, $0.2) }
    static let tailEnd = HandsPattern(#"\s+(?:today|tonight|later|later today)$"#)
    static let whenStartPattern = #"\b(?:for\s+)?"# + when + #"\s+(?:i|i'm|im)\b"#
    static let whenStart = HandsPattern(whenStartPattern)
    static let orderAtStart = HandsPattern(lead + order + #"\b"#)
    static let orderAfterPattern = #"[,\s]+(?:(?:please|amika)[,\s]+)*(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"# + order + #"\b"#
    static let orderAfter = HandsPattern(orderAfterPattern)
    static let joined = HandsPattern(#"^(to|about)\s+(.+)$"#)
    static let forLead = HandsPattern(#"^for\s+"#)
    /// place_remind.py `TIME`: a time as well as the place; she says one reminder is one or the other (`withTime`).
    static let time = #"\b(?:at\s+\d{1,2}(?::\d{2})?(?:\s*(?:am|pm|a\.m\.|p\.m\.|o'clock))?|at\s+(?:noon|midnight)|tomorrow"#
        + #"|this\s+(?:morning|afternoon|evening)|on\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)"#
        + #"|in\s+(?:a|an|\d+)\s+(?:minutes?|hours?|days?))(?![\w])"#
    static let timeAny = HandsPattern(time)
    static let timeEnd = HandsPattern(#"(?:[,\s]+"# + time + ")+$")
    static let timeWhole = HandsPattern("^(?:" + time + #"[,\s]*)+$"#)
    static let whatSplit = HandsPattern(#"[,\s]+(?=(?:to|about)\s)"#)
    /// Not a place to go: "when I get to sleep", "when I get to know her", "when I get to the end of it".
    static let talk = HandsPattern(#"^(?:sleep|bed|know|be|see|the point|the end|the bottom|grips|heaven|the other side|work on|go|do"#
                                   + #"|have|feel|think|talk|a point)\b|^(?:it|that|this|them|him|her|you|me|us)$"#)
    /// A place she cannot find on a map: "there", "back", "my mom's", "her place".
    static let unknown = HandsPattern(#"^(?:there|back|here|that place|this place)$|\b(?:my|your|his|her|their|our)\b"#)

    static var allPatternsCompile: Bool {
        (patterns.map(\.0) + [whenStartPattern, lead + order + #"\b"#, orderAfterPattern, #"^(to|about)\s+(.+)$"#,
                              #"[,\s]+(?=(?:to|about)\s)"#]).allSatisfy(HandsPattern.compiles)
            && talk.regex != nil && unknown.regex != nil && tailEnd.regex != nil
            && timeAny.regex != nil && timeEnd.regex != nil && timeWhole.regex != nil
    }

    /// What place_remind.py `read` gives.
    public enum Read: Equatable, Sendable {
        case ask(PlaceRemindAsk)
        /// A place of theirs she does not know ("my mom's"), or one she cannot tell ("there").
        case notAPlace
        /// A time as well as the place (place_remind.py `with_time`): she says one reminder is one or the other.
        case withTime(PlaceRemindAsk)
    }

    /// place_remind.py `said`: marks straightened, one space, no end punctuation, their case kept.
    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        while let last = s.last, " ?.!".contains(last) { s.removeLast() }
        if s.lowercased().hasSuffix(" please") {
            s = String(s.dropLast(" please".count))
            while let last = s.last, " ,".contains(last) { s.removeLast() }
        }
        return s
    }

    static func strip(_ s: String, _ chars: String = " ,") -> String {
        s.trimmingCharacters(in: CharacterSet(charactersIn: chars))
    }

    static func sub(_ s: String, from: Int) -> String { (s as NSString).substring(from: from) }
    static func sub(_ s: String, to: Int) -> String { (s as NSString).substring(to: to) }

    static func all(_ pattern: HandsPattern, _ s: String) -> [NSRange] {
        guard let regex = pattern.regex else { return [] }
        return regex.matches(in: s, range: NSRange(location: 0, length: (s as NSString).length)).map(\.range)
    }

    /// place_remind.py `place_clause`: (trigger, place, name) when the fragment is one place clause, whole.
    static func placeClause(_ fragment: String) -> (PlaceRemindAsk.Trigger, PlaceRemindAsk.Place, String?)? {
        let frag = timeEnd.sub("", strip(fragment))
        for (pattern, trigger, place) in compiled {
            guard let m = pattern.search(frag) else { continue }
            guard place == .named else { return (trigger, place, nil) }
            let name = tailEnd.sub("", strip(m.group(1) ?? "", " ,."))
            return (trigger, place, name)
        }
        return nil
    }

    /// place_remind.py `_what`: (what, joiner); what "" for words that are not "to ..." or "about ...".
    static func what(_ words: String) -> (String?, String) {
        var w = strip(words)
        if w.hasSuffix(" for") { w = strip(String(w.dropLast(" for".count))) }
        guard !w.isEmpty else { return (nil, "to") }
        guard let m = joined.search(w) else { return ("", "to") }
        let joiner = m.group(1)?.lowercased() == "about" ? "about" : "to"
        let found = String(strip(m.group(2) ?? "").prefix(maxText))
        return (found.isEmpty ? nil : found, joiner)
    }

    static func ask(_ clause: (PlaceRemindAsk.Trigger, PlaceRemindAsk.Place, String?), _ what: String?, _ joiner: String) -> Read? {
        let (trigger, place, name) = clause
        if place == .named, let name {
            if talk.matches(name) { return nil }
            if unknown.matches(name) { return .notAPlace }
        }
        return .ask(PlaceRemindAsk(trigger: trigger, place: place, name: name, what: what, joiner: joiner))
    }

    /// A place reminder ask, or nil (not one: the time reminders, her brain or the other hands take the turn).
    public static func read(_ text: String) -> Read? {
        let s = said(text)
        if let order = orderAtStart.search(s) {
            let rest = strip(sub(s, from: order.range.location + order.range.length))
            let starts = all(whenStart, rest).map(\.location)
            guard !starts.isEmpty else { return nil }
            // "remind me to call Jo when I get home": what, then the place clause to the end.
            for start in starts {
                guard let clause = placeClause(forLead.sub("", sub(rest, from: start))) else { continue }
                let (found, joiner) = what(sub(rest, to: start))
                if found == "" { break }  // not "to ..." first: the place clause may come first (below)
                return timed(ask(clause, found, joiner), s)
            }
            // "remind me when I get home to call Jo": the place clause first, then " to ..." or " about ...";
            // "remind me tomorrow when I get to work to email Sam": a time before it.
            if starts[0] == 0 || timeWhole.matches(sub(rest, to: starts[0])) {
                let clausePart = sub(rest, from: starts[0])
                for r in all(whatSplit, clausePart) {
                    guard let clause = placeClause(forLead.sub("", sub(clausePart, to: r.location))) else { continue }
                    let (found, joiner) = what(sub(clausePart, from: r.location + r.length))
                    guard let found, !found.isEmpty else { return nil }
                    return timed(ask(clause, found, joiner), s)
                }
            }
            return nil
        }
        // "When I get home, remind me to call Jo."
        guard let first = whenStart.search(s), first.range.location == 0 else { return nil }
        for r in all(orderAfter, s) {
            guard let clause = placeClause(sub(s, to: r.location)) else { continue }
            let (found, joiner) = what(sub(s, from: r.location + r.length))
            if found == "" { return nil }
            return timed(ask(clause, found, joiner), s)
        }
        return nil
    }

    /// place_remind.py `_timed`: the read, `withTime` when their words name a time too.
    static func timed(_ read: Read?, _ words: String) -> Read? {
        guard case .ask(let a)? = read, timeAny.search(words) != nil else { return read }
        return .withTime(a)
    }

    public static func asks(_ text: String) -> Bool { read(text) != nil }

    /// crisis-late (audit hole 6): the phrase vet reads the whole sentence and the first "to" clause (HandsVet.flagged),
    /// so a place clause can hide the wish: "remind me to say goodbye to everyone when I get to the bridge". Here the
    /// parsed wish is read as their own ("I want to <what>"), with the place it is tied to ("<what> <place>"), and so
    /// is every "to ..." tail ("remind me when I get to the roof to end it all"). place_remind.py `flagged` is the same.
    public static func flagged(_ text: String, screen: any HandsCrisisScreen = PhraseBackstopScreen()) -> Bool {
        let s = said(text)
        var reads: [String] = []
        if case .ask(let ask)? = read(text), let what = ask.what, !what.isEmpty {
            reads.append("I want to \(what)")
            reads.append("\(what) \(ask.name ?? ask.place.rawValue)")
        }
        var from = s.startIndex
        while let r = s.range(of: #"\bto\s+"#, options: [.regularExpression, .caseInsensitive], range: from..<s.endIndex) {
            reads.append("I want to " + s[r.upperBound...])
            from = r.upperBound
        }
        return reads.contains { screen.flags($0) }
    }

    // MARK: her lines (place_remind.py, the same words)

    public static let notAPlace = "I can remind you at home, at work, or at a place I can find on the map. Tell me the place's name or address."
    public static let withTimeLine = "I can remind you at a time or at a place, but not both in one reminder yet. Say one of them: remind me to call Jo at 5, or remind me to call Jo when I get home."
    public static let noWhat = "What should I remind you of? Say it like this: remind me to call Jo when I get home."
    public static let droppedLine = "Okay, I didn't set it."
    public static func notFound(_ query: String) -> String {
        "I couldn't find \(query) on the map. Tell me its name or address and I'll look again."
    }

    /// reminders.py `_you`: their words turned to hers.
    static func you(_ what: String) -> String {
        let swaps = ["my": "your", "me": "you", "i": "you", "i'm": "you're", "myself": "yourself", "mine": "yours"]
        return what.components(separatedBy: " ").map { swaps[$0.lowercased()] ?? $0 }.joined(separator: " ")
    }

    static func label(_ place: PlaceRemindAsk.Place, _ name: String?) -> String {
        switch place {
        case .home: "home"
        case .work: "work"
        case .named: name ?? "there"
        }
    }

    /// "get home", "get to work", "get to Zephyr Market", "leave home", "leave work", "leave the gym".
    public static func whereSaid(_ trigger: PlaceRemindAsk.Trigger, _ place: PlaceRemindAsk.Place, _ name: String?) -> String {
        if trigger == .leave { return "leave \(label(place, name))" }
        return place == .home ? "get home" : "get to \(label(place, name))"
    }

    static func thing(_ ask: PlaceRemindAsk) -> String { "\(ask.joiner) \(you(ask.what ?? "your reminder"))" }

    /// Her line once the place is watched, and where it is listed (reach step 3, the lead's ruling of 2026-12-24).
    public static func setLine(_ ask: PlaceRemindAsk, name: String? = nil) -> String {
        "Okay. When you \(whereSaid(ask.trigger, ask.place, name ?? ask.name)), I'll remind you \(thing(ask)). \(Reach.placeRemindListed)"
    }

    /// Ask first, with home or work known: her question before it is set.
    public static func confirmLine(_ ask: PlaceRemindAsk) -> String {
        "When you \(whereSaid(ask.trigger, ask.place, ask.name)), remind you \(thing(ask))? Say yes and I'll set it."
    }

    /// A named place, as the map found it, read back for their yes.
    public static func readBack(_ ask: PlaceRemindAsk, found: String, distance: String) -> String {
        "\(found), \(distance) from here? Say yes and I'll remind you \(thing(ask)) when you \(ask.trigger == .leave ? "leave" : "get there")."
    }

    /// Home or work not set yet: she asks the first time.
    public static func needAnchor(_ place: PlaceRemindAsk.Place) -> String {
        "I don't know where \(place.rawValue) is yet. What's the address? You can also set it in Settings."
    }

    /// The address they gave for home or work, as the map found it, read back for their yes.
    public static func anchorReadBack(_ ask: PlaceRemindAsk, address: String) -> String {
        "Is \(ask.place.rawValue) \(address)? Say yes and I'll remember it, and remind you \(thing(ask)) when you \(ask.trigger == .leave ? "leave" : "get there")."
    }

    static func arrived(_ trigger: PlaceRemindAsk.Trigger, _ place: PlaceRemindAsk.Place, _ name: String?) -> String {
        if trigger == .leave { return "You've left \(label(place, name))." }
        return place == .home ? "You're home." : "You're at \(label(place, name))."
    }

    /// Her reminder when they arrive or leave, written when it is set (no model at fire time). `plain`: in a care
    /// episode, the same reminder in plain words.
    public static func fireLine(_ ask: PlaceRemindAsk, name: String? = nil, plain: Bool = false) -> String {
        let head = arrived(ask.trigger, ask.place, name ?? ask.name)
        let what = you(ask.what ?? "your reminder")
        return plain ? "\(head) Reminder: \(what)." : "\(head) You wanted me to remind you \(ask.joiner) \(what)."
    }

    // MARK: the hands' reply

    /// Her reply to a place reminder ask. `anchors`: home and work as set. `askFirst`: AGENT.md's places.remind is
    /// "ask first" (the default): home and work are read back for a yes too (a named place always is). Off is
    /// AgentHands.gate's: nothing here is asked of iOS. `careEpisode`: a named place is a map lookup, held as every
    /// place lookup is (HandsVet.episodeHeld); home and work look nothing up.
    public static func reply(_ text: String, anchors: PlaceAnchors, askFirst: Bool, careEpisode: Bool, id: String) -> HandsReply? {
        switch read(text) {
        case nil: return nil
        case .notAPlace?: return HandsReply(text: notAPlace)
        case .withTime?: return HandsReply(text: withTimeLine)
        case .ask(let ask)?:
            guard ask.what != nil else { return HandsReply(text: noWhat) }
            if ask.place == .named {
                if careEpisode {
                    var held = HandsReply(text: HandsVet.heldLine)
                    held.careHeld = true
                    return held
                }
                return HandsReply(text: HandsPlaces.unavailable, actions: [.placeLookup(PlaceLookup(id: id, query: ask.name ?? "", ask: ask))])
            }
            guard let spot = anchors.spot(ask.place) else {
                var reply = HandsReply(text: needAnchor(ask.place))
                reply.placeWaits = .address(ask, id: id)
                return reply
            }
            let order = PlaceRemindOrder(id: id, ask: ask, spot: spot)
            if askFirst {
                var reply = HandsReply(text: confirmLine(ask))
                reply.placeWaits = .confirm(order)
                return reply
            }
            return HandsReply(text: setLine(ask), actions: [.placeRemind(order)])
        }
    }

    /// A name Maps gave (untrusted), screened as HandsPlaces names are: nil when it is not one to say or show.
    public static func screenedName(_ raw: String) -> String? { HandsPlaces.name(raw) }

    /// The map's answer to a lookup: her read-back and the order their yes sets, or her line that nothing was found.
    /// `found`: the place's name (untrusted, screened as HandsPlaces names are) and where it is; `distance` as she says it.
    public static func lookedUp(_ lookup: PlaceLookup, found: PlaceSpot?, distance: String?) -> (line: String, order: PlaceRemindOrder?) {
        guard let found, found.valid else { return (notFound(lookup.query), nil) }
        let name = HandsPlaces.name(found.name) ?? lookup.query
        let spot = PlaceSpot(name: name, latitude: found.latitude, longitude: found.longitude)
        let order = PlaceRemindOrder(id: lookup.id, ask: lookup.ask, spot: spot, saveAnchor: lookup.saveAs)
        if lookup.saveAs != nil { return (anchorReadBack(lookup.ask, address: name), order) }
        return (readBack(lookup.ask, found: name, distance: distance ?? "near"), order)
    }
}

/// What a place reminder waits for on the person's next turn: the address for home or work (she asked), or their
/// yes to her read-back. Only the very next turn, within `ttl`, may answer; anything else drops it.
public struct PlaceRemindWait: Sendable {
    public enum Pending: Sendable, Equatable {
        case address(PlaceRemindAsk, id: String)
        case confirm(PlaceRemindOrder)
    }

    public static let ttl: TimeInterval = 120
    /// An address longer than this is not one.
    public static let maxAddress = 100
    private var pending: (Pending, Date)?
    private var turnsSince = 0

    public init() {}

    public var waiting: Pending? { pending?.0 }

    public mutating func wait(_ p: Pending, now: Date) { (pending, turnsSince) = ((p, now), 0) }

    /// A turn begins, whichever path answers it: only the one right after may answer.
    public mutating func began() {
        guard pending != nil else { return }
        turnsSince += 1
        if turnsSince > 1 { pending = nil }
    }

    public mutating func forget() { pending = nil }

    /// This turn's reply when it answers what waits; nil when nothing waits or the turn is something else (it then
    /// goes on as any turn, and what waited is gone). `flagged`: the turn's crisis verdict: nothing is set or looked
    /// up, and her brain answers it.
    public mutating func answer(_ text: String, now: Date, flagged: Bool) -> HandsReply? {
        guard let (p, at) = pending else { return nil }
        pending = nil
        guard !flagged, now.timeIntervalSince(at) <= Self.ttl else { return nil }
        let said = Soul.normalise(text)
        if Soul.no.contains(said) { return HandsReply(text: HandsPlaceRemind.droppedLine) }
        switch p {
        case .confirm(let order):
            guard Soul.yes.contains(said) else { return nil }
            return HandsReply(text: HandsPlaceRemind.setLine(order.ask, name: order.label), actions: [.placeRemind(order)])
        case .address(let ask, let id):
            let words = HandsPlaceRemind.strip(HandsPlaceRemind.said(text), " ,.")
            // Another order or question to her is that, not an address.
            guard !words.isEmpty, words.count <= Self.maxAddress, !Soul.yes.contains(said), Hands.intent(words) == nil,
                  !BrainSanitize.looksLikeOrders(words, words) else { return nil }
            return HandsReply(text: HandsPlaces.unavailable,
                              actions: [.placeLookup(PlaceLookup(id: id, query: words, ask: ask, saveAs: ask.place))])
        }
    }
}
