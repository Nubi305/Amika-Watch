import Foundation

// docs/briefs/errands.md step 7: "text Sam that I'm running late", "call Mom". She opens the system's message sheet or
// call prompt, prefilled; the person sends or calls. She never sends or dials by herself: the sheet waits for their Send
// (MFMessageComposeViewController) and iOS asks before any call an app starts (a tel: link). A name is looked up in
// their contacts on the iPhone, and only once iOS allows it; nothing of their contacts leaves the phone.
// A closed grammar (D-431/D-434): the whole utterance is one of the forms below; "I texted Sam", "should I call him",
// "call it a day" are talk.

/// What a message or call order asks.
public struct ComposeOrder: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case message, call, facetime }
    public var kind: Kind
    /// Who, as they said it: "Sam", "mom", "555 0100".
    public var to: String
    /// The message's words, prefilled in the sheet; nil for a call or a message with no words yet.
    public var body: String?

    public init(kind: Kind, to: String, body: String? = nil) {
        self.kind = kind
        self.to = to
        self.body = body
    }
}

/// One of their contacts, as the phone hands it to the matcher: names and phone numbers only.
public struct ComposeContact: Sendable, Equatable {
    public var name: String
    public var nickname: String
    public var numbers: [String]

    public init(name: String, nickname: String = "", numbers: [String]) {
        self.name = name
        self.nickname = nickname
        self.numbers = numbers
    }
}

public enum HandsCompose {
    public static let cannotText = "This iPhone can't send messages."
    public static let cannotCall = "This iPhone can't make calls."
    /// The lead's review, SHOULD 4: asked from the Watch (or with the iPhone locked), nothing is shown unseen.
    public static let openIPhone = "Open Amika on your iPhone and ask me again: I can only bring that up while it's open."
    public static let contactsDenied = "I need access to your contacts to find them by name; you can allow it for Amika in Settings."
    public static let maxBody = 300

