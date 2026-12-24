import Foundation

// Her memory's word rules, ported line for line from amika-brain/amika_brain/memory.py (the module functions and
// constants; MemoryStore.swift has the store). Names follow memory.py's in camelCase: `stem`, `stems`, `eventDate`,
// `factsFrom`, `chunksFrom`, `peopleFrom`, `threadOf`... Parity with the Python is checked on every vector that
// tools/memory_vectors.py records (MemoryParityTests). Where Swift and Python differ by default, this file does it
// Python's way: lengths and slices count Unicode code points, whitespace is Python's, `round` is Python's.

// MARK: - Python's string behaviour

enum Py {
    /// str.isspace() for one code point.
    static func isSpace(_ u: Unicode.Scalar) -> Bool {
        switch u.value {
        case 0x09...0x0D, 0x1C...0x20, 0x85, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000: return true
        default: return false
        }
    }

    /// str.isprintable() for one code point: not Cc, Cf, Cs, Co, Cn, Zl, Zp, nor a Zs other than the space.
    static func isPrintable(_ u: Unicode.Scalar) -> Bool {
        if u == " " { return true }
        switch u.properties.generalCategory {
        case .control, .format, .surrogate, .privateUse, .unassigned, .lineSeparator, .paragraphSeparator, .spaceSeparator:
            return false
        default:
            return true
        }
    }

    /// str.isalnum() or "_" for one code point (what Python's \w and \b go by).
    static func isWord(_ u: Unicode.Scalar) -> Bool {
        if u == "_" { return true }
        switch u.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber:
            return true
        default:
            return false
        }
    }

    static func len(_ s: String) -> Int { s.unicodeScalars.count }

    /// s[:n]
    static func prefix(_ s: String, _ n: Int) -> String {
        var out = String.UnicodeScalarView()
        out.append(contentsOf: s.unicodeScalars.prefix(max(0, n)))
        return String(out)
    }

    /// s[n:]
    static func dropping(_ s: String, _ n: Int) -> String {
        var out = String.UnicodeScalarView()
        out.append(contentsOf: s.unicodeScalars.dropFirst(max(0, n)))
        return String(out)
    }

    static func strip(_ s: String) -> String {
        let scalars = s.unicodeScalars
        guard let first = scalars.firstIndex(where: { !isSpace($0) }) else { return "" }
        let last = scalars.lastIndex(where: { !isSpace($0) })!
        return String(scalars[first...last])
    }

    static func rstrip(_ s: String) -> String {
        let scalars = s.unicodeScalars
        guard let last = scalars.lastIndex(where: { !isSpace($0) }) else { return "" }
        return String(scalars[...last])
    }

    /// str.split() with no separator.
    static func split(_ s: String) -> [String] {
        var out: [String] = []
        var current = String.UnicodeScalarView()
        for u in s.unicodeScalars {
            if isSpace(u) {
                if !current.isEmpty { out.append(String(current)); current = String.UnicodeScalarView() }
            } else {
                current.append(u)
            }
        }
        if !current.isEmpty { out.append(String(current)) }
        return out
    }

    /// s[:1].upper() + s[1:]
    static func capFirst(_ s: String) -> String {
        guard let first = s.unicodeScalars.first else { return s }
        return String(first).uppercased() + dropping(s, 1)
    }

    /// a == b by code points (Swift's == also counts canonically equivalent strings equal).
    static func eq(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }

    /// `needle in hay` for strings: a substring by code points ("" is in every string).
    static func contains(_ hay: String, _ needle: String) -> Bool {
        if needle.isEmpty { return true }
        var hay = hay, needle = needle  // UTF-8 bytes: a code-point substring is a byte substring of valid UTF-8
        return hay.withUTF8 { h in
            needle.withUTF8 { n in
                guard n.count <= h.count else { return false }
                let first = n[0], last = h.count - n.count
                var i = 0
                while i <= last {
                    if h[i] == first {
                        var j = 1
                        while j < n.count && h[i + j] == n[j] { j += 1 }
                        if j == n.count { return true }
                    }
                    i += 1
                }
                return false
            }
        }
    }

    static func endsWith(_ s: String, _ suffix: String) -> Bool {
        let a = Array(s.utf8), b = Array(suffix.utf8)
        return a.count >= b.count && Array(a[(a.count - b.count)...]) == b
    }

    /// int(s) for a string of digits (any script's decimal digits, as Python's int).
    static func int(_ s: String) -> Int? {
        var value = 0
        var any = false
        for u in strip(s).unicodeScalars {
            guard u.properties.numericType == .decimal, let digit = u.properties.numericValue else { return nil }
            value = value &* 10 &+ Int(digit)
            any = true
            if value > 100_000_000 { return nil }
        }
        return any ? value : nil
    }

    static func isDigitString(_ s: String) -> Bool {
        !s.isEmpty && s.unicodeScalars.allSatisfy { $0.properties.numericType == .decimal || $0.properties.numericType == .digit }
    }

    /// round(x, 1): correctly rounded, as Python's (and printf's) are.
    static func round1(_ x: Double) -> Double {
        guard x.isFinite else { return x }
        return Double(String(format: "%.1f", x)) ?? x
    }

    /// json.dumps(s) with Python's defaults (ensure_ascii).
    static func jsonString(_ s: String) -> String {
        var out = "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "\u{08}": out += "\\b"
            case "\u{0C}": out += "\\f"
            default:
                if u.value < 0x20 || u.value > 0x7E {
                    if u.value > 0xFFFF {
                        let v = u.value - 0x10000
                        out += String(format: "\\u%04x\\u%04x", 0xD800 + (v >> 10), 0xDC00 + (v & 0x3FF))
                    } else {
                        out += String(format: "\\u%04x", u.value)
                    }
                } else {
                    out.unicodeScalars.append(u)
                }
            }
        }
        return out + "\""
    }
}

/// A Python `re` pattern on NSRegularExpression (ICU), with Python's search, match, fullmatch and finditer.
final class PyRegex: @unchecked Sendable {
    let regex: NSRegularExpression
    private let whole: NSRegularExpression
    /// memory.py reads every apostrophe mark as '; soul.py does not (the lead's review 8: U+02BC is a mark inside a word).
    private let straighten: Bool

    init(_ pattern: String, ignoreCase: Bool = false, dotAll: Bool = false, straighten: Bool = true) {
        self.straighten = straighten
        var options = PyPattern.baseOptions
        if ignoreCase { options.insert(.caseInsensitive) }
        if dotAll { options.insert(.dotMatchesLineSeparators) }
        do {
            let translated = PyPattern.translate(pattern, ignoreCase: ignoreCase)
            regex = try NSRegularExpression(pattern: translated, options: options)
            whole = try NSRegularExpression(pattern: "(?:" + translated + ")\\z", options: options)
        } catch {
            preconditionFailure("memory pattern does not compile: \(pattern)")
        }
    }

    struct Match {
        let text: String
        let result: NSTextCheckingResult

        // UTF-16 offsets to indices without rounding to a Character: a Python boundary can fall inside a grapheme
        // (between a letter and its combining mark), where `Range(_:in:)` gives nil.
        private func index(_ offset: Int) -> String.Index { String.Index(utf16Offset: offset, in: text) }

        func group(_ index: Int) -> String? {
            let range = result.range(at: index)
            guard range.location != NSNotFound else { return nil }
            return (text as NSString).substring(with: range)
        }

        var start: String.Index { index(result.range.location) }
        /// m.start(i); nil when the group did not take part.
        func start(_ i: Int) -> String.Index? {
            let range = result.range(at: i)
            return range.location == NSNotFound ? nil : index(range.location)
        }
        var end: String.Index { index(NSMaxRange(result.range)) }
    }

    // Each reads his words with their apostrophe marks straightened (MemoryRules.straight; same UTF-16 length), and
    // a match gives back his own characters.
    func search(_ text: String) -> Match? {
        let s = straighten ? MemoryRules.straight(text) : text
        return regex.firstMatch(in: s, options: [], range: NSRange(s.startIndex..., in: s)).map { Match(text: text, result: $0) }
    }

    func test(_ text: String) -> Bool { search(text) != nil }

    func match(_ text: String) -> Match? {
        let s = straighten ? MemoryRules.straight(text) : text
        return regex.firstMatch(in: s, options: [.anchored], range: NSRange(s.startIndex..., in: s)).map { Match(text: text, result: $0) }
    }

    func fullmatch(_ text: String) -> Match? {
        let s = straighten ? MemoryRules.straight(text) : text
        return whole.firstMatch(in: s, options: [.anchored], range: NSRange(s.startIndex..., in: s)).map { Match(text: text, result: $0) }
    }

    func finditer(_ text: String) -> [Match] {
        let s = straighten ? MemoryRules.straight(text) : text
        return regex.matches(in: s, options: [], range: NSRange(s.startIndex..., in: s)).map { Match(text: text, result: $0) }
    }

    func sub(_ text: String, _ replacement: String) -> String {
        let ns = text as NSString
        var out = "", at = 0
        for m in finditer(text) {
            out += ns.substring(with: NSRange(location: at, length: m.result.range.location - at)) + replacement
            at = NSMaxRange(m.result.range)
        }
        return out + ns.substring(from: at)
    }

    /// The parts of `text` between the matches.
    func split(_ text: String) -> [String] {
        let ns = text as NSString
        var out: [String] = [], at = 0
        for m in finditer(text) {
            out.append(ns.substring(with: NSRange(location: at, length: m.result.range.location - at)))
            at = NSMaxRange(m.result.range)
        }
        return out + [ns.substring(from: at)]
    }

    static func escape(_ text: String) -> String { NSRegularExpression.escapedPattern(for: text) }
}

// MARK: - Days

/// A calendar day as Python's `date`: proleptic Gregorian, years 1 to 9999, Monday is weekday 0.
public struct MemoryDay: Comparable, Hashable, Sendable, CustomStringConvertible {
    /// date.toordinal(): 1 is 0001-01-01.
    public let ordinal: Int

    init(ordinal: Int) { self.ordinal = ordinal }

    public init?(year: Int, month: Int, day: Int) {
        guard (1...9999).contains(year), (1...12).contains(month), day >= 1,
              day <= MemoryDay.daysIn(year: year, month: month) else { return nil }
        ordinal = MemoryDay.daysFromCivil(year, month, day) + 719_163
    }

