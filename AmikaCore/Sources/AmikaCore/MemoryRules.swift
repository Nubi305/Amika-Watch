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

    init(_ pattern: String, ignoreCase: Bool = false, dotAll: Bool = false) {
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
        let s = MemoryRules.straight(text)
        return regex.firstMatch(in: s, options: [], range: NSRange(s.startIndex..., in: s)).map { Match(text: text, result: $0) }
    }

    func test(_ text: String) -> Bool { search(text) != nil }

    func match(_ text: String) -> Match? {
        let s = MemoryRules.straight(text)
        return regex.firstMatch(in: s, options: [.anchored], range: NSRange(s.startIndex..., in: s)).map { Match(text: text, result: $0) }
    }

    func fullmatch(_ text: String) -> Match? {
        let s = MemoryRules.straight(text)
        return whole.firstMatch(in: s, options: [.anchored], range: NSRange(s.startIndex..., in: s)).map { Match(text: text, result: $0) }
    }

    func finditer(_ text: String) -> [Match] {
        let s = MemoryRules.straight(text)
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
    static let datedDaysAfter = 3
    static let undatedDays = (1, 2)
    static let maxThreads = 60

    static let saidWords: Set<String> = ["he", "his", "him", "say", "said", "tell", "told"]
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
    static let smallTalk: Set<String> = Set("hi hello hey night morning bye thanks thank yes no ok okay sure cool nice great fine good"
        .split(separator: " ").map(String.init))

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
    static let keptWords = PyRegex(#"(?:He said|He asked you to remember): "(.*)""#)

    /// About how many tokens her model reads for `text`.
    public static func tokens(_ text: String) -> Int { max(1, (Py.len(text) + 3) / 4) }

    static let wrapped = PyRegex(#"^He said: "(.*)"$"#, dotAll: true)
    static let bareRule = PyRegex(#"He said: "(.*)""#, dotAll: true)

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
        (.theNth, PyRegex(#"\b(?:on|for)\s+the\s+(\d{1,2})(?:st|nd|rd|th)\b"#, ignoreCase: true)),
    ]
    private static let numbers = ["two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7]
    static let past = PyRegex(#"\b(was|were|went|had|did|yesterday|last|ago)\b"#, ignoreCase: true)
    static let notDay = PyRegex(#"\b(?:not|instead of|rather than)\s+(?:on\s+|this\s+|next\s+)?$"#, ignoreCase: true)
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
    /// memory.py `_WEEKDAY_NTH`.
    static let weekdayNth = PyRegex(#",?\s+(?:the\s+)?(\d{1,2})(?:st|nd|rd|th)\b"#, ignoreCase: true)

    public static func eventDate(_ text: String, said: MemoryDay) -> MemoryDay? {
        let lowered = text.pyLower
        if birthdayDay.test(lowered) { return nil }
        for (kind, pattern) in datePatterns {
            guard let m = pattern.finditer(text).first(where: { !notDay.test(String(text[..<$0.start])) }) else { continue }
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
                let rest = String(text[m.end...])
                if let nth = weekdayNth.finditer(rest).first, nth.start == rest.startIndex {
                    // "Wednesday the 16th": the date, not the nearer Wednesday (F2, set 4); no such date: none
                    guard let n = Py.int(nth.group(1) ?? ""), let d = MemoryDay(year: said.year, month: said.month, day: n) else { return nil }
                    if d >= said { return d }
                    return MemoryDay(year: said.year + (said.month == 12 ? 1 : 0), month: said.month % 12 + 1, day: n)
                }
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

    /// `eventDate`, less a day that is the day he said it and no plan ("My brain is mush today").
    public static func eventDay(_ text: String, said: MemoryDay) -> MemoryDay? {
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
    static let change = PyRegex(#"\b(moved|changed?|switched?|quit|resigned|no longer|any ?more|anymore|instead|actually|used to|from now on|sold|broke up|split up|cancell?ed|postponed|not .{0,20} any ?more|rescheduled|delayed|put off|pushed(?:\s+back)?|bumped|brought forward)\b"#, ignoreCase: true)
    static let cancel = PyRegex(#"\b(?:(?:i\s?'?m|i am|we'?re|we are)\s+(?:out of|not (?:going|doing|running|racing|coming|playing))|pull(?:ed|ing)? out of|drop(?:ped|ping)? out of|call(?:ed|ing)?(?:\s+it)? off|cancell?(?:ed|ing)|withdr[ae]wn?\s+from|(?:case|charges?)\s+(?:got|was|were|been)\s+dropped|it\s?'?s\s+dead|^\W*pulled\s+out|(?:is|was|'s) off\b(?!\s+(?:sick|ill|work|today|duty|school))|isn'?t happening|not happening|scrap(?:ped|ping)?|bail(?:ed|ing)?|not (?:going|doing (?:it|that))\b[^.!?]{0,30}\bany ?more|(?:don'?t|do not|doesn'?t) need (?:the|my|it|to)\b[^.!?]{0,30}\bafter all|can'?t (?:make it|go|do it|run|race|come(?!\s+(?:soon|quick|fast)\w*\s+enough)|play)|won'?t be (?:going|doing|running|racing|coming|able))\b"#, ignoreCase: true)
    static let cancelWords: Set<String> = Set("out pulled pull dropped drop called call off cancelled canceled cancel can't cannot won't make able going doing coming happening isn't not"
        .split(separator: " ").map { stem(String($0)) })
    static let changeWords: Set<String> = Set("moved move change changed switch switched quit resigned longer anymore instead actually used sold broke split cancelled canceled postponed now rescheduled delayed put off pushed back bumped brought forward"
        .split(separator: " ").map { stem(String($0)) })
    /// The lead's anticipation kind (memory.py `_ANTICIPATION`): looking forward about an open thread's day is that thread.
    static let anticipation = PyRegex(#"\b(?:can'?t|cannot|couldn'?t)\s+(?:wait|come\s+(?:soon|quick|fast)\w*\s+enough|believe\s+(?:it'?s|its|it\s+is)\s+(?:almost|nearly|already))|couldn'?t\s+be\s+more\s+(?:excited|hyped|ready)|needs?\s+to\s+hurry\s+up|(?:so|too)\s+(?:excited|hyped|pumped|ready)\s+for|counting\s+down|bring\s+on|roll\s+on|(?:want|wish)\s+\w+\s+(?:to\s+be\s+here|was\s+here|would\s+hurry)\b"#, ignoreCase: true)
    static let another = PyRegex(#"\b(?:another|second|other|one more|also)\b"#, ignoreCase: true)
    /// F-3 (lead; memory.py `_DELAY`): a thing put off with no new day stays one thread, open and undated.
    static let delay = PyRegex(#"\b(?:postponed|rescheduled|delayed|put\s+off|pushed(?:\s+back)?|bumped|moved)\b"#, ignoreCase: true)
    /// memory.py `_TWO_WAY_DAY` (D-467): a day read two ways; a delay to one clears the day.
    static let twoWayDay = PyRegex(#"\b(?:next|(?:the\s+)?following)\s+(?:mon|tues|wednes|thurs|fri|satur|sun)day\b|\b(?:mon|tues|wednes|thurs|fri|satur|sun)day\s+after\s+next\b|\b(?:mon|tues|wednes|thurs|fri|satur|sun)day\s+(?:next|the\s+following|after\s+next)\s+week\b|\bweek\s+(?:on|from)\s+(?:mon|tues|wednes|thurs|fri|satur|sun)day\b"#, ignoreCase: true)
    /// memory.py `_MY_HURT` (D-467): his own hurt or illness; a call-off line that tells of it still opens its thread.
    static let myHurt = PyRegex(#"\bi(?:\s?'ve|\s+have)?\s+(?:twisted|sprained|broke|broken|hurt|injured|pulled|tore|torn|cut|burnt|burned|banged)\b|\bi\s?'?m\s+(?:ill|sick|injured|poorly|unwell|hurt)\b|\bi\s+(?:have|got|caught|'ve\s+got)\s+(?:the\s+|a\s+)?(?:flu|covid|cold|virus|bug|fever|migraine)\b"#, ignoreCase: true)
    /// memory.py `_CANCEL_IT` (D-467): a call-off said with "it" and no word of the thing.
    /// memory.py `_DELAY_LINE` (F2-1, F2-2): a line that puts his thing off or moves its day opens no thread and settles none.
    static let delayLine = PyRegex(#"\b(?:postponed|rescheduled|delayed|put\s+off|pushed\s+back|bumped|on\s+hold)\b|\b(?:moved|pushed|shifted|changed)\s+(?:(?:it|that|me|us|him|her|them)\s+|(?:my|the|our|his|her|their)\s+\w+\s+)?(?:back\s+|forward\s+|over\s+)?(?:to|till|until)\s+(?:(?:the|next|this|a|following)\s+)*(?:(?:mon|tues|wednes|thurs|fri|satur|sun)day|week|month|tomorrow|later|day\s+after|date|\d)"#, ignoreCase: true)
    static let cancelIt = PyRegex(#"\b(?:it|that)(?:\s?'?s(?:\s+been)?|\s+is|\s+was|\s+got|\s+has\s+been)\s+(?:off|not\s+happening|cancell?ed|called\s+off|scrapped)\b(?!-|\s+(?:sick|ill|work|today|duty|school|the\s+charts|to\s+\w+|for\s+me))|\bnot\s+(?:going|doing\s+(?:it|that))\b(?!\s+to\s+(?:the|a|an|my|our|his|her|their)\b)[^.!?]{0,30}\bany\s?more\b|\bbail(?:ed)?\b(?!\s+(?:on|out\s+of)\s+(?!it\b))|\bscrapped\s+it\b|\bcall(?:ed)?\s+it\s+off\b|\b(?:they|we|i)\s+(?:cancell?ed|scrapped|called\s+off)\s+it\b|^\W*(?:(?:it\s?'?s|it\s+is)\s+)?(?:not|isn'?t)\s+happening\b|\b(?:they|we)(?:\s?'?ve|\s+have)?\s+cancell?ed\b(?!\s+(?:\w+\s+)?\w)|\bit\s?'?s\s+dead\b|^\W*pulled\s+out\b(?!\s+of\s+(?!it\b))"#, ignoreCase: true)
    /// memory.py `_PAST_CALL_OFF`: a call-off told of the past is not now's.
    static let pastCallOff = PyRegex(#"\b(?:last\s+(?:year|month|week|time)|years?\s+ago|back\s+then|that\s+time)\b"#, ignoreCase: true)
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
    static func values(_ text: String) -> Set<String> {
        var out = Set<String>()
        var current = ""
        func flush() {
            guard !current.isEmpty else { return }
            var trimmed = current
            while trimmed.pyEndsWith("s") { trimmed.removeLast() }
            if weekdays.contains(trimmed) || months.contains(current) || current.allSatisfy({ $0.isASCII && $0.isNumber }) {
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
        for u in oneLine(text, limit: 1200).unicodeScalars {
            let punct = u == "." || u == "!" || u == "?"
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

    /// What he told her about his life, in his words, a message at a time (longer ones in parts of about `limit`).
    public static func chunksFrom(_ userText: String, limit: Int = 200, skip: [String] = []) -> [String] {
        var out: [String] = []
        var current: [String] = []
        for sentence in sentences(userText) {
            if sentence.pyEndsWith("?") || (stems(sentence).subtracting(smallTalk).isEmpty && !feels(sentence)) { continue }
            if !current.isEmpty && Py.len(current.joined(separator: " ")) + 1 + Py.len(sentence) > limit {
                out.append(current.joined(separator: " "))
                current = []
            }
            current.append(Py.prefix(sentence, limit))
        }
        if !current.isEmpty { out.append(current.joined(separator: " ")) }
        return out.filter { c in
            !sentences(c).allSatisfy { s in skip.contains { Py.eq($0, s) } }
                && (stems(c).subtracting(smallTalk).count >= 2 || (Py.len(c) >= 12 && feels(c)))
        }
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
    static func givenNamesURL() -> URL? {
        var places = [Bundle.main.resourceURL, Bundle.main.bundleURL]
        #if canImport(ObjectiveC)
        let own = Bundle(for: BundleMarker.self)
        // `swift test` on a Mac leaves AmikaCore's bundle beside the test bundle, not inside it (Compile 47717517358).
        places += [own.resourceURL, own.bundleURL, own.bundleURL.deletingLastPathComponent()]
        #endif
        for case let place? in places {
            for name in ["AmikaCore_AmikaCore.bundle", "AmikaCore_AmikaCore.resources"] {
                if let bundle = Bundle(url: place.appendingPathComponent(name)),
                   let url = bundle.url(forResource: "given_names", withExtension: "txt") { return url }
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
            let s = Py.strip(sentence)
            if s.isEmpty || s.pyEndsWith("?") { continue }
            let name = hisName(s)
            if !name.isEmpty { out.append(("name", "core", "His name is \(name).")) }
            if let m = favorite.search(s) {
                let thing = Py.strip(m.group(1) ?? "").pyLower
                out.append(("favorite:\(thing)", "said", "His favorite \(thing) is \(Py.strip(m.group(2) ?? ""))."))
            } else if let m = named.search(s) {
                let thing = Py.strip(m.group(1) ?? "").pyLower
                out.append(("named:\(thing)", "said", "His \(thing) is called \(Py.strip(m.group(2) ?? ""))."))
            }
            if let m = moved.search(s), case let at = place(m.group(1) ?? ""), !notAHome(at) {
                out.append(("home", "core", "He lives in \(at) (he moved there)."))
            } else if let m = home.search(s), case let at = place(m.group(1) ?? ""), !notAHome(at) {
                out.append(("home", "core", "He said he lives in or comes from \(at)."))
            }
            if let m = birthday.search(s) {
                out.append(("birthday", "core", "His birthday is \(Py.strip(m.group(1) ?? ""))."))
            }
            if let m = work.search(s) {
                out.append(("work", "core", "About his work, he said: \"I \(Py.dropping(Py.strip(m.group(0) ?? ""), 2))\""))
            } else if let m = newWork.search(s), case let at = place(m.group(1) ?? ""), !notAPlace.test(at) {
                out.append(("work", "core", "He works at \(at) now (a new job)."))
            }
            if let m = remember.search(s) {
                let said = Py.strip(m.group(1) ?? "")
                out.append((keyFor(said, isDiet(said) ? "diet" : "asked"), "said", "He asked you to remember: \"\(said)\""))
            } else if isDiet(s) {
                out.append((keyFor(s, "diet"), "said", "He said: \"\(Py.capFirst(s))\""))
            } else if let m = likes.search(s) {
                let said = Py.strip(m.group(0) ?? "")
                out.append((keyFor(said, "likes"), "said", "He said: \"\(Py.capFirst(said))\""))
            }
        }
        return out.map { (key: $0.0, kind: $0.1, text: oneLine($0.2)) }
    }

    // MARK: threads

    static let ongoing = PyRegex(#"\b(?:ill|sick|unwell|poorly|in (?:the )?hospital|surgery|(?:an |the |his |her |my )operation|diagnos\w*|cancer|chemo|injur\w*|recovering|broke (?:his|her|my) \w+|(?:twisted|sprained|pulled|strained|hurt|bruised|broken|fractured|cut) (?:his|her|my) (?:ankle|knee|wrist|back|foot|leg|arm|hand|shoulder|neck|hip|toe|finger|ribs?|hamstring|calf)|the move|moving (?:house|flat|home|out|in|to)|(?:we're|i\s?'?m|we are|i am) moving|house[- ]hunting|flat[- ]hunting|job[- ]hunt\w*|looking for (?:a )?(?:new )?(?:job|work|flat|place|house|room)|appl(?:ied|ying) (?:for|to)|waiting (?:to hear|on|for) (?:back|the results|results|news|an answer)|(?:test|exam|scan|blood) results|fell out|falling out|(?:a )?row with|(?:an )?argument with|not speaking|split up|broke up|breaking up|struggling|stressed about|worried about|nervous about|anxious about|scared about|redundan\w*|laid off|lost (?:my|his|her) job|pregnant|expecting a baby|renovat\w*|court case|visa)\b"#, ignoreCase: true)
    static let distress = PyRegex(#"\b(?:kill (?:my|him|her)?self|killing myself|end it(?: all)?|end my life|suicid\w*|(?:want|wanna|going) to die|don'?t want to (?:be here|live|wake up|exist)|hurt(?:ing)? myself|self[- ]harm|can'?t (?:go on|do this anymore|take (?:it|this) anymore)|no point (?:in )?(?:living|anything|any more|anymore)|hopeless|worthless|better off without me|overdose)\b"#, ignoreCase: true)
    static let low = PyRegex(#"\b(?:sad|awful|terrible|horrible|rough|bad day|crying|cried|upset|depressed|lonely|angry|furious|scared|miserable|devastated|heartbroken|exhausted|panic\w*|not (?:okay|ok|good|great|well))\b"#, ignoreCase: true)
    static let longAgo = PyRegex(#"\b(?:last (?:year|month|week|summer|winter|spring|autumn)|years? ago|months? ago|used to|when i was)\b"#, ignoreCase: true)
    private static let endPattern = #"(?=\s*(?:[.!,;]|$|please\b|amika\b|ok\b|okay\b))"#
    static let forget = PyRegex(#"(?<!don't )(?<!dont )(?<!not )(?<!never )\b(?:forget (?:that|it|about (?:that|it))"# + endPattern
        + #"|forget (?:i said that|what i (?:said|told you))|never mind (?:that|about (?:that|it))"# + endPattern
        + #"|don'?t (?:ask(?: me)?|bring (?:it|that) up)(?: about (?:it|that))?(?: again)?"# + endPattern + "|drop it" + endPattern + ")",
        ignoreCase: true)
    static let greeting = PyRegex(#"^\W*(?:hi|hey|hello|hiya|heya|hey there|yo|howdy|morning|evening|afternoon|good (?:morning|afternoon|evening|day))\b[\s,!.~-]*(?:amika\b)?[\s,!.~-]*"#, ignoreCase: true)
    static let howAreYou = PyRegex(#"^(?:how(?:'s| is| are| was|'re)? (?:you|ya|u|it going|things|your day|life|everything|you doing)|what'?s up|whats up|you (?:there|around|okay|ok|up)|how have you been|how'?ve you been)\b"#, ignoreCase: true)
    static let whenWords: Set<String> = Set((weekdays + months + ["next", "week", "tomorrow", "tonight", "today", "weekend",
                                                                   "morning", "afternoon", "evening", "coming", "soon"]).map { stem($0) })

    /// What a thread is about: its words that carry meaning, without the days and the small talk.
    static func topic(_ text: String) -> Set<String> {
        stems(text).subtracting(whenWords).subtracting(smallTalk).subtracting(saidWords)
    }

    // Round 24 (lead, item F; D-422; memory.py `told_outcome`): how a thread's thing went, told in a closed past form,
    // about the thing (one of its topic words) or a pronoun in the turn right after the thing was named.
    static let outcome = PyRegex(#"\b(?:went|was|were|got|passed|failed|lost|won|cancell?ed|canceled)\b"#, ignoreCase: true)
    static let notOutcome = PyRegex(#"\b(?:moved|pushed|put\s+off|postponed|rescheduled|brought\s+forward|(?:'?ve|have|has)\s+got)\b"#, ignoreCase: true)
    static let outcomePronoun = PyRegex(#"^\W*(?:(?:oh|well|yeah|yes|so|honestly)\W+)*(?:it|we|they|he|she)\b"#, ignoreCase: true)

    // Owner parts (the lead's F-1; memory.py `anothers_thing`): a possessive of another person right before a word of
    // the thread ("Dev's interview", "my sister's exam", "her exam"; one word may stand between, not a determiner or a
    // verb) makes it theirs, unless the clause holds a first-person word of his own once "my sister" is read as her name.
    static let ownerPronouns: Set<String> = ["his", "her", "their"]
    static let ownerKin: Set<String> = Set(relation.components(separatedBy: "|").filter { !$0.contains(" ") }).union(["mate", "pal", "buddy", "bestie"])
    static let notOwner: Set<String> = notAName.union("""
        Here What Who Where How Today Tonight Tomorrow Yesterday Last Next Everyone Everybody Everything Nothing Nobody \
        Something Someone Somebody Let
        """.split(separator: " ").map(String.init))
    static let gapWords: Set<String> = Set("""
        the a an this that these those my your our its no some any is was were has had got gets went been being going not
        """.split(separator: " ").map(String.init))
    static let token = PyRegex(#"[A-Za-z][\w'-]*|\d[\w.,/%-]*"#)
    static let clauseBreak = PyRegex(#"[,;]|\b(?:and|but|so|because|while|though)\b"#, ignoreCase: true)
    static let namingKin = PyRegex(#"\b(?i:my|our)\s+(?i:"# + relation + #"|mate|pal|buddy|bestie)(?:s'?|'s)?(?![\w'])"#)
    static let firstPerson = PyRegex(#"\b(?:i|me|my|mine|we|us|our)\b"#, ignoreCase: true)
    static let nameOnly = PyRegex(nameWord)
    static let mine = PyRegex(#"\b(?:mine|ours)\b"#, ignoreCase: true)
    static let kinWord = PyRegex(#"\b(?i:"# + relation + #")\b"#)

    /// ("pronoun" | "kin" | "name", the owner) when `word` is a possessive of another person.
    static func ownerOf(_ word: String) -> (kind: String, owner: String)? {
        let w = straight(word)
        let low = w.lowercased()
        if ownerPronouns.contains(low) { return ("pronoun", low) }
        if low.hasSuffix("'s") {  // straightened above
            let base = String(w.dropLast(2))
            if ownerKin.contains(base.lowercased()) { return ("kin", base.lowercased()) }
            if nameOnly.fullmatch(base) != nil && !notOwner.contains(base) { return ("name", base) }
            if !base.isEmpty, base.unicodeScalars.allSatisfy({ (97...122).contains($0.value) }),
               !notOwner.contains(base.prefix(1).uppercased() + base.dropFirst()), givenNames.contains(folded(base)) {
                return ("name", base)  // texting in lower case: "sam's driving test" (D-467)
            }
            return nil
        }
        let base = low.hasSuffix("s'") ? String(w.dropLast(2)) : low.hasSuffix("s") ? String(w.dropLast(1)) : ""
        if ownerKin.contains(base.lowercased()) { return ("kin", base.lowercased()) }  // texting: "my brothers driving test"
        if !base.isEmpty && nameOnly.fullmatch(base) != nil && !notOwner.contains(base) && givenNames.contains(folded(base)) {
            return ("name", base)  // "Toms pitch"
        }
        return nil
    }

    /// memory.py `_anothers_answer` (D-467): after she asked, a line about another person's thing that names none of
    /// his thing's words is not his answer.
    static let outcomeVerbs: Set<String> = ["went", "was", "ran", "did", "got", "passed", "failed", "finished"]
    /// memory.py `_HERS`.
    static let hers = PyRegex(#"\b(?:ran|did|finished|passed|smashed|aced|failed)\s+(?:hers|his|theirs)\b"#, ignoreCase: true)

    static func anothersAnswer(_ text: String, topic: Set<String>) -> Bool {
        let tokens = token.finditer(straight(text)).map { $0.group(0) ?? "" }
        if !topic.isDisjoint(with: stems(text)) {
            // F2 (set 4): it names the thing, but as another's, and never as his ("my test")
            guard tokens.count > 1 else { return hers.test(text) }
            for i in 0..<(tokens.count - 1) where tokens[i].lowercased() == "my" && topic.contains(stem(tokens[i + 1].lowercased())) {
                return false
            }
            for i in 0..<(tokens.count - 1) {
                guard let owner = ownerOf(tokens[i]) else { continue }
                if owner.kind == "pronoun" && !["his", "their"].contains(owner.owner) { continue }
                let next = tokens[i + 1].lowercased()
                if topic.contains(stem(next)) || (owner.kind != "pronoun" && outcomeVerbs.contains(next)) { return true }
            }
            return hers.test(text)
        }
        if hers.test(text) { return true }
        guard tokens.count > 1 else { return false }
        for i in 0..<(tokens.count - 1) {
            guard let owner = ownerOf(tokens[i]) else { continue }
            if owner.kind != "pronoun" && straight(tokens[i]).hasSuffix("'s") && outcomeVerbs.contains(tokens[i + 1].lowercased()) {
                return true  // "Priya's went great"
            }
            if owner.kind == "pronoun" && !["his", "their"].contains(owner.owner) { continue }
            let next = tokens[i + 1].lowercased()
            if !gapWords.contains(next) && !stop.contains(next) { return true }
        }
        return false
    }

    /// A thread's words name someone besides him: a kin word or a name (memory.py `_has_person`).
    static func hasPerson(_ text: String) -> Bool {
        if kinWord.test(text) { return true }
        for sentence in sentences(text) {
            let words = token.finditer(sentence).map { $0.group(0) ?? "" }
            for (i, word) in words.enumerated() {
                let base = straight(word).hasSuffix("'s") ? String(word.dropLast(2)) : word
                if nameOnly.fullmatch(base) != nil && !notOwner.contains(base)
                    && (i > 0 || base != word || givenNames.contains(folded(base))) { return true }
            }
        }
        return false
    }

    /// Each clause as its lower-case words, one space apart, with the thread's words as "zzthing" or, where the owner
    /// parts give them to another person, "zzother" (memory.py `_marked`).
    static func marked(_ sentence: String, topic: Set<String>, thread: String = "") -> [String] {
        let alone = !hasPerson(thread)
        let named = !topic.isDisjoint(with: stems(sentence))
        var out: [String] = []
        for clause in clauseBreak.sub(sentence, "\n").components(separatedBy: "\n") {
            let isMine = firstPerson.test(namingKin.sub(clause, " "))
            let words = token.finditer(clause).map { $0.group(0) ?? "" }
            var others = Set<Int>()
            for (i, word) in words.enumerated() {
                guard let owner = ownerOf(word), !isMine else { continue }
                if owner.kind == "pronoun" ? !alone : !stems(owner.owner).isDisjoint(with: topic) { continue }
                if i + 1 < words.count {
                    others.insert(i + 1)
                    if i + 2 < words.count && !gapWords.contains(straight(words[i + 1]).lowercased()) { others.insert(i + 2) }
                }
            }
            var marks: [String] = []
            for (i, word) in words.enumerated() {
                let low = straight(word).lowercased()
                if !stems(word).isDisjoint(with: topic) {
                    marks.append(others.contains(i) ? "zzother" : "zzthing")
                } else if named && (low == "mine" || low == "ours") {
                    marks.append("zzthing")
                } else {
                    marks.append(low)
                }
            }
            out.append(marks.joined(separator: " "))
        }
        return out
    }

    /// F-1: each word of the thread in `sentence` is another person's thing (memory.py `anothers_thing`).
    static func anothersThing(_ sentence: String, topic: Set<String>, thread: String = "") -> Bool {
        let lines = marked(sentence, topic: topic, thread: thread).map { $0.split(separator: " ").map(String.init) }
        return lines.contains { $0.contains("zzother") } && !lines.contains { $0.contains("zzthing") }
    }

    // F-2 (lead; memory.py `_TOLD_PARTS`): how his thing went, from parts on a marked clause.
    static let toldT = #"zzthing(?:\s+zzthing)*"#
    static let toldDet = #"(?:(?:the|my|our|that|this|a|an)\s+)?"#
    static let toldAdj = #"(?:(?!(?:for|to|about|before|after|with|of|in|on|at)\b)[a-z][\w'-]*\s+)?"#
    static let toldFill = #"(?:\s+(?:results?|grades?|marks?|scores?|itself|really|finally|actually|all|just|so|honestly|today|yesterday))*"#
    static let toldPrep = #"(?:\s+(?:at|with|for|in|on|to|from|of)\s+"# + toldDet + #"[\w'-]+(?:\s+[\w'-]+)?)?"#
    static let toldParts = PyRegex([
        #"\b"# + toldT + toldFill + toldPrep + toldFill + #"\s+(?:went|was|were|got|passed|failed|lost|won|cancell?ed|canceled)\b"#,
        #"\b"# + toldT + #"\s+(?:(?:is|was|are|were|s)\s+)?(?:(?:all|finally|now|officially|just)\s+)*(?:done|over|finished|wrapped\s+up|out\s+of\s+the\s+way|behind\s+me|sorted|complete|completed)\b"#,
        #"\b(?:finished|did|completed|survived|sat|got\s+through)\s+"# + toldDet + toldAdj + toldT + #"\b"#,
        #"\bgot\s+"# + toldDet + toldAdj + toldT + #"\s+(?:out\s+of\s+the\s+way|over\s+with|done)\b"#,
        #"\b(?:nailed|smashed|crushed|killed|rocked|aced|owned|won|passed|bossed|breezed\s+through|sailed\s+through|flew\s+through|failed|flunked|bombed|lost|blew|messed\s+up)\s+"# + toldDet + toldAdj + toldT + #"\b"#,
        #"\b"# + toldT + #"(?:\s+[\w'-]+){0,2}?\s+came\s+back\b"#,
        #"\b(?:results?|grades?|marks?)\s+(?:from|of|for)\s+"# + toldDet + #"(?:[\w'-]+\s+){0,3}?"# + toldT + #"\s+came\s+back\b"#,
        #"\b(?:got|scored|shot|bowled|came|finished|placed|ranked)\s+(?:a\s+)?(?:\d[\d.,/%-]*(?:st|nd|rd|th)?|first|second|third|last)(?:\s+(?:out\s+of\s+\d[\d.]*|points|percent|marks))?\s+(?:on|in|at|for)\s+"# + toldDet + toldAdj + toldT + #"\b"#,
        #"(?:^|\s)\d[\d.]*%?\s+(?:on|in|for)\s+"# + toldDet + toldAdj + toldT + #"\b"#,
    ].joined(separator: "|"))

    static func toldOutcome(_ text: String, topic: Set<String>, named: Bool, thread: String = "") -> Bool {
        for sentence in sentences(text) {
            if Py.rstrip(sentence).pyEndsWith("?") || notOutcome.test(sentence) { continue }
            if marked(sentence, topic: topic, thread: thread).contains(where: { toldParts.test($0) })
                || (named && outcome.test(sentence) && outcomePronoun.test(sentence)) { return true }
        }
        return false
    }

    public enum ThreadKind: String, Sendable { case dated, undated }

    /// (day or nil, why) when this part of what he said is something a friend would ask about later.
    /// F-4 (lead; memory.py `_MY_THING`): his own thing ("my exam") is something in a day even as the one word beside it.
    static let myThing = PyRegex(#"\b(?:my|our|a|an|the)\s+(?:([A-Za-z][\w'-]*)\s+)?([A-Za-z][\w'-]*)"#, ignoreCase: true)
    static let onDay = PyRegex(#"\b(?!(?:speak|talk|see|chat|catch|call|ring|text|bye|night|back|later|then|you|me|us|them|it)\b)([A-Za-z][\w'-]*)\s+(?:is\s+|'s\s+)?on\s+(?:the\s+\d|(?:this\s+|next\s+)?(?:"# + weekdays.joined(separator: "|") + #")\b)"#, ignoreCase: true)

    public static func threadOf(_ chunk: String, saidOn: MemoryDay) -> (day: MemoryDay?, why: ThreadKind)? {
        if chunk.isEmpty || distress.test(chunk) { return nil }
        if let day = eventDay(chunk, said: saidOn) {
            if day < saidOn || (day == saidOn && past.test(chunk)) { return nil }
            let content = stems(chunk).subtracting(whenWords).subtracting(smallTalk)
            let things = onDay.finditer(chunk).map { $0.group(1) ?? "" } + myThing.finditer(chunk).flatMap { [$0.group(1) ?? "", $0.group(2) ?? ""] }
            if content.count < 2 && content.isDisjoint(with: things.reduce(into: Set<String>()) { $0.formUnion(stems($1)) }) {
                return nil  // "Tomorrow then." names a day and nothing in it; "My exam is on Friday." names his thing (F-4)
            }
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

    /// (name, relation) for the people his words name.
    public static func peopleFrom(_ userText: String, known: [String: String]) -> [(name: String, relation: String)] {
        var found: [(String, String)] = []
        let text = oneLine(userText, limit: 1200)
        for m in person.finditer(text) {
            let name = m.group(2) ?? ""
            if let last = Py.split(name).last, !notAName.contains(last) { found.append((name, (m.group(1) ?? "").pyLower)) }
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
        straight(relation).pyHas("'") ? "\(name) is \(relation)." : "\(name) is his \(relation)."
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
    static let learnedName = PyRegex(#"\b(?:his name is|his name\s?'?s|he is called|he\s?'?s called|he is named|he\s?'?s named|he goes by)\s+([^\s.,!?;:]+)"#, ignoreCase: true)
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
    static let learnedLike = PyRegex(#"\b(?:he\s+(?:(?:really|also|still|truly|especially|absolutely|always|deeply)\s+)*(?:likes|loves|enjoys|adores|hates|dislikes|detests|despises|prefers|can'?t\s+stand|cannot\s+stand|does\s*n[o']?t\s+like|is\s+(?:a\s+(?:big\s+|huge\s+)?fan\s+of|into|fond\s+of|passionate\s+about|crazy\s+about|obsessed\s+with))|his\s+(?:(?:all[\s-]time|very)\s+)?favou?rite)\b"#, ignoreCase: true)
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
    /// memory.py `_DENIED`: a like he takes back (round 23, closed forms only); what follows it is his.
    static let likingDenied = PyRegex(#"\b(?:just|only)\s+(?:kidding|joking)\b|\bi'?m\s+(?:kidding|joking)\b|\byeah,?\s+right\b"#
                                      + #"|,\s*(?:kidding|joking)\s*,|,\s*not\s*[.!]*\s*$"#
                                      + #"|(?:^|(?<=[.!?])\s)\s*(?:kidding|joking)\b(?:\s*[.!]+|\s*,\s*obviously[.!]*|\s*$)"#
                                      + #"|(?:,|\bbut)\s+(?:(?:that'?s|it'?s|that\s+is|it\s+is)\s+)?long\s+gone(?:\s+now)?\s*[.!]*\s*$"#
                                      + #"|(?:,|\bbut)\s+not\s+any\s?more(?:\s+now)?\s*[.!]*\s*$"#, ignoreCase: true)
    /// memory.py `_DISLIKE_SAID`: a dislike in his words.
    static let dislikeSaid = PyRegex(#"\b(?:hate|hates|hated|detest|detests|despise|despises|loathe|loathes|can'?t\s+stand|cannot\s+stand)\b"#, ignoreCase: true)
    static let ownHedge = PyRegex(#"\b(?:if\s+i'?m\s+(?:being\s+)?honest|if\s+you\s+ask\s+me|to\s+be\s+honest|i\s+(?:have|had|gotta|got)\s+to\s+say|i\s+must\s+say|i'?ve\s+got\s+to\s+say|i'?ll\s+be\s+honest|not\s+gonna\s+lie|truth\s+be\s+told|honestly)\b"#, ignoreCase: true)
    static let ownQuote = PyRegex(#"\bi\s+(?:(?:always|often|keep|just|once)\s+)?(?:say|said|tell|told|keep\s+saying)(?:\s+(?:her|him|them|people|everyone|my\s+\w+))?\s*,?\s*(['\"])(.*?)\1"#, ignoreCase: true)
    static let quoted = PyRegex(#"(?:^|(?<=\s))'[^']*'(?=[\s.,!?]|$)|\"[^\"]*\""#)
    static let likingSentenceEnd = PyRegex(#"(?<=[.!?;])\s+|,\s+(?=but\b)"#, ignoreCase: true)
    static let ownNot = PyRegex(#"\b(?:don'?t|do\s+not|didn'?t|did\s+not|never|not|dont|won'?t|wouldn'?t)\b"#, ignoreCase: true)
    static let praiseAfter = PyRegex(#"\b(?:as\s+much\s+as|more\s+than|better\s+than)\b"#, ignoreCase: true)
    static let positiveLiking = PyRegex(#"(?:likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|prefer\w*|fan\s+of|into|fond\s+of|keen\s+on|big\s+on)"#, ignoreCase: true)
    static let learnedDislike = PyRegex(#"\b(?:dislikes|hates|detests|despises|can'?t\s+stand|cannot\s+stand|does\s*n[o']?t\s+like|is\s+not\s+a\s+fan)\b"#, ignoreCase: true)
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
        if let denied = likingDenied.finditer(said).last {
            let rest = String(said[denied.end...])  // what he says after taking it back is his: a dislike he states stands
            return !(learnedDislike.test(text) && dislikeSaid.test(rest) && likingClauses(rest).contains { likingInOwnFrame($0, text) })
        }
        let quotedByHim = ownQuote.finditer(said).compactMap { $0.group(2) }
        let own = yourLiking.sub(quoted.sub(ownHedge.sub(ownQuote.sub(said, " "), " "), " "), " ")
        for sentence in quotedByHim + likingClauses(own)
        where carriesLiking(sentence) && !notHisSentence.test(sentence) && likingInOwnFrame(sentence, text) {
            return false
        }
        return true
    }

    /// memory.py `unliked`: a learned like or dislike from words that only state a plain fact and carry no liking word
    /// (round 20), or whose liking words are all someone else's (round 21).
    public static func unliked(_ text: String, said: String) -> Bool {
        guard learnedLike.test(text) else { return false }
        if plainFact.test(said) && !likingWord.test(yourLiking.sub(said, " ")) { return true }
        return likedByAnother(text, said: said)
    }

    /// memory.py `_HIS_NEGATIVE`: a negative fact of his on one content word ("He has no siblings.") is not empty.
    static let hisNegative = PyRegex(#"^(?:he|his)\b[^.!?]*\b(?:no|not|never|none)\b"#, ignoreCase: true)
    /// memory.py `_SAME_THING`: one word he may say for the thing the learn call names (a closed list).
    static let sameThing: [String: Set<String>] = ["child": ["kid"], "tv": ["tel", "telly", "television"], "sibling": ["brother", "sister"],
                                                   "mother": ["mum", "mom"], "father": ["dad"], "car": ["motor"]]

    /// memory.py `_negated_said`: every word of a one-word negative line is in his own words of that turn, or a word
    /// of `sameThing` for it.
    static func negatedSaid(_ text: String, said: String) -> Bool {
        let his = stems(said)
        return stems(text).allSatisfy { his.contains($0) || !(sameThing[$0] ?? []).isDisjoint(with: his) }
    }

    /// memory.py `_LEARNED_PLACE`: a learned line that places him, and the word it places him at (round 19).
    static let learnedPlace = PyRegex(#"\b(?:he\s+(?:lives|lived|is living|moved|is moving|moves|is from|comes from|came from|grew up|is based|is staying|stays)|he\s?'?s\s+(?:living|moving|from|based|staying)|his\s+(?:location|home|hometown|home town|city|town|country|place of origin)\s+is)\s+(?:(?:in|to|at|from)\s+)?(?:the\s+)?([^\s.,!?;:]+)"#, ignoreCase: true)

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
                let name = first.map { ("A"..."Z").contains($0) } == true && (index > 0 || initial) && !["I", "He", "His", "Him"].contains(w)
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
