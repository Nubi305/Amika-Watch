import Foundation

/// Python `re` pattern syntax rewritten for ICU (NSRegularExpression), so a ported rule matches where Python's does.
///
/// Python's character classes are not ICU's, and the differences sit exactly where odd characters go:
/// - `\w` in Python is `str.isalnum()` or "_": letters and every number (Nd, Nl, No: "²" is a word character).
///   ICU's `\w` adds combining and spacing marks (Mn, Mc, Me), connector punctuation (U+203F "‿") and the joiners
///   (U+200C, U+200D), and leaves out No. Here `\w` is `[\p{L}\p{N}_]` and `\W` its complement.
/// - `\b` in Python is a plain change between `\w` and not-`\w`. ICU's `\b` also skips format characters and marks
///   (a zero-width space or soft hyphen beside a word hides the boundary). Here `\b` and `\B` are lookarounds on the
///   class above.
/// - `\s` in Python is `str.isspace()`: ICU's White_Space plus U+001C to U+001F.
/// - `.` and `$` see only "\n" as a line end in Python: the caller sets `.useUnixLineSeparators`.
/// - `\Z` is ICU's `\z`; `(?P<name>` and `(?P=name)` are named groups. Inside a class, `[` and `&` are literal in
///   Python and set syntax in ICU, so they are escaped; `\b` there is a backspace.
/// The shared cause of the review's C-5, B-8, B-10 and B-11 (docs/reviews/fable-core.md).
enum PyPattern {
    static let word = #"\p{L}\p{N}_"#
    static let space = #"\p{White_Space}\x{1C}-\x{1F}"#
    // `(?-i:` keeps ICU from closing the class over case under IGNORECASE (U+0345 folds to a Greek letter there);
    // Python's \w ignores the flag.
    static let wordClass = "(?-i:[" + word + "])"
    static let nonWordClass = "(?-i:[^" + word + "])"
    static let boundary = "(?-i:(?<=[" + word + "])(?![" + word + "])|(?<![" + word + "])(?=[" + word + "]))"
    static let nonBoundary = "(?-i:(?<=[" + word + "])(?=[" + word + "])|(?<![" + word + "])(?![" + word + "]))"

    /// The options every Python pattern gets on ICU (Python's line ends are "\n" only).
    static let baseOptions: NSRegularExpression.Options = [.useUnixLineSeparators]

    /// The letters Python's IGNORECASE lets a letter match, beyond its own upper and lower case (`re._casefix`
    /// for ASCII, and "İ", whose simple lowercase is "i").
    static let caseExtras: [Unicode.Scalar: [Unicode.Scalar]] = [
        "i": ["\u{131}", "\u{130}"], "s": ["\u{17F}"], "k": ["\u{212A}"],
    ]

    /// `c` and the letters IGNORECASE matches with it, as class text.
    static func caseSet(_ c: Unicode.Scalar) -> String {
        var all: [Unicode.Scalar] = [c]
        for form in [c.properties.lowercaseMapping, c.properties.uppercaseMapping] {
            if form.unicodeScalars.count == 1, let one = form.unicodeScalars.first, !all.contains(one) { all.append(one) }
        }
        let lower = c.properties.lowercaseMapping.unicodeScalars
        if lower.count == 1, let l = lower.first, let extra = caseExtras[l] { all += extra.filter { !all.contains($0) } }
        return all.map(literal).joined()
    }

    /// One code point as class text ICU reads literally: ASCII letters and digits as they are, other ASCII
    /// escaped, the rest as \x{...}.
    static func literal(_ c: Unicode.Scalar) -> String {
        if c.isASCII, c.properties.isAlphabetic || ("0"..."9").contains(c) { return String(c) }
        if c.isASCII, c.value >= 0x21, c.value < 0x7F { return "\\" + String(c) }
        return String(format: "\\x{%X}", c.value)
    }

