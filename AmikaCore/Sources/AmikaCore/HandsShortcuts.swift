import Foundation

// docs/briefs/hands-more.md item 1: "run my Morning shortcut", "start my Driving shortcut". She opens
// shortcuts://run-shortcut?name=<name> on the iPhone, and only on their yes (AGENT.md `shortcuts.run`, default ask
// first). She says she opened it, never that it ran or what it did: iOS does not tell her. No list of their shortcuts
// is read (iOS has no way to); a name they do not have fails in the Shortcuts app.
// A closed grammar (D-431/D-434): the whole utterance is one of the forms below; "I ran my shortcut", "what does my
// Morning shortcut do", "make a shortcut", "take a shortcut home" are talk. The name is the person's own words from
// this turn, never text she read (mail, the web, a contact): this grammar is only ever applied to their turn.

/// Which of their shortcuts to open.
public struct ShortcutOrder: Codable, Sendable, Equatable {
    /// The shortcut's name as they said it: "Morning", "Driving Home".
    public var name: String

    public init(name: String) { self.name = name }
}

public enum HandsShortcuts {
    public static let couldNotOpen = "I couldn't open Shortcuts on your iPhone just now; unlock it and ask me again."
    public static let maxName = 40

    static let lead = #"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let verb = #"(?:run|start|launch|open|trigger|do|play|kick\s+off|fire\s+up|fire\s+off|activate)"#
    /// A name: letters and digits, with spaces, apostrophes, hyphens, ampersands; at most 40 characters.
    static let name = #"([\p{L}0-9][\p{L}0-9' &-]{0,39}?)"#
    static let tail = #"(?:\s+(?:please|for me|now|on my phone))*$"#
    static let patterns: [String] = [
        // 0: "run my Morning shortcut", "start the Driving Home shortcut".
        lead + verb + #"\s+(?:my|the)\s+['"]?"# + name + #"['"]?\s+shortcut"# + tail,
        // 1: "run the shortcut Morning", "run my shortcut called Driving Home", "run shortcut Morning".
        lead + verb + #"\s+(?:(?:my|the)\s+)?shortcut\s+(?:(?:called|named)\s+)?"# + name + tail,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static let askedOfHer = HandsPattern(#"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:can|could|would|will)\s+you\s"#)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) && askedOfHer.regex != nil }

    /// Never a shortcut's name: words that make the form something else ("run my own shortcut", "do the shortcut").
    static let notAName: Set<String> = ["own", "new", "a", "an", "the", "my", "that", "this", "it", "some", "any", "one",
                                        "other", "same", "usual", "favorite", "favourite", "called", "named", "again",
                                        "every", "each", "your", "his", "her", "their", "our", "what", "which"]

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text)
        while let last = s.last, ".!,".contains(last) { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    /// The shortcut the whole utterance asks to run, or nil.
    public static func order(_ text: String) -> ShortcutOrder? {
        // A question is talk ("run my Morning shortcut?"), except an ask put to her: "can you run my Morning shortcut?".
        var s = said(text)
        if s.hasSuffix("?") {
            while s.hasSuffix("?") { s.removeLast() }
            guard askedOfHer.search(s.lowercased()) != nil else { return nil }
        }
        // The patterns are case-insensitive (HandsPattern): matched on what they said itself, so the name keeps its
        // own letters and no range is carried from a lowercased copy ("İstanbul" changes length when lowercased).
        for pattern in compiled {
            guard let m = pattern.search(s), let raw = m.group(1) else { continue }
            let name = raw.trimmingCharacters(in: .whitespaces)
            let words = name.lowercased().split(separator: " ").map(String.init)
            guard !name.isEmpty, name.count <= maxName, let first = words.first, !notAName.contains(first),
                  !notAName.contains(words.last ?? first), !words.contains("shortcut"),
                  !BrainSanitize.looksLikeOrders(name, name) else { return nil }
            return ShortcutOrder(name: name)
        }
        return nil
    }

    public static func asks(_ text: String) -> Bool { order(text) != nil }

    static func reply(_ text: String) -> HandsReply? {
        guard let order = order(text) else { return nil }
        return HandsReply(text: couldNotOpen, actions: [.shortcut(order)])
    }

    /// The URL that asks the Shortcuts app to run it: the name percent-encoded so nothing in it is read as a query.
    public static func url(_ order: ShortcutOrder) -> URL? {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        guard let name = order.name.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "shortcuts://run-shortcut?name=\(name)")
    }

    /// The name as she says it back: letters, digits, spaces and plain punctuation, at most 40 characters.
    static func shown(_ name: String) -> String {
        let kept = name.unicodeScalars.filter { CharacterSet.letters.contains($0) || CharacterSet.decimalDigits.contains($0) || " '&-".unicodeScalars.contains($0) }
        return String(String(String.UnicodeScalarView(kept)).prefix(maxName)).trimmingCharacters(in: .whitespaces)
    }

    /// AGENT.md ask first: her question before it opens.
    public static func askLine(_ order: ShortcutOrder) -> String { "Run your \(shown(order.name)) shortcut? Say yes and I will." }

    /// iOS has not said whether it opened (AwaitBound.open): asked, never "failed", for it may still open.
    public static func asked(_ order: ShortcutOrder) -> String {
        "I asked your iPhone to open your \(shown(order.name)) shortcut, but it hasn't told me whether it did."
    }

    /// Her line once Shortcuts was opened: opened, never "it ran" (iOS does not say what it did).
    public static func opened(_ order: ShortcutOrder) -> String {
        "I've opened your \(shown(order.name)) shortcut in Shortcuts. If you don't have one by that name, Shortcuts will say so."
    }
}
