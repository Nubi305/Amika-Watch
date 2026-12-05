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

    /// `ignoreCase`: the pattern is compiled with Python's IGNORECASE. Python's `re` then also matches "i" with
    /// dotless "ı" and dotted "İ" (its simple lowercase and its case fixes); ICU's folding does not, so a literal i
    /// becomes a class holding all four.
    static func translate(_ pattern: String, ignoreCase: Bool = false) -> String {
        let chars = Array(pattern.unicodeScalars)
        var out = ""
        var i = 0
        var inClass = false
        var classStart = false // just after "[" or "[^": a "]" here is literal in Python
        var classCoversI = false // the class holds i or I, or a range over one (IGNORECASE adds ı and İ)
        var prevInClass: Unicode.Scalar?
        func put(_ s: String) { out += s }
        while i < chars.count {
            let c = chars[i]
            if c == "\\", i + 1 < chars.count {
                let n = chars[i + 1]
                i += 2
                classStart = false
                prevInClass = nil
                // \xhh, \uhhhh, \Uhhhhhhhh: the digits copied whole as ICU's \x{...} (never read as letters)
                if let width = ["x": 2, "u": 4, "U": 8][n], i + width <= chars.count {
                    put(#"\x{"# + String(String.UnicodeScalarView(chars[i..<i + width])) + "}")
                    i += width
                    continue
                }
                if inClass {
                    switch n {
                    case "w": put(word)
                    case "W": put("[^" + word + "]")
                    case "s": put(space)
                    case "S": put("[^" + space + "]")
                    case "b": put(#"\x{08}"#)
                    default: put("\\" + String(n))
                    }
                } else {
                    switch n {
                    case "w": put(wordClass)
                    case "W": put(nonWordClass)
                    case "s": put("[" + space + "]")
                    case "S": put("[^" + space + "]")
                    case "b": put(boundary)
                    case "B": put(nonBoundary)
                    case "Z": put(#"\z"#)
                    default: put("\\" + String(n))
                    }
                }
                continue
            }
            if inClass {
                if c == "]", !classStart {
                    inClass = false
                    if ignoreCase, classCoversI { put(#"\x{131}\x{130}"#) }
                    put("]")
                } else if c == "[" || c == "&" || c == "]" || c == "~" {
                    put("\\" + String(c))
                } else {
                    if c == "-", let low = prevInClass, i + 1 < chars.count, chars[i + 1] != "]" {
                        let high = chars[i + 1]
                        if (low.value <= 0x69 && high.value >= 0x69) || (low.value <= 0x49 && high.value >= 0x49) { classCoversI = true }
                    }
                    if c == "i" || c == "I" { classCoversI = true }
                    put(String(c))
                }
                prevInClass = c
                classStart = false
                i += 1
                continue
            }
            if c == "[" {
                inClass = true
                classCoversI = false
                prevInClass = nil
                put("[")
                i += 1
                if i < chars.count, chars[i] == "^" { put("^"); i += 1 }
                classStart = true
                continue
            }
            if c == "(", i + 2 < chars.count, chars[i + 1] == "?", chars[i + 2] != "P" {
                // a group opener copied as it is: (?: (?= (?! (?<= (?<! (?<name> and inline flags (?i: (?-i:
                var j = i + 2
                let n = chars[j]
                if n == ":" || n == "=" || n == "!" {
                    j += 1
                } else if n == "<", j + 1 < chars.count, chars[j + 1] == "=" || chars[j + 1] == "!" {
                    j += 2
                } else if n == "<" {
                    while j < chars.count, chars[j] != ">" { j += 1 }
                    j += 1
                } else {
                    while j < chars.count, chars[j] != ":" && chars[j] != ")" { j += 1 }
                    j += 1
                }
                j = Swift.min(j, chars.count)
                put(String(String.UnicodeScalarView(chars[i..<j])))
                i = j
                continue
            }
            if c == "(", i + 2 < chars.count, chars[i + 1] == "?", chars[i + 2] == "P" {
                // (?P<name>...) and (?P=name)
                if i + 3 < chars.count, chars[i + 3] == "<" {
                    var j = i + 4, name = ""
                    while j < chars.count, chars[j] != ">" { name.unicodeScalars.append(chars[j]); j += 1 }
                    put("(?<" + name + ">"); i = Swift.min(j + 1, chars.count); continue
                }
                if i + 3 < chars.count, chars[i + 3] == "=" {
                    var j = i + 4, name = ""
                    while j < chars.count, chars[j] != ")" { name.unicodeScalars.append(chars[j]); j += 1 }
                    put(#"\k<"# + name + ">"); i = j + 1; continue
                }
            }
            if ignoreCase, c == "i" || c == "I" {
                put(#"[iI\x{131}\x{130}]"#)
            } else if ignoreCase, c.isASCII, c.properties.isAlphabetic {
                // one letter as a one-letter class: ICU folds a literal run in full ("st" matches "ﬆ", "ss"
                // matches "ß"); a set folds one code point at a time, as Python's `re` does
                put("[" + String(c) + "]")
            } else {
                put(String(c))
            }
            i += 1
        }
        return out
    }
}
