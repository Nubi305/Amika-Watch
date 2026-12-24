import Foundation

// Asked what she can do, she is given what she really can (docs/briefs/her-voice.md, the lead's line of 2026-12-23:
// "What can you help me with?" -> "Anything, really. Just… let me know."). A closed set of askings, nothing guessed;
// the things are the caller's to give (the app knows what is switched on), with a standing list that is true wherever
// she runs. Twin of amika-brain/amika_brain/can_do.py; one table (Fixtures/can_do/can_do.json).
public enum BrainCanDo {
    public static let standing = ["set a timer, an alarm or a reminder", "keep a list for him", "remember what he tells you"]
    private static let asksRe = PyRe(
        #"\b(?:what|how) (?:can|could) you (?:actually |really |even )?(?:do|help)\b(?! (?:me )?(?:about|with (?:this|that|it|my|the)))"#
        + #"|\bwhat (?:kinds?|sorts?) of things can you do\b|\bwhat are you able to do\b|\banything you can do for me\b"#
        + #"|\bwhat are you good for\b|\bwhat can i ask you(?: to do| for)?\s*\??$"#)

    /// Their words ask what she can do (not what she can do about one thing).
    public static func asks(_ text: String) -> Bool {
        asksRe.search(text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").pyStrip()) != nil
    }

    /// The line for her context, or "" when they did not ask.
    public static func line(_ text: String, things: [String] = standing) -> String {
        guard !things.isEmpty, asks(text) else { return "" }
        return "(He is asking what you can do. What you can really do for him: \(things.joined(separator: "; ")). Name two or three of "
            + "these in your own words, like someone offering, not a list. Claim nothing else as a thing you do.)"
    }

    private static let factRe = PyRe(
        #"\b(?:tell me|give me|share|got|know|have|want|hear|how about|another)\b.*\b(?:fun|interesting|cool|random|weird|strange) facts?\b|\btell me something (?:interesting|cool|fun|new|i (?:don't|do not|didn't) know)\b"#
        + #"|\bsomething interesting about\b"#)
    public static let factText = "(He is asking for a fact. Give one plain fact you are sure is true, the kind a school book has, in a sentence or two. "
        + "No exact figure unless you are certain of it; a thing you only half remember, leave out. Nothing made up, no capitals.)"

    /// The line for her context when they ask for a fun fact (her mind made a figure up, in capitals), or "".
    public static func factLine(_ text: String) -> String {
        factRe.search(text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")) != nil ? factText : ""
    }
}