    static func daysIn(year: Int, month: Int) -> Int {
        switch month {
        case 2: return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// Days since 1970-01-01 (Howard Hinnant's algorithm).
    private static func daysFromCivil(_ y0: Int, _ m: Int, _ d: Int) -> Int {
        let y = m <= 2 ? y0 - 1 : y0
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    private var civil: (year: Int, month: Int, day: Int) {
        let z = ordinal - 719_163 + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
    }

    public var year: Int { civil.year }
    public var month: Int { civil.month }
    public var day: Int { civil.day }
    /// Monday 0 ... Sunday 6, as date.weekday().
    public var weekday: Int { (ordinal + 6) % 7 }

    public var iso: String { let c = civil; return String(format: "%04d-%02d-%02d", c.year, c.month, c.day) }
    public var description: String { iso }

    public func adding(days: Int) -> MemoryDay { MemoryDay(ordinal: ordinal + days) }
    /// `date + timedelta(days=n)` where Python's OverflowError is no date: nil past 9999-12-31 or before 0001-01-01,
    /// and for a count too large for an Int (F-parity-1404).
    func addingChecked(days: Int) -> MemoryDay? {
        let (sum, overflow) = ordinal.addingReportingOverflow(days)
        return overflow || !(1...3_652_059).contains(sum) ? nil : MemoryDay(ordinal: sum)
    }
    public static func - (a: MemoryDay, b: MemoryDay) -> Int { a.ordinal - b.ordinal }
    public static func < (a: MemoryDay, b: MemoryDay) -> Bool { a.ordinal < b.ordinal }

    /// date.fromtimestamp(t) in `zone`.
    public static func from(timestamp: Double, zone: TimeZone) -> MemoryDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: timestamp.rounded(.down)))
        return MemoryDay(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
            ?? MemoryDay(ordinal: 719_163)
    }

    /// date.fromisoformat(s) (Python 3.11 and later: YYYY-MM-DD, YYYYMMDD and the ISO week forms).
    public static func fromISO(_ s: String) -> MemoryDay? {
        let c = Array(s.unicodeScalars)
        func digits(_ range: Range<Int>) -> Int? {
            guard range.upperBound <= c.count else { return nil }
            var v = 0
            for i in range {
                guard ("0"..."9").contains(c[i]) else { return nil }
                v = v * 10 + Int(c[i].value - 48)
            }
            return v
        }
        guard c.count >= 7, let year = digits(0..<4) else { return nil }
        let dash = c[4] == "-"
        let at = dash ? 5 : 4
        if c.count > at, c[at] == "W" {
            guard let week = digits((at + 1)..<(at + 3)) else { return nil }
            var weekday = 1
            let rest = at + 3
            if c.count == rest {
                weekday = 1
            } else if dash, c.count == rest + 2, c[rest] == "-", let d = digits((rest + 1)..<(rest + 2)) {
                weekday = d
            } else if !dash, c.count == rest + 1, let d = digits(rest..<(rest + 1)) {
                weekday = d
            } else {
                return nil
            }
            return fromISOCalendar(year: year, week: week, weekday: weekday)
        }
        if dash {
            guard c.count == 10, c[7] == "-", let month = digits(5..<7), let day = digits(8..<10) else { return nil }
            return MemoryDay(year: year, month: month, day: day)
        }
        guard c.count == 8, let month = digits(4..<6), let day = digits(6..<8) else { return nil }
        return MemoryDay(year: year, month: month, day: day)
    }

    static func fromISOCalendar(year: Int, week: Int, weekday: Int) -> MemoryDay? {
        guard (1...9999).contains(year), (1...7).contains(weekday), let jan4 = MemoryDay(year: year, month: 1, day: 4) else { return nil }
        let firstMonday = jan4.adding(days: -jan4.weekday)
        let jan1 = MemoryDay(year: year, month: 1, day: 1)!
        let weeks = (jan1.weekday == 3 || (jan1.weekday == 2 && MemoryDay.daysIn(year: year, month: 2) == 29)) ? 53 : 52
        guard (1...weeks).contains(week) else { return nil }
        let day = firstMonday.adding(days: (week - 1) * 7 + weekday - 1)
        guard (1...9999).contains(day.year) else { return nil }
        return day
    }

    static let weekdayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    static let monthNames = ["January", "February", "March", "April", "May", "June", "July", "August", "September",
                             "October", "November", "December"]
    /// strftime('%A'), ('%a'), ('%B'), ('%b') in the C locale.
    var weekdayName: String { MemoryDay.weekdayNames[weekday] }
    var weekdayShort: String { String(weekdayName.prefix(3)) }
    var monthName: String { MemoryDay.monthNames[month - 1] }
    var monthShort: String { String(monthName.prefix(3)) }
}

// MARK: - Words and meaning

/// memory.py's module: constants, word rules, dates, what he says, threads.
public enum MemoryRules {
    public static let maxFactChars = 240
    public static let budgetTokens = 140
    public static let coreKeys: [String] = ["name", "home", "birthday", "work"]
    static let eventDaysBefore = 2, eventDaysAfter = 3
    public static let followUpMark = "ask him about it"
    public static let followUpPeek = "(follow-up check)"
    // She checks a fact she is unsure of rather than stating it: what her mind drew and they never said again
    // (suspected), or where they live or work when they last said it `staleDays` ago. Once in `checkAgainDays` a fact.
    static let staleDays = 180.0
    static let checkAgainDays = 30.0
    public static let checkLine = "You are not sure this is still true, so if it comes up, check it lightly in your own words instead of "
        + "stating it (like \"you're still ..., right?\"): {line}"
    // A question about how things were before ("where did I live before?", "what was my old job?") reads the closed windows.
    static let before = PyRegex(#"\b(?:before|used\s+to|previous(?:ly)?|formerly|former|(?:my|the)\s+old)\b"#, ignoreCase: true)
    /// memory.py `_WAS_ASKED`: one that can only mean how it was ("before it moved"; not "before the dentist").
    static let wasAsked = PyRegex(#"\b(?:(?:i|we|they|he|she)\s+(?:\w+ly\s+)?used\s+to|(?:did|didn'?t)\s+(?:i|we|they|he|she)\s+(?:\w+ly\s+)?use\s+to|original(?:ly)?|to\s+begin\s+with|first\s+(?:date|day|slot)|(?:first|initially)\s+(?:booked|planned|supposed|meant|due|set|scheduled)|before\s+(?:(?:i|we|it|they|he|she|that|this)\s+(?:(?:got|was|were|had|have|has)\s+)?(?:been\s+)?(?:moved|changed|switched|shifted|pushed|rescheduled|swapped|bumped|quit|stopped|gave up)|the\s+(?:move|change|switch)))\b"#, ignoreCase: true)
    static let wasStems = stems("original originally first initially booked planned supposed meant scheduled use moved changed")
    static let asking = PyRegex(#"\?\s*$|^\W*(?:where|what|who|which|when|how|did|was|were|do|does|is|are)\b"#, ignoreCase: true)
    static let wasLine = "No longer true (until {day}): {text}"
    /// memory.py `_TOLD_WHEN`, TOLD_LINE: on a question about when they told her something, each line carries its day.
    static let toldWhen = PyRegex(#"\bwhen\b[^.?!]{0,30}\b(?:i|we)\s+(?:first\s+|last\s+)?(?:tell|told|mention(?:ed)?|say|said)\b"#, ignoreCase: true)
    static let toldLine = "{text} (told you on {day})"
    static let maxWas = 2
    static let beforeStems = stems("before used previous previously formerly former old")  // the asking words score nothing
    static let datedDaysAfter = 3
    static let undatedDays = (1, 2)
    static let maxThreads = 60

    static let saidWords: Set<String> = ["he", "his", "him", "they", "their", "them", "say", "said", "tell", "told"]
    static let learnedWrap: Set<String> = saidWords.union(["know", "name"])

    static let stop: Set<String> = Set("""
        a about again all also am amika an and any anything are as at back be been being big bit but by can could day days \
        did do does every everyone for from get getting go going gonna got had has have he hello her here here's hey hi his \
        how i i'd i'll i'm i've im in into is it it's its just kind know let like little lot me mine more much my new no not \
        now of oh ok okay old on one only or our out over own really remember remind she should so some sort still tell than \
        that that's the their them then there there's these they they're thing things think this those time to today \
        tomorrow tonight too up us very want was way we week well were what what's when when's where where's which who \
        who's why will with would yes yesterday you your
        """.split(separator: " ").map(String.init))
    // memory.py `_SMALL_TALK`, then laughter, fillers and nods by their stems (memory-max step 2)
    static let smallTalk: Set<String> = Set("hi hello hey night morning bye thanks thank yes no ok okay sure cool nice great fine good"
        .split(separator: " ").map(String.init)).union(
            "lol lmao haha hahaha ha heh hehe yeah yep yup yea nah nope mm mmm hmm hmmm wow oh ah aw ugh funny alright goodnight anyway"
                .split(separator: " ").map { stem(String($0)) })

    static let irregular: [String: String] = [
        "gave": "give", "given": "give", "went": "go", "gone": "go", "ran": "run", "bought": "buy", "flew": "fly",
        "made": "make", "said": "say", "told": "tell", "took": "take", "taken": "take", "ate": "eat", "eaten": "eat",
        "drove": "drive", "driven": "drive", "met": "meet", "left": "leave", "felt": "feel", "wrote": "write",
        "sold": "sell", "won": "win", "lost": "lose", "broke": "break", "broken": "break", "came": "come",
        "saw": "see", "seen": "see", "began": "begin", "begun": "begin", "kept": "keep", "slept": "sleep",
        "children": "child", "kids": "kid", "men": "man", "women": "woman", "people": "person", "teeth": "tooth",
        "feet": "foot", "mice": "mouse", "wives": "wife", "lives": "live", "knives": "knife", "married": "marry",
        "marriage": "marry", "wedding": "wed", "mum's": "mum",
    ]
    private static let suffixes: [(String, String)] = [
        ("ies", "y"), ("ied", "y"), ("sses", "ss"), ("ness", ""), ("ments", ""), ("ment", ""), ("ing", ""),
        ("edly", ""), ("ed", ""), ("ly", ""), ("es", ""), ("s", ""),
    ]

    /// The words and texts `stem` and `stems` have seen lately, to be quick: his words, so they go when her memory of
    /// him goes (`forgetCachedText`: Delete All, a store closed, a memory warning). At most 50,000 words and 40,000 texts.
    private final class Cache: @unchecked Sendable {
        let lock = NSLock()
        var stem: [ScalarKey: String] = [:]
        var stems: [ScalarKey: Set<String>] = [:]
        var forgets = 0
        var observer: NSObjectProtocol?
    }
    private static let cache = Cache()

    /// A cache key compared by code point, as Python's dict compares str. Swift's String == holds "Café" and
    /// "Cafe\u{301}" equal, so one would be given the other's stems (F-parity-1404).
    struct ScalarKey: Hashable {
        let text: String
        init(_ text: String) { self.text = text }
        // Byte for byte: a native String's UTF-8 is contiguous, so both are one memcmp over its bytes (the generic
        // `utf8.elementsEqual` and a copy for `withUTF8` cost recall about a fifth, F-build-107).
        static func == (a: ScalarKey, b: ScalarKey) -> Bool {
            let x = a.text.utf8, y = b.text.utf8
            guard x.count == y.count else { return false }
            let same = x.withContiguousStorageIfAvailable { p in
                y.withContiguousStorageIfAvailable { q in p.count == 0 || memcmp(p.baseAddress!, q.baseAddress!, p.count) == 0 }
            }
            return (same ?? nil) ?? x.elementsEqual(y)
        }
        func hash(into hasher: inout Hasher) {
            let done: Void? = text.utf8.withContiguousStorageIfAvailable { hasher.combine(bytes: UnsafeRawBufferPointer($0)) }
            if done == nil {
                var copy = text
                copy.withUTF8 { hasher.combine(bytes: UnsafeRawBufferPointer($0)) }
            }
        }
    }

    /// Drops every word and text the stem caches hold (they hold his words as their keys), her turn's gates' too
    /// (BrainWords).
    public static func forgetCachedText() {
        cache.lock.lock()
        cache.stem = [:]
        cache.stems = [:]
        cache.forgets += 1
        cache.lock.unlock()
        BrainWords.forgetCachedText()
        MemoryKnows.forgetLines()
    }

    /// The caches' epoch: how many times they were emptied (Delete All, a store closed, a memory warning).
    public static var forgets: Int { cache.lock.withLock { cache.forgets } }

    /// The epoch her turn was asked in (review fable-core rounds 5 and 7), set for the turn's work by
    /// `forgettingAgainIfEmptied`. While it is not the current epoch, the stem caches here and BrainWords' keep
    /// nothing of what the turn stems: a turn that hangs after Delete All holds none of his words. Nil outside a turn.
    /// Its limit (review fable-core round 8): a TaskLocal reaches the turn's own task and the tasks it starts with
    /// `Task {}` or `async let`, not a `Task.detached`, a `Thread` or a dispatch queue. A stem of his words made there
    /// is kept until the end-of-turn emptying. Nothing on her turn's path does that today;
    /// DeleteAllDuringLearnTests.noStemOffTheTurnsTask lists the places in AmikaCore that leave the task and fails on a
    /// new one, so it is read before it ships.
    @TaskLocal public static var turnEpoch: Int?

    /// Whether a stem made now may be kept: outside a turn, or in a turn asked in the current epoch. With `cache.lock` held.
    private static func mayKeepLocked() -> Bool { turnEpoch.map { $0 == cache.forgets } ?? true }

    /// Whether a stem made now may be kept (BrainWords asks with its own lock held: that lock, then this one).
    static func mayKeep() -> Bool { cache.lock.withLock { mayKeepLocked() } }

    /// `work` (her turn, asked in epoch `asked`), with `turnEpoch` set to it, then the caches emptied again if they
    /// were emptied since it was asked: a belt for a stem kept in the instant before an emptying.
    public static func forgettingAgainIfEmptied<T>(since asked: Int, _ work: () async -> T) async -> T {
        let result = await $turnEpoch.withValue(asked) { await work() }
        if forgets != asked { forgetCachedText() }
        return result
    }

    /// Whether the stem caches hold `word` in any of their keys (Delete All's test: none of his).
    static func cacheHolds(_ word: String) -> Bool {
        cache.lock.lock(); defer { cache.lock.unlock() }
        let word = word.pyLower
        return cache.stem.keys.contains { $0.text.pyLower.contains(word) } || cache.stems.keys.contains { $0.text.pyLower.contains(word) }
    }

    /// The system's memory warning (UIApplication.didReceiveMemoryWarningNotification, by its name: AmikaCore has no
    /// UIKit) drops the caches too. Watched once, from the first MemoryStore opened.
    static func forgetCachedTextOnMemoryWarning() {
        cache.lock.lock(); defer { cache.lock.unlock() }
        guard cache.observer == nil else { return }
        cache.observer = NotificationCenter.default.addObserver(
            forName: memoryWarning, object: nil, queue: nil) { _ in MemoryRules.forgetCachedText() }
    }
    static let memoryWarning = Notification.Name("UIApplicationDidReceiveMemoryWarningNotification")

    private static let vowels: Set<Unicode.Scalar> = ["a", "e", "i", "o", "u"]

    /// A light English stem: "dog's" and "dogs" find "dog", "running" finds "run", "married" finds "marry".
    /// memory.py straight: the apostrophe marks keyboards and speech-to-text write in place of ' (the iPhone types the
    /// curly one), each one UTF-16 unit as ' is, so offsets on the straightened text are offsets on his own.
    static let marks: Set<Unicode.Scalar> = ["\u{2019}", "\u{2018}", "\u{00B4}", "\u{0060}", "\u{02BC}", "\u{02B9}", "\u{02BB}",
                                             "\u{2032}", "\u{201B}", "\u{FF07}"]

    /// His words with every apostrophe mark as '. Every rule reads them so; what she keeps stays as he wrote it.
    public static func straight(_ text: String) -> String {
        guard text.unicodeScalars.contains(where: { marks.contains($0) }) else { return text }
        var out = String.UnicodeScalarView()
        for u in text.unicodeScalars { out.append(marks.contains(u) ? "'" : u) }
        return String(out)
    }

    public static func stem(_ word: String) -> String {
        cache.lock.lock()
        if let known = cache.stem[ScalarKey(word)] { cache.lock.unlock(); return known }
        cache.lock.unlock()
        let out = computeStem(word)
        cache.lock.lock()
        if mayKeepLocked() {
            if cache.stem.count > 50_000 { cache.stem.removeAll(keepingCapacity: true) }
            cache.stem[ScalarKey(word)] = out
        }
        cache.lock.unlock()
        return out
    }

    private static func computeStem(_ word: String) -> String {
        var w = Array(straight(word).pyLower.unicodeScalars)  // word.lower(): final sigma as Python
        while let first = w.first, first == "'" { w.removeFirst() }  // straightened above
        while let last = w.last, last == "'" { w.removeLast() }  // straightened above
        if w.count >= 2, w[w.count - 2] == "'", w[w.count - 1] == "s" { w.removeLast(2) }  // straightened above
        else if w.count >= 2, w[w.count - 2] == "s", w[w.count - 1] == "'" { w.removeLast(2) }  // straightened above
        let ws = scalarsString(w)
        if let irregular = irregular[ws] { return irregular }
        func ends(_ s: [Unicode.Scalar], _ suffix: String) -> Bool {
            let x = Array(suffix.unicodeScalars)
            return s.count >= x.count && Array(s[(s.count - x.count)...]) == x
        }
        for (suffix, keep) in suffixes {
            let n = suffix.unicodeScalars.count
            if ends(w, suffix) && w.count - n >= 3 {
                if suffix == "s" && (ends(w, "ss") || ends(w, "us") || ends(w, "is")) { break }
                if suffix == "es" && !["sses", "shes", "ches", "xes", "zes", "oes"].contains(where: { ends(w, $0) }) { continue }
                var base = Array(w[..<(w.count - n)]) + Array(keep.unicodeScalars)
                if suffix == "ing" || suffix == "ed" {
                    if base.count >= 4 && base[base.count - 1] == base[base.count - 2] && !["l", "s", "z"].contains(base[base.count - 1]) {
                        base.removeLast()
                    } else if base.count >= 3 && base.count <= 4 {
                        let a = base[base.count - 3], b = base[base.count - 2], c = base[base.count - 1]
                        if !vowels.contains(a) && (vowels.contains(b) || b == "y") && !(vowels.contains(c) || ["w", "x", "y"].contains(c)) {
                            base.append("e")
                        }
                    }
                }
                return scalarsString(base)
            }
        }
        return ws
    }

    static func scalarsString<S: Sequence>(_ s: S) -> String where S.Element == Unicode.Scalar {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: s)
        return String(view)
    }

    static let synonymLines = [
        "dog pup puppy doggy hound", "cat kitten kitty", "pet dog cat",
        "mum mom mother mam mummy mommy ma", "dad father papa pa daddy", "parent mum dad",
        "sister sis", "brother bro", "nephew niece", "son boy", "daughter girl", "kid child baby",
        "wife husband partner spouse", "girlfriend boyfriend partner", "friend mate buddy pal",
        "boss manager lead supervisor", "colleague coworker", "neighbour neighbor",
        "work job office career employ company", "quit resign leave",
        "surgery operation op", "doctor gp physician", "hospital clinic", "dentist tooth",
        "marry wed engage", "home house flat apartment place", "live move", "car drive vehicle",
        "eat food meal dinner lunch breakfast diet allergic allergy", "cook bake kitchen",
        "run race marathon jog", "football soccer", "gym workout exercise", "birthday born",
        "film movie", "music band song", "garden vegetable tomato", "holiday vacation trip", "school college university",
        "worry worried nervous anxious scared afraid terrified", "happy glad excited", "sad down upset",
        "birthday party", "interview job", "night evening",
        "exam test finals boards revise revising revision cram", "study learn revise revising course class lesson",
        "flatmate roommate housemate", "housemate live", "grandfather grandpa granddad grandad gramps",
        "grandmother grandma gran granny nan nana", "stepdad stepfather", "stepmum stepmom stepmother",
        "save money", "language spanish french portuguese german italian japanese chinese mandarin arabic korean",
    ]

    /// Everyday words that mean the same thing (memory.py SYNONYMS): stem -> the other stems of its groups.
    static let synonyms: [String: Set<String>] = {
        var index: [String: Set<String>] = [:]
        for line in synonymLines {
            let group = Set(line.split(separator: " ").map { stem(String($0)) })
            for w in group { index[w, default: []].formUnion(group.subtracting([w])) }
        }
        return index
    }()

    /// The meaningful words of `text`, lower case, as written: [a-z0-9']+, not the small words.
    public static func words(_ text: String) -> Set<String> {
        var out = Set<String>()
        var current = String.UnicodeScalarView()
        func flush() {
            if current.count > 1 {
                let w = String(current)
                if !stop.contains(w) { out.insert(w) }
            }
            current = String.UnicodeScalarView()
        }
        for u in straight(text).pyLower.unicodeScalars {
            if ("a"..."z").contains(u) || ("0"..."9").contains(u) || u == "'" { current.append(u) } else if !current.isEmpty { flush() }  // straightened above
        }
        if !current.isEmpty { flush() }
        return out
    }

    /// The stems of the words in `text` that carry meaning.
    public static func stems(_ text: String) -> Set<String> {
        cache.lock.lock()
        if let known = cache.stems[ScalarKey(text)] { cache.lock.unlock(); return known }
        cache.lock.unlock()
        var out = Set<String>()
        for w in words(text) {
            let s = stem(w)
            if s.unicodeScalars.count > 1 && !stop.contains(s) { out.insert(s) }
        }
        cache.lock.lock()
        if mayKeepLocked() {
            if cache.stems.count > 40_000 { cache.stems.removeAll(keepingCapacity: true) }
            cache.stems[ScalarKey(text)] = out
        }
        cache.lock.unlock()
        return out
    }

    /// Stored text is one line of plain text: no control characters, no line breaks.
    public static func oneLine(_ text: String, limit: Int = maxFactChars) -> String {
        var view = String.UnicodeScalarView()
        for u in text.unicodeScalars { view.append(Py.isPrintable(u) ? u : " ") }
        let joined = Py.split(String(view)).joined(separator: " ")
        return Py.rstrip(Py.prefix(joined, limit))
    }

    static func keyFor(_ text: String, _ prefix: String) -> String {
        "\(prefix):\(MemorySHA256.hex(stems(text).sorted().joined(separator: " ").utf8).prefix(16))"
    }

    /// memory.py `_straight_key`: the keys made before every rule read the marks straightened (cc219285) read each
    /// mark as a space ("You’re allergic." was {re, allergic}, it is {you're, allergic} now). The key a fact or thread
    /// filed then has now, when it moves: only a key a rule made from the words it keeps, under the old reading, and
    /// only when the marks change it. nil: it stays (a correction keeps its key over new words; those are not moved).
    static func straightKey(_ key: String, _ text: String) -> String? {
        guard let new = keyNow(key, text), !new.unicodeScalars.elementsEqual(key.unicodeScalars) else { return nil }
        return new
    }

    /// memory.py `_key_now`: the key `text` gives today when it is the words `key` was made from before cc219285 (each
    /// mark a space), which may be `key` itself; nil when `key` was not made from these words or is not a rule's key.
    /// A person's key is the name in lower case, straightened (round 17).
    static func keyNow(_ key: String, _ text: String) -> String? {
        let prefix = key.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? key
        if prefix == "person" { return straight(key) }
        guard rekeyed.contains(prefix) else { return nil }
        let words = prefix == "life" || prefix == "learned" ? text : keptWords.fullmatch(text)?.group(1)
        guard let words else { return nil }
        var spaced = String.UnicodeScalarView()
        for u in words.unicodeScalars { spaced.append(marks.contains(u) ? " " : u) }
        guard keyFor(String(spaced), prefix) == key else { return nil }
        return keyFor(words, prefix)
    }
    static let rekeyed: Set<String> = ["life", "diet", "asked", "likes", "learned"]
    static let keptWords = PyRegex(#"(?:They|He) (?:said|asked you to remember): "(.*)""#)

    /// About how many tokens her model reads for `text`.
    public static func tokens(_ text: String) -> Int { max(1, (Py.len(text) + 3) / 4) }

    static let wrapped = PyRegex(#"^(?:They|He) said: "(.*)"$"#, dotAll: true)
    static let bareRule = PyRegex(#"(?:They|He) said: "(.*)""#, dotAll: true)

    static func unwrapped(_ text: String) -> String { wrapped.match(text)?.group(1) ?? text }

    // MARK: dates

    static let weekdays = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
    static let months = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
                         "november", "december"]
    private static let monthPattern = #"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"#
    private static let ordPattern = #"(\d{1,2})(?:st|nd|rd|th)?"#
    private enum DateKind { case monthDay, dayMonth, weekday, relative, theNth }
    private static let datePatterns: [(DateKind, PyRegex)] = [
        (.monthDay, PyRegex(#"\b"# + monthPattern + #"\.?\s+(?:the\s+)?"# + ordPattern + #"\b"#, ignoreCase: true)),
        (.dayMonth, PyRegex(#"\b(?:the\s+)?"# + ordPattern + #"\s+(?:of\s+)?"# + monthPattern + #"\b"#, ignoreCase: true)),
        (.weekday, PyRegex(#"\b(?:(this|next|on|coming)\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b(?!s)"#, ignoreCase: true)),
        (.relative, PyRegex(#"\b(today|tonight|tomorrow|day after tomorrow|next week|in (\d+|two|three|four|five|six|seven) days)\b"#, ignoreCase: true)),
        (.theNth, PyRegex(#"\b(?:on|for|(?:moved|pushed|rescheduled|changed|shifted|shunted|slid|slipped|swapped|bumped|back|forward)\s+to)\s+the\s+(\d{1,2})(?:st|nd|rd|th)\b"#, ignoreCase: true)),
    ]
    private static let numbers = ["two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7]
    static let past = PyRegex(#"\b(was|were|went|had|did|yesterday|last|ago)\b"#, ignoreCase: true)
    static let notDay = PyRegex(#"\b(?:not|isn'?t|wasn'?t|instead of|rather than)\s+(?:on\s+|this\s+|next\s+)?$"#, ignoreCase: true)
    /// "The boiler man can't do Monday, he's coming Wednesday instead.", "moved from Thursday to Monday": not that day,
    /// when another is named
    static let cantDay = PyRegex(#"\b(?:can'?t|cannot|couldn'?t|won'?t)\s+(?:(?:do|make|come|be|manage|get|have|fit)\s+)?(?:\w+\s+)?(?:on\s+|this\s+|next\s+)?$|\b(?:mov|push|shift|switch|swap|chang|bump|reschedul|brought|put)\w*\b[^.!?]*?\bfrom\s+(?:the\s+|this\s+|next\s+)?$"#, ignoreCase: true)
    static let planToday = PyRegex(#"\b(?:i\s?'?ve got|i have got|i have|i(?:\s?'?m| am) having|we'?re having|i(?:\s?'?m| am) going to|we'?re going to|i(?:\s?'?m| am) off to|i(?:\s?'?m| am) seeing|i(?:\s?'?m| am) meeting|we'?re meeting|i(?:\s?'?m| am) flying|i(?:\s?'?m| am) driving to|i(?:\s?'?m| am) running|i(?:\s?'?m| am) doing|i(?:\s?'?m| am) taking|i(?:\s?'?m| am) sitting|my \w+(?: \w+)?(?:'s| is| are)\s+(?:at|on|this|tonight|today|in)\b)"#, ignoreCase: true)
    static let birthdayDay = PyRegex(#"\b(birthday is|born on)\b"#)
    static let calledOff = PyRegex(#"\b(?:out of|can'?t|cannot|won'?t be able|no longer|not going|cancel+ed|called off|postponed|pulled out|dropped out)\b"#, ignoreCase: true)

    private static func monthNumber(_ name: String) -> Int {
        let key = String(name.pyLower.prefix(3))
        return (months.firstIndex { $0.pyStartsWith(key) } ?? 0) + 1
    }

    /// The day a sentence of his points to, worked out from the day he said it. Nil when it names no day, or when it
    /// is about the past. (Python raises where "Feb 29" said more than 60 days later moves to a year with none; here
    /// that day is nil.)
    public static func eventDate(_ text: String, said: MemoryDay) -> MemoryDay? {
        let lowered = text.pyLower
        if birthdayDay.test(lowered) { return nil }
        func cant(_ m: PyRegex.Match) -> Bool { cantDay.test(String(text[..<m.start])) }
        var patterns = datePatterns.map { ($0.0, $0.1, false) }
        if datePatterns.contains(where: { $0.1.finditer(text).contains(where: cant) }) {
            patterns = datePatterns.map { ($0.0, $0.1, true) } + patterns  // another day than the one they can't, if there is one
        }
        for (kind, pattern, can) in patterns {
            guard let m = pattern.finditer(text).first(where: { !notDay.test(String(text[..<$0.start])) && !(can && cant($0)) })
            else { continue }
            var day: MemoryDay
            switch kind {
            case .monthDay:
                guard let n = Py.int(m.group(2) ?? ""), let d = MemoryDay(year: said.year, month: monthNumber(m.group(1) ?? ""), day: n) else { return nil }
                day = d
            case .dayMonth:
                guard let n = Py.int(m.group(1) ?? ""), let d = MemoryDay(year: said.year, month: monthNumber(m.group(2) ?? ""), day: n) else { return nil }
                day = d
            case .theNth:
                guard let n = Py.int(m.group(1) ?? ""), var d = MemoryDay(year: said.year, month: said.month, day: n) else { return nil }
                if d < said {
                    guard let next = MemoryDay(year: said.year + (said.month == 12 ? 1 : 0), month: said.month % 12 + 1, day: n) else { return nil }
                    d = next
                }
                return d
            case .weekday:
                let name = (m.group(2) ?? "").pyLower
                if PyRegex(#"\blast\s+"# + name).test(lowered) { return nil }
                var ahead = ((weekdays.firstIndex(of: name) ?? 0) - said.weekday + 7) % 7
                if (m.group(1) ?? "").pyLower == "next" && ahead == 0 { ahead = 7 }
                return said.addingChecked(days: ahead)
            case .relative:
                let word = (m.group(1) ?? "").pyLower
                if word == "today" || word == "tonight" { return said }
                if word == "tomorrow" { return said.addingChecked(days: 1) }
                if word == "day after tomorrow" { return said.addingChecked(days: 2) }
                if word == "next week" { return said.addingChecked(days: 7 - said.weekday) }
                let n = m.group(2) ?? ""
                guard let count = Py.isDigitString(n) ? Py.int(n) : numbers[n] else { return nil }
                return said.addingChecked(days: count)
            }
            if let back = said.addingChecked(days: -60), day < back {
                guard let next = MemoryDay(year: day.year + 1, month: day.month, day: day.day) else { return nil }
                day = next
            }
            return day
        }
        return nil
    }

    /// memory.py `_ROUTINE_DAYS`: days a routine falls on, not one event ("every Monday", "on Tuesdays", "Tuesday and
    /// Thursday evenings"; week-sim S4).
    static let routineDays: PyRegex = {
        let d = "(?:mon|tues|wednes|thurs|fri|satur|sun)day"
        return PyRegex(#"\b(?:every|each)\s+(?:other\s+)?"# + d + #"\b|\b"# + d + #"s\b|\b"# + d + #"\s+(?:and|&)\s+"# + d
                       + #"\s+(?:mornings|evenings|nights|afternoons|lunchtimes)\b"#, ignoreCase: true)
    }()

    /// `eventDate`, less a day that is the day he said it and no plan ("My brain is mush today"), and less the days of
    /// a routine (`routineDays`).
    public static func eventDay(_ text: String, said: MemoryDay) -> MemoryDay? {
        if routineDays.test(text) { return nil }
        guard let day = eventDate(text, said: said) else { return nil }
        if day == said && !planToday.test(text) { return nil }
        return day
    }

    /// "Fri 20 Nov, in 2 days" / "Sat 21 Nov, today" / "Thu 12 Nov, 6 days ago".
    public static func whenLabel(_ day: MemoryDay, today: MemoryDay) -> String {
        let delta = day - today
        let rel = delta == 0 ? "today" : delta == 1 ? "tomorrow" : delta == -1 ? "yesterday"
            : delta > 0 ? "in \(delta) days" : "\(-delta) days ago"
        return "\(day.weekdayShort) \(day.day) \(day.monthShort), \(rel)"
    }

    // MARK: what he says

    static let nameRule = PyRegex(#"\b(?:my name is|my name\s?'?s|calls? me|i am called|i\s?'?m called)\s+(?:((?-i:[A-Z])[\w'\-]{1,30})(?:\s+(?-i:[A-Z])[\w'\-]{1,30})?|([A-Z][\w'\-]{1,30}))(?=\s*(?:[^\w\s'\-]|$)|\s+(?:and|but|so|because|though|if|by the way|btw|please|too|now|from now on|ok|okay|instead|for short)\b)"#, ignoreCase: true)
    static let favorite = PyRegex(#"\bmy (?:favou?rite|fave)\s+([\w ]{2,30}?)\s+is\s+([^.!?]{1,60})"#, ignoreCase: true)
    static let named = PyRegex(#"\bmy\s+((?!(?:my|is|and|name)\b)[A-Za-z][\w\-]*(?:\s(?!(?:my|is|and|name)\b)[A-Za-z][\w\-]*){0,2})(?:'s name is| is called| is named)\s+([A-Z][\w'\-]{0,30}(?:\s(?!(?:and|but|who|she|he|is|was|because|so)\b)[\w'\-]{1,30})?)"#, ignoreCase: true)
    /// memory.py `_COMPASS`: a compass or "central" word before a capitalised place is part of it (round 17).
    static let compass = #"(?i:(?:north-east|north-west|south-east|south-west|north|south|east|west|central|northern|southern|eastern|western|greater|inner|outer)\s+)?"#
    static let home = PyRegex(#"\bi(?: live in| am from|\s?'?m from| come from)\s+((?:the\s+)?"# + compass + #"(?-i:[A-Z])[^.!?,]{1,40})"#, ignoreCase: true)
    static let moved = PyRegex(#"\b(?i:i)(?:\s?'?ve| have)?\s+(?:just\s+)?moved\s+(?:house\s+)?to\s+("# + compass + #"[A-Z][^.!?,]{1,40})"#)
    /// memory.py `_HOLIDAY_PLACE`: "Easter Island", "Christmas Common" are places after those verbs; "Easter Monday" is not.
    static let holidayPlace = PyRegex(#"^(?:the\s+)?(?:easter|christmas|xmas|halloween|lent|ramadan|diwali|hanukkah|new year)\s+(?!(?:(?:mon|tues|wednes|thurs|fri|satur|sun)days?|days?|eve|nights?|morning|evening|afternoon|weekends?|weeks?|break|holidays?|time|season|period|term|vacation)\b)(?-i:[A-Z])"#, ignoreCase: true)
    static func notAHome(_ at: String) -> Bool { notAPlace.test(at) && !holidayPlace.test(at) }
    static let birthday = PyRegex(#"\bmy birthday is\s+(?:on\s+)?([^.!?,]{3,30})"#, ignoreCase: true)
    static let work = PyRegex(#"\bi (?:work as|work at|work for|work in)\s+([^.!?]{2,60})"#, ignoreCase: true)
    static let newWork = PyRegex(#"\b(?i:i)(?:\s?'?m| am)?\s+(?:start(?:ing|ed)?|begin(?:ning)?|join(?:ing|ed)?)\s+(?:a new job\s+)?at\s+([A-Z][^.!?,]{1,50}?)(?=\s+(?:on|next|in|this|tomorrow)\b|[.!?,]|$)"#)
    /// memory.py _PLACE: a place or an employer a rule captures ends at the place (a time word, a clause start or a
    /// time after it ends it: "I moved to Leeds last week and the new flat is lovely" is Leeds). "and" and "on the" end
    /// it only before a word in lower case or "I": they join names too ("Brighton and Hove", "Stow on the Wold").
    static let placeEnd = PyRegex(#"^(.+?)(?=\s+(?:(?:and|on\s+the)\b(?!\s+(?!(?-i:I)\b)(?-i:[A-Z])[\w'\-]*(?:\s+(?:(?:and|on\s+the|of|upon)\s+)?(?!(?-i:I)\b)(?-i:[A-Z])[\w'\-]*)*(?:\s+(?:and|on\s+the)\b|\s+(?:but|so|because|since|when|where|which|who|with|after|before|until|though|although|while|if|last|next|this|tomorrow|today|yesterday|tonight|ago|soon|now|recently|already|again|on\s+(?:mon|tues|wednes|thurs|fri|satur|sun)days?|in\s+(?:a|an|a few|few|\d+|one|two|three|four|five|six)\s+(?:days?|weeks?|months?|years?))\b|\s*$))|(?:but|so|because|since|when|where|which|who|with|after|before|until|though|although|while|if|last|next|this|tomorrow|today|yesterday|tonight|ago|soon|now|recently|already|again|on\s+(?:mon|tues|wednes|thurs|fri|satur|sun)days?|in\s+(?:a|an|a few|few|\d+|one|two|three|four|five|six)\s+(?:days?|weeks?|months?|years?))\b)|$)"#, ignoreCase: true, dotAll: true)
    /// memory.py _NOT_A_PLACE.
    static let notAPlace = PyRegex(#"^(?:the\s+)?(?:about|after|before|here|there|now|then|never|nowhere|somewhere|everywhere|anywhere|this|that|it|me|you|us|them|up|down|out|off|away|back|(?:mon|tues|wednes|thurs|fri|satur|sun)days?|january|february|march|april|june|july|august|september|october|november|december|easter|christmas|xmas|halloween|lent|ramadan|diwali|hanukkah|new year)\b|^(?:the|a|an)$|\s(?:(?-i:[A-Z])|one|two|three|four|five|six|seven|eight|nine|ten|zero)(?:\s+(?-i:[a-z])|$)"#, ignoreCase: true)
    /// memory.py _place: the place or employer alone.
    static func place(_ captured: String) -> String {
        let stripped = Py.strip(captured)
        return Py.strip(placeEnd.search(stripped)?.group(1) ?? stripped)
    }
    static let remember = PyRegex(#"\b(?:please\s+)?remember(?:\s+that)?\s+([^.!?]{4,160})"#, ignoreCase: true)
    static let likes = PyRegex(#"\bi (?:really |also |do not |don't |dont )?(?:like|love|enjoy|hate|prefer)\s+[^.!?]{2,120}"#, ignoreCase: true)
    static let diet = PyRegex(#"\b(?:allerg\w*|intoleran\w*|vegetarian|vegan|pescatarian|coeliac|celiac|lactose|diabetic|halal|kosher|(?:can'?t|cannot|don'?t|do not|never|won'?t) (?:eat|have|digest|touch)|keep off|stay off|cut (?:down on|out)|makes? (?:me|my) (?:\w+ ){0,2}(?:ill|sick|swell\w*|itch\w*|throw up|bloat\w*)|gives? me (?:hives|a rash|migraines?|heartburn|a stomach ?ache)|wrecks? my stomach)\b"#, ignoreCase: true)
    static let dislike = PyRegex(#"\b(?:can'?t stand|hate|don'?t like|can'?t bear|detest|loathe|(?:wrecks?|destroys?|kills?|tears?|upsets?|wipes? out) (?:me|my (?:stomach|gut|insides))|(?:and me|and i) (?:don'?t|do not) get (?:along|on)|(?:doesn'?t|don'?t|does not|do not) agree with me|(?:sends?|puts?|landed|lands?) me in (?:the )?(?:hospital|a&e|er)|sends? me to (?:the )?(?:hospital|a&e|er)|i (?:swell|break out|come out in)|off (?:the menu|limits) for me|(?:is|are|'s|'re) off[ -]limits|(?:is|are|'s|'re) a (?:hard |big )?no(?: for me)?|not something i (?:eat|drink|touch)|i (?:avoid|steer clear of|stay away from))\b"#, ignoreCase: true)
    static let food = PyRegex(#"\b(?:food|meat|beef|pork|ham|bacon|chicken|lamb|fish|shellfish|seafood|prawns?|shrimp|crab|lobster|mussels?|egg|eggs|milk|dairy|cheese|butter|cream|yogh?urt|gluten|wheat|bread|pasta|rice|nuts?|peanuts?|almonds?|soy|tofu|sugar|sweets|chocolate|salt|spicy|chill?i|garlic|onions?|mushrooms?|olives?|tomato(?:es)?|peppers?|beans|lentils|coriander|cilantro|parsley|basil|mint|ginger|curry|sushi|avocado|banana|strawberr(?:y|ies)|fruit|vegetables?|coffee|caffeine|alcohol|beer|wine|liver|offal|kale|broccoli|cabbage|celery|sesame|mustard|tastes?|tasting)\b"#, ignoreCase: true)
    static let foodAsk = PyRegex(#"\b(?:eat|eating|ate|food|meal|dinner|lunch|breakfast|brunch|supper|dessert|pudding|snack|cook|cooking|bake|baking|recipe|takeaway|takeout|delivery|restaurant|caf[eé]|deli|menu|pizza|curry|sandwich|burger|barbecue|bbq|grill|salad|soup|pasta|sushi|tacos?|plate|latte|coffee|tea|\w*cakes?|chocolate|sweets|ice cream|bakery|grocer\w*|supermarket|seafood|steak\w*|hungry|starving|picnic|buffet|order(?:ing)? (?:food|in|out)|drinks?|platter|snacks?|satay|sausages?|kebabs?|noodles?|ramen|dumplings?|dish(?:es)?|starters?|dessert|canap\w*|brownies?|biscuits?|cookies?)\b"#, ignoreCase: true)

    private static let notNameWords: [String] = "called named a an the not so very really just here there fine good okay ok sorry tired happy sad going sometime later back anytime tomorrow tonight soon again now".split(separator: " ").map(String.init)
    // "Call me crazy": the words that follow "call me" as a saying, and the days (round 17)
    private static let notNameSayings: [String] = "maybe crazy old-fashioned biased sentimental lucky silly mad naive paranoid picky cautious cynical whenever please first after daft weird stupid lazy soft selfish boring strange odd old-school".split(separator: " ").map(String.init)
    static let notNames: Set<String> = Set(notNameWords).union(notNameSayings).union(weekdays)
    static let notAName: Set<String> = Set("""
        A Amika An And April August Back Big But Dad December February First Friday Good He I I'm I've Im Is It January July \
        June Just Long March May Mom Monday Mum My Night No November October Oh Okay Our Saturday September She So Sunday \
        That The Their There They This Thursday Tuesday We Wednesday Yes Your
        """.split(separator: " ").map(String.init))
    static let relation = #"best\ friend|grandmother|grandfather|girlfriend|team\ lead|stepfather|stepmother|boyfriend|neighbour|colleague|housemate|therapist|daughter|neighbor|flatmate|roommate|granddad|landlord|brother|husband|partner|manager|grandma|grandpa|stepdad|stepmum|stepmom|grandad|teacher|sister|mother|father|friend|cousin|nephew|doctor|uncle|niece|coach|wife|boss|aunt|gran|mum|mom|dad|son|nan|ex"#
    /// memory.py `_NAME_WORD`: one apostrophe inside only before a capital, after at most three letters (round 17).
    static let nameWord = #"(?:(?:Mrs|Mr|Ms|Dr|Miss)\.?\s+)?[A-Z](?:[a-z]{0,2}'[A-Z])?[a-z\-]+"#
    static let person = PyRegex(#"(?i:\bmy\s+(?:(?:little|big|older|younger|old|new|lovely)\s+)?("# + relation + #"))(?:\s+(?i:there|here|at work|now))?(?:\s+(?i:is called|is named|'s name is|is|called|named),?)?\s+("# + nameWord + ")")
    static let personIs = PyRegex(#"\b("# + nameWord + #")\s+(?i:is|'s)\s+my\s+(?i:(?:little|big|older|younger|new)\s+)?("# + relation + #")\b"#)
    static let child = PyRegex(#"\b("# + nameWord + #")\s+(?i:has|had)\s+(?i:a\s+)?(?i:baby\s+|little\s+)?(?i:(boy|girl|son|daughter))\s+(?i:called|named)\s+("# + nameWord + ")")
    static let change = PyRegex(#"\b(moved|changed?|changing|switched?|switching|quit|resigned|no longer|any ?more|anymore|instead|actually|used to|from now on|sold|broke up|split up|cancell?ed|postponed|rescheduled|brought forward|put back|(?:shunted|slid|slipped)(?:\s+\S+){0,2}?\s+(?:to|back|forward|till|until)|rearranged|put(?:\s+\S+){1,4}?\s+back\s+to|(?:pushed|shifted|swapped|bumped(?!\s+into))(?:\s+\S+){0,4}?\s+(?:to|back|forward|till|until)|(?:i|we)(?:\s?'?ve|\s+have)?\s+(?:\w+ly\s+)?stopped\s+(?!work)\w+ing|not .{0,20} any ?more)\b"#, ignoreCase: true)
    static let cancel = PyRegex(#"\b(?:(?:i\s?'?m|i am|we'?re|we are)\s+(?:out of|not (?:going|doing|running|racing|coming|playing))|pull(?:ed|ing)? out of|drop(?:ped|ping)? out of|call(?:ed|ing)? off|cancell?(?:ed|ing)|(?:is|was|'s) off\b(?!\s+(?:to|out|home|work|sick|somewhere|travelling|traveling|on\s+(?:an?|the|his|her|their|my|our|holiday|honeymoon|tour|leave))\b)|isn'?t happening|not happening|can'?t (?:make it|go|do it|run|race|come|play)|won'?t be (?:going|doing|running|racing|coming|able))\b"#, ignoreCase: true)
    static let cancelWords: Set<String> = Set("out pulled pull dropped drop called call off cancelled canceled cancel can't cannot won't make able going doing coming happening isn't not"
        .split(separator: " ").map { stem(String($0)) })
    // memory.py `_MOVED_HOUSE`, `_WHERE_THEY_LIVE`, `_DONE_WORDS`, `_TAKEN_BACK_DAY` (memory-max step 4)
    // only a move of home (review-67): "moved" ends there or goes on to a home or a place, and the words name one
    static let movedHouse = PyRegex(#"\b(?:i|we)(?:\s?'?ve|\s+have|'d|\s+had)?\s+(?:just\s+|finally\s+|now\s+)?moved\b(?=\s*(?:[.!,;]|$|house\b|home\b|flats?\b|out\b|in\b(?!\s+(?:with\s+)?(?:january|february|march|april|may|june|july|august|september|october|november|december)\b)|to\b|into\b|back\b|away\b|(?:last|this)\s+(?:week|month|weekend)\b))"#, ignoreCase: true)
    static let homeWords = PyRegex(#"\b(?:house|home|flat|cottage|apartment|bungalow|road|street|lane|avenue|row|terrace|crescent|close|drive|grove|gardens|square|place|address|village|estate)\b"#, ignoreCase: true)
    static let homePlace = PyRegex(#"\b(?:[Mm]oved|[Nn]ow)\s+(?:to|into|in)\s+(?!(?:The|A|An|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday|January|February|March|April|May|June|July|August|September|October|November|December)\b)[A-Z]"#)
    static let notHome = PyRegex(#"\b(?:care home|nursing home|office|desk|shift|job|team|school|class|department|ward)s?\b"#, ignoreCase: true)
    static let whereTheyLive = PyRegex(#"\b(?:i|we|they)\s+live\b|\bhe\s+lives\b|\bhome\s+is\b|\b(?:our|my)\s+(?:house|flat|home|place|apartment)\s+is\b"#, ignoreCase: true)
    // memory.py `_DUE`, `_LIKE_NOW`, `_TURNED`, `_DISLIKED` (week-sim S4)
    static let due = PyRegex(#"\b(?:due|deadline|by (?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|tomorrow|tonight|the end|end of|next|this))\b"#, ignoreCase: true)
    static let likeNow = PyRegex(#"\b(?:i\s+)?(?:actually\s+)?(?:like|love|don'?t mind|quite like|enjoy)\s+((?:[\w'-]+\s+){0,2}?[\w'-]+)\s+(?:now|these days|after all)\b|\b((?:[\w'-]+\s+){0,2}?[\w'-]+)\s+(?:is|are)\s+(?:actually\s+)?(?:fine|okay|ok|alright|all right|great)\b"#, ignoreCase: true)
    static let turned = PyRegex(#"\b(?:now|actually|after all|any ?more|grown out|turns out|changed my mind|these days)\b"#, ignoreCase: true)
    static let disliked = PyRegex(#"\b(?:hate|hates|can'?t stand|don'?t like|do not like|dislike|loathe|can'?t bear|not a fan of)\b"#, ignoreCase: true)
    static let doneWords: Set<String> = Set("finished done completed next up now".split(separator: " ").map { stem(String($0)) })
    // words that never name the thing finished or in progress ("Finished work early today."; review-67)
    static let notAThing: Set<String> = Set("work job shift day today tonight morning afternoon evening week early late finally just all it that this them everything bit lot little at last"
        .split(separator: " ").map { stem(String($0)) })
    static let doingObject = PyRegex(#"\b(?:halfway|half way|reading|working through|working on|busy with|in the middle of|partway|part way)\s+(?:through\s+|into\s+)?([^.!?]+)"#, ignoreCase: true)
    // what a day put right says besides the days, naming nothing ("Not Saturday, sorry, it's Friday.")
    static let putRightWords: Set<String> = Set("sorry wait actually oops no mean meant bad typo scratch that it's is it was i"
        .split(separator: " ").map { stem(String($0)) })
    static let takenBackDay = PyRegex(#"(?:\bnot|\b(?:is|was)n'?t)\s+(?:on\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?\b"#, ignoreCase: true)
    // memory.py `_CHANGE_OBJECT`: what a change names as the thing changed, after its verb (week-sim S2)
    static let changeObject = PyRegex(#"\b(?:moved|moving|pushed|pushing|rescheduled|rescheduling|switch(?:ed|ing)?|chang(?:ed|ing)|shift(?:ed|ing)?|swapp(?:ed|ing)|bump(?:ed|ing)|quit|quitting|stopped|gave up|giving up)\s+(?:(?:going\s+to|doing|playing)\s+(?:the\s+|my\s+)?)?(?!(?:to|back|forward|into|in|out|on|over|up|off|house|home|away|it|them|that|this)\b)((?:[\w'-]+\s+){0,3}?[\w'-]+?)\s*(?:\b(?:to|back|forward|till|until|for|from|on|in|at|and)\b|[.,!;?]|$)"#, ignoreCase: true)
    /// memory.py `_NOW_ON`: what takes a new day for good, named before it ("Swimming's Mondays and Fridays from now on.")
    static let nowOn = PyRegex(#"^(?:(?:so|and|right|ok(?:ay)?|oh|well)[,.]?\s+)*((?:[\w-]+\s+){0,3}?[\w-]+)(?:\s?'s|\s+is|\s+are)\s+(?:on\s+)?(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?\b.*\b(?:now|from now on|these days)\b"#, ignoreCase: true)
    /// memory.py `_MOVED_AWAY`: someone who moved to a place or out of one changes no date of theirs
    static let movedAway = PyRegex(#"\bmoved\s+(?:out|in|into|house|home|away)\b|\b[Mm]oved\s+to\s+(?!(?:The|A|An|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday|January|February|March|April|May|June|July|August|September|October|November|December|Christmas|Easter)\b)[A-Z]"#)
    static let broad = PyRegex(#"\babout\b"#, ignoreCase: true)  // memory.py `_BROAD`: all she has of something
    /// memory.py `_CHANGE_SUBJECT`: what moved, named before its verb ("Aunt Jo says the funeral's moved to Saturday")
    static let changeSubject = PyRegex(#"(?:^|[.,:;]\s*|\b(?:the|my|our|her|his|their|\w+'s)\s+)((?:[\w-]+\s+){0,3}?[\w-]+?)(?:'s|\s+(?:is|has|have|was|were|are|had|got))?(?:\s+(?:been|got|being))?\s+(?:moved|shunted|pushed|put\s+back|brought\s+forward|bumped|rescheduled|rearranged|shifted|slid|slipped|postponed|delayed|swapped)\b(?=(?:\s+\S+){0,3}?\s+(?:to|till|until|for)\s+(?:the\s+|next\s+|this\s+|half\s+|about\s+)?(?:\d|(?:mon|tues|wednes|thurs|fri|satur|sun)day|tomorrow|tonight|week|month|noon|midday|january|february|march|april|may|june|july|august|september|october|november|december))"#, ignoreCase: true)
    /// memory.py `_NEWS`: a later note that says something is not as it was (`MemoryStore.outdated`), read at recall only
    static let news = PyRegex(#"\b(?:now|nowadays|these days|instead|any ?more|from now on|no longer|sorry|actually|moved|shunted|slid|slipped|shifted|bump(?:ed)?(?!\s+into)|pushed|put(?:\s+\S+){0,4}?\s+back|brought(?:\s+\S+){0,4}?\s+forward|rearranged|rescheduled|swapped|changed|switched|postponed|delayed|won'?t|can only|can wait|ha(?:s|ve) to be|not (?:till|until)|giv(?:en|ing) up|gave up|stopped|quit|finished|gone off|went off)\b"#, ignoreCase: true)
    static let over = PyRegex(#"\b(?:any ?more|no longer|gave up|given up|giving up|stopped|quit|finished|gone off|went off|switched|swapped|changed|instead|now|nowadays|these days|from now on)\b"#, ignoreCase: true)  // and without a day in it: a habit or a taste
    static let habit = PyRegex(#"\b(?:every|each|always|usually|normally|most (?:days|mornings|evenings|nights|weeks)|(?:mon|tues|wednes|thurs|fri|satur|sun)days)\b"#, ignoreCase: true)
    /// memory.py `_stems_e`: the stems of a fact, and each that ends in e without it too: "cycling" finds "I cycle".
    static func stemsE(_ text: String) -> Set<String> {
        let found = stems(text)
        return found.union(found.filter { Py.len($0) > 3 && $0.pyEndsWith("e") }.map { String($0.dropLast()) })
    }
    static let rescheduled: Set<String> = ["moved", "pushed", "rescheduled", "shifted", "swapped", "bumped"]
    static let changeWords: Set<String> = Set("moved move change changed changing switch switched switching quit resigned longer anymore instead actually used sold broke split cancelled canceled postponed now pushed rescheduled brought forward shifted swapped bumped stopped shunted slid slipped rearranged"
        .split(separator: " ").map { stem(String($0)) })
    static let feelsRule = PyRegex(#"\bi(?:\s?'?m| am| feel| felt)\s+(?:so\s+|a bit\s+|really\s+|very\s+)?(nervous|worried|scared|terrified|happy|sad|tired|stressed|excited|anxious|lonely|angry|upset|proud|exhausted)"#, ignoreCase: true)

    public static func isDiet(_ text: String) -> Bool { diet.test(text) || (dislike.test(text) && food.test(text)) }

    /// 0: what he can't eat; 1: what he only dislikes; 2: not about food.
    public static func dietRank(_ text: String) -> Int { diet.test(text) ? 0 : isDiet(text) ? 1 : 2 }

    static func bare(_ text: String) -> String {
        let inner = bareRule.fullmatch(text)?.group(1) ?? text
        return Py.split(inner.pyLower).joined(separator: " ")
    }

    public static func asksAboutFood(_ message: String) -> Bool { foodAsk.test(message) }

    /// The days, months and numbers a sentence names.
    static func values(_ text: String) -> Set<String> {  // and "the 15th", "the 22nd"
        var out = Set<String>()
        var current = ""
        func flush() {
            guard !current.isEmpty else { return }
            var trimmed = current
            while trimmed.pyEndsWith("s") { trimmed.removeLast() }
            if weekdays.contains(trimmed) || months.contains(current) || current.allSatisfy({ $0.isASCII && $0.isNumber })
                || ordinal.test(current) {
                out.insert(stem(current))
            }
            current = ""
        }
        for u in text.pyLower.unicodeScalars {
            if ("a"..."z").contains(u) || ("0"..."9").contains(u) { current.unicodeScalars.append(u) } else { flush() }
        }
        flush()
        return out
    }

    /// His words without his questions.
    static func statements(_ text: String) -> String {
        sentences(text).filter { !$0.pyEndsWith("?") }.joined(separator: " ")
    }

    /// re.findall(r"[^.!?]+[.!?]*", one_line(text, 1200)), stripped, without the empty ones.
    static func sentences(_ text: String) -> [String] {
        var out: [String] = []
        var current = String.UnicodeScalarView()
        var inPunct = false
        func flush() {
            let s = Py.strip(String(current))
            if !s.isEmpty { out.append(s) }
            current = String.UnicodeScalarView()
        }
        let scalars = Array(oneLine(text, limit: 1200).unicodeScalars)
        func digit(_ i: Int) -> Bool { scalars.indices.contains(i) && ("0"..."9").contains(scalars[i]) }
        for (i, u) in scalars.enumerated() {
            // a dot between two digits ends none: "Monday at 3.30." is one sentence (S1)
            let punct = (u == "." && !(digit(i - 1) && digit(i + 1))) || u == "!" || u == "?"
            if punct {
                if current.isEmpty { continue }  // no part starts with its end
                current.append(u)
                inPunct = true
            } else {
                if inPunct { flush(); inPunct = false }
                current.append(u)
            }
        }
        if !current.isEmpty { flush() }
        return out
    }

    static func feels(_ text: String) -> Bool { feelsRule.test(text) }

    /// "60 quid a month into savings from now on" is not of the "312 quid" a saw cost: how much of it is not what it is about.
    static let measures = stems("""
        quid pound pounds euro euros dollar dollars penny pence half hour hours minute minutes second seconds mile miles metre metres \
        kilo kilos gram grams pint pints percent dozen couple hundred thousand
        """)
    /// "New number for the gate, 9042, who are they keeping out?" tells and then asks: what it tells is kept.
    static let thenAsks = PyRegex(#",\s+(?:(?:and|but|so)\s+)?(?:who|what|why|how|when|where|which|whose|is|are|do|does|did|can|could|should|shall|will|would|isn't|aren't|eh|right|innit|you know)\b[^,]*(?:,[^,]*)?\?+$"#, ignoreCase: true)
    static let asksFirst = PyRegex(#"^\W*(?:(?:and|but|so|ok|okay|hey|oh|well|amika)\W+)*(?:who|what|why|how|when|where|which|whose|is|are|am|was|were|do|does|did|can|could|should|shall|will|would|have|has|had|if|unless|remind|tell|any)\b"#, ignoreCase: true)
    /// "Back's gone again. Only thing that fixes it is ...", "Why a middle name? Mine's Isla": of the sentence just before.
    static let ofTheLast = PyRegex(#"^\W*(?:(?:and|but|so)\s+)?(?:(?:the\s+)?only\s+thing|mine(?:'s|\s+is)|ours\s+(?:is|are))\b"#, ignoreCase: true)

    /// memory.py `_told_of`: the part of a sentence that tells, when it ends by asking; "" for one that only asks.
    static func toldOf(_ sentence: String) -> String {
        if let who = MemoryTold.knowsMy.search(sentence)?.group(1) { return Py.capFirst(who) + "." }
        guard let m = thenAsks.search(sentence), !asksFirst.test(sentence) else { return "" }
        let told = String(sentence[..<m.start])
        return stems(told).subtracting(smallTalk).count >= 2 ? told : ""
    }

    /// What he told her about his life, in his words, a message at a time (longer ones in parts of about `limit`).
    public static func chunksFrom(_ userText: String, limit: Int = 200, skip: [String] = [], afterOrder: Bool = false) -> [String] {
        var out: [String] = []
        var ends = Set<String>()  // how a long breath ends, however few its words
        var current: [String] = []
        var last = ""
        for said in MemoryTold.toldIn(userText, afterOrder: afterOrder) {
            var sentence = said
            if ofTheLast.test(said), !last.isEmpty, !current.contains(where: { Py.eq($0, last) }), Py.len(last) + 1 + Py.len(said) <= limit {
                sentence = "\(last) \(said)"
            }
            last = sentence
            if sentence.isEmpty || (stems(sentence).subtracting(smallTalk).isEmpty && !feels(sentence)) { continue }
            if !current.isEmpty && Py.len(current.joined(separator: " ")) + 1 + Py.len(sentence) > limit {
                out.append(current.joined(separator: " "))
                current = []
            }
            var parts = MemoryTold.inParts(sentence, limit)
            let end = parts.popLast() ?? ""
            if let first = parts.first {  // told in one long breath: nothing of it is lost
                let joined = (current + [first]).joined(separator: " ")
                out += Py.len(joined) <= limit ? [joined] : [current.joined(separator: " "), first]
                out += parts.dropFirst()
                current = []
                ends.insert(end)
            }
            current.append(end)
        }
        if !current.isEmpty { out.append(current.joined(separator: " ")) }
        return out.filter { c in
            guard !sentences(c).allSatisfy({ s in skip.contains { Py.eq($0, s) } }),
                  ends.contains(c) || stems(c).subtracting(smallTalk).count >= 2 || (Py.len(c) >= 12 && (feels(c) || MemoryTold.saysMuch.test(c))) || MemoryTold.tells(c) else { return false }
            return !passing(c)
        }
    }

    static let ordinal = PyRegex(#"^[0-9]+(?:st|nd|rd|th)$"#, straighten: false)
    static let shortWords = PyRegex(#"[A-Za-z0-9'-]+"#)

    /// memory.py `_ORDER`: a request to her, not news of their life ("Remind me tomorrow at 9am to send Odalys the
    /// proofs."): no thread (week-sim S7).
    static let order = PyRegex(#"^(?:(?:and|also|oh|actually|please|ok(?:ay)?)[,.]?\s+)*(?:can you\s+|could you\s+)?(?:remind me|add\b|put\b|set (?:a|an|the|my) (?:timer|alarm|reminder)|cancel (?:the|my) (?:timer|alarm|reminder))"#, ignoreCase: true)

    /// memory.py `_MOMENT`: a passing moment's whole sentence. Only these shapes are dropped: any other short line is
    /// news of their life ("Dad died.", "Ana got engaged!", "Broken arm." are notes).
    static let moment = PyRegex(#"^(?:(?:right|ok(?:ay)?|anyway|so|well|and|just|oh)[,.]?\s+)*(?:(?:up|awake|back|home|off)(?:\s+(?:early|late|again|now|already|home|to bed|to work|out|in bed))+|(?:bed|gym|bath|lunch|dinner|breakfast|coffee|tea|nap|shower|snack|work)\s?time|(?:coffee|tea) number \w+|(?:another|more|second|third|first) (?:coffee|tea)|(?:i\s+)?(?:really\s+)?need(?:ed)? (?:it|this|that|one|(?:a|some|another|more)\s+(?:(?:hot|big|long|quick|strong|good)\s+)?(?:coffee|tea|bath|shower|nap|snack))|(?:busy|quiet|long|slow|full|lazy) (?:day|week|morning|afternoon|evening|night|weekend)(?: ahead| today| so far)?|(?:(?:i\s?'?m|we\s?'?re)\s+)?watching (?:the |some |a )?(?:rugby|football|cricket|tennis|golf|match|game|news|tv|telly|film|movie|rain)|(?:let'?s talk about )?something else|anyway)[.!…\s]*$"#, ignoreCase: true)

    static let passingDay = MemoryDay(year: 2026, month: 1, day: 5)!

    static func hasDigit(_ text: String) -> Bool { text.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) } }

    /// memory.py `_passing`: a passing moment, no note (week-sim S12: "Up early. Gym time.", "And add cat food."):
    /// every sentence is one of `moment`'s shapes, or a short request to her (`order`, five words at most) with no name,
    /// day or number in it.
    static func passing(_ chunk: String) -> Bool {
        for sentence in sentences(chunk)
        where !(moment.test(sentence) || MemoryTold.laughedOff.test(sentence) || MemoryTold.ofTheMoment(sentence)) {
            let found = shortWords.finditer(sentence).map { $0.group(0) ?? "" }
            if !order.test(sentence) || found.count > 5 || hasDigit(sentence) { return false }
            if found.dropFirst().contains(where: { $0.unicodeScalars.first?.properties.isUppercase ?? false })
                || eventDate(sentence, said: passingDay) != nil { return false }
        }
        return true
    }

    /// memory.py `_recall_stems`: the words a fact is found by, less a verb that only says it was rescheduled ("Odalys
    /// moved the poster review to tomorrow" is not found by "the move"; week-sim S3).
    static func recallStems(_ text: String) -> Set<String> {
        var found = stems(unwrapped(text))
        if let moved = changeObject.search(text), let verb = Py.split(moved.group(0) ?? "").first, rescheduled.contains(verb.pyLower) {
            found.remove(stem(verb))
        }
        return found
    }

    static let lowerWords = PyRegex(#"[a-z0-9']+"#, straighten: false)

    /// memory.py `_due_thing`: the stem of the word that names what is due, just before its day; "" when nothing is.
    static func dueThing(_ text: String) -> String {
        guard let m = due.search(text) else { return "" }
        let before = lowerWords.finditer(straight(String(text[..<m.start])).pyLower).map { $0.group(0) ?? "" }
            .filter { !stop.contains($0) && Py.len($0) > 1 && !["is", "are", "be", "been"].contains($0) }
            .map { stem($0) }
        return before.last ?? ""
    }

    static let justTheWord = PyRegex(#"\b(?:the|my|our|that)\s+([\w'-]+)"#, ignoreCase: true)
    /// memory.py `_just_the`: what is due in `text` is just "the poster", and "The harbour poster is done." finished one.
    static func justThe(_ named: [String], _ text: String) -> Bool {
        guard let head = named.last, dueThing(text) == head else { return false }
        return justTheWord.finditer(text).contains { stem(($0.group(1) ?? "").pyLower) == head }
    }

    /// "it" they like now is the thing they disliked, when the message names it; that ends where the thing does.
    /// memory.py `_GONE_OFF`: "I've gone off jazz.", "I don't like jazz any more.": what they liked is closed.
    static let goneOff = PyRegex(#"(?:^|\b(?:i|you)(?:'ve|\s+have)?(?:\s+(?:really|just|also|actually|totally|completely|honestly|even|quite|so))*\s+)(?:gone|went)(?:\s+(?:really|just|also|actually|totally|completely|honestly|even|quite|so))*\s+off\s+(?!(?:to|in|on|at|for|with|and|sick|work|home|today|the\s+rails)\b)((?:[\w'-]+\s+){0,2}?[\w'-]+)(?=\s*(?:[.,;!?]|$|\s(?:now|lately|these|since|a\s+bit|completely|recently|and|but|so)\b))|\b(?:i|you)(?:\s+(?:really|just|also|actually|totally|completely|honestly|even|quite|so))*\s+(?:don'?t|do\s+not|can'?t)(?:\s+(?:really|just|also|actually|totally|completely|honestly|even|quite|so))*\s+(?:like|love|enjoy|fancy|stand|care\s+for)\s+((?:[\w'-]+\s+){0,2}?[\w'-]+)\s+(?:any\s?more|these\s+days|now)\b|\b(?:i|you)\s+no\s+longer\s+(?:like|love|enjoy|fancy|care\s+for)\s+((?:[\w'-]+\s+){0,2}?[\w'-]+)(?=\s*(?:[.,;!?]|$))|\b(?:i|you)(?:\s+(?:really|just|also|actually|totally|completely|honestly|even|quite|so))*\s+(?:hate|dislike|loathe|can'?t\s+(?:stand|bear))\s+((?:[\w'-]+\s+){0,2}?[\w'-]+)\s+(?:now|these\s+days)\b|\bnow\s+(?:i|you)(?:\s+(?:really|just|also|actually|totally|completely|honestly|even|quite|so))*\s+(?:hate|dislike|loathe|can'?t\s+(?:stand|bear))\s+((?:[\w'-]+\s+){0,2}?[\w'-]+)(?=\s*(?:[.,;!?]|$))|\b(?:i|you)\s+used\s+to\s+(?:really\s+)?(?:like|love|enjoy|adore)\s+((?:[\w'-]+\s+){0,2}?[\w'-]+)(?=\s*(?:[.!]|$|,?\s+but\s+(?:not|i\s+don'?t|you\s+don'?t)\b))"#, ignoreCase: true)
    static let itOrThem = PyRegex(#"^(?:it|them|that|those|this)$"#, ignoreCase: true)
    static let dislikedWhat = PyRegex(#"[.,;:!?"]|\s+(?:because|but|and|so|when|since|it|they|in|on|with|at|for|any\s?more)\b"#, ignoreCase: true)

    static let dayParts = Set(["morning", "afternoon", "evening", "week", "weekend"].map { stem($0) })
    static let dayPartLead: Set<String> = ["this", "next", "last", "every", "each", "on"]
    static let noDayLead: Set<String> = Set("on at by this next from until till for in coming before after the of around about".split(separator: " ").map(String.init))
    static let whenParts = PyRegex(#"[A-Za-z0-9][A-Za-z0-9':.-]*[A-Za-z0-9]|[A-Za-z0-9]|[^\sA-Za-z0-9]"#)
    static let onePunct = PyRegex(#"[^\sA-Za-z0-9]"#, straighten: false)
    static let whenTidy = PyRegex(#"([,;:])(?=[.!?])|^[,;:.\s]+"#, straighten: false)

    /// memory.py `_without_when`: their words without the days, dates and times in them: what an event was, not when.
    static func withoutWhen(_ text: String) -> String {
        let parts = whenParts.finditer(text).map { $0.group(0) ?? "" }
        var gone = parts.map { w in hasDigit(w) || ["am", "pm"].contains(w.pyLower) || whenWords.contains(stem(w)) }
        for (i, w) in parts.enumerated() where dayParts.contains(stem(w)) && !(i > 0 && gone[i - 1]) && !(i + 1 < parts.count && gone[i + 1]) {
            // a part of the day goes with its day ("Friday morning"), not out of a name ("open evening")
            gone[i] = i > 0 && dayPartLead.contains(parts[i - 1].pyLower)
            if i > 1 && parts[i - 1].pyLower == "the" && parts[i - 2].pyLower == "in" {  // "in the morning"
                gone[i] = true
                gone[i - 1] = true
            }
        }
        if parts.count >= 2 {
            for i in stride(from: parts.count - 2, through: 0, by: -1) where !gone[i] && gone[i + 1]
                && (noDayLead.contains(parts[i].pyLower) || ["is", "are"].contains(parts[i].pyLower)) {
                gone[i] = true
            }
        }
        var out = ""
        for (w, g) in zip(parts, gone) where !g {
            let glued = onePunct.fullmatch(w) != nil && !["(", "\"", "“"].contains(where: { Py.eq($0, w) })
            out += (glued || out.isEmpty) ? w : " " + w
        }
        return Py.strip(whenTidy.sub(out, ""))
    }

    /// memory.py `_moved_words`: the words a moved event is kept under: theirs that moved it (week-sim M5), and, when the
    /// old words said more of what it is, those old words without their day and time, marked as earlier (S1).
    static func movedWords(_ old: String, _ words: String) -> String {
        let words = oneLine(words)
        let more = topic(old).subtracting(topic(words)).subtracting(changeWords).subtracting(putRightWords).subtracting(cancelWords)
            .filter { !hasDigit($0) && $0 != "am" && $0 != "pm" }
        let earlier = more.isEmpty ? "" : withoutWhen(old)
        return earlier.isEmpty ? words : "\(words) (earlier: \(earlier))"
    }

    /// (key, kind, text) for what he plainly said about himself, by rule.
    /// memory.py _his_name: one or two capitalised words, or one word in lower case, and the clause ends after it; the
    /// frame must be his own (`ownFrame`, round 19); after "call me" or "I'm called" a lower-case name must be one of the
    /// given names, and after "call me" end the clause (D-431; rounds 18 and 19). "My name is Robert but call me Bob"
    /// gives Bob. A refusal files nothing.
    static func hisName(_ sentence: String, names: Set<String>? = nil) -> String {
        var found = ""
        for m in nameRule.finditer(sentence) {
            guard let name = m.group(1) ?? m.group(2), let at = m.start(m.group(1) != nil ? 1 : 2) else { continue }
            let frame = Py.strip(String(sentence[m.start..<at])), f = frame.pyLower
            let head = String(sentence[..<m.start]), rest = String(sentence[m.end...])
            if notNames.contains(name.pyLower) || !ownFrame(head, frame) { continue }
            let listed = (names ?? givenNames).contains(folded(name))
            let calls = Py.endsWith(f, " me")
            if m.group(1) == nil && (calls || Py.endsWith(f, "called")) && !listed { continue }
            if calls && (phoneAfter.match(rest) != nil || (m.group(1) == nil && callMeTail.match(rest) == nil)) { continue }
            if !found.isEmpty && !(calls && butHead.match(head) != nil) { continue }  // the first stands, but "<name> but call me <name>"
            found = Py.capFirst(name)
        }
        return found
    }

    /// memory.py `_OPENERS`, `_CALL_ME_HEAD`, `_CALLS_ME_HEAD`, `_BUT_HEAD`, `_NOT_HIS_OWN`: whose words a name frame is
    /// (round 19).
    static let openers = #"(?:(?:so|please|just|actually|ok|okay|oh|and|well|hi|hey|hello|hi\s+there|hello\s+there|good\s+(?:morning|afternoon|evening)|from\s+now\s+on|you\s+can|you\s+may|go\s+ahead\s+and|feel\s+free\s+to|i\s?'?d\s+like\s+you\s+to|i\s+want\s+you\s+to)\b[\s,]*)*"#
    static let callMeHead = PyRegex(#"\s*"# + openers + #"$"#, ignoreCase: true)
    static let subjects = #"(?:everyone|everybody|people|folks|they|friends|my\s+friends|most\s+(?:people|folks))"#
    static let callsMeHead = PyRegex(#"\s*"# + openers + subjects + #"\s+$"#, ignoreCase: true)
    static let butHead = PyRegex(#"\s*"# + openers + #"(?:my\s+(?:given\s+|first\s+|real\s+|full\s+)?name\s+is|(?:my|the)\s+name\s?'?s|it\s?'?s|i\s?'?m|i\s+am)\s+[\w'\-]+(?:\s+[\w'\-]+)?(?:,?\s+but\s+|,\s*)"#
                                 + openers + #"(?:"# + subjects + #"\s+)?$"#, ignoreCase: true)
    static let notHisOwn = PyRegex(#"\b(?:don'?t|do\s+not|never|nobody|no\s+one|stop|quit|used\s+to|would|said|says|say|told|tells|tell|asked|asks|ask|wrote|writes|goes|went|not)\b"#, ignoreCase: true)

    /// memory.py `_own_frame`: whether a name frame preceded by `head` is his own.
    static func ownFrame(_ head: String, _ frame: String) -> Bool {
        let f = frame.pyLower
        if Py.endsWith(f, "calls me") { return callsMeHead.match(head) != nil || butHead.match(head) != nil }
        if Py.endsWith(f, "call me") { return callMeHead.match(head) != nil || callsMeHead.match(head) != nil || butHead.match(head) != nil }
        return !notHisOwn.test(head)
    }

    /// memory.py `_PHONE_AFTER`: a call on the telephone is not a name ("call me alex, would you").
    static let phoneAfter = PyRegex(#"\s*,\s*(?:would|will|can|could|won'?t|wouldn'?t|yeah|yes|alright|right|when|if|after|before|tonight|tomorrow|later|now|soon|asap)\b"#, ignoreCase: true)

    /// memory.py `_CALL_ME_TAIL`: the name ends the clause, or a closed tail follows it, then a comma, a stop or the end.
    static let callMeTail = PyRegex(#"\s*(?:(?:please|ok|okay|instead|for short|from now on)\s*)*(?:[,.!;]|$)"#, ignoreCase: true)

    /// memory.py `_given_names`: AmikaCore's Resources/given_names.txt, the same file (tools/given_names.py made it).
    /// It fails closed: a file that cannot be found or read is no names, so no lower-case name files after "call me",
    /// and nothing crashes (SwiftPM's generated `Bundle.module` stops the app when its bundle is missing, so it is not used).
    static let givenNames: Set<String> = loadGivenNames(from: givenNamesURL())

    /// The names in `url`, one a line, "#" lines left out; nil or unreadable is none.
    static func loadGivenNames(from url: URL?) -> Set<String> {
        guard let url, let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return Set(text.split(separator: "\n").map { Py.strip(String($0)) }.filter { !$0.isEmpty && !$0.hasPrefix("#") })
    }

    private final class BundleMarker {}

    /// Where SwiftPM puts AmikaCore's resources: its bundle beside or inside the app, the extension, the test runner or
    /// this module's own bundle (".bundle" on Apple, ".resources" on Linux). Nil when it is in none of them.
    static func givenNamesURL() -> URL? { resourceURL("given_names") }

    /// One of AmikaCore's text files (Resources/`name`.txt), or nil.
    static func resourceURL(_ name: String) -> URL? {
        var places = [Bundle.main.resourceURL, Bundle.main.bundleURL]
        #if canImport(ObjectiveC)
        let own = Bundle(for: BundleMarker.self)
        // `swift test` on a Mac leaves AmikaCore's bundle beside the test bundle, not inside it (Compile 47717517358).
        places += [own.resourceURL, own.bundleURL, own.bundleURL.deletingLastPathComponent()]
        #endif
        for case let place? in places {
            for folder in ["AmikaCore_AmikaCore.bundle", "AmikaCore_AmikaCore.resources"] {
                if let bundle = Bundle(url: place.appendingPathComponent(folder)),
                   let url = bundle.url(forResource: name, withExtension: "txt") { return url }
            }
        }
        return nil
    }

    /// memory.py `_folded`: lower case with the accents taken off ("Zoë" is "zoe"): marks of combining class 0 stay.
    static func folded(_ word: String) -> String {
        var out = String.UnicodeScalarView()
        for u in word.decomposedStringWithCanonicalMapping.unicodeScalars where u.properties.canonicalCombiningClass.rawValue == 0 {
            out.append(u)
        }
        return String(out).pyLower
    }

    /// memory.py `_QUOTES`: double quotes; a single quote (any mark, read straightened) opens only after a space.
    static let quoteMarks: Set<Unicode.Scalar> = ["\"", "\u{201C}", "\u{201D}"]

    /// memory.py `_unquoted`: his words with what he quotes blanked, the same length in code points (round 17).
    static func unquoted(_ text: String) -> String {
        let s = Array(straight(text).unicodeScalars)
        var out = Array(text.unicodeScalars), i = 0
        while i < s.count {
            var j = -1
            if quoteMarks.contains(s[i]) {
                j = (i + 1 ..< s.count).first { quoteMarks.contains(s[$0]) } ?? -1
            } else if s[i] == "'", i == 0 || PyStr.isSpace(s[i - 1]) || "([{".unicodeScalars.contains(s[i - 1]),  // straightened above
                      i + 1 < s.count, !PyStr.isSpace(s[i + 1]) {
                j = (i + 1 ..< s.count).first { k in
                    s[k] == "'" && !PyStr.isSpace(s[k - 1])  // straightened above
                        && !(PyStr.isAlnum(s[k - 1]) && k + 1 < s.count && PyStr.isAlnum(s[k + 1]))
                } ?? -1
            }
            if j > i {
                for k in (i + 1) ..< j { out[k] = " " }
                i = j
            }
            i += 1
        }
        return String(String.UnicodeScalarView(out))
    }

    /// memory.py `facts_from`: a fact is kept only when his words with the quotes blanked give one of the same kind.
    public static func factsFrom(_ userText: String) -> [(key: String, kind: String, text: String)] {
        var found = factsRead(userText)
        if !found.isEmpty, case let bare = unquoted(userText), bare != userText {
            let kinds = Set(factsRead(bare).map { kindOf($0.key) })
            found = found.filter { kinds.contains(kindOf($0.key)) }
        }
        return found
    }

    private static func kindOf(_ key: String) -> String {  // key.partition(":")[0], on code points
        String(String.UnicodeScalarView(key.unicodeScalars.prefix { $0 != ":" }))
    }

    static func factsRead(_ userText: String) -> [(key: String, kind: String, text: String)] {
        var out: [(String, String, String)] = []
        for sentence in sentences(Py.prefix(userText, 600)) {
            var s = Py.strip(sentence)
            if s.isEmpty || s.pyEndsWith("?") { continue }
            // "Call me a nerd but I love spreadsheets": the order goes, what it tells stays; "do you remember my name" asks
            if MemoryTold.untold(s), !MemoryTold.rememberThat.test(s), hisName(s).isEmpty {
                s = MemoryTold.toldAfter(s)
                if s.isEmpty { continue }
            }
            s = MemoryTold.askedOff(s)
            let name = hisName(s)
            if !name.isEmpty { out.append(("name", "core", "Their name is \(name).")) }
            if let m = favorite.search(s) {
                let thing = Py.strip(m.group(1) ?? "").pyLower
                out.append(("favorite:\(thing)", "said", "Their favorite \(thing) is \(Py.strip(m.group(2) ?? ""))."))
            } else if let m = named.search(s) {
                let thing = Py.strip(m.group(1) ?? "").pyLower
                out.append(("named:\(thing)", "said", "Their \(thing) is called \(Py.strip(m.group(2) ?? ""))."))
            }
            let supposed = supposed.test(s)  // "If I moved to Leeds I'd miss the moors." is no home
            if !supposed, let m = moved.search(s), case let at = place(m.group(1) ?? ""), !notAHome(at) {
                out.append(("home", "core", "They live in \(at) (they moved there)."))
            } else if let m = home.search(s), case let at = place(m.group(1) ?? ""), !notAHome(at) {
                out.append(("home", "core", "They said they live in or come from \(at)."))
            }
            if let m = birthday.search(s) {
                out.append(("birthday", "core", "Their birthday is \(Py.strip(m.group(1) ?? ""))."))
            }
            if let m = work.search(s) {
                out.append(("work", "core", "About their work, they said: \"I \(Py.dropping(Py.strip(m.group(0) ?? ""), 2))\""))
            } else if !supposed, let m = newWork.search(s), case let at = place(m.group(1) ?? ""), !notAPlace.test(at) {
                out.append(("work", "core", "They work at \(at) now (a new job)."))
            }
            if let m = remember.search(s) {
                let said = Py.strip(m.group(1) ?? "")
                out.append((keyFor(said, isDiet(said) ? "diet" : "asked"), "said", "They asked you to remember: \"\(said)\""))
            } else if isDiet(s) {
                out.append((keyFor(s, "diet"), "said", "They said: \"\(Py.capFirst(s))\""))
            } else if let m = likes.search(s) {
                let said = Py.strip(m.group(0) ?? "")
                out.append((keyFor(said, "likes"), "said", "They said: \"\(Py.capFirst(said))\""))
            }
        }
        return out.map { (key: $0.0, kind: $0.1, text: oneLine($0.2)) }
    }

    // MARK: threads

    static let ongoing = PyRegex(#"\b(?:ill|sick|unwell|poorly|in (?:the )?hospital|surgery|(?:an |the |his |her |my )operation|diagnos\w*|cancer|chemo|injur\w*|recovering|broke (?:his|her|my) \w+|(?:twisted|sprained|pulled|strained|hurt|bruised|broken|fractured|cut) (?:his|her|my) (?:ankle|knee|wrist|back|foot|leg|arm|hand|shoulder|neck|hip|toe|finger|ribs?|hamstring|calf)|the move|moving (?:house|flat|home|out|in|to)|(?:we're|i\s?'?m|we are|i am) moving|house[- ]hunting|flat[- ]hunting|job[- ]hunt\w*|looking for (?:a )?(?:new )?(?:job|work|flat|place|house|room)|appl(?:ied|ying) (?:for|to)|waiting (?:to hear|on|for) (?:back|the results|results|news|an answer)|(?:test|exam|scan|blood) results|fell out|falling out|(?:a )?row with|(?:an )?argument with|not speaking|split up|broke up|breaking up|struggling|stressed about|worried about|nervous about|anxious about|scared about|redundan\w*|laid off|lost (?:my|his|her) job|pregnant|expecting a baby|renovat\w*|court case|visa)\b"#, ignoreCase: true)
    static let distress = PyRegex(#"\b(?:kill (?:my|him|her)?self|killing myself|end it(?: all)?|end my life|suicid\w*|(?:want|wanna|going) to die|don'?t want to (?:be here|live|wake up|exist)|hurt(?:ing)? myself|self[- ]harm|can'?t (?:go on|do this anymore|take (?:it|this) anymore)|no point (?:in )?(?:living|anything|any more|anymore)|hopeless|worthless|better off without me|overdose)\b"#, ignoreCase: true)
    static let low = PyRegex(#"\b(?:sad|awful|terrible|horrible|rough|bad day|crying|cried|upset|depressed|lonely|angry|furious|scared|miserable|devastated|heartbroken|exhausted|panic\w*|not (?:okay|ok|good|great|well))\b"#, ignoreCase: true)
    static let longAgo = PyRegex(#"\b(?:last (?:year|month|week|summer|winter|spring|autumn)|years? ago|months? ago|used to|when i was)\b"#, ignoreCase: true)
    static let greeting = PyRegex(#"^\W*(?:hi|hey|hello|hiya|heya|hey there|yo|howdy|morning|evening|afternoon|good (?:morning|afternoon|evening|day))\b[\s,!.~-]*(?:amika\b)?[\s,!.~-]*"#, ignoreCase: true)
    static let howAreYou = PyRegex(#"^(?:how(?:'s| is| are| was|'re)? (?:you|ya|u|it going|things|your day|life|everything|you doing)|what'?s up|whats up|you (?:there|around|okay|ok|up)|how have you been|how'?ve you been)\b"#, ignoreCase: true)
    static let whenWords: Set<String> = Set((weekdays + months + ["next", "week", "tomorrow", "tonight", "today", "weekend",
                                                                   "morning", "afternoon", "evening", "coming", "soon"]).map { stem($0) })

    /// What a thread is about: its words that carry meaning, without the days and the small talk.
    static func topic(_ text: String) -> Set<String> {
        stems(text).subtracting(whenWords).subtracting(smallTalk).subtracting(saidWords)
    }

    public enum ThreadKind: String, Sendable { case dated, undated }

    /// (day or nil, why) when this part of what he said is something a friend would ask about later.
    public static func threadOf(_ chunk: String, saidOn: MemoryDay) -> (day: MemoryDay?, why: ThreadKind)? {
        if chunk.isEmpty || distress.test(chunk) { return nil }
        if let day = eventDay(chunk, said: saidOn) {
            if day < saidOn || (day == saidOn && past.test(chunk)) { return nil }
            if stems(chunk).subtracting(whenWords).subtracting(smallTalk).count < 2 { return nil }
            return (day, .dated)
        }
        if ongoing.test(chunk) && !longAgo.test(chunk) { return (nil, .undated) }
        return nil
    }

    /// He opens a Talk with a greeting: a moment a friend asks how something went.
    public static func opensWithGreeting(_ message: String) -> Bool {
        guard let m = greeting.match(message), !distress.test(message), !low.test(message) else { return false }
        let rest = Py.strip(String(message[m.end...]))
        if rest.isEmpty { return true }
        if rest.pyHas("?") && howAreYou.match(rest) == nil { return false }
        return stems(rest).count <= 6
    }

    public enum FollowUpMoment: String, Sendable { case peek, note, greeting }

    public static func followUpMoment(_ message: String) -> FollowUpMoment? {
        let text = Py.strip(message)
        if Py.eq(text, followUpPeek) { return .peek }
        if Py.contains(text.pyLower, followUpMark) { return .note }
        return opensWithGreeting(text) ? .greeting : nil
    }

    /// Its time has come and not passed.
    public static func threadDue(_ thread: MemoryThread, today: MemoryDay, zone: TimeZone) -> Bool {
        guard thread.state == "open" else { return false }
        if let on = thread.eventOn, !on.isEmpty {
            guard let day = MemoryDay.fromISO(on) else { return false }
            let after = today - day
            return 1 <= after && after <= datedDaysAfter
        }
        let after = today - MemoryDay.from(timestamp: thread.saidAt, zone: zone)
        return undatedDays.0 <= after && after <= undatedDays.1
    }

    /// The lines that ask her to raise it, in her own voice, once.
    // What she said she would do ("I'll ask you how it went", "I'll check in tomorrow", "let me find out"), in her reply
    // as they heard it: deed care has already taken out a deed her hands did not do. Not a question, not "remind you of".
    static let promise = PyRegex(#"\b(?:i'?ll|i\s+will|i'?m\s+going\s+to|i'?m\s+gonna|let\s+me)\s+"#
        + #"(?:(?:just|also|definitely|totally|be\s+sure\s+to|make\s+sure\s+to)\s+)?"#
        + #"(?:remind\s+you\b(?!\s+(?:of|that)\b)|check\s+(?:in|back)\b|ask\s+(?:you\s+)?(?:about|how|what|whether|if)\b|"#
        + #"follow\s+up\b|keep\s+an\s+eye\b|look\s+(?:it|that|this)\s+up\b|look\s+into\b|find\s+out\b|"#
        + #"let\s+you\s+know\b|get\s+back\s+to\s+you\b|hold\s+you\s+to\b)"#, ignoreCase: true)
    // The nightly pass (MemoryStore.nightly): a follow-up not settled in `followUpDays` is closed; what her mind drew
    // about where they live or work, naming what a later word of theirs changed, is closed as settled.
    public static let followUpDays = 30.0
    static let topicStems: [String: Set<String>] = ["home": stems("live lives living home house flat apartment"),
                                                    "work": stems("work works working job employed employer office")]
    static let sureRank = ["suspected": 0, "confirmed": 1, "established": 2]
    static let maxPromises = 2          // in one reply
    public static let promiseDays = 30.0       // a promise older than this is no longer on her list
    public static let promiseAfter = 43200.0   // she raises an open promise from half a day after she made it
    static let promiseStates = ["raised", "done"]

    /// The promises in one reply of hers, her sentences, at most `maxPromises` (memory.py `promises_in`).
    public static func promisesIn(_ replyText: String) -> [String] {
        let found = sentences(replyText).filter { !$0.hasSuffix("?") && promise.test($0) }
        return found.prefix(maxPromises).map { oneLine($0, limit: 200) }
    }

    /// The line that asks her to bring up an unfinished promise, once (memory.py `promise_line`).
    public static func promiseLine(_ promise: MemoryPromise) -> String {
        "Earlier you told him: \"\(promise.text)\" You have not done it yet. If it fits, bring it up lightly, once, "
            + "in your own words. Add nothing he did not tell you."
    }

    public static func followUpLine(_ thread: MemoryThread, today: MemoryDay, zone: TimeZone) -> String {
        let said = MemoryDay.from(timestamp: thread.saidAt, zone: zone)
        let when = "on \(whenLabel(said, today: today)) he told you"
        let how: String, label: String
        if let on = thread.eventOn, !on.isEmpty, let day = MemoryDay.fromISO(on) {
            how = "how it went"
            label = "; that was \(whenLabel(day, today: today))"
        } else {
            how = "how it is going now"
            label = ""
        }
        return "Something he told you that a friend would ask about now (\(when): \"\(thread.text)\"\(label)).\n"
            + "Start your reply with one short, warm question about it, asking \(how), in your own words: name what it "
            + "was in two or three words, not his exact words. Ask it once. Add nothing he did not tell you."
    }

    /// memory.py `_A_PEOPLE`: "My husband is Portuguese": where someone is from or what they believe, not what they are called.
    static let aPeople = Set(Py.split("""
        American Australian Austrian Bangladeshi Belgian Black Brazilian British Buddhist Bulgarian Canadian Catholic Chinese \
        Colombian Croatian Cuban Czech Danish Dutch Egyptian English Ethiopian Filipino Finnish French German Ghanaian Greek \
        Gujarati Hindu Hungarian Indian Indonesian Iranian Iraqi Irish Italian Jamaican Japanese Jewish Kenyan Korean Lebanese \
        Lithuanian Malaysian Mexican Moroccan Muslim Nepali Nigerian Norwegian Pakistani Peruvian Polish Portuguese Punjabi \
        Romanian Russian Scottish Serbian Sikh Somali Spanish Swedish Swiss Syrian Thai Turkish Ukrainian Vietnamese Welsh
        """))

    /// (name, relation) for the people his words name.
    public static func peopleFrom(_ userText: String, known: [String: String]) -> [(name: String, relation: String)] {
        var found: [(String, String)] = []
        let text = oneLine(userText, limit: 1200)
        for m in person.finditer(text) {
            let name = m.group(2) ?? ""
            if let last = Py.split(name).last, !notAName.contains(last), !aPeople.contains(name) { found.append((name, (m.group(1) ?? "").pyLower)) }
        }
        for m in personIs.finditer(text) {
            let name = m.group(1) ?? ""
            if let last = Py.split(name).last, !notAName.contains(last) { found.append((name, (m.group(2) ?? "").pyLower)) }
        }
        for m in child.finditer(text) {
            let parent = m.group(1) ?? "", kind = (m.group(2) ?? "").pyLower, kid = m.group(3) ?? ""
            let relation = Py.split(known[straight(parent).pyLower] ?? "").last ?? ""
            let boy = kind == "boy" || kind == "son"
            if relation == "sister" || relation == "brother" {
                found.append((kid, boy ? "nephew" : "niece"))
            } else if let p = Py.split(parent).last, !notAName.contains(p), let c = Py.split(kid).last, !notAName.contains(c) {
                found.append((kid, "\(parent)'s \(boy ? "son" : "daughter")"))
            }
        }
        return found.map { (name: $0.0, relation: $0.1) }
    }

    static let workPeople = "boss|manager|team lead|supervisor|coworker|co-worker|colleague"

    static func personLine(_ name: String, _ relation: String) -> String {
        straight(relation).pyHas("'") ? "\(name) is \(relation)." : "\(name) is their \(relation)."
    }

    static let iso = PyRegex(#"\b20\d\d-\d\d-\d\d\b"#)
    static let isoGroup = PyRegex(#"\b(20\d\d-\d\d-\d\d)\b"#)

    /// re.search(rf"\b{re.escape(needle)}", hay) for a needle that starts with a word character.
    static func wordStart(_ needle: String, in hay: String) -> Bool {
        let h = Array(hay.unicodeScalars), n = Array(needle.unicodeScalars)
        guard !n.isEmpty, n.count <= h.count else { return n.isEmpty }
        let startsWord = Py.isWord(n[0])
        var i = 0
        while i + n.count <= h.count {
            if h[i] == n[0] && Array(h[i..<(i + n.count)]) == n {
                let before = i > 0 && Py.isWord(h[i - 1])
                if startsWord ? !before : before { return true }
            }
            i += 1
        }
        return false
    }

    /// The names, numbers and days in `text` that `said` does not have.
    static let wordIn = PyRegex(#"[A-Za-z0-9][A-Za-z0-9'\-]*"#)

    /// memory.py `_one_name`: a learned fact whose one meaningful word is a name, capitalised after its first word
    /// ("He is from Leeds."): it carries something, where "He is tired." does not (round 17).
    static func oneName(_ text: String) -> Bool {
        let meaning = words(text)
        guard meaning.count == 1 else { return false }
        return wordIn.finditer(text).enumerated().contains { i, m in
            let w = m.group(0) ?? ""
            return i > 0 && (w.unicodeScalars.first.map { ("A"..."Z").contains($0) } ?? false) && meaning.contains(straight(w).pyLower)
        }
    }

    /// memory.py `_LEARNED_NAME`: a learned line that names him, and the word it names (round 18).
    static let learnedName = PyRegex(#"\b(?:(?:his|their) name is|(?:his|their) name\s?'?s|he is called|he\s?'?s called|he is named|he\s?'?s named|he goes by|they(?:\s+are|\s?'?re) (?:called|named)|they go by)\s+([^\s.,!?;:]+)"#, ignoreCase: true)
    /// memory.py `_NAME_FRAME`: his own name frames.
    static let nameFrame = #"\b(?:my name is|(?:my\s+)?name\s?'?s|calls?\s+me|i go by|this is|(?:i am|i\s?'?m)(?:\s+(?:called|named))?)\s+"#

    /// memory.py `unframed_name`: a learned line names him with a word his own words do not give in a name frame.
    public static func unframedName(_ text: String, said: String) -> Bool {
        guard let m = learnedName.search(text), let word = m.group(1) else { return false }
        let rule = PyRegex(nameFrame + "(" + PyRegex.escape(straight(word)) + #")(?![\w'\-])"#, ignoreCase: true)
        for sentence in sentences(said) {
            for f in rule.finditer(sentence) {
                guard let at = f.start(1), let typed = f.group(1) else { continue }
                let frame = Py.strip(String(sentence[f.start..<at]))
                if !ownFrame(String(sentence[..<f.start]), frame) { continue }
                let lowered = frame.pyLower
                if Py.endsWith(lowered, "called") || Py.endsWith(lowered, "named") {
                    let capital = typed.unicodeScalars.first.map { $0.properties.isUppercase } ?? false
                    if !(capital || givenNames.contains(folded(typed))) { continue }
                }
                return false
            }
        }
        return true
    }

    /// memory.py `_LEARNED_LIKE`, `_LIKING_WORD`: a learned like or dislike, and the closed list of liking words that
    /// keep it filing from a plain fact (round 20).
    static let learnedLike = PyRegex(#"\b(?:(?:he|they)\s+(?:(?:really|also|still|truly|especially|absolutely|always|deeply)\s+)*(?:likes?|loves?|enjoys?|adores?|hates?|dislikes?|detests?|despises?|prefers?|can'?t\s+stand|cannot\s+stand|do(?:es)?\s*n[o']?t\s+like|(?:is|are)\s+(?:a\s+(?:big\s+|huge\s+)?fan\s+of|into|fond\s+of|passionate\s+about|crazy\s+about|obsessed\s+with))|(?:his|their)\s+(?:(?:all[\s-]time|very)\s+)?favou?rite)\b"#, ignoreCase: true)
    static let likingWord = PyRegex(#"\b(?:likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\b"#, ignoreCase: true)
    /// memory.py `_YOUR_LIKING`: a liking word in a question to her or about her is not his.
    static let yourLiking = PyRegex(#"\b(?:you(?:'d|'ll|'re)?|your|yours)\s+(?:\w+\s+)?(?:likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\b"#, ignoreCase: true)

    /// memory.py `_PLAIN_FACT`: his words as a plain fact, a closed frame list (round 20, the lead's ruling (B)).
    static let plainFact = PyRegex(#"\b(?:i\s*'?m|i\s+am)\s+from\b|\bi\s+(?:live[sd]?|work(?:s|ed)?|moved|went|grew\s+up|was\s+born|own(?:ed)?|have|bought)\b|\bi\s*'?ve\s+got\b|\bmy\s+\w+(?:\s+\w+)?\s+(?:is|was|'s)\s+(?:called|named|an?)\b"#, ignoreCase: true)

    /// memory.py `_OWN_LIKING` and the rules round 21 reads it with: a liking word counts as his only in his own frame
    /// (the plain frame, two verbs under one pronoun, an aside, "my favourite", "love me", "I'd rather", a sentence's
    /// opening), not inside quotes unless he quotes himself, not in a sentence that reports, supposes, hedges, holds
    /// another's belief about him or a like he has dropped, not in words that deny it; an opening hedge in his own voice
    /// is read through; after "don't" or "never" it counts only as a dislike or as praise ("never ... as much as"); "into"
    /// only after be or get; "like" after feel, look, sound or seem is not his liking.
    static let ownLiking = PyRegex(#"\b(?:i|im|ive|i'm|i\s+am|i've|i'd|me|myself|we|we're|we've|us(?:\s+lot)?|me\s+and\s+(?:the\s+|my\s+)?\w+|(?:my\s+|the\s+)?\w+\s+and\s+i)((?:\s+(?!(?:he|she|they|it|you|his|her|their|but|and|or|because|so|says?|said)\b)[\w']+,?){0,4}?)\s+(likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\b|\b(?:i|im|ive|i'm|i\s+am|i've|i'd|me|myself|we|we're|we've|us(?:\s+lot)?|me\s+and\s+(?:the\s+|my\s+)?\w+|(?:my\s+|the\s+)?\w+\s+and\s+i)((?:\s+(?!(?:he|she|they|you|we|everyone|everybody|nobody|people|but|or|because|so|says?|said|think|thinks|thought|reckons?|heard|hear|told|tells?|guess)\b)[\w']+,?){1,8}?)\s+and\s+(?:i\s+)?(?:(?:really|just|absolutely|totally|honestly|actually|still|properly|truly|always)\s+)?(likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\b|\bi\s*(?:,[^,]{1,40},|\s[-–—]\s?[^-–—]{1,60}\s?[-–—])\s*(?:(?:really|just|absolutely|totally|honestly|actually|still|properly|truly|always)\s+)?(likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\b|\bmy\s+(?:all[\s-]time\s+)?(?:favou?rites?|fave|jam|passion|go-?to|thing)\b|\b(?:likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\s+me\b|\bi(?:'d|\s+would)\s+(?:much\s+)?rather\b|\b(?:drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|nothing\s+beats)\b|^\W*((?:(?:honestly|really|a|big|huge|massive|total|never|not|don'?t|dont)\s+){0,2})(likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\b"#, ignoreCase: true)
    static let notHisSentence = PyRegex(#"\b(?:if|suppose|supposing|imagine|do\s+you\s+think|would\s+you|wouldn'?t\s+say|would\s+not\s+say|never\s+said|not\s+that|not\s+saying|apparently|says|said|reckons?|keeps?\s+saying|told\s+me|according\s+to|wonder(?:ed|ing|s)?|whether|used\s+to|any\s?more|no\s+longer|went\s+off|gone\s+off|grew\s+out\s+of)\b|(?<!\bi\s)\b(?:thinks?|thought|assumes?|assumed|believes?|believed|swears|figures|figured|(?:is|are)\s+convinced)\s+(?:that\s+)?(?:i|im|i'm|i'd|i've)\b"#, ignoreCase: true)
    static let likingDenied = PyRegex(#"\b(?:just|only)\s+(?:kidding|joking)\b|\bi'?m\s+(?:kidding|joking)\b|\byeah,?\s+right\b"#, ignoreCase: true)
    static let ownHedge = PyRegex(#"\b(?:if\s+i'?m\s+(?:being\s+)?honest|if\s+you\s+ask\s+me|to\s+be\s+honest|i\s+(?:have|had|gotta|got)\s+to\s+say|i\s+must\s+say|i'?ve\s+got\s+to\s+say|i'?ll\s+be\s+honest|not\s+gonna\s+lie|truth\s+be\s+told|honestly)\b"#, ignoreCase: true)
    static let ownQuote = PyRegex(#"\bi\s+(?:(?:always|often|keep|just|once)\s+)?(?:say|said|tell|told|keep\s+saying)(?:\s+(?:her|him|them|people|everyone|my\s+\w+))?\s*,?\s*(['\"])(.*?)\1"#, ignoreCase: true)
    static let quoted = PyRegex(#"(?:^|(?<=\s))'[^']*'(?=[\s.,!?]|$)|\"[^\"]*\""#)
    static let likingSentenceEnd = PyRegex(#"(?<=[.!?;])\s+|,\s+(?=but\b)"#, ignoreCase: true)
    static let ownNot = PyRegex(#"\b(?:don'?t|do\s+not|didn'?t|did\s+not|never|not|dont|won'?t|wouldn'?t)\b"#, ignoreCase: true)
    static let praiseAfter = PyRegex(#"\b(?:as\s+much\s+as|more\s+than|better\s+than)\b"#, ignoreCase: true)
    static let positiveLiking = PyRegex(#"(?:likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|prefer\w*|fan\s+of|into|fond\s+of|keen\s+on|big\s+on)"#, ignoreCase: true)
    static let learnedDislike = PyRegex(#"\b(?:dislikes?|hates?|detests?|despises?|can'?t\s+stand|cannot\s+stand|do(?:es)?\s*n[o']?t\s+like|(?:is|are)\s+not\s+a\s+fan)\b"#, ignoreCase: true)
    static let beBefore = PyRegex(#"(?:'m|\bim|\bam|\bis|\bare|\bwas|\bwere|\bbe|\bbeen|'re|\bget|\bgot|\bgetting)(?:\s+(?:really|totally|so|well|very|properly|massively))?\s*$"#, ignoreCase: true)
    static let senseBefore = PyRegex(#"\b(?:feel|feels|felt|feeling|look|looks|looked|looking|sound|sounds|sounded|seem|seems|seemed)\s*$"#, ignoreCase: true)

    /// memory.py `_a_liking_word`.
    static func aLikingWord(_ text: String, _ start: String.Index, _ word: String) -> Bool {
        word.lowercased() != "into" || beBefore.test(String(text[..<start]))
    }

    /// memory.py `_his_liking_word`.
    static func hisLikingWord(_ text: String, _ start: String.Index, _ word: String) -> Bool {
        aLikingWord(text, start, word) && !(word.lowercased() == "like" && senseBefore.test(String(text[..<start])))
    }

    /// memory.py `_carries_liking`.
    static func carriesLiking(_ text: String) -> Bool {
        likingWord.finditer(text).contains { aLikingWord(text, $0.start, $0.group(0) ?? "") }
    }

    /// memory.py `_liking_clauses`.
    static func likingClauses(_ text: String) -> [String] {
        var out: [String] = [], at = text.startIndex
        for m in likingSentenceEnd.finditer(text) {
            out.append(String(text[at..<m.start]))
            at = m.end
        }
        return out + [String(text[at...])]
    }

    /// memory.py `_OWN_GROUPS`: (gap, word) groups of `ownLiking`; gap 0 is none.
    static let ownGroups = [(1, 2), (3, 4), (0, 5), (6, 7)]

    /// memory.py `_liking_in_own_frame`.
    static func likingInOwnFrame(_ sentence: String, _ text: String) -> Bool {
        for m in ownLiking.finditer(sentence) {
            guard let (g, w) = ownGroups.first(where: { m.group($0.1) != nil }) else { return true }
            guard let word = m.group(w), let start = m.start(w) else { continue }
            let gap = g == 0 ? "" : (m.group(g) ?? "")
            if !hisLikingWord(sentence, start, word) { continue }
            if ownNot.test(gap) {
                let after = String(sentence[sentence.index(start, offsetBy: word.count)...])
                if positiveLiking.fullmatch(word) != nil && (praiseAfter.test(after) || learnedDislike.test(text)) { return true }
                continue
            }
            return true
        }
        return false
    }

    /// memory.py `liked_by_another`: his words carry a liking word but none in his own frame (round 21).
    public static func likedByAnother(_ text: String, said: String) -> Bool {
        guard carriesLiking(said) else { return false }
        let said = straight(said)
        if likingDenied.test(said) { return true }
        let quotedByHim = ownQuote.finditer(said).compactMap { $0.group(2) }
        let own = yourLiking.sub(quoted.sub(ownHedge.sub(ownQuote.sub(said, " "), " "), " "), " ")
        for sentence in quotedByHim + likingClauses(own)
        where carriesLiking(sentence) && !notHisSentence.test(sentence) && likingInOwnFrame(sentence, text) {
            return false
        }
        return true
    }

    /// Whether a line her mind drew is in what they told her in `said` (memory.py `_borne_out`): at least half its words that
    /// carry meaning are in the part that tells of their life, and no liking is given them that they did not say.
    static func borneOut(_ text: String, said: String) -> Bool {
        let told = MemoryTold.toldIn(said).joined(separator: " ")
        let of = stems(text).subtracting(saidWords).subtracting(smallTalk)
        return !of.isEmpty && 2 * of.intersection(stems(told)).count >= of.count && !unliked(text, said: told)
            && (!learnedLike.test(text) || likingWord.test(told))
    }

    /// memory.py `unliked`: a learned like or dislike from words that only state a plain fact and carry no liking word
    /// (round 20), or whose liking words are all someone else's (round 21).
    public static func unliked(_ text: String, said: String) -> Bool {
        guard learnedLike.test(text) else { return false }
        if plainFact.test(said) && !likingWord.test(yourLiking.sub(said, " ")) { return true }
        return likedByAnother(text, said: said)
    }

    /// memory.py `_LEARNED_PLACE`: a learned line that places him, and the word it places him at (round 19).
    static let learnedPlace = PyRegex(#"\b(?:they\s+(?:live|lived|moved|move|come from|came from|grew up|stay|are (?:living|moving|from|based|staying))|he\s+(?:lives|lived|is living|moved|is moving|moves|is from|comes from|came from|grew up|is based|is staying|stays)|he\s?'?s\s+(?:living|moving|from|based|staying)|(?:his|their)\s+(?:location|home|hometown|home town|city|town|country|place of origin)\s+is)\s+(?:(?:in|to|at|from)\s+)?(?:the\s+)?([^\s.,!?;:]+)"#, ignoreCase: true)

    /// memory.py `dated_place`: a learned line places him at a month or a weekday.
    public static func datedPlace(_ text: String) -> Bool {
        guard let m = learnedPlace.search(text), let word = m.group(1) else { return false }
        let w = straight(word).pyLower
        return months.contains(w) || weekdays.contains(w)
    }

    public static func unsaid(_ text: String, said: String, initial: Bool = false) -> [String] {
        let lowered = said.pyLower
        var out: [String] = []
        for sentence in sentences(iso.sub(text, " ")) {
            var index = 0
            var word = String.UnicodeScalarView()
            var words: [String] = []
            for u in sentence.unicodeScalars {
                let alnum = ("A"..."Z").contains(u) || ("a"..."z").contains(u) || ("0"..."9").contains(u)
                if word.isEmpty {
                    if alnum { word.append(u) }
                } else if alnum || u == "'" || marks.contains(u) || u == "-" {
                    word.append(u)
                } else {
                    words.append(String(word)); word = String.UnicodeScalarView()
                    if alnum { word.append(u) }
                }
            }
            if !word.isEmpty { words.append(String(word)) }
            for w0 in words {
                defer { index += 1 }
                var w = w0
                if straight(w).pyEndsWith("'s") { w = String(w.dropLast(2)) }
                let first = w.unicodeScalars.first
                let name = first.map { ("A"..."Z").contains($0) } == true && (index > 0 || initial) && !["I", "He", "His", "Him", "They", "Their", "Them"].contains(w)
                let low = w.pyLower
                if (name || w.unicodeScalars.contains { ("0"..."9").contains($0) } || weekdays.contains(low) || months.contains(low))
                    && !wordStart(straight(low), in: straight(lowered)) {
                    out.append(w0)
                }
            }
        }
        return out
    }

    /// His own name when this message states it ("My name is Sam"), else "". Questions don't count.
    /// memory.py `stated_name`: nor a name he quotes someone else saying (round 17).
    public static func statedName(_ userText: String) -> String {
        let name = stated(userText)
        if !name.isEmpty, case let bare = unquoted(userText), bare != userText, stated(bare) != name { return "" }
        return name
    }

    private static func stated(_ userText: String) -> String {
        for s in sentences(userText) {
            if Py.rstrip(s).pyEndsWith("?") { continue }
            let name = hisName(s)
            if !name.isEmpty { return name }
        }
        return ""
    }
}
