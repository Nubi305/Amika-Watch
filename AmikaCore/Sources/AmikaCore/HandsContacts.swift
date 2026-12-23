import Foundation

// her-skills, the phone-alone pass: "what's Sam's number", "do you have a number for Priya". A read of their contacts
// on the iPhone, no Mac: the same lookup a call by name uses (PhoneCompose.lookUp), behind the same contacts.read
// switch (ask first by default). She says the number; her history keeps neither it nor the contact's name, because the
// history can reach their Mac. A closed grammar (D-431/D-434): the whole turn is one of the forms below. "What's Sam's
// problem", "what's my number" and "what's the number for the pizza place" are not hers.

/// Whose number they asked for, as they said it: "Sam", "my sister".
public struct ContactAsk: Sendable, Equatable {
    public var who: String
    public init(who: String) { self.who = who }
}

public enum HandsContacts {
    static let lead = #"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh)\b\W*)*(?:(?:can|could|would) you\s+(?:please\s+)?|please\s+)?"#
    static let who = #"((?:my\s+)?[\p{L}][\p{L}.-]*(?:\s+[\p{L}][\p{L}.-]*){0,2}?)"#
    static let number = #"(?:(?:phone|cell|mobile|telephone|home|work)\s+)?number"#
    static let patterns: [String] = [
        // 0: "what's Sam's number", "give me Sam's phone number", "look up Priya's number".
        lead + #"(?:what(?:'s| is|s)|tell me|give me|find|find me|look up|get|get me|read me|show me|do you have|do you know|have you got|i need)\s+"# + who + #"(?:'s|')\s+"# + number + #"(?:\s+(?:again|please|for me))*\W*$"#,
        // 1: "do you have a number for Priya", "what's the phone number for my sister".
        lead + #"(?:what(?:'s| is|s) the|do (?:you|i) have (?:a|the|any)|have (?:you|i) got (?:a|the)|find (?:me )?(?:a|the)|give me (?:a|the)|look up (?:a|the)|i need (?:a|the))\s+"# + number + #"\s+for\s+"# + who + #"(?:\s+(?:again|please|for me))*\W*$"#,
        // 2: never a person.
        #"^(?:my|your|his|her|their|our|it|this|that|the|a|an|today|tomorrow|yesterday|someone|somebody|everyone|anyone|me|you|him|them|us|who|what|lucky|god|santa)$|^(?:the|a|an|your|his|her|their|our|this|that)\s"#,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    static func ask(_ text: String) -> ContactAsk? {
        let s = MemoryRules.straight(text).trimmingCharacters(in: .whitespacesAndNewlines)
        let low = s.lowercased()
        guard low.count == s.count else { return nil }
        for p in [compiled[0], compiled[1]] {
            guard let m = p.search(low), let found = m.group(1)?.trimmingCharacters(in: .whitespaces), !compiled[2].matches(found) else { continue }
            let range = (low as NSString).range(of: found)
            guard range.location != NSNotFound, NSMaxRange(range) <= (s as NSString).length else { return ContactAsk(who: found) }
            return ContactAsk(who: (s as NSString).substring(with: range))
        }
        return nil
    }

    public static func asks(_ text: String) -> Bool { ask(text) != nil }

    static func reply(_ text: String) -> HandsReply? {
        // The iPhone's answer takes the place of this line (PhoneCompose.number).
        ask(text).map { HandsReply(text: HandsCompose.notFound($0.who), actions: [.contact($0)], undoable: false) }
    }

    /// What her history keeps of a number she said.
    public static let history = "I told them the number they asked for."

    /// Her answer from what Contacts gave (nil: no access to their contacts).
    public static func result(_ ask: ContactAsk, _ match: HandsCompose.Match?) -> HandsErrandResult {
        switch match {
        case nil: return .failed(HandsCompose.contactsDenied)
        case .none?: return .failed(HandsCompose.notFound(ask.who))
        case .several(let names)?: return .answered(HandsCompose.several(ask.who, names), filed: HandsCompose.severalHistory(ask.who))
        case .number(let number)?: return .answered("That's \(plain(number)).", filed: history)
        case .one(let name, let number)?:
            let digits = plain(number)
            guard !digits.isEmpty else { return .failed(HandsCompose.notFound(ask.who)) }
            let shown = HandsCompose.shown(name)
            return .answered("\(shown.isEmpty ? ask.who : shown): \(digits).", filed: history)
        }
    }

    /// A contact's number field is their text, not hers: only a number's own characters are said.
    static func plain(_ number: String) -> String {
        let kept = number.unicodeScalars.filter { "0123456789+ -()".unicodeScalars.contains($0) || $0 == "\u{00A0}" }
        return String(String(String.UnicodeScalarView(kept)).replacingOccurrences(of: "\u{00A0}", with: " ").prefix(24)).trimmingCharacters(in: .whitespaces)
    }
}

/// "What have you done for me today": read from her "What I did" log (DidLog.recap) on the iPhone, never made up. "What
/// did you do today" with no "for me" is talk between them, and stays her mind's.
public enum HandsDidToday {
    static let patterns: [String] = [
        #"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh)\b\W*)*(?:(?:can|could|would) you\s+(?:please\s+)?)?(?:(?:tell|show|remind) me\s+)?what(?:'ve| all have| all did| have| did)?\s+(?:have\s+)?(?:you|you've)\s+(?:all\s+)?(?:do|did|done|get done|got done|gotten done|take care of|taken care of|handle|handled|set up)\s+(?:for me)(?:\s+(?:so far|already))?(?:\s+today)?(?:\s+so far)?\W*$"#,
        #"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh)\b\W*)*(?:(?:can|could|would) you\s+(?:please\s+)?)?(?:read|show|tell) me (?:your log|what i asked you to do|the things you did for me)(?:\s+(?:for\s+)?today)?\W*$"#,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }
    public static func asks(_ text: String) -> Bool {
        let s = MemoryRules.straight(text).lowercased()
        return compiled.contains { $0.matches(s) }
    }

    public static let nothing = "Nothing yet today. When I do something for you, I keep it in Settings, under What I did."

    static func reply(_ log: DidLog?, clock: HandsClock) -> HandsReply {
        HandsReply(text: log?.recap(clock.now, calendar: clock.calendar) ?? nothing, undoable: false)
    }
}
