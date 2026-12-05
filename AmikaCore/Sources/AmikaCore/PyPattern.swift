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
    static let wordClass = "[" + word + "]"
    static let nonWordClass = "[^" + word + "]"
    static let boundary = "(?:(?<=" + wordClass + ")(?!" + wordClass + ")|(?<!" + wordClass + ")(?=" + wordClass + "))"
    static let nonBoundary = "(?:(?<=" + wordClass + ")(?=" + wordClass + ")|(?<!" + wordClass + ")(?!" + wordClass + "))"

    /// The options every Python pattern gets on ICU (Python's line ends are "\n" only).
    static let baseOptions: NSRegularExpression.Options = [.useUnixLineSeparators]

    static func translate(_ pattern: String) -> String {
        let chars = Array(pattern.unicodeScalars)
        var out = ""
        var i = 0
        var inClass = false
        var classStart = false // just after "[" or "[^": a "]" here is literal in Python
        func put(_ s: String) { out += s }
        while i < chars.count {
            let c = chars[i]
            if c == "\\", i + 1 < chars.count {
                let n = chars[i + 1]
                i += 2
                classStart = false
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
                    put("]")
                } else if c == "[" || c == "&" || c == "]" || c == "~" {
                    put("\\" + String(c))
                } else {
                    put(String(c))
                }
                classStart = false
                i += 1
                continue
            }
            if c == "[" {
                inClass = true
                put("[")
                i += 1
                if i < chars.count, chars[i] == "^" { put("^"); i += 1 }
                classStart = true
                continue
            }
            if c == "(", i + 2 < chars.count, chars[i + 1] == "?", chars[i + 2] == "P" {
                // (?P<name>...) and (?P=name)
                if i + 3 < chars.count, chars[i + 3] == "<" {
                    put("(?<"); i += 4; continue
                }
                if i + 3 < chars.count, chars[i + 3] == "=" {
                    var j = i + 4, name = ""
                    while j < chars.count, chars[j] != ")" { name.unicodeScalars.append(chars[j]); j += 1 }
                    put(#"\k<"# + name + ">"); i = j + 1; continue
                }
            }
            put(String(c))
            i += 1
        }
        return out
    }
}
