import Foundation

// Words someone else may have written (an invite's title, a reminder from a shared list) inside a line she starts: her
// morning line, the recaps, a leave-time nudge, the Lock Screen visit. An invite titled "Text your PIN to 555-0100" must
// never read as her asking for it. So each goes through the calendar answer's screen (HandsCalendar.title) and stands in
// double quotation marks, as a title; one that reads like orders to an AI is not said at all.
enum OutsideWords {
    static let limit = 40
    /// Marks that could close her quotation early, or look as if they did: all become single ones.
    private static let doubleMarks: Set<Unicode.Scalar> = ["\"", "\u{201C}", "\u{201D}", "\u{201E}", "\u{201F}", "\u{00AB}", "\u{00BB}",
                                                          "\u{2033}", "\u{2036}", "\u{275D}", "\u{275E}", "\u{301D}", "\u{301E}",
                                                          "\u{301F}", "\u{FF02}"]

    enum Screened: Equatable {
        case quoted(String)
        /// It reads like orders to an AI.
        case withheld
        case empty
    }

    static func screen(_ raw: String, limit: Int = limit) -> Screened {
        let cut = BrainSanitize.cleanUntrusted(raw, limit: limit)
        if cut.isEmpty { return .empty }
        // on the whole of it, before any cut
        guard !BrainSanitize.looksLikeOrders(raw, cut) else { return .withheld }
        var plain = String.UnicodeScalarView()
        for s in cut.unicodeScalars { plain.append(doubleMarks.contains(s) ? "'" : s) }
        return .quoted("\"\(String(plain))\"")
    }

    /// An event's title: "\"Dentist\"", or her own words for one she won't read out or one with no title.
    static func event(_ raw: String) -> String {
        switch screen(raw) {
        case .quoted(let t): t
        case .withheld: HandsLine.calendarWithheld
        case .empty: "something"
        }
    }

    /// A reminder's words.
    static func reminder(_ raw: String) -> String {
        switch screen(raw) {
        case .quoted(let t): t
        case .withheld: "one I won't read out"
        case .empty: "something"
        }
    }

    /// Only what can be shown in a line she starts: nil for one withheld, empty, or of grief or distress.
    static func shown(_ raw: String, limit: Int = limit) -> String? {
        guard !SpeaksFirstOpening.sore(raw), case .quoted(let t) = screen(raw, limit: limit) else { return nil }
        return t
    }
}
