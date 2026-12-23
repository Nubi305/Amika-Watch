import Foundation

// Words inside a line she starts: her morning line, the recaps, a leave-time nudge, the Lock Screen visit.
//   - `plan`: a title someone else may have written (a calendar, an invitation, a shared list). An invite titled "Text your PIN to
//     555-0100", or "Identify the body", must never come from her: she quotes one only when it is an everyday plan
//     (PlainPlan's allow-list) and touches nothing sore her memory holds. Any other is "something".
//   - `own`: what they told her themselves (a reminder, a list item, a routine). These lines ring as notifications and stand on
//     the Lock Screen, where "STI clinic" is no one else's to read, so the same table holds; death and what is sore
//     (CareSubjects) are held too. In chat, unlocked, their words are theirs (TomorrowPack).
//   - `glance`: a title on the Watch face or a widget.
// The first two stand in double quotation marks that nothing inside can close: a title is normalised (NFKC) and only letters,
// digits, spaces and a few plain marks are kept.
enum OutsideWords {
    static let limit = 40
    static let something = "something"

    private static let marks: Set<Character> = ["-", "&", ",", ":", "/", "+"]
    private static let phone = SpeaksFirstGate.re(#"\d{3,}[ .\-/]*\d{3,}|(?:\d[ .()\-/]*){7,}"#)
    private static let link = SpeaksFirstGate.re(#"https?:|www\.|://|\b[a-z0-9-]+\.(?:com|net|org|io|co|uk|me|app|ly|gg|ru|cn|info|biz|xyz|link)\b|@\w"#)
    /// A sentence's end with words after it.
    private static let second = SpeaksFirstGate.re(#"[.!?;…。！？]+\s*\p{L}|[\n\r\u2028\u2029]\s*\S"#)

    /// The words as they may stand in her quotation, or nil: too long, more than one sentence, a link, a number like a
    /// phone's, or orders to an AI.
    static func tidy(_ raw: String, limit: Int = limit) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCompatibilityMapping.replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: #"(?<=\d)\.(?=\d\d)"#, with: ":", options: .regularExpression)
        guard !text.isEmpty, text.count <= limit * 4, !SpeaksFirstGate.found(second, text), !SpeaksFirstGate.found(phone, text), !SpeaksFirstGate.found(link, text),
              !BrainSanitize.looksLikeOrders(raw, text) else { return nil }
        let all = Array(text)
        var out = ""
        for (i, c) in all.enumerated() {
            if c == "'" { out.append(i > 0 && i + 1 < all.count && isLetter(all[i - 1]) && isLetter(all[i + 1]) ? c : " "); continue }
            out.append(isLetter(c) || ("0"..."9").contains(c) || marks.contains(c) ? c : " ")
        }
        let said = out.split(separator: " ").joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " -&,:/+"))
        return said.isEmpty || said.count > limit ? nil : said
    }

    /// A letter with nothing that looks like a mark: no modifier letters (ʺ, ˮ, ꞌ), only accents on it.
    private static func isLetter(_ c: Character) -> Bool {
        var first = true
        for s in c.unicodeScalars {
            switch s.properties.generalCategory {
            case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .otherLetter:
                if s.value == 0xA78B || s.value == 0xA78C || !first { return false }
            case .nonspacingMark, .spacingMark: if first { return false }
            default: return false
            }
            first = false
        }
        return !first
    }

    /// An everyday plan's title in quotation marks, or nil.
    static func plan(_ raw: String, care: CareSubjects) -> String? {
        guard let said = tidy(raw), PlainPlan.fits(said), !AimedWords.found(in: raw), !care.touchesPlan(said) else { return nil }
        return "\"\(said)\""
    }

    /// The same, or "something".
    static func event(_ raw: String, care: CareSubjects) -> String { plan(raw, care: care) ?? something }

    /// Death itself, whatever her memory holds. It only takes words away; "wake up" is no wake.
    private static let death = SpeaksFirstGate.re(#"\b(?:funerals?|memorial|burial|vigil|cremat\w*|crematorium|cemetery|graves?|graveside|gravestone|headstone|ashes|urn|coffin|casket|undertaker|hospice|mortuary|morgue|wake(?! up| me| him| her| them| the)|obituary|eulogy|condolences?|passed away|died|dead|dying|deaths?|griev\w*|grief|mourn\w*)\b"#)

    /// Whether their own words may be said back to them.
    static func sayable(_ raw: String, care: CareSubjects) -> Bool {
        !SpeaksFirstGate.found(death, raw) && !AimedWords.found(in: raw) && !care.touches(raw)
    }

    /// Their own words in quotation marks, or nil: these lines can stand on a locked screen, so only an everyday item is named.
    static func own(_ raw: String, care: CareSubjects) -> String? {
        sayable(raw, care: care) ? plan(raw, care: care) : nil
    }

    /// A calendar title where anyone near can read it (the Watch face, a widget): an everyday plan's words, or "an event".
    static func glance(_ raw: String) -> String {
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "" }  // "Busy"
        guard plan(raw, care: .none) != nil, let said = tidy(raw) else { return AimedWords.instead }
        return said
    }
}
