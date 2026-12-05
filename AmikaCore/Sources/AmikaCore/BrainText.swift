import Foundation

// Python's `re` and `str` as her turn's rules use them, on Foundation only (Linux too): the ported rules in
// Brain*.swift read like the Python they come from, so a reader can hold the two side by side. Offsets are UTF-16
// (NSString), never mixed with Swift's Character offsets. docs/briefs/phone-turn.md.

/// A compiled pattern with Python's flags. A pattern ICU refuses never matches (`BrainRules` is checked by a test:
/// `PyRe.failures` stays empty).
struct PyRe: @unchecked Sendable {
    enum Flag { case i, s, m }

    let pattern: String
    let regex: NSRegularExpression

    nonisolated(unsafe) static var failures: [String] = []
    private static let lock = NSLock()

    init(_ pattern: String, _ flags: [Flag] = []) {
        var options: NSRegularExpression.Options = []
        if flags.contains(.i) { options.insert(.caseInsensitive) }
        if flags.contains(.s) { options.insert(.dotMatchesLineSeparators) }
        if flags.contains(.m) { options.insert(.anchorsMatchLines) }
        self.pattern = pattern
        if let compiled = try? NSRegularExpression(pattern: pattern, options: options) {
            regex = compiled
        } else {
            PyRe.lock.lock()
            PyRe.failures.append(pattern)
            PyRe.lock.unlock()
            regex = try! NSRegularExpression(pattern: "(?!)") // swiftlint:disable:this force_try
        }
    }

    /// `re.search(pattern, s[pos:])`, positions in `s`.
    func search(_ s: String, from pos: Int = 0) -> PyMatch? {
        let ns = s as NSString
        guard pos <= ns.length else { return nil }
        return regex.firstMatch(in: s, options: [], range: NSRange(location: pos, length: ns.length - pos))
            .map { PyMatch(ns: ns, result: $0) }
    }

    func found(_ s: String) -> Bool { search(s) != nil }

    /// `re.match`: anchored at the start.
    func match(_ s: String) -> PyMatch? {
        let ns = s as NSString
        return regex.firstMatch(in: s, options: [.anchored], range: NSRange(location: 0, length: ns.length))
            .map { PyMatch(ns: ns, result: $0) }
    }

    func finditer(_ s: String, from pos: Int = 0) -> [PyMatch] {
        let ns = s as NSString
        guard pos <= ns.length else { return [] }
        return regex.matches(in: s, options: [], range: NSRange(location: pos, length: ns.length - pos))
            .map { PyMatch(ns: ns, result: $0) }
    }

    /// `re.findall` for a pattern with no group (the whole match) or one (that group; "" where it took no part).
    func findall(_ s: String) -> [String] {
        finditer(s).map { regex.numberOfCaptureGroups >= 1 ? ($0.group(1) ?? "") : $0.group(0)! }
    }

    /// `re.sub` with a function.
    func sub(_ s: String, _ repl: (PyMatch) -> String) -> String {
        let found = finditer(s)
        if found.isEmpty { return s }
        let ns = s as NSString
        var out = "", last = 0
        for m in found {
            out += ns.substring(with: NSRange(location: last, length: m.start() - last))
            out += repl(m)
            last = m.end()
        }
        return out + ns.substring(from: last)
    }

    /// `re.sub` with plain replacement text (no group references).
    func sub(_ s: String, _ text: String) -> String { sub(s) { _ in text } }
}

struct PyMatch {
    let ns: NSString
    let result: NSTextCheckingResult

    func group(_ i: Int = 0) -> String? {
        guard i <= result.numberOfRanges - 1 else { return nil }
        let r = result.range(at: i)
        return r.location == NSNotFound ? nil : ns.substring(with: r)
    }

    func start(_ i: Int = 0) -> Int { result.range(at: i).location }
    func end(_ i: Int = 0) -> Int { NSMaxRange(result.range(at: i)) }
}

extension String {
    var u16: Int { (self as NSString).length }

    /// `s[a:b]` in UTF-16 offsets (the offsets `PyMatch` gives).
    func u16(_ a: Int, _ b: Int? = nil) -> String {
        let ns = self as NSString
        let end = Swift.min(b ?? ns.length, ns.length), start = Swift.max(0, Swift.min(a, end))
        return ns.substring(with: NSRange(location: start, length: end - start))
    }

    /// `s[:n]` in code points (Python's `len`).
    func pyPrefix(_ n: Int) -> String {
        let scalars = unicodeScalars
        guard scalars.count > n else { return self }
        return String(String.UnicodeScalarView(scalars.prefix(n)))
    }

    var pyLen: Int { unicodeScalars.count }