    /// `ignoreCase`: the pattern is compiled with Python's IGNORECASE; inline `(?i:` and `(?-i:` groups switch it
    /// for their span. Under it, each ASCII letter outside a class becomes a one-letter class (ICU folds a run of
    /// literals in full, "st" to "ﬆ", "ss" to "ß"; Python's `re` folds one code point at a time), and a class is
    /// read with ICU's case matching off and its letters spelled out in every case Python matches (ICU would close
    /// `\w` inside the class over case too: U+0345 folds to a Greek letter). "i" also matches "ı" and "İ".
    static func translate(_ pattern: String, ignoreCase: Bool = false) -> String {
        let chars = Array(pattern.unicodeScalars)
        var out = ""
        var i = 0
        var ic = ignoreCase
        var stack: [Bool] = [] // the flag outside each open group
        func put(_ s: String) { out += s }
        while i < chars.count {
            let c = chars[i]
            if c == "\\", i + 1 < chars.count {
                put(escape(chars, &i, inClass: false))
                continue
            }
            if c == "[" {
                put(characterClass(chars, &i, ignoreCase: ic))
                continue
            }
            if c == "(" {
                stack.append(ic)
                if i + 2 < chars.count, chars[i + 1] == "?" {
                    let n = chars[i + 2]
                    if n == "P", i + 3 < chars.count, chars[i + 3] == "<" {
                        var j = i + 4, name = ""
                        while j < chars.count, chars[j] != ">" { name.unicodeScalars.append(chars[j]); j += 1 }
                        put("(?<" + name + ">"); i = Swift.min(j + 1, chars.count); continue
                    }
                    if n == "P", i + 3 < chars.count, chars[i + 3] == "=" {
                        _ = stack.popLast()
                        var j = i + 4, name = ""
                        while j < chars.count, chars[j] != ")" { name.unicodeScalars.append(chars[j]); j += 1 }
                        put(#"\k<"# + name + ">"); i = j + 1; continue
                    }
                    var j = i + 2
                    if n == ":" || n == "=" || n == "!" {
                        j += 1
                    } else if n == "<", j + 1 < chars.count, chars[j + 1] == "=" || chars[j + 1] == "!" {
                        j += 2
                    } else if n == "<" {
                        while j < chars.count, chars[j] != ">" { j += 1 }
                        j += 1
                    } else {
                        // inline flags: (?i:...) (?-i:...) (?i) (?ai-s:...)
                        var on = true, flags = ""
                        while j < chars.count, chars[j] != ":", chars[j] != ")" {
                            if chars[j] == "-" { on = false } else if chars[j] == "i" { ic = on } else { flags.unicodeScalars.append(chars[j]) }
                            j += 1
                        }
                        let closes = j < chars.count && chars[j] == ")"
                        j = Swift.min(j + 1, chars.count)
                        if closes {
                            // a global flag group, (?i): no span of its own, the flag holds from here
                            _ = stack.popLast()
                            put(String(String.UnicodeScalarView(chars[i..<j])))
                            i = j
                            continue
                        }
                    }
                    j = Swift.min(j, chars.count)
                    put(String(String.UnicodeScalarView(chars[i..<j])))
                    i = j
                    continue
                }
                put("(")
                i += 1
                continue
            }
            if c == ")" {
                if let outer = stack.popLast() { ic = outer }
                put(")")
                i += 1
                continue
            }
            if ic, c.isASCII, c.properties.isAlphabetic {
                put("[" + caseSet(c) + "]")
            } else {
                put(String(c))
            }
            i += 1
        }
        return out
    }

    /// An escape at `i` ("\\" and what follows), translated; `i` moves past it.
    private static func escape(_ chars: [Unicode.Scalar], _ i: inout Int, inClass: Bool) -> String {
        let n = chars[i + 1]
        i += 2
        // \xhh, \uhhhh, \Uhhhhhhhh: the digits copied whole as ICU's \x{...} (never read as letters)
        if let width = ["x": 2, "u": 4, "U": 8][n], i + width <= chars.count {
            defer { i += width }
            return #"\x{"# + String(String.UnicodeScalarView(chars[i..<i + width])) + "}"
        }
        // a braced or bracketed argument (\p{..}, \N{..}, \k<..>) is copied as it is
        if let close: Unicode.Scalar = (["p": "}", "P": "}", "N": "}", "k": ">"] as [Unicode.Scalar: Unicode.Scalar])[n],
           i < chars.count, chars[i] == "{" || chars[i] == "<" {
            var j = i
            while j < chars.count, chars[j] != close { j += 1 }
            j = Swift.min(j + 1, chars.count)
            defer { i = j }
            return "\\" + String(n) + String(String.UnicodeScalarView(chars[i..<j]))
        }
        if inClass {
            switch n {
            case "w": return word
            case "W": return "[^" + word + "]"
            case "s": return space
            case "S": return "[^" + space + "]"
            case "b": return #"\x{08}"#
            default: return "\\" + String(n)
            }
        }
        switch n {
        case "w": return wordClass
        case "W": return nonWordClass
        case "s": return "[" + space + "]"
        case "S": return "[^" + space + "]"
        case "b": return boundary
        case "B": return nonBoundary
        case "Z": return #"\z"#
        default: return "\\" + String(n)
        }
    }

    /// A class at `i` ("[" to its "]"), translated; `i` moves past it. Python reads "[" and "&" inside a class as
    /// literals and a "]" first as a literal; ICU reads them as set syntax, so they are escaped. Under IGNORECASE
    /// the class is read with case matching off, its letters and letter ranges given in every case Python matches.
    private static func characterClass(_ chars: [Unicode.Scalar], _ i: inout Int, ignoreCase: Bool) -> String {
        var body = ""
        var extra = Set<String>() // case forms added under IGNORECASE
        i += 1
        var negated = false
        if i < chars.count, chars[i] == "^" { negated = true; i += 1 }
        var first = true
        while i < chars.count {
            let c = chars[i]
            if c == "]", !first { i += 1; break }
            first = false
            if c == "\\", i + 1 < chars.count {
                body += escape(chars, &i, inClass: true)
                continue
            }
            // a range a-z: its own case forms too
            if i + 2 < chars.count, chars[i + 1] == "-", chars[i + 2] != "]", chars[i + 2] != "\\" {
                let low = c, high = chars[i + 2]
                body += literal(low) + "-" + literal(high)
                if ignoreCase {
                    for v in low.value...Swift.max(low.value, high.value) {
                        guard let u = Unicode.Scalar(v), u.properties.changesWhenCaseMapped || caseExtras[u] != nil else { continue }
                        extra.insert(caseSet(u))
                        if v - low.value > 0x400 { break } // a wide range: its letters' cases are left to ICU
                    }
                }
                i += 3
                continue
            }
            body += literal(c)
            if ignoreCase, c.properties.changesWhenCaseMapped || caseExtras[c] != nil { extra.insert(caseSet(c)) }
            i += 1
        }
        let set = "[" + (negated ? "^" : "") + body + extra.sorted().joined() + "]"
        return ignoreCase ? "(?-i:" + set + ")" : set
    }
}
