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
        lead + #"(?:text|txt|message|imessage|send (?:a )?(?:text|txt|message|imessage) to|write (?:a )?(?:text|message) to|shoot (?:a )?text to)\s+"# + who + #"(?:\s+(?:saying|that says|to say|that|and say|and tell (?:him|her|them))\s+(.{1,300}))?$"#,
        // 1: a call: "call Sam", "phone my sister", "dial 555 0100", "FaceTime Sam" (a call prompt either way).
        lead + #"(?:call|phone|dial|facetime|ring|video (?:call|chat))\s+"# + who + #"(?:\s+(?:now|for me|please|on speaker|on facetime|on video|on the phone))?$"#,
        // 2 (real tasks round 6): "send Ken a text saying the meeting moved".
        lead + #"(?:send|shoot)\s+"# + who + #"\s+an?\s+(?:text|txt|message|imessage)(?:\s+(?:saying|that says|to say|that)\s+(.{1,300}))?$"#,
    ]
    /// hands-more item 3: "text Mum I'm on my way", with no "that" or "saying": a name of one or two words (after an
    /// optional "my"), then words that can only open a message (a closed list), then the message.
    static let starters = ["i", "i'm", "im", "i'll", "i've", "i'd", "we", "we're", "we'll", "you", "you're", "are", "can",
                           "could", "will", "would", "don't", "dont", "do", "did", "have", "be", "see", "running",
                           "happy", "thanks", "thank", "love", "where", "what", "when", "how", "hi", "hello", "sorry",
                           "good", "let's", "lets", "just", "leaving", "almost", "here", "home", "ok", "okay",
                           "it's", "miss", "congrats", "congratulations", "goodnight", "dinner", "lunch"]
    static let bare = HandsPattern(lead + #"(?:text|txt|message|imessage)\s+((?:my\s+)?[\p{L}][\p{L}'.-]*(?:\s+[\p{L}][\p{L}'.-]*)??)\s+((?:"#
                                   + starters.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|") + #")\b.{0,300})$"#)
    /// Real tasks round 6: "tell Jo I'll be there in 10", "let Rosa know I'm on my way": a message, when a name of
    /// one or two words is followed by words that can only open a message ("tell" needs one of `starters`, or "that").
    /// "tell me a joke", "let me know when it's done", "tell her I said hi" name no one (`notAName`): talk.
    static let tell = HandsPattern(lead + #"tell\s+((?:my\s+)?[\p{L}][\p{L}'.-]*(?:\s+[\p{L}][\p{L}'.-]*)??)\s+(?:that\s+)?((?:"#
                                   + starters.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|") + #")\b.{0,300})$"#)
    static let letKnow = HandsPattern(lead + #"let\s+((?:my\s+)?[\p{L}][\p{L}'.-]*(?:\s+[\p{L}][\p{L}'.-]*)?)\s+know\s+(?:that\s+)?(.{1,300})$"#)
    /// A number said digit by digit: "four one five two two two …".
    static let digitWords: [String: Character] = ["zero": "0", "oh": "0", "o": "0", "one": "1", "two": "2", "three": "3",
                                                  "four": "4", "five": "5", "six": "6", "seven": "7", "eight": "8", "nine": "9"]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool {
        patterns.allSatisfy(HandsPattern.compiles) && bare.regex != nil && tell.regex != nil && letKnow.regex != nil
            && spokenNumber.regex != nil && noWords.regex != nil && wordsLead.regex != nil
    }

    /// "call the number four one five two two two three three three three": a number said digit by digit, three
    /// digits or more, written as digits ("4152223333"); "the number" before it goes.
    static let spokenNumber = HandsPattern(#"\b(?:the number\s+)?((?:zero|oh|one|two|three|four|five|six|seven|eight|nine)(?:[\s-]+(?:zero|oh|one|two|three|four|five|six|seven|eight|nine)){2,})\b"#)
    static func digitsSaid(_ s: String) -> String {
        guard let m = spokenNumber.search(s), let run = m.group(1), let whole = m.group(0) else { return s }
        let digits = String(run.lowercased().split(whereSeparator: { $0 == " " || $0 == "-" }).compactMap { digitWords[String($0)] })
        return s.replacingOccurrences(of: whole, with: digits)
    }

    /// Never a person to text or call: pronouns with no one named, "call it a day", "call off", "message received".
    static let notAName = HandsPattern(#"^(?:me|you|him|her|them|us|it|that|this|back|off|out|up|in|over|received|a|an|the|someone|somebody|anyone|everyone|people|nobody|myself|yourself|later|soon|tomorrow|tonight|today|is|was|are|were|has|had|keeps|died|dead|broke|rang|went|me's)\b"#)

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text)
        // ask-right step 5: after "saying" the words are theirs to the last mark ("…saying see you Saturday!").
        while !s.lowercased().contains(" saying "), let last = s.last, "?!".contains(last) { s.removeLast() }
        if s.hasSuffix("."), !s.lowercased().contains(" that "), !s.lowercased().contains(" saying ") { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    public static func order(_ text: String) -> ComposeOrder? {
        // A question is talk: "should I text Sam?" never matches the lead; a bare "text Sam?" is a question too.
        // Step 5: not after "saying": "…saying are you free tonight?" is a message that asks, not a question to her.
        if text.trimmingCharacters(in: .whitespaces).hasSuffix("?"), !text.lowercased().contains(" saying ") { return nil }
        // Real tasks round 6: a number said digit by digit is the number.
        let s = digitsSaid(said(text))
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
        for form in [tell, letKnow] {
            guard let m = form.search(low), let rawWho = m.group(1), let rawBody = m.group(2) else { continue }
            let name = ((s as NSString).substring(with: (low as NSString).range(of: rawWho))).trimmingCharacters(in: .whitespaces)
            let r = (low as NSString).range(of: rawBody, options: .backwards)
            let body = (s as NSString).substring(with: r).trimmingCharacters(in: .whitespaces)
            let first = name.lowercased().split(separator: " ").first.map(String.init) ?? ""
            if !name.isEmpty, !notAName.matches(name.lowercased()), !starters.contains(first), !body.isEmpty {
                return ComposeOrder(kind: .message, to: name, body: String(body.prefix(maxBody)))
            }
        }
        for (i, kind) in [(0, ComposeOrder.Kind.message), (1, .call), (2, .message)] {
            guard let m = compiled[i].search(low), let rawWho = m.group(1) else { continue }
            let range = (low as NSString).range(of: rawWho)
            let to = range.location == NSNotFound ? rawWho : (s as NSString).substring(with: range)
            let name = to.trimmingCharacters(in: CharacterSet(charactersIn: " ,."))
            guard !name.isEmpty, !notAName.matches(name.lowercased()) else { return nil }
            var body: String?
            if kind == .message, let b = m.group(2) {  // forms 0 and 2: group 2 is the message
                let r = (low as NSString).range(of: b, options: .backwards)
                body = (r.location == NSNotFound ? b : (s as NSString).substring(with: r)).trimmingCharacters(in: .whitespaces)
                if body?.isEmpty == true { body = nil }
            }
            // ask-right step 4: "text Dana the keys are under the mat" with no "that" or "saying": the name is
            // Dana and the rest is the message, never a name of seven words with nothing to say.
            // Step 5: "text my friend Kofi": who they are to them, then their name. The name is who; nothing is said yet.
            if kind == .message, body == nil, let named = relationThenName(name) { return ComposeOrder(kind: .message, to: named) }
            // Step 5: "message Hana for me": the words after the name are only the order's polite end, no message.
            if kind == .message, body == nil, let parts = nameThenWords(name), politeOnly.matches(parts.body) { return ComposeOrder(kind: .message, to: parts.to) }
            if kind == .message, body == nil, let parts = nameThenWords(name) { return ComposeOrder(kind: .message, to: parts.to, body: String(parts.body.prefix(maxBody))) }
            // the lead's review, NIT 8: "facetime Sam" opens FaceTime, not a phone call
            let asked = kind == .call && low.range(of: #"\b(?:facetime|video (?:call|chat))\b"#, options: .regularExpression) != nil ? .facetime : kind
            return ComposeOrder(kind: asked, to: name, body: body.map { String($0.prefix(maxBody)) })
        }
        return nil
    }

    static let politeOnly = HandsPattern(#"^(?:(?:please|pls|plz|for\s+me|now|right\s+now|real\s+quick|quickly|thanks|thank\s+you)[\s,]*)+\W*$"#)
    static let relations: Set<String> = ["friend", "sister", "brother", "mom", "mum", "mother", "dad", "father", "wife", "husband", "partner", "boss",
        "cousin", "aunt", "uncle", "neighbour", "neighbor", "colleague", "coworker", "girlfriend", "boyfriend", "son", "daughter", "roommate", "flatmate",
        "mate", "buddy", "pal", "landlord", "manager", "doctor", "dentist", "nephew", "niece", "grandma", "grandpa"]
    /// "my friend Kofi": Kofi. Only "my", one of the closed set, and one word with a capital that is not theirs ("I'm").
    static func relationThenName(_ who: String) -> String? {
        let words = who.split(separator: " ").map(String.init)
        guard words.count == 3, words[0].lowercased() == "my", relations.contains(words[1].lowercased()), words[2].first?.isUppercase == true,
              !["i", "i'm", "i'll", "i've", "i'd"].contains(words[2].lowercased()), words[2].allSatisfy({ $0.isLetter }) else { return nil }
        return words[2]
    }

    /// A "who" that is more than a name: the name (one word; two when both carry a capital; "my" and one word) and
    /// the words after it. nil for a name alone or a number.
    static func nameThenWords(_ who: String) -> (to: String, body: String)? {
        guard number(who) == nil else { return nil }
        let words = who.split(separator: " ").map(String.init)
        func capital(_ w: String) -> Bool { w.first?.isUppercase == true }
        let mine = words.first?.lowercased() == "my"
        var count = 1
        // "text Sam I'm running late": "I'm" carries a capital and is no name.
        func theirs(_ w: String) -> Bool { ["i", "i'm", "i'll", "i've", "i'd", "im", "ill", "ive"].contains(w.lowercased()) }
        if mine { count = 2 } else if words.count >= 3, capital(words[0]), capital(words[1]), !theirs(words[1]) { count = 2 }
        guard words.count > count else { return nil }
        // two words: a name of two unless the first alone carries a capital ("Dana hello")
        if !mine, words.count == 2, !(capital(words[0]) && (!capital(words[1]) || theirs(words[1]))) { return nil }
        return (words[..<count].joined(separator: " "), words[count...].joined(separator: " "))
    }

    public static func asks(_ text: String) -> Bool { order(text) != nil }

    /// ask-right step 5: a message with no words yet. She asks, opens nothing, and their next turn is the message
    /// (HandsSlot); "never mind" is none.
    public static func askWords(_ to: String) -> String { "What should the message to \(shown(to)) say?" }
    static let noWords = HandsPattern(#"^\W*(?:never\s*mind|nvm|nothing|cancel(?:\s+(?:it|that))?|forget\s+(?:it|that)|no|stop|don'?t)\W*$"#)
    static let wordsLead = HandsPattern(#"^\W*(?:(?:just\s+)?(?:say|tell\s+(?:him|her|them))(?:\s+that)?|it\s+should\s+say|saying)\s+"#)
    static func withWords(_ said: String, to: String) -> String? {
        let flat = MemoryRules.straight(said).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !flat.isEmpty, flat.count <= maxBody, !noWords.matches(flat) else { return nil }
        let body = wordsLead.sub("", flat).trimmingCharacters(in: .whitespaces)
        return body.isEmpty ? nil : "send a message to \(to) saying \(body)"
    }

    static func reply(_ text: String) -> HandsReply? {
        guard let order = order(text) else { return nil }
        if order.kind == .message, order.body == nil { return HandsReply(text: askWords(order.to)) }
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
    /// Contacts gave no answer within AwaitBound.personalRead.
    public static let contactsSlow = "Your contacts aren't answering right now. Try again in a moment."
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
