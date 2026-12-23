import Foundation

// A plain sum they ask is worked out for her (docs/briefs/her-voice.md): her mind (a 4B model) gets small sums wrong
// ("What is two plus two?" -> "Six."), under any persona, so the answer is put in her context for the turn and she
// says it in her own voice. A closed grammar on MemoryForms.normalize's digits, nothing guessed: no line when in
// doubt. The twin of amika-brain/amika_brain/sums.py, one table (Fixtures/sums/sums.json, read by both ports).
//
// Whole numbers up to 100000, three at most, so nothing here can overflow Int.
public enum BrainSums {
    static let limit = 100000
    private static let n = #"(?<![\w.,:/$])\d{1,6}(?!\w|[.,:/]\d)"#
    private static let op = #"(?:\s*[+×*÷−]\s*|\s+[-x/]\s+|\s+(?:plus|added to|minus|take away|times|multiplied by|divided by)\s+)"#
    private static let more = #"(?!\s*(?:[-+×*÷−/%]|(?:x|plus|added|minus|take away|times|multiplied|divided|squared|percent|per cent)(?![a-z])))"#
    private static let chainRe = PyRe("\(n)(?:\(op)\(n)){1,2}\(more)")
    private static let afterRe = PyRe(more)
    private static let beforeRe = PyRe(#"(?:[-+×*÷−/]|\bx|plus|added to|minus|take away|times|multiplied by|divided by)\s*$"#)
    private static let partRe = PyRe(#"\b(half|quarter) of ("# + n + ")")
    private static let foldRe = PyRe(#"\b(double|twice|triple) ("# + n + ")")
    private static let percentRe = PyRe("(" + n + #")\s*(?:%|percent|per cent) of ("# + n + ")")
    private static let squaredRe = PyRe("(" + n + #") squared\b"#)
    private static let cueRe = PyRe(#"\b(?:what(?:'s| is)|whats|how much is|calculate|work out|compute)\b"#)
    private static let partsRe = PyRe(#"\d+|[-+*/]"#)
    private static let digitsRe = PyRe(#"\d+"#)
    private static let words = [("multiplied by", "*"), ("divided by", "/"), ("take away", "-"), ("added to", "+"), ("plus", "+"),
                                ("minus", "-"), ("times", "*"), ("x", "*"), ("×", "*"), ("÷", "/"), ("−", "-")]
    private static let shownOp = ["+": "+", "-": "-", "*": "×", "/": "÷"]

    private static func gcd(_ a: Int, _ b: Int) -> Int {
        var (a, b) = (abs(a), abs(b))
        while b != 0 { (a, b) = (b, a % b) }
        return a
    }

    private static func reduce(_ n: Int, _ d: Int) -> (Int, Int) {
        let g = max(gcd(n, d), 1)
        return (n / g, d / g)
    }

    /// A whole number, a decimal of one or two places, or "about" two places; "minus" before one below zero.
    static func written(_ value: (Int, Int)) -> String {
        let sign = value.0 < 0 ? "minus " : "", n = abs(value.0), d = value.1
        if d == 1 { return "\(sign)\(n)" }
        let exact = 100 % d == 0
        let hundredths = (2 * n * 100 + d) / (2 * d)  // rounded half up
        let whole = hundredths / 100, part = hundredths % 100
        var digits = (part < 10 ? "0" : "") + String(part)
        if exact { while digits.hasSuffix("0") { digits.removeLast() } }
        return "\(sign)\(exact ? "" : "about ")\(whole).\(digits)"
    }

    private static func chain(_ found: String) -> (String, (Int, Int))? {
        var t = found
        for (word, sign) in words { t = t.replacingOccurrences(of: word, with: sign) }
        t = t.replacingOccurrences(of: " ", with: "")
        let parts = partsRe.findall(t)
        let numbers = stride(from: 0, to: parts.count, by: 2).compactMap { Int(parts[$0]) }
        let ops = stride(from: 1, to: parts.count, by: 2).map { parts[$0] }
        guard numbers.count == ops.count + 1, !numbers.contains(where: { $0 > limit }) else { return nil }
        var shown = String(numbers[0])
        for (o, v) in zip(ops, numbers.dropFirst()) { shown += " \(shownOp[o] ?? o) \(v)" }
        // × and ÷ first, left to right, then + and -
        var terms = [(numbers[0], 1)]
        var signs: [String] = []
        for (o, v) in zip(ops, numbers.dropFirst()) {
            let (a, b) = terms[terms.count - 1]
            if o == "*" {
                terms[terms.count - 1] = reduce(a * v, b)
            } else if o == "/" {
                if v == 0 { return nil }
                terms[terms.count - 1] = reduce(a, b * v)
            } else {
                signs.append(o)
                terms.append((v, 1))
            }
        }
        var total = terms[0]
        for (o, term) in zip(signs, terms.dropFirst()) {
            let (a, b) = term, (n, d) = total
            total = reduce(n * b + (o == "+" ? a * d : -a * d), d * b)
        }
        return (shown, total)
    }

    /// (the sum as written, its answer) for the one plain sum in their words, or nil.
    public static func worked(_ text: String) -> (sum: String, answer: String)? {
        let t = MemoryForms.normalize(text).lowercased().pyStrip()
        guard t.contains(where: \.isNumber) else { return nil }
        var found: (Int, Int, String, (Int, Int))?
        func int(_ m: PyMatch, _ i: Int) -> Int { Int(m.group(i) ?? "") ?? 0 }
        if let m = percentRe.search(t) {
            let a = int(m, 1), b = int(m, 2)
            guard a <= limit, b <= limit else { return nil }
            found = (m.start(), m.end(), "\(a)% of \(b)", reduce(a * b, 100))
        } else if let m = partRe.search(t) {
            let v = int(m, 2), word = m.group(1) ?? ""
            found = (m.start(), m.end(), "\(word) of \(v)", reduce(v, word == "half" ? 2 : 4))
        } else if let m = foldRe.search(t) {
            let v = int(m, 2), word = m.group(1) ?? ""
            found = (m.start(), m.end(), "\(word) \(v)", (v * (word == "triple" ? 3 : 2), 1))
        } else if let m = squaredRe.search(t) {
            let v = int(m, 1)
            guard v <= limit else { return nil }
            found = (m.start(), m.end(), "\(v) squared", (v * v, 1))
        } else if let m = chainRe.search(t) {
            guard let c = chain(m.group(0) ?? "") else { return nil }
            found = (m.start(), m.end(), c.0, c.1)
        }
        guard let (start, end, shown, value) = found else { return nil }
        if digitsRe.findall(shown).contains(where: { (Int($0) ?? 0) > limit }) { return nil }
        let before = t.u16(0, start), after = t.u16(end)
        if beforeRe.found(before) || afterRe.match(after) == nil { return nil }  // part of a longer sum: not worked out
        // asked, not mentioned: a cue before it, or the sum is all they said
        let rest = (before + after).trimmingCharacters(in: CharacterSet(charactersIn: " ?.!="))
        if !rest.isEmpty && !cueRe.found(before) { return nil }
        return (shown, written(value))
    }

    /// The line for her context, or "" when their words hold no plain sum.
    public static func line(_ text: String) -> String {
        guard let found = worked(text) else { return "" }
        return "(The sum they asked, worked out for you: \(found.sum) = \(found.answer). If you answer it, this is the answer.)"
    }
}
