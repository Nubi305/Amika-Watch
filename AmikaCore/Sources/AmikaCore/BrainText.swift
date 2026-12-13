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
        var options = PyPattern.baseOptions
        if flags.contains(.i) { options.insert(.caseInsensitive) }
        if flags.contains(.s) { options.insert(.dotMatchesLineSeparators) }
        if flags.contains(.m) { options.insert(.anchorsMatchLines) }
        self.pattern = pattern
        if let compiled = try? NSRegularExpression(pattern: PyPattern.translate(pattern, ignoreCase: flags.contains(.i)), options: options) {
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

    /// `str.lower()`: each code point's full lower case, and CPython's final sigma (a capital sigma after a cased
    /// letter and not before one, case-ignorable characters skipped, is "ς"); Swift's lowercased() gives "σ".
    var pyLower: String {
        // Swift's lowercased() is also each code point's full lower case; only the final sigma differs. A text with
        // no capital sigma (0xCE is the lead byte of U+0380 to U+03BF) takes it: her memory lowers every word it
        // reads, and the slow way cost recall a fifth of its time (F-build-107).
        guard utf8.contains(0xCE), unicodeScalars.contains("\u{3A3}") else { return lowercased() }
        let scalars = Array(unicodeScalars)
        var out = String.UnicodeScalarView()
        for i in scalars.indices { out.append(contentsOf: Self.pyLowered(scalars, i)) }
        return String(out)
    }

    /// `str.capitalize()` (Python 3.8+): the first code point in title case ("ß" to "Ss", "ﬁ" to "Fi", "ǅ" kept),
    /// the rest in lower case, read in the whole string (final sigma).
    var pyCapitalize: String {
        let scalars = Array(unicodeScalars)
        guard let first = scalars.first else { return self }
        var out = String.UnicodeScalarView(first.properties.titlecaseMapping.unicodeScalars)
        for i in scalars.indices.dropFirst() { out.append(contentsOf: Self.pyLowered(scalars, i)) }
        return String(out)
    }

    /// The lower case of `scalars[i]` as CPython's `lower_ucs4` gives it.
    static func pyLowered(_ scalars: [Unicode.Scalar], _ i: Int) -> String.UnicodeScalarView {
        let c = scalars[i]
        if c == "\u{3A3}" {
            var j = i - 1
            while j >= 0, scalars[j].properties.isCaseIgnorable { j -= 1 }
            var final = j >= 0 && scalars[j].properties.isCased
            if final {
                j = i + 1
                while j < scalars.count, scalars[j].properties.isCaseIgnorable { j += 1 }
                final = j == scalars.count || !scalars[j].properties.isCased
            }
            return String.UnicodeScalarView([final ? "\u{3C2}" : "\u{3C3}"])
        }
        return c.properties.lowercaseMapping.unicodeScalars
    }

    /// `str.isdigit()` for the ASCII and Unicode decimal digits.
    /// Each Unicode decimal digit ("１", "٣") as its ASCII digit, as Python's int() and float() read a `\d` match;
    /// Swift's Int("１") is nil, which crashed recall's number reading on a fullwidth digit (parity fuzz, 2026-12-12).
    var asciiDigits: String {
        String(String.UnicodeScalarView(unicodeScalars.map { s in
            s.properties.numericType == .decimal ? Unicode.Scalar(UInt8(48 + Int(s.properties.numericValue ?? 0))) : s
        }))
    }
    var pyIsDigit: Bool { !isEmpty && unicodeScalars.allSatisfy { $0.properties.numericType != nil && $0.properties.numericType != .numeric } }

    func pyEndsWithAny(_ suffixes: [String]) -> Bool { suffixes.contains { pyEndsWith($0) } }

    // Python compares code points; Swift's hasPrefix, hasSuffix, contains and dropFirst compare Characters, so a
    // combining mark joins the character before it ("!" + U+0301 is not "!"; "polite_" + U+20E3 has no "polite_").
    /// `str.startswith(p)`.
    func pyStartsWith(_ p: String) -> Bool { unicodeScalars.starts(with: p.unicodeScalars) }
    /// `str.endswith(s)`.
    func pyEndsWith(_ s: String) -> Bool { unicodeScalars.reversed().starts(with: s.unicodeScalars.reversed()) }
    /// `s in str`.
    func pyHas(_ s: String) -> Bool { s.isEmpty || (self as NSString).range(of: s, options: .literal).location != NSNotFound }
    /// `str[n:]`.
    func pyDropFirst(_ n: Int) -> String { String(String.UnicodeScalarView(unicodeScalars.dropFirst(n))) }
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

    /// Python 3.13's `datetime.fromisoformat` (persona.py reads the context line's time with it), step for step as
    /// CPython's `_pydatetime`: a date (YYYY-MM-DD, YYYYMMDD or an ISO week form), then any one character and a time
    /// (HH, HH:MM or HHMM, seconds optional, then a fraction of any length after "." or ","), then "Z" or an offset
    /// (+HH, +HHMM, +HH:MM, with seconds and a fraction optional, under a day). Its wall clock as written (an aware
    /// datetime prints its own local time). nil where Python raises ValueError.
    public static func iso(_ text: String) -> BrainClock? {
        let c = Array(text.unicodeScalars)
        guard c.count >= 7 else { return nil }
        guard let at = isoSeparator(c) else { return nil }
        let dateText = String(String.UnicodeScalarView(c[0..<Swift.min(at, c.count)]))
        guard [7, 8, 10].contains(dateText.unicodeScalars.count), dateText.unicodeScalars.allSatisfy(\.isASCII),
              let day = MemoryDay.fromISO(dateText) else { return nil }
        // a separator with no time after it: CPython's C parser refuses it (the pure-Python one does not)
        if at == c.count - 1 { return nil }
        let rest = at + 1 < c.count ? Array(c[(at + 1)...]) : []
        var time = [0, 0, 0, 0]
        if !rest.isEmpty {
            guard rest.count >= 2, rest.allSatisfy(\.isASCII) else { return nil }
            let tz = rest.firstIndex(of: "-") ?? rest.firstIndex(of: "+") ?? rest.firstIndex(of: "Z")
            guard let parsed = hhmmssff(Array(rest[0..<(tz ?? rest.count)])) else { return nil }
            time = parsed
            if let tz, !(tz == rest.count - 1 && rest[tz] == "Z") {
                let zone = Array(rest[(tz + 1)...])
                guard ![0, 1, 3].contains(zone.count), let offset = hhmmssff(zone) else { return nil }
                // Int64: the Watch's Int is 32 bits (arm64_32), where a day in microseconds does not fit (IPA run
                // 47570501236 failed to archive on it).
                let seconds = (Int64(offset[0]) * 60 + Int64(offset[1])) * 60 + Int64(offset[2])
                let micro = seconds * 1_000_000 + Int64(offset[3])
                guard micro < Int64(86_400) * 1_000_000 else { return nil }
            }
        }
        guard time[0] < 24, time[1] < 60, time[2] < 60 else { return nil }
        return BrainClock(year: day.year, month: day.month, day: day.day, hour: time[0], minute: time[1], second: time[2])
    }

    /// `_find_isoformat_datetime_separator`: where the date ends.
    private static func isoSeparator(_ c: [Unicode.Scalar]) -> Int? {
        let digit = { (i: Int) in i < c.count && ("0"..."9").contains(c[i]) }
        if c.count == 7 { return 7 }
        if c[4] == "-" {
            guard c[5] == "W" else { return 10 }
            if c.count > 8, c[8] == "-" {
                if c.count == 9 { return nil }
                return c.count > 10 && digit(10) ? 8 : 10
            }
            return 8
        }
        guard c[4] == "W" else { return 8 }
        var idx = 7
        while idx < c.count, digit(idx) { idx += 1 }
        if idx < 9 { return idx }
        return idx % 2 == 0 ? 7 : 8
    }

    /// `_parse_hh_mm_ss_ff`: HH[:?MM[:?SS[{.,}f+]]] as [hour, minute, second, microsecond].
    private static func hhmmssff(_ t: [Unicode.Scalar]) -> [Int]? {
        func two(_ at: Int) -> Int? {
            guard at + 2 <= t.count, ("0"..."9").contains(t[at]), ("0"..."9").contains(t[at + 1]) else { return nil }
            return Int(t[at].value - 48) * 10 + Int(t[at + 1].value - 48)
        }
        var comps = [0, 0, 0, 0], pos = 0, hasSep = false
        for comp in 0..<3 {
            guard let v = two(pos) else { return nil }
            comps[comp] = v
            pos += 2
            let next: Unicode.Scalar? = pos < t.count ? t[pos] : nil
            if comp == 0 { hasSep = next == ":" }
            if next == nil || comp >= 2 { break }
            if hasSep, next != ":" { return nil }
            pos += hasSep ? 1 : 0
        }
        if pos < t.count {
            guard t[pos] == "." || t[pos] == "," else { return nil }
            pos += 1
            let digits = t[pos...]
            guard !digits.isEmpty, digits.allSatisfy({ ("0"..."9").contains($0) }) else { return nil }
            let six = String(String.UnicodeScalarView(digits.prefix(6)))
            comps[3] = Int(six)! * [100_000, 10_000, 1000, 100, 10, 1][six.count - 1]
        }
        return comps
    }

    static func daysIn(_ year: Int, _ month: Int) -> Int {
        switch month {
        case 2: return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }
}