    static let lead = #"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let who = #"([\p{L}0-9][\p{L}0-9' .+()-]{0,40}?)"#
    static let patterns: [String] = [
        // 0: a message: "text Sam that I'm running late", "message mom saying happy birthday", "send a text to Sam".
        lead + #"(?:text|message|imessage|send (?:a )?(?:text|message|imessage) to|write (?:a )?(?:text|message) to|shoot (?:a )?text to)\s+"# + who + #"(?:\s+(?:saying|that says|to say|that|and say|and tell (?:him|her|them))\s+(.{1,300}))?$"#,
        // 1: a call: "call Sam", "phone my sister", "dial 555 0100", "FaceTime Sam" (a call prompt either way).
        lead + #"(?:call|phone|dial|facetime)\s+"# + who + #"(?:\s+(?:now|for me|please|on speaker))?$"#,
    ]
    /// hands-more item 3: "text Mum I'm on my way", with no "that" or "saying": a name of one or two words (after an
    /// optional "my"), then words that can only open a message (a closed list), then the message.
    static let starters = ["i", "i'm", "im", "i'll", "i've", "i'd", "we", "we're", "we'll", "you", "you're", "are", "can",
                           "could", "will", "would", "don't", "dont", "do", "did", "have", "be", "see", "running",
                           "happy", "thanks", "thank", "love", "where", "what", "when", "how", "hi", "hello", "sorry",
                           "good", "let's", "lets", "just", "leaving", "almost", "here", "home", "ok", "okay",
                           "it's", "miss", "congrats", "congratulations", "goodnight", "dinner", "lunch"]
    static let bare = HandsPattern(lead + #"(?:text|message|imessage)\s+((?:my\s+)?[\p{L}][\p{L}'.-]*(?:\s+[\p{L}][\p{L}'.-]*)??)\s+((?:"#
                                   + starters.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|") + #")\b.{0,300})$"#)
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) && bare.regex != nil }

    /// Never a person to text or call: pronouns with no one named, "call it a day", "call off", "message received".
    static let notAName = HandsPattern(#"^(?:me|you|him|her|them|us|it|that|this|back|off|out|up|in|over|received|a|an|the|someone|somebody|anyone|everyone|people|nobody|myself|yourself|later|soon|tomorrow|tonight|today|is|was|are|were|has|had|keeps|died|dead|broke|rang|went|me's)\b"#)

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text)
        while let last = s.last, "?!".contains(last) { s.removeLast() }
        if s.hasSuffix("."), !s.lowercased().contains(" that "), !s.lowercased().contains(" saying ") { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    public static func order(_ text: String) -> ComposeOrder? {
        // A question is talk: "should I text Sam?" never matches the lead; a bare "text Sam?" is a question too.
        if text.trimmingCharacters(in: .whitespaces).hasSuffix("?") { return nil }
        let s = said(text)
        let low = s.lowercased()
        if let m = bare.search(low), let rawWho = m.group(1), let rawBody = m.group(2) {
            // the shortest name before a word that opens a message: "text Sam Lee I'm outside" is Sam Lee
            let name = ((s as NSString).substring(with: (low as NSString).range(of: rawWho))).trimmingCharacters(in: .whitespaces)
            let r = (low as NSString).range(of: rawBody, options: .backwards)
            let body = (s as NSString).substring(with: r).trimmingCharacters(in: .whitespaces)
            let first = name.lowercased().split(separator: " ").first.map(String.init) ?? ""
            let connectors: Set<String> = ["that", "saying", "says", "to", "and", "tell", "say"]
            let named = Set(name.lowercased().split(separator: " ").map(String.init))
            if !name.isEmpty, !notAName.matches(name.lowercased()), !starters.contains(first), !body.isEmpty, named.isDisjoint(with: connectors) {
                return ComposeOrder(kind: .message, to: name, body: String(body.prefix(maxBody)))
            }
        }
        for (i, kind) in [(0, ComposeOrder.Kind.message), (1, .call)] {
            guard let m = compiled[i].search(low), let rawWho = m.group(1) else { continue }
            let range = (low as NSString).range(of: rawWho)
            let to = range.location == NSNotFound ? rawWho : (s as NSString).substring(with: range)
            let name = to.trimmingCharacters(in: CharacterSet(charactersIn: " ,."))
            guard !name.isEmpty, !notAName.matches(name.lowercased()) else { return nil }
            var body: String?
            if kind == .message, let b = m.group(2) {
                let r = (low as NSString).range(of: b, options: .backwards)
                body = (r.location == NSNotFound ? b : (s as NSString).substring(with: r)).trimmingCharacters(in: .whitespaces)
                if body?.isEmpty == true { body = nil }
            }
            // the lead's review, NIT 8: "facetime Sam" opens FaceTime, not a phone call
            let asked = kind == .call && low.range(of: #"\bfacetime\b"#, options: .regularExpression) != nil ? .facetime : kind
            return ComposeOrder(kind: asked, to: name, body: body.map { String($0.prefix(maxBody)) })
        }
        return nil
    }

    public static func asks(_ text: String) -> Bool { order(text) != nil }

    static func reply(_ text: String) -> HandsReply? {
        guard let order = order(text) else { return nil }
        return HandsReply(text: order.kind == .message ? cannotText : cannotCall, actions: [.compose(order)])
    }

    // MARK: who they mean

    public enum Match: Sendable, Equatable {
        case one(name: String, number: String)
        case several([String])
        case none
        /// A number said out loud: no contact needed.
        case number(String)
    }

    /// The digits of a spoken number, when what they said is one ("555 0100", "+1 555-0100").
    public static func number(_ said: String) -> String? {
        let allowed = CharacterSet(charactersIn: "0123456789+ -().")
        guard said.unicodeScalars.allSatisfy(allowed.contains) else { return nil }
        let digits = said.filter { $0.isNumber || $0 == "+" }
        return digits.filter(\.isNumber).count >= 3 ? digits : nil
    }

    public static let family: [String: [String]] = [
        "mom": ["mom", "mum", "mother", "mommy", "mama"], "mum": ["mom", "mum", "mother", "mummy", "mama"],
        "dad": ["dad", "father", "daddy", "papa"],
    ]

    /// Their contact for the name: exact full name, then nickname, then first name; "my mom" finds a "Mom" contact.
    public static func match(_ said: String, contacts: [ComposeContact]) -> Match {
        if let n = number(said) { return .number(n) }
        var want = said.lowercased().trimmingCharacters(in: .whitespaces)
        if want.hasPrefix("my ") { want = String(want.dropFirst(3)) }
        let usable = contacts.filter { !$0.numbers.isEmpty }
        func pick(_ found: [ComposeContact]) -> Match? {
            if found.count == 1, let c = found.first, let n = c.numbers.first { return .one(name: c.name, number: n) }
            if found.count > 1 { return .several(found.map(\.name)) }
            return nil
        }
        let aliases = family[want] ?? [want]
        if let m = pick(usable.filter { aliases.contains($0.name.lowercased()) }) { return m }
        if let m = pick(usable.filter { aliases.contains($0.nickname.lowercased()) }) { return m }
        if let m = pick(usable.filter { $0.name.lowercased().split(separator: " ").first.map(String.init) == want }) { return m }
        return .none
    }

    // MARK: her lines

    // The lead's review, SHOULD 3 (errands) and MUST 1 (hands-more): no name read from their contacts is filed in her
    // history (it reaches the Mac). Her lines name no contact, but for `several`, which says the names aloud so they
    // can pick and files `severalHistory` instead; only the word they said themselves, already in their own turn.
    public static let messageReady = "Your message is ready; send it when you're happy with it."
    public static func messagePickRecipient(_ said: String) -> String { "I couldn't find \(said) in your contacts; choose who it goes to in the message." }
    public static let callAsked = "Calling once you confirm."
    public static let facetimeAsked = "Starting FaceTime once you confirm."
    public static func notFound(_ said: String) -> String { "I couldn't find \(said) in your contacts." }
    public static func several(_ said: String) -> String { "You have more than one \(said) in your contacts; say their full name." }
    /// hands-more item 3: several contacts fit; she asks which by first and last name, never reading a number. Said
    /// only: the turn files `severalHistory(said)` (PhoneCompose: HandsErrandResult's history).
    public static func several(_ said: String, _ names: [String]) -> String {
        let named = Array(Set(names.map(shown).filter { !$0.isEmpty })).sorted().prefix(3)
        let list = named.count == 2 ? named.joined(separator: " or ") : named.joined(separator: ", ")
        return named.count < 2 ? several(said) : "Which \(said) do you mean: \(list)? Say their first and last name."
    }
    /// What her history keeps of `several`: no contact's name.
    public static func severalHistory(_ said: String) -> String { "I asked which \(said) in their contacts they meant." }

    /// A name as she says it back (a contact's name field is theirs, not hers to follow): letters, digits, spaces and
    /// plain punctuation, at most 40 characters. Nothing in it is ever read as an order.
    public static func shown(_ name: String) -> String {
        let kept = name.unicodeScalars.filter { CharacterSet.letters.contains($0) || CharacterSet.decimalDigits.contains($0) || " '.-".unicodeScalars.contains($0) }
        return String(String(String.UnicodeScalarView(kept)).prefix(40)).trimmingCharacters(in: .whitespaces)
    }
}
