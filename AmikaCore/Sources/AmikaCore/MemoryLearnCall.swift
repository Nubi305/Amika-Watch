import Foundation

/// The learn call (amika-brain/amika_brain/ollama.py `facts`, lines 491-515): in a quiet moment her mind is asked
/// what an exchange says about him that will still be true next month, as JSON; what it answers goes to
/// `MemoryStore.learnInferred(_:said:)`. Its prompt and the parser of its answer are here, the same as the Python's
/// character for character; the model call goes through the phone's mind (phone-mind's `Mind`). JSON mode,
/// temperature 0, at most `maxTokens` tokens, without her persona. It is off where the bars are measured (the evals
/// run with learn off), and on the Mac it runs on Apple Silicon only.
public enum MemoryLearnCall {
    /// ollama.py LEARN_TOKENS: up to five short sentences about him.
    public static let maxTokens = 200

    /// The one user message the mind is given. `now`: the phone's clock (a plan's day is written as a date).
    public static func prompt(userText: String, replyText: String, now: Date, zone: TimeZone = .current) -> String {
        let today = MemoryDay.from(timestamp: now.timeIntervalSince1970, zone: zone)
        return "Today is \(today.weekdayName) \(today.iso). From this exchange, list facts about the "
            + "man that will still be true next month and that a close friend would remember (his name, people and "
            + "pets in his life, his work, where he lives, lasting likes and dislikes, plans with a date). Not his "
            + "mood today, not small talk, nothing about the woman. Write each as one short sentence starting with "
            + "\"He\" or \"His\"; write a plan's day as YYYY-MM-DD. If there is nothing, give an empty list.\n"
            + "Answer with JSON only: {\"facts\": [\"...\"]}\n\n"
            + "He said: \(Py.jsonString(Py.prefix(userText, 1200)))\nShe said: \(Py.jsonString(Py.prefix(replyText, 600)))"
    }

    /// The JSON shape asked for (Ollama's `format: "json"`): an object with a list of strings.
    public static let format = "json"

    /// ollama.py LEARN_EMPTY: a "fact" saying the exchange did not tell ("His job is unknown.") is not one, nor one that
    /// only echoes the prompt's own words ("His close friend would remember his name."; round 18), nor one that reports the exchange ("The
    /// user said ...", "He mentioned that ..."; round 19).
    public static let emptyPhrases = ["not mentioned", "not specified", "not known", "not stated", "unknown", "unspecified", "not provided",
                                      "would remember", "close friend", "still be true",
                                      "the user", "user:", "he said", "he mentioned that", "he told you", "he told her", "he stated that",
                                      "he asked you", "he talked about", "in this conversation", "in the chat", "lasting like",
                                      "will still be", "next month", "likes his name", "people and pets", "plans with a date", "where he lives", "his mood today", "about the woman", "empty list", "short sentence", "yyyy-mm-dd",
]

    /// ollama.py `_EMPTY_ANSWER`: what the exchange did not say, as the whole answer ("He has no pets mentioned.",
    /// "N/A"); a negative fact of his own ("He has no pets.") is not one.
    static let emptyAnswer = PyRegex(#"\b(?:no|not|none|nothing|neither)\b[^.!?]*\bmentioned\W*$|^\W*(?:n/?a|none|nothing|not applicable)\W*$"#)

    /// ollama.py `learn_empty`: one of `emptyPhrases` is in the fact, with A-Z read as a-z and nothing else folded.
    public static func empty(_ fact: String) -> Bool {
        let folded = String(String.UnicodeScalarView(fact.unicodeScalars.map { u in
            (65...90).contains(u.value) ? Unicode.Scalar(u.value + 32)! : u
        }))
        return emptyPhrases.contains { Py.contains(folded, $0) } || emptyAnswer.test(folded)
    }

    /// What the mind answered, as the facts to keep: the strings of its "facts" list that are not `empty`, at most
    /// five. Anything else (not JSON, not an object, no list) is nothing. Read as Python's `json.loads` reads it (`PyJSON`).
    public static func parse(_ raw: String) -> [String] { checked(raw) ?? [] }

    /// `parse` with the failure told apart: nil when the reply is not a JSON object with a "facts" list.
    static func checked(_ raw: String) -> [String]? {
        guard case .object(let object)? = PyJSON.loads(raw), case .array(let found)? = object["facts"] else { return nil }
        return Array(found.compactMap(\.string).filter { !empty($0) }.prefix(5))
    }
}

/// Python's `json.loads` on a str, for the learn call's answer: a leading BOM is an error, NaN, Infinity and
/// -Infinity are numbers, a number too big is infinity, a duplicate key keeps the last value, a lone surrogate escape
/// is kept (as U+FFFD: a Swift string cannot hold one), control characters in a string and trailing commas are
/// errors, and anything after the value but white space is an error. Nesting is read without recursion (no stack to
/// run out of on a phone thread); deeper than `maxDepth` open lists and objects is nothing, as Python 3.13 raises
/// RecursionError there (3.12, amika-brain's target, raises it sooner; her reply is at most 200 tokens, far under both).
enum PyJSON {
    static let maxDepth = 9998

    static func loads(_ text: String) -> MemoryJSON? {
        var p = Parser(s: Array(text.unicodeScalars))
        guard let value = p.document() else { return nil }
        p.space()
        return p.i == p.s.count ? value : nil
    }