    /// `str.split()`: on runs of white space, no empty parts.
    func pySplit() -> [String] {
        var out: [String] = [], word = String.UnicodeScalarView()
        for scalar in unicodeScalars {
            if PyStr.isSpace(scalar) {
                if !word.isEmpty { out.append(String(word)); word = String.UnicodeScalarView() }
            } else {
                word.append(scalar)
            }
        }
        if !word.isEmpty { out.append(String(word)) }
        return out
    }

    /// `str.strip(chars)`; `nil`: white space.
    func pyStrip(_ chars: String? = nil) -> String { pyLStrip(chars).pyRStrip(chars) }

    func pyLStrip(_ chars: String? = nil) -> String {
        let set = chars.map { Set($0.unicodeScalars) }
        let kept = unicodeScalars.drop { scalar in set.map { $0.contains(scalar) } ?? PyStr.isSpace(scalar) }
        return String(String.UnicodeScalarView(kept))
    }

    func pyRStrip(_ chars: String? = nil) -> String {
        let set = chars.map { Set($0.unicodeScalars) }
        var scalars = Array(unicodeScalars)
        while let last = scalars.last, set.map({ chars in chars.contains(last) }) ?? PyStr.isSpace(last) { scalars.removeLast() }
        return String(String.UnicodeScalarView(scalars))
    }

    /// `str.lower()`.
    var pyLower: String { lowercased() }

    /// `str.capitalize()`: the first letter upper case, the rest lower.
    var pyCapitalize: String {
        guard let first = unicodeScalars.first else { return self }
        return String(first).uppercased() + String(String.UnicodeScalarView(unicodeScalars.dropFirst())).lowercased()
    }

    /// `str.isdigit()` for the ASCII and Unicode decimal digits.
    var pyIsDigit: Bool { !isEmpty && unicodeScalars.allSatisfy { $0.properties.numericType != nil && $0.properties.numericType != .numeric } }

    func pyEndsWithAny(_ suffixes: [String]) -> Bool { suffixes.contains { hasSuffix($0) } }
}

enum PyStr {
    /// Python's `str.isspace` for one code point.
    static func isSpace(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x09...0x0D, 0x1C...0x20, 0x85, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000: return true
        default: return false
        }
    }

    /// Python's `str.isalnum` for one code point: a letter (L*) or a number (Nd, Nl, No, and numeric characters).
    static func isAlnum(_ s: Unicode.Scalar) -> Bool {
        switch s.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber:
            return true
        default:
            return s.properties.numericType != nil
        }
    }

    static func hasWords(_ text: String) -> Bool { text.unicodeScalars.contains(where: isAlnum) }
}

/// A wall-clock moment as her brain reads it (Python's naive `datetime`): the date and time as written, no zone.
public struct BrainClock: Equatable, Sendable, Codable {
    public var year, month, day, hour, minute, second: Int

    public init(year: Int, month: Int, day: Int, hour: Int = 0, minute: Int = 0, second: Int = 0) {
        (self.year, self.month, self.day, self.hour, self.minute, self.second) = (year, month, day, hour, minute, second)
    }

    /// Python's `date.toordinal()`: 0001-01-01 is 1.
    var ordinal: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        let fromEpoch = era * 146_097 + doe - 719_468  // days since 1970-01-01
        return fromEpoch + 719_163
    }

    /// Python's `weekday()`: Monday 0 ... Sunday 6.
    var weekday: Int { (ordinal + 6) % 7 }

    static let dayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    /// `strftime('%A')`
    var dayName: String { BrainClock.dayNames[weekday] }

    /// `strftime('%H:%M')`
    var hhmm: String { String(format: "%02d:%02d", hour, minute) }

    /// Python's `datetime.fromisoformat` for the forms a context line carries: a date, then `T` or a space and a time
    /// (hours and minutes, seconds and a fraction optional), then an offset or `Z` optional. Its wall clock as
    /// written (an aware datetime prints its own local time). nil for anything else.
    public static func iso(_ text: String) -> BrainClock? {
        let pattern = PyRe(#"^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2})(?::?(\d{2})(?::?(\d{2})(?:[.,]\d{1,6})?)?)?(?:Z|[+-]\d{2}(?::?\d{2}(?::?\d{2}(?:\.\d{1,6})?)?)?)?)?$"#)
        guard let m = pattern.match(text) else { return nil }
        let n = { (i: Int) in m.group(i).flatMap { Int($0) } }
        guard let y = n(1), let mo = n(2), let d = n(3), (1...12).contains(mo), (1...31).contains(d) else { return nil }
        let clock = BrainClock(year: y, month: mo, day: d, hour: n(4) ?? 0, minute: n(5) ?? 0, second: n(6) ?? 0)
        guard clock.hour < 24, clock.minute < 60, clock.second < 60, d <= daysIn(y, mo) else { return nil }
        return clock
    }

    static func daysIn(_ year: Int, _ month: Int) -> Int {
        switch month {
        case 2: return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }
}
