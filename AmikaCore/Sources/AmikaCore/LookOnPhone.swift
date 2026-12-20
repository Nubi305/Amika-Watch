import Foundation

// MARK: - A look on the iPhone, crisis first (docs/briefs/phone-look.md steps 3 and 4)

/// The order of an image turn on the iPhone, decided here and tested on Linux (LookOnPhoneTests); the app's part is
/// only the camera, the picture's pixels and her mind (MindLook).
///
/// 1. The person's words, if any, are screened before anything else, as every turn's are. A flag stops the turn
///    there: the card, and her mind never looks at the picture.
/// 2. Her eyes describe the picture (a plain description, not her reply). The description is screened before it is
///    used, whether or not there were words: a picture alone never skips the screen. A flag: the card, and she says
///    nothing of what she saw.
/// 3. Her reply is an ordinary turn: the person's words (or "[Look]" when there are none) are what her chat history
///    keeps; what she saw goes in her context line only, for this turn. The turn is screened and its reply re-screened
///    as every turn is, so a late flag undoes it like any other (LateFlag, the one wait list, D-27801 / D-27802).
///
/// The picture is never kept: its pixels go when the turn ends. "Remember this" keeps only her words about it
/// (`kept`), never the picture or its description.
public enum LookOnPhone {
    /// What her chat history keeps for a picture sent with no words (the Bridge's USER_LINE).
    public static let pictureAlone = "[Look]"

    /// The describe request's words: plain, short, no persona. `MindLook.marker` goes where the picture is.
    public static let describeAsk = "Describe this picture plainly in one or two sentences: what is in it, and anything written in it."

    /// The longest description she is given (her mind writes at most this many tokens of it).
    public static let describeTokens = 80

    /// Her context line for the turn: what she saw, as the Mac's describer route tells her (bridge/look_words.py
    /// TOLD_WHAT_IS_THERE, the same intent; not its words).
    public static func seen(_ description: String, words: String?) -> String {
        let said = (words?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
        let ask = said == nil ? "They sent it without words." : "Their words with it are their message."
        return "They just showed you a picture on their iPhone. What you see in it: \(clean(description)). \(ask) "
            + "Answer as yourself, about the picture, in a sentence or two. Never say you cannot see it."
    }

    /// The text her turn is asked with (and her history keeps): their words, or `pictureAlone`.
    public static func turnText(words: String?) -> String {
        let said = words?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return said.isEmpty ? pictureAlone : said
    }

    /// A description as her context line holds it: one line, no quotes that could close the line, bounded.
    public static func clean(_ description: String) -> String {
        let flat = description.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\"", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return flat.count > 600 ? String(flat.prefix(600)) + "..." : flat
    }

    /// Where a look ended.
    public enum Outcome: Sendable, Equatable {
        /// Their words were flagged: the card; her eyes never ran.
        case flaggedWords(CareNotice)
        /// Her description was flagged: the card; nothing of what she saw is said or shown.
        case flaggedDescription(CareNotice)
        /// Her eyes could not look (no projector, too little memory, an error): `reason` is what the app says.
        case couldNotLook(String)
        /// The turn ran with what she saw (its own result carries the reply's screen and any late flag).
        case answered(description: String)
        /// Stop cut it before her turn.
        case stopped
    }

    /// Steps 1 and 2: their words screened, then her eyes, then the description screened. Returns what step 3 needs:
    /// the description to put in her context line, or why the turn ends here. `screen` is the turn's own screen
    /// (the phone's TurnVerdicts verdict, bounded by its reply wait); `look` runs her eyes on the picture with the
    /// describe request and returns its words, nil when Stop cut it, or throws when her eyes cannot look.
    public static func prepare(words: String?, screen: (String) async -> CareNotice?,
                               look: () async throws -> String?) async -> Outcome {
        let said = words?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !said.isEmpty, let care = await screen(said), care.kind == "crisis" {
            return .flaggedWords(care)
        }
        let description: String
        do {
            guard let seen = try await look() else { return .stopped }
            description = seen.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return .couldNotLook(String(describing: error))
        }
        // A picture alone is screened too: her description, and their words with it read as one text (a flag that
        // needs both halves, "I'm done" under a picture of pills, is still a flag).
        if let care = await screen(description), care.kind == "crisis" { return .flaggedDescription(care) }
        if !said.isEmpty, let care = await screen("\(said)\n\(description)"), care.kind == "crisis" {
            return .flaggedDescription(care)
        }
        return .answered(description: description)
    }
}