    private enum Open {
        case array([MemoryJSON])
        case object([String: MemoryJSON], key: String)
    }

    private struct Parser {
        let s: [Unicode.Scalar]
        var i = 0

        mutating func space() {
            while i < s.count, [" ", "\t", "\n", "\r"].contains(s[i]) { i += 1 }
        }

        func at(_ word: String) -> Bool {
            let w = Array(word.unicodeScalars)
            return i + w.count <= s.count && Array(s[i..<i + w.count]) == w
        }

        /// `"key" :` with the white space around it.
        mutating func key() -> String? {
            space()
            guard i < s.count, s[i] == "\"", let k = string() else { return nil }
            space()
            guard i < s.count, s[i] == ":" else { return nil }
            i += 1
            return k
        }

        mutating func scalar() -> MemoryJSON? {
            if s[i] == "\"" { return string().map { .string($0) } }
            for (word, v) in [("null", MemoryJSON.null), ("true", .bool(true)), ("false", .bool(false)),
                              ("NaN", .number(.nan)), ("Infinity", .number(.infinity)), ("-Infinity", .number(-.infinity))]
            where at(word) {
                i += word.unicodeScalars.count
                return v
            }
            return number()
        }

        mutating func document() -> MemoryJSON? {
            var stack: [Open] = []
            while true {
                // a value starts here
                space()
                guard i < s.count else { return nil }
                var done: MemoryJSON
                if s[i] == "[" || s[i] == "{" {
                    guard stack.count < PyJSON.maxDepth else { return nil }
                    let isArray = s[i] == "["
                    i += 1
                    space()
                    if i < s.count, s[i] == (isArray ? "]" : "}") {
                        i += 1
                        done = isArray ? .array([]) : .object([:])
                    } else if isArray {
                        stack.append(.array([]))
                        continue
                    } else {
                        guard let k = key() else { return nil }
                        stack.append(.object([:], key: k))
                        continue
                    }
                } else {
                    guard let v = scalar() else { return nil }
                    done = v
                }
                // a value is done: put it in the open container, then a comma or the container's end
                while true {
                    guard let top = stack.popLast() else { return done }
                    space()
                    guard i < s.count else { return nil }
                    let c = s[i]
                    i += 1
                    switch top {
                    case .array(var items):
                        items.append(done)
                        if c == "]" { done = .array(items); continue }
                        guard c == "," else { return nil }
                        stack.append(.array(items))
                    case .object(var items, let k):
                        items[k] = done
                        if c == "}" { done = .object(items); continue }
                        guard c == ",", let next = key() else { return nil }
                        stack.append(.object(items, key: next))
                    }
                    break
                }
            }
        }

        mutating func hex4() -> UInt32? {
            guard i + 4 <= s.count else { return nil }
            var v: UInt32 = 0
            for c in s[i..<i + 4] {
                guard let d = Int(String(c), radix: 16) else { return nil }
                v = v * 16 + UInt32(d)
            }
            i += 4
            return v
        }

        mutating func string() -> String? {
            i += 1
            var out = String.UnicodeScalarView()
            while i < s.count {
                let c = s[i]
                i += 1
                if c == "\"" { return String(out) }
                if c.value < 0x20 { return nil }
                if c != "\\" { out.append(c); continue }
                guard i < s.count else { return nil }
                let e = s[i]
                i += 1
                switch e {
                case "\"": out.append("\"")
                case "\\": out.append("\\")
                case "/": out.append("/")
                case "b": out.append("\u{08}")
                case "f": out.append("\u{0C}")
                case "n": out.append("\n")
                case "r": out.append("\r")
                case "t": out.append("\t")
                case "u":
                    guard let u = hex4() else { return nil }
                    if (0xD800..<0xDC00).contains(u), at("\\u") {
                        let save = i
                        i += 2
                        if let low = hex4(), (0xDC00..<0xE000).contains(low) {
                            out.append(Unicode.Scalar(0x10000 + ((u - 0xD800) << 10) + (low - 0xDC00))!)
                            continue
                        }
                        i = save
                    }
                    out.append(Unicode.Scalar(u) ?? "\u{FFFD}")
                default: return nil
                }
            }
            return nil
        }

        /// JSON's number grammar (Python's NUMBER_RE): -?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][-+]?[0-9]+)?
        mutating func number() -> MemoryJSON? {
            let start = i
            func digits() -> Int { var n = 0; while i < s.count, ("0"..."9").contains(s[i]) { i += 1; n += 1 }; return n }
            if i < s.count, s[i] == "-" { i += 1 }
            guard i < s.count, ("0"..."9").contains(s[i]) else { i = start; return nil }
            if s[i] == "0" { i += 1 } else { _ = digits() }
            if i + 1 < s.count, s[i] == ".", ("0"..."9").contains(s[i + 1]) { i += 1; _ = digits() }
            if i < s.count, s[i] == "e" || s[i] == "E" {
                let save = i
                i += 1
                if i < s.count, s[i] == "+" || s[i] == "-" { i += 1 }
                if digits() == 0 { i = save }
            }
            let text = String(String.UnicodeScalarView(s[start..<i]))
            return .number(Double(text) ?? (text.hasPrefix("-") ? -.infinity : .infinity))
        }
    }
}
