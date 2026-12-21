import Foundation

// One form for the ways a value can be written, before a forgotten or fixed fact is compared with other lines
// (round 3 of memory-see, the lead's plan item 1). The Python twin is amika-brain/amika_brain/forms.py; both read the
// same table tests (Tests/AmikaCoreTests/Fixtures/forms/forms.json) and must give every row's `normalize` and `forms`.
//
// - "n:52000"  a number (number words, commas, "k", "grand", "thousand" and "million" read)
// - "t:19:30"  a clock time on the 24-hour clock
// - "t~7:30"   a time written without am or pm: it reads as 7:30 or 19:30 (`readings`)
// - "d:3-12"   a day of a month (month-day)
// - "d~3/12"   a slashed date both of whose numbers could be the month: 3-12 or 12-3 (`readings`)
// - "u:kg"     a unit after a number (its short and long spellings are one), or a currency ("u:usd")
// - "x:vegan"  a small closed table: a diet and its plain description, and everyday names for a few things
//
// The tables are closed and small on purpose (the lead's rule): a rewording outside them is the stated limit, which
// the Forget sheet says out loud.
public enum MemoryForms {
    static let unitsWords: [String: Int] = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
        "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16,
        "seventeen": 17, "eighteen": 18, "nineteen": 19,
    ]
    static let tensWords: [String: Int] = [
        "twenty": 20, "thirty": 30, "forty": 40, "fourty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80,
        "ninety": 90,
    ]
    static let ordinalWords: [String: Int] = [
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8, "ninth": 9,
        "tenth": 10, "eleventh": 11, "twelfth": 12, "thirteenth": 13, "fourteenth": 14, "fifteenth": 15,
        "sixteenth": 16, "seventeenth": 17, "eighteenth": 18, "nineteenth": 19, "twentieth": 20, "thirtieth": 30,
    ]
    static let scales: [String: Int] = ["hundred": 100, "thousand": 1000, "million": 1_000_000]
    static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    static let month = #"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?"#
        + #"|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"#

    /// Units after a number: every spelling of one unit is one token. Bare "m", "l" and "in" are left out.
    static let unitTable: [(String, String)] = [
        ("kg", "kg kgs kilo kilos kilogram kilograms kilogramme kilogrammes"),
        ("g", "g gram grams gramme grammes"),
        ("mg", "mg mgs milligram milligrams milligramme milligrammes"),
        ("mcg", "mcg microgram micrograms"),
        ("lb", "lb lbs pound pounds"),
        ("oz", "oz ounce ounces"),
        ("st", "stone stones"),
        ("km", "km kms kilometre kilometres kilometer kilometers"),
        ("mi", "mi mile miles"),
        ("cm", "cm centimetre centimetres centimeter centimeters"),
        ("mm", "mm millimetre millimetres millimeter millimeters"),
        ("metre", "metre metres meter meters"),
        ("ft", "ft foot feet"),
        ("inch", "inch inches"),
        ("ml", "ml millilitre millilitres milliliter milliliters"),
        ("litre", "litre litres liter liters"),
        ("c", "c celsius centigrade"),
        ("f", "fahrenheit"),
        ("h", "h hr hrs hour hours"),
        ("min", "min mins minute minutes"),
        ("mph", "mph"),
        ("kph", "kph kmh"),
        ("pct", "percent %"),
        ("usd", "dollar dollars buck bucks usd"),
        ("gbp", "quid gbp"),
        ("eur", "euro euros eur"),
    ]
    static let unitOf: [String: String] = {
        var out: [String: String] = [:]
        for (unit, spellings) in unitTable { for s in spellings.split(separator: " ") { out[String(s)] = unit } }
        return out
    }()
    static let currencySigns: [String: String] = ["$": "usd", "£": "gbp", "€": "eur"]

    /// A diet and its plain description (closed, small; the stated limit carries the rest).
    static let dietTable: [(String, [String])] = [
        ("vegan", ["vegan", "plant-based", "plant based", "no animal products", "no meat or dairy", "no meat and no dairy",
                   "no meat, no dairy"]),
        ("vegetarian", ["vegetarian", "veggie", "meat-free", "meat free", "no meat", "don't eat meat", "doesn't eat meat"]),
        ("pescatarian", ["pescatarian", "pescetarian", "fish but no meat", "only eats fish"]),
        ("gluten", ["gluten-free", "gluten free", "coeliac", "celiac", "no gluten", "no wheat"]),
        ("dairy", ["lactose", "dairy-free", "dairy free", "no dairy", "no milk"]),
        ("halal", ["halal", "no pork"]),
    ]
    /// Everyday names for a few things (closed, small).
    static let colloquialTable: [(String, [String])] = [
        ("tv", ["tv", "telly", "television"]),
        ("fridge", ["fridge", "refrigerator"]),
        ("bike", ["bike", "bicycle", "push bike"]),
        ("phone", ["phone", "mobile", "cellphone", "cell phone"]),
        ("flat", ["flat", "apartment"]),
        ("car", ["car", "motor", "auto"]),
        ("plane", ["plane", "airplane", "aeroplane"]),
        ("doctor", ["doctor", "doc", "gp"]),
        ("vet", ["vet", "veterinarian", "veterinary"]),
        ("medicine", ["meds", "medication", "medicine", "pills", "tablets"]),
        ("glasses", ["glasses", "specs", "spectacles"]),
        ("university", ["uni", "university"]),
        ("sneakers", ["trainers", "sneakers"]),
        ("lift", ["lift", "elevator"]),
        ("physio", ["physio", "physiotherapist", "physical therapist"]),
        ("inhaler", ["inhaler", "puffer"]),
    ]
    /// UK and US spellings of one word (closed, small; a pair whose other spelling is another word, as "tyre" and
    /// "tire" or "cheque" and "check", is left out). Read at the word level (MemoryStore.computeTerms), Swift only.
    public static let spellings: [(String, String)] = [
        ("grey", "gray"), ("colour", "color"), ("favourite", "favorite"), ("flavour", "flavor"), ("honour", "honor"),
        ("humour", "humor"), ("harbour", "harbor"), ("labour", "labor"), ("behaviour", "behavior"), ("centre", "center"),
        ("theatre", "theater"), ("fibre", "fiber"), ("jewellery", "jewelry"), ("pyjamas", "pajamas"),
        ("aluminium", "aluminum"), ("cosy", "cozy"), ("organise", "organize"), ("realise", "realize"),
        ("apologise", "apologize"), ("recognise", "recognize"), ("analyse", "analyze"), ("travelling", "traveling"),
        ("travelled", "traveled"), ("cancelled", "canceled"), ("programme", "program"), ("catalogue", "catalog"),
        ("dialogue", "dialog"), ("defence", "defense"), ("licence", "license"), ("offence", "offense"),
        ("practise", "practice"), ("plough", "plow"), ("moustache", "mustache"), ("sceptical", "skeptical"),
        ("paediatrician", "pediatrician"), ("anaemia", "anemia"), ("manoeuvre", "maneuver"), ("enrol", "enroll"),
        ("doughnut", "donut"), ("yoghurt", "yogurt"), ("ageing", "aging"), ("judgement", "judgment"), ("mum", "mom"),
    ]
    /// Abbreviations with one meaning (closed, small), read as that word.
    public static let abbreviations: [String: String] = [
        "appt": "appointment", "appts": "appointments", "bday": "birthday", "dept": "department", "govt": "government",
        "approx": "approximately", "mgr": "manager", "tues": "tuesday", "tue": "tuesday", "thurs": "thursday",
        "thu": "thursday", "weds": "wednesday", "fri": "friday", "wk": "week", "wks": "weeks", "yr": "year",
        "yrs": "years", "hosp": "hospital", "ave": "avenue", "info": "information", "anniv": "anniversary",
    ]
    /// Abbreviations with two meanings: each meaning is only a reading, so a line that has it reaches the second
    /// heading at most, never ticked (the lead, round 4).
    public static let twoMeanings: [String: [String]] = [
        "dr": ["doctor", "drive"], "st": ["street", "saint"], "wed": ["wednesday", "wedding"],
        "temp": ["temperature", "temporary"],
    ]
    static let phrases: [(String, NSRegularExpression, String)] = (dietTable + colloquialTable).flatMap { key, phrases in
        phrases.map { p in
            (p, try! NSRegularExpression(pattern: "(?<![A-Za-z])" + NSRegularExpression.escapedPattern(for: p) + "(?![A-Za-z])",
                                       options: [.caseInsensitive]), "x:" + key)
        }
    }

    // MARK: Text helpers

    /// `a + b` and `a * b`, nil past Int (a number spelled out without end).
    static func add(_ a: Int?, _ b: Int) -> Int? {
        guard let a else { return nil }
        let (sum, over) = a.addingReportingOverflow(b)
        return over ? nil : sum
    }
    static func times(_ a: Int, _ b: Int) -> Int? {
        let (product, over) = a.multipliedReportingOverflow(by: b)
        return over ? nil : product
    }

    static func rx(_ pattern: String, _ caseless: Bool = false) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: caseless ? [.caseInsensitive] : [])
    }

    /// Every match of `re` in `t`, with its groups (nil: the group took no part).
    static func matches(_ re: NSRegularExpression, _ t: String) -> [(range: NSRange, groups: [String?])] {
        let ns = t as NSString
        return re.matches(in: t, range: NSRange(location: 0, length: ns.length)).map { m in
            (m.range, (0..<m.numberOfRanges).map { i in m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i)) })
        }
    }

    /// `t` with every match of `re` replaced by what `with` makes of its groups.
    static func sub(_ re: NSRegularExpression, _ t: String, _ with: ([String?]) -> String) -> String {
        let ns = t as NSString
        var out = "", at = 0
        for m in re.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: at, length: m.range.location - at))
            out += with((0..<m.numberOfRanges).map { i in m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i)) })
            at = m.range.location + m.range.length
        }
        return out + ns.substring(from: at)
    }

    /// Curly quotes and long dashes as plain ones.
    static func straight(_ text: String) -> String {
        var t = text
        for (a, b) in [("\u{2018}", "'"), ("\u{2019}", "'"), ("\u{201C}", "\""), ("\u{201D}", "\""), ("\u{2013}", "-"), ("\u{2014}", "-")] {
            t = t.replacingOccurrences(of: a, with: b)
        }
        return t
    }

    /// A written number ("7.50", "052") in one form ("7.5", "52"), times 10 to the `zeros` ("1.5", 3: "1500").
    public static func canonNumber(_ digits: String, _ zeros: Int = 0) -> String {
        let parts = digits.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        var whole = String(parts[0]), frac = parts.count > 1 ? String(parts[1]) : ""
        frac += String(repeating: "0", count: zeros)
        whole += frac.prefix(zeros)
        frac = String(frac.dropFirst(zeros))
        whole = String(whole.drop { $0 == "0" })
        if whole.isEmpty { whole = "0" }
        while frac.hasSuffix("0") { frac.removeLast() }
        return whole + (frac.isEmpty ? "" : "." + frac)
    }

    static let letters = rx("[A-Za-z]+")
    static let secondBefore = rx(#"(?:\bthe |"# + month + #" )$"#)

    /// Number words as digits: "thirty-eight" 38, "two hundred and five" 205, "a dozen" 12, "the twenty-first" 21th.
    static func wordsToDigits(_ text: String) -> String {
        // as Python's re.split(r"([A-Za-z]+)"): even pieces are between words, odd pieces are words
        let ns = text as NSString
        var pieces: [String] = [], at = 0
        for m in letters.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            pieces.append(ns.substring(with: NSRange(location: at, length: m.range.location - at)))
            pieces.append(ns.substring(with: m.range))
            at = m.range.location + m.range.length
        }
        pieces.append(ns.substring(from: at))
        let n = pieces.count
        func isNumberWord(_ w: String) -> Bool {
            unitsWords[w] != nil || tensWords[w] != nil || scales[w] != nil || ordinalWords[w] != nil
        }
        var out = "", i = 0
        while i < n {
            let piece = pieces[i]
            if i % 2 == 0 { out += piece; i += 1; continue }
            let w = piece.lowercased()
            let aScale = w == "a" && i + 2 < n && pieces[i + 1] == " "
                && ["hundred", "thousand", "million", "dozen"].contains(pieces[i + 2].lowercased())
            let starts = unitsWords[w] != nil || tensWords[w] != nil || ordinalWords[w] != nil || aScale
            if w == "dozen" || (w == "a" && starts && pieces[i + 2].lowercased() == "dozen") {
                let j = w == "dozen" ? i : i + 2
                out += "12"
                i = j + 1
                continue
            }
            if w == "second" {
                let before = pieces[max(0, i - 2)..<i].joined().lowercased()
                if secondBefore.firstMatch(in: before, range: NSRange(location: 0, length: (before as NSString).length)) == nil {
                    out += piece; i += 1; continue
                }
            }
            if !starts { out += piece; i += 1; continue }
            var total = 0, current = 0, last = "", ordinal = false, used = false, j = i, end = i
            while j < n {
                let word = pieces[j].lowercased()
                var kind = ""
                if word == "a" && !used { kind = "a" }
                else if unitsWords[word] != nil { kind = "unit" }
                else if tensWords[word] != nil { kind = "ten" }
                else if scales[word] != nil { kind = "scale" }
                else if ordinalWords[word] != nil { kind = "ord" }
                if kind.isEmpty { break }
                if kind == "unit", last == "unit" || last == "ten", !(last == "ten" && unitsWords[word]! < 10) { break }
                if kind == "ten", last == "unit" || last == "ten" { break }
                if kind == "ord", last == "unit" || (last == "ten" && ordinalWords[word]! >= 10) { break }
                // A run past Int ("hundred" ten times over, in any stored turn) ends the number at the word before,
                // where `*` and `+` trapped on every Forget that read the turn (crash-audit item 4).
                var nextTotal: Int? = total, nextCurrent: Int? = current
                switch kind {
                case "a": nextCurrent = 1
                case "unit": nextCurrent = Self.add(current, unitsWords[word] ?? 0)
                case "ten": nextCurrent = Self.add(current, tensWords[word] ?? 0)
                case "ord": nextCurrent = Self.add(current, ordinalWords[word] ?? 0)
                default:
                    let scale = scales[word] ?? 1
                    if scale == 100 { nextCurrent = Self.times(current == 0 ? 1 : current, 100) } else {
                        nextTotal = Self.times(current == 0 ? 1 : current, scale).flatMap { Self.add(total, $0) }
                        nextCurrent = 0
                    }
                }
                guard let newTotal = nextTotal, let newCurrent = nextCurrent else { break }
                total = newTotal
                current = newCurrent
                if kind == "ord" { ordinal = true }
                used = used || kind != "a"
                last = kind
                end = j
                if ordinal { break }
                if j + 2 < n, pieces[j + 1] == " " || pieces[j + 1] == "-", !pieces[j + 2].isEmpty {
                    let next = pieces[j + 2].lowercased()
                    if next == "and", kind == "scale", j + 4 < n, pieces[j + 3] == " ",
                       unitsWords[pieces[j + 4].lowercased()] != nil || tensWords[pieces[j + 4].lowercased()] != nil {
                        j += 4
                        continue
                    }
                    if isNumberWord(next) { j += 2; continue }
                }
                break
            }
            // The sum is checked too (the Fable review of crash-proof, M1): two halves each within Int need not add up
            // within it. Past Int the words stay as they were said.
            guard used, let whole = Self.add(total, current) else { out += piece; i += 1; continue }
            out += String(whole) + (ordinal ? "th" : "")
            i = end + 1
        }
        return out
    }

    static let year = rx(#"^(?:19|20)\d\d$"#)
    static let singles = rx(#"(?<!\d)(?<!\d[.,:/-])\d(?:[ -]\d){2,}(?!\d|[.,:/-]\d)"#)
    static let groups = rx(#"(?<!\d)(?<!\d[.,:/-])\d{2,5}(?: \d{2,5}){2,}(?!\d|[.,:/-]\d)"#)
    static let partsWithCents = rx(#"\b(\d+) (dollars?|bucks?|euros?) (?:and )?(\d{2}) cents?\b"#, true)
    static let partsBare = rx(#"\b(\d+) (dollars?|bucks?|euros?) (?:and )?(\d{2})\b(?! ?(?:[A-Za-z%]|\d))"#, true)
    static let centsAfter = rx(#"\b(\d+)(?: cents?\b|\u00a2)"#, true)
    static let penceAfter = rx(#"\b(\d+)(?:p| pence)\b(?!\.?m\b)"#, true)
    static let halfDozen = rx(#"\bhalf a dozen\b"#, true)
    static let halfScale = rx(#"\bhalf an? (million|thousand|grand)\b"#, true)
    static let quarterScale = rx(#"\ba quarter of an? (million|thousand)\b"#, true)
    static let andHalf = rx(#"\b(\d+) and an? half\b"#, true)
    static let andQuarter = rx(#"\b(\d+) and a quarter\b"#, true)
    static let andThreeQuarters = rx(#"\b(\d+) and 3 quarters\b"#, true)

    /// A count of cents or pence as the whole unit ("50": "0.5", "105": "1.05"), on the digits as text.
    static func cents(_ n: String) -> String {
        let padded = String(repeating: "0", count: max(0, 3 - n.count)) + n
        return canonNumber(String(padded.dropLast(2)) + "." + String(padded.suffix(2)))
    }

    /// Digits said one at a time ("3 8 1 7", "3-8-1-7") as one number; a phone-style run of groups ("0770 900 123",
    /// seven digits or more, not all years) as one number too.
    static func codes(_ t: String) -> String {
        let joined = sub(singles, t) { ($0[0] ?? "").filter { $0 != " " && $0 != "-" } }
        return sub(groups, joined) { g in
            let whole = g[0] ?? "", parts = whole.split(separator: " ").map(String.init)
            let years = parts.allSatisfy { $0.count == 4 && year.firstMatch(in: $0, range: NSRange(location: 0, length: ($0 as NSString).length)) != nil }
            if parts.reduce(0, { $0 + $1.count }) < 7 || years { return whole }
            return parts.joined()
        }
    }

    /// Money written in parts ("5 dollars 50", "5 dollars and 50 cents") as one amount; cents and pence as the whole
    /// unit ("50 cents": 0.5 dollars, "50p": 0.5 quid). Pounds with pence stay as written: "pounds" is a weight too.
    static func money(_ t: String) -> String {
        let low = t.lowercased()
        guard ["dollar", "buck", "euro", "cent", "\u{00A2}", "p"].contains(where: { low.contains($0) }) else { return t }
        var t = sub(partsWithCents, t) { "\($0[1] ?? "").\($0[3] ?? "") \($0[2] ?? "")" }
        t = sub(partsBare, t) { "\($0[1] ?? "").\($0[3] ?? "") \($0[2] ?? "")" }
        t = sub(centsAfter, t) { cents($0[1] ?? "0") + " dollars" }
        return sub(penceAfter, t) { cents($0[1] ?? "0") + " quid" }
    }

    /// Before number words are read: fraction signs, and half or a quarter of a scale ("half a million": 0.5 million).
    static func halves(_ text: String) -> String {
        var t = text
        let low = t.lowercased()
        guard low.contains("half") || low.contains("quarter") || t.contains(where: { "\u{00BD}\u{00BC}\u{00BE}".contains($0) })
        else { return t }
        for (sign, frac) in [("\u{00BD}", "5"), ("\u{00BC}", "25"), ("\u{00BE}", "75")] where t.contains(sign) {
            t = sub(rx("(\\d)" + sign), t) { ($0[1] ?? "") + "." + frac }
            t = t.replacingOccurrences(of: sign, with: "0." + frac)
        }
        t = sub(halfDozen, t) { _ in "6" }
        t = sub(halfScale, t) { "0.5 " + ($0[1] ?? "") }
        return sub(quarterScale, t) { "0.25 " + ($0[1] ?? "") }
    }

    /// After number words are read: "2 and a half" 2.5, "2 and a quarter" 2.25, "2 and 3 quarters" 2.75.
    static func andAHalf(_ text: String) -> String {
        guard text.range(of: " and ", options: .caseInsensitive) != nil else { return text }
        var t = sub(andHalf, text) { ($0[1] ?? "") + ".5" }
        t = sub(andQuarter, t) { ($0[1] ?? "") + ".25" }
        return sub(andThreeQuarters, t) { ($0[1] ?? "") + ".75" }
    }

    static let commas = rx(#"(?<![\d,])(\d{1,3})((?:,\d{3})+)(?![\d,])"#)
    static let scaled = rx(#"\b(\d+(?:\.\d+)?) ?(k|grand|thousand|million)\b"#, true)
    static let glued = rx(#"(\d)(?!(?:st|nd|rd|th)\b)([A-Za-z])"#)

    /// The text with every number written as digits (case and the other words as they were).
    public static func normalize(_ text: String) -> String {
        func uncomma(_ t: String) -> String { sub(commas, t) { ($0[1] ?? "") + ($0[2] ?? "").replacingOccurrences(of: ",", with: "") } }
        var t = halves(straight(text))
        if t.contains(where: \.isNumber) { t = uncomma(t) }
        t = wordsToDigits(t)
        guard t.contains(where: \.isNumber) else { return t }
        t = uncomma(t)
        t = money(codes(andAHalf(t)))
        t = sub(scaled, t) { g in
            let zeros = ["k": 3, "grand": 3, "thousand": 3, "million": 6][(g[2] ?? "").lowercased()] ?? 0
            return canonNumber(g[1] ?? "0", zeros)
        }
        t = sub(glued, t) { ($0[1] ?? "") + " " + ($0[2] ?? "") }
        return t
    }

    static let ampm = #"\s*(a\.?m\.?|p\.?m\.?)(?![A-Za-z])"#
    static let parts = "(morning|afternoon|evening|night)"
    static let timePatterns: [(NSRegularExpression, String)] = [
        (rx(#"\b(\d{1,2})[:.](\d{2})"# + ampm, true), "hm_ampm"),
        (rx(#"\b(\d{1,2}) (\d{2})"# + ampm, true), "hm_ampm"),
        (rx(#"\bhalf past (\d{1,2})"# + ampm, true), "half_ampm"),
        (rx(#"\bquarter past (\d{1,2})"# + ampm, true), "qpast_ampm"),
        (rx(#"\bquarter to (\d{1,2})"# + ampm, true), "qto_ampm"),
        (rx(#"\b(\d{1,2})(?: o'?clock)?"# + ampm, true), "h_ampm"),
        (rx(#"\b(\d{1,2})[:.](\d{2}) in the "# + parts + #"\b"#, true), "hm_part"),
        (rx(#"\bhalf past (\d{1,2}) in the "# + parts + #"\b"#, true), "half_part"),
        (rx(#"\bquarter past (\d{1,2}) in the "# + parts + #"\b"#, true), "qpast_part"),
        (rx(#"\bquarter to (\d{1,2}) in the "# + parts + #"\b"#, true), "qto_part"),
        (rx(#"\b(\d{1,2})(?: o'?clock)? in the "# + parts + #"\b"#, true), "h_part"),
        (rx(#"\b(\d{1,2})(?: o'?clock)? at (night)\b"#, true), "h_part"),
        (rx(#"(?<![$£€\d.:])\b(\d{1,2}):(\d{2})\b(?![.:/]\d)"#, true), "hm"),
        (rx(#"\bat (\d{1,2})\.(\d{2})\b(?![.:/]\d)"#, true), "at_hm"),
        (rx(#"\bhalf past (\d{1,2})\b"#, true), "half"),
        (rx(#"\bquarter past (\d{1,2})\b"#, true), "qpast"),
        (rx(#"\bquarter to (\d{1,2})\b"#, true), "qto"),
        (rx(#"\b(\d{1,2}) o'?clock\b"#, true), "h"),
        (rx(#"\bat (\d{1,2}) (\d{2})\b(?![.:/]\d)"#, true), "at_hm"),
        (rx(#"\bnoon\b|\bmidday\b"#, true), "noon"),
        (rx(#"\bmidnight\b"#, true), "midnight"),
    ]
    static let datePatterns: [(NSRegularExpression, String)] = [
        (rx(#"\b(\d{4})-(\d{1,2})-(\d{1,2})\b"#), "iso"),
        (rx(#"\b"# + month + #"\.? (?:the )?(\d{1,2})(?:st|nd|rd|th)?\b"#, true), "md"),
        (rx(#"\b(?:the )?(\d{1,2})(?:st|nd|rd|th)? (?:of )?"# + month + #"\b"#, true), "dm"),
        (rx(#"\b(\d{1,2})/(\d{1,2})(?:/(\d{2}|\d{4}))?\b"#), "slash"),
    ]
    static let currencyBefore = rx(#"([$£€]) ?(\d+(?:\.\d+)?)\b"#)
    static let unitAfter = rx(#"(\d)(?: |-)?(?:°|degrees? )?(%|[A-Za-z]+)(?![A-Za-z])"#)
    static let number = rx(#"(?<![\d.])(\d+(?:\.\d+)?)(?:st|nd|rd|th)?(?![\d])"#)

    static func hour(_ h: Int, _ ampm: String) -> Int {
        let pm = ampm.lowercased().hasPrefix("p")
        if h == 12 { return pm ? 12 : 0 }
        return pm ? h + 12 : h
    }

    static func partHour(_ h: Int, _ part: String) -> Int {
        let p = part.lowercased()
        let later = p == "afternoon" || p == "evening" || (p == "night" && h != 12 && h >= 6)
        if h == 12 { return p == "night" ? 0 : 12 }
        return later && h < 12 ? h + 12 : h
    }

    static func clock(_ h: Int, _ m: Int, ambiguous: Bool, written: String = "") -> String? {
        guard (0...23).contains(h), (0...59).contains(m) else { return nil }
        let mm = m < 10 ? "0\(m)" : "\(m)"
        if ambiguous, (1...12).contains(h), !written.hasPrefix("0") { return "t~\(h):\(mm)" }
        return "t:\(h):\(mm)"
    }

    /// The plain tokens an ambiguous one may mean ("t~7:30": t:7:30 and t:19:30); a plain token is its own reading.
    public static func readings(_ token: String) -> [String] {
        if token.hasPrefix("t~") {
            let p = token.dropFirst(2).split(separator: ":")
            let h = Int(p[0]) ?? 0, m = String(p[1])
            if h == 12 { return ["t:0:\(m)", "t:12:\(m)"] }
            return ["t:\(h):\(m)", "t:\(h + 12):\(m)"]
        }
        if token.hasPrefix("d~") {
            let p = token.dropFirst(2).split(separator: "/")
            let a = Int(p[0]) ?? 0, b = Int(p[1]) ?? 0
            return ["d:\(a)-\(b)", "d:\(b)-\(a)"]
        }
        return [token]
    }

    static func monthNumber(_ name: String) -> Int { (months.firstIndex(of: String(name.lowercased().prefix(3))) ?? 0) + 1 }

    static func validDay(_ month: Int, _ day: Int) -> Bool {
        guard (1...12).contains(month) else { return false }
        return (1...(month == 2 ? 29 : [4, 6, 9, 11].contains(month) ? 30 : 31)).contains(day)
    }

    /// The value tokens `text` holds, sorted, each once (the header above).
    public static func forms(_ text: String) -> [String] { Array(Set(spans(text).found.map(\.token))).sorted() }

    /// The text with numbers as digits, and each value token it holds with where it is written in that text.
    static func spans(_ text: String) -> (norm: String, found: [(token: String, range: NSRange)]) {
        let t = normalize(text)
        var found: [(token: String, range: NSRange)] = []
        let low = t.lowercased()
        let digits = t.contains(where: \.isNumber)
        var taken = [Bool](repeating: false, count: (t as NSString).length)
        func free(_ r: NSRange) -> Bool { !taken[r.location..<(r.location + r.length)].contains(true) }
        func take(_ r: NSRange) { for k in r.location..<(r.location + r.length) { taken[k] = true } }
        func int(_ s: String?) -> Int { Int(s ?? "") ?? 0 }

        for (pattern, kind) in datePatterns where digits && mayHold(kind, low) {
            for (range, g) in matches(pattern, t) where free(range) {
                var token: String?
                switch kind {
                case "iso":
                    let (mo, d) = (int(g[2]), int(g[3]))
                    token = validDay(mo, d) ? "d:\(mo)-\(d)" : nil
                case "md":
                    if g[1] == "may" || g[1] == "march" { continue }  // "you may 2", "we march 5": the verbs, in lower case
                    let (mo, d) = (monthNumber(g[1] ?? ""), int(g[2]))
                    token = validDay(mo, d) ? "d:\(mo)-\(d)" : nil
                case "dm":
                    let (mo, d) = (monthNumber(g[2] ?? ""), int(g[1]))
                    token = validDay(mo, d) ? "d:\(mo)-\(d)" : nil
                default:
                    let (a, b) = (int(g[1]), int(g[2]))
                    if a == b && validDay(a, b) { token = "d:\(a)-\(b)" }
                    else if a <= 12 && b <= 12 && validDay(a, b) && validDay(b, a) { token = "d~\(a)/\(b)" }
                    else if a <= 12 && validDay(a, b) { token = "d:\(a)-\(b)" }
                    else if b <= 12 && validDay(b, a) { token = "d:\(b)-\(a)" }
                }
                guard let token else { continue }
                found.append((token, range))
                take(range)
                if kind == "iso" || kind == "slash", let year = g[kind == "iso" ? 1 : 3] { found.append(("n:" + canonNumber(year), range)) }
            }
        }
        let named = low.contains("noon") || low.contains("midnight") || low.contains("midday")
        for (pattern, kind) in timePatterns where (digits && mayHold(kind, low)) || ((kind == "noon" || kind == "midnight") && named) {
            for (range, g) in matches(pattern, t) where free(range) {
                var token: String?
                switch kind {
                case "hm_ampm":
                    let h = int(g[1])
                    token = (1...12).contains(h) ? clock(hour(h, g[3] ?? ""), int(g[2]), ambiguous: false) : nil
                case "half_ampm", "qpast_ampm", "qto_ampm", "h_ampm":
                    let h = int(g[1])
                    if (1...12).contains(h) {
                        let minute = ["half_ampm": 30, "qpast_ampm": 15, "qto_ampm": 45, "h_ampm": 0][kind]!
                        let hr = kind != "qto_ampm" ? hour(h, g[2] ?? "") : (hour(h, g[2] ?? "") + 23) % 24
                        token = clock(hr, minute, ambiguous: false)
                    }
                case "hm_part":
                    let h = int(g[1])
                    token = (1...12).contains(h) ? clock(partHour(h, g[3] ?? ""), int(g[2]), ambiguous: false) : nil
                case "half_part", "qpast_part", "qto_part":
                    let h = int(g[1])
                    if (1...12).contains(h) {
                        let minute = ["half_part": 30, "qpast_part": 15, "qto_part": 45][kind]!
                        let hr = partHour(h, g[2] ?? "")
                        token = clock(kind == "qto_part" ? (hr + 23) % 24 : hr, minute, ambiguous: false)
                    }
                case "h_part":
                    let h = int(g[1])
                    token = (1...12).contains(h) ? clock(partHour(h, g[2] ?? ""), 0, ambiguous: false) : nil
                case "hm", "at_hm":
                    token = clock(int(g[1]), int(g[2]), ambiguous: true, written: g[1] ?? "")
                case "half", "qpast", "qto", "h":
                    let h = int(g[1])
                    if (1...12).contains(h) {
                        let minute = ["half": 30, "qpast": 15, "qto": 45, "h": 0][kind]!
                        token = clock(kind != "qto" ? h : (h == 1 ? 12 : h - 1), minute, ambiguous: true)
                    }
                case "noon": token = "t:12:00"
                default: token = "t:0:00"
                }
                guard let token else { continue }
                found.append((token, range))
                take(range)
            }
        }
        if !digits { return (t, found + phraseSpans(t, low)) }
        let signs = low.contains("$") || low.contains("£") || low.contains("€")
        for (range, g) in signs ? matches(currencyBefore, t) : [] where free(range) {
            found.append(("u:" + currencySigns[g[1] ?? ""]!, NSRange(location: range.location, length: 1)))
        }
        let unitRanges = unitAfter.matches(in: t, range: NSRange(location: 0, length: (t as NSString).length)).map { $0.range(at: 2) }
        for ((range, g), unitRange) in zip(matches(unitAfter, t), unitRanges) where !taken[range.location] {
            let word = (g[2] ?? "").lowercased()
            var unit = unitOf[word]
            let ns = t as NSString, after = range.location + range.length
            if word == "per", after + 5 <= ns.length, ns.substring(with: NSRange(location: after, length: 5)).lowercased() == " cent" { unit = "pct" }
            if let unit { found.append(("u:" + unit, unitRange)) }
        }
        for (range, g) in matches(number, t) where !taken[range.location] { found.append(("n:" + canonNumber(g[1] ?? "0"), range)) }
        return (t, found + phraseSpans(t, low))
    }

    /// Whether a text (in lower case) may hold a time or date of this kind: a quick look for the words its pattern
    /// needs, so most lines run few patterns (one Forget reads every line she holds).
    static func mayHold(_ kind: String, _ low: String) -> Bool {
        func any(_ xs: [String]) -> Bool { xs.contains { low.contains($0) } }
        switch kind {
        case "iso": return low.contains("-")
        case "slash": return low.contains("/")
        case "md", "dm": return months.contains { low.contains($0) }
        case "hm_ampm", "half_ampm", "qpast_ampm", "qto_ampm", "h_ampm": return any(["am", "pm", "a.m", "p.m"])
        case "hm_part", "half_part", "qpast_part", "qto_part", "h_part": return any(["morning", "afternoon", "evening", "night"])
        case "hm": return low.contains(":")
        case "at_hm": return low.contains("at ")
        case "half", "qpast", "qto": return any(["half past", "quarter"])
        case "h": return low.contains("clock")
        default: return true
        }
    }

    /// The table phrases `t` holds (`low`: it in lower case, to look first without a pattern).
    static func phraseSpans(_ t: String, _ low: String) -> [(token: String, range: NSRange)] {
        var found: [(token: String, range: NSRange)] = []
        for (raw, re, token) in phrases where low.contains(raw) {
            for m in re.matches(in: t, range: NSRange(location: 0, length: (t as NSString).length)) { found.append((token, m.range)) }
        }
        return found
    }
}
