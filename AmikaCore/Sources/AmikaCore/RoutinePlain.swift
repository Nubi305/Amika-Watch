import Foundation

// routines, review-66's re-check (MUST B): their words made plain before the rules read them. Clock times said in words
// ("half past six", "quarter to 8", "7.30", "from 6 to 7"), and the asides that tell nothing of the routine ("while she's
// in there", "unless it rains", "since I retired", "did I mention that?"). A blind set of 60 sentences scored recall 0.57
// without it, mostly for these.

enum RoutinePlain {
    /// A tag question after what they told ("…, did I mention that?") does not make it a question.
    static let tag = PyRe(#"\s*[,.;-]\s*(?:(?:did|have|had)\s+i\s+(?:ever\s+)?(?:mention|tell|say|told|mentioned|said)[^?,.]*|you\s+know|right|remember|ok(?:ay)?|get\s+it|isn't\s+it|innit|can\s+you\s+believe\s+it)\s*\?+\s*$"#, [.i])

    private static let numbers = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
                                  "ten": 10, "eleven": 11, "twelve": 12, "fifteen": 15, "twenty": 20, "thirty": 30, "forty": 40,
                                  "forty-five": 45, "ninety": 90]
    private static let hourWord = #"(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)"#
    private static let hour = #"(\d{1,2}|"# + hourWord + #")"#
    private static func number(_ s: String?) -> Int? { s.flatMap { Int($0) ?? numbers[$0] } }

    static let dotted = PyRe(#"(?<![\d.:£$€])(\d{1,2})\.([0-5]\d)(?![\d%.]|\s*(?:k|km|kg|miles?|m|litres?|liters?)\b)"#)
    static let ish = PyRe(#"(?<=\d)\s?-?ish\b"#)
    static let oclock = PyRe(#"\b"# + hour + #"\s+o'?\s?clock\b"#)
    static let past = PyRe(#"(?<!\bfrom )\b(half|(?:a\s+)?quarter|five|ten|twenty(?:[\s-]five)?|(?:5|10|20|25)(?=\s+(?:minutes\s+)?past)|(?<=\bat )(?:5|10|20|25))\s+(?:minutes\s+)?(past|to|till)\s+"# + hour + #"\b(?!\s*(?:minutes?|mins?|hours?|people|of|[:]))"#)
    static let half = PyRe(#"\b(at|around|about|by)\s+half\s+"# + hour + #"\b"#)
    static let spoken = PyRe(#"\b"# + "(" + hourWord + #")\s+(fifteen|thirty|forty[\s-]five)\b(?!\s*(?:minutes?|mins?))"#)
    static let worded = PyRe(#"\b(at|around|about|by|until|till|from)\s+("# + hourWord + #")\b(?!\s*(?:minutes?|mins?|hours?|different|of|people|places))"#)
    static let wordedAm = PyRe(#"\b("# + hourWord + #")\s*(am|pm|a\.m\.|p\.m\.)(?!\w)"#)
    static let length = PyRe(#"\b(one|two|three|four|five|ten|fifteen|twenty|thirty|forty[\s-]five|forty|ninety)[\s-]+(minutes?|mins?|hours?)\b"#)
    /// "from 6 to 7", "6-7pm", "between 6 and 7", "6 till 7": when it starts.
    static let span = PyRe(#"\b(?:from\s+|between\s+|at\s+)?(\d{1,2}(?::\d{2})?)\s*(am|pm)?\s*(?:-|–|to|until|till|til|(?<=\bbetween\s\d{1,2}(?::\d{2})?(?:am|pm|\s)?\s?)and)\s*(?:about\s+)?(\d{1,2}(?::\d{2})?)(?:\s*(am|pm)\b|(?=\s*(?:$|,|on\b|every\b|i\b|we\b|and\b|then\b)))"#)

    static func clock(_ s: String) -> String {
        var t = dotted.sub(s) { "\($0.group(1) ?? ""):\($0.group(2) ?? "")" }
        t = ish.sub(t, "")
        t = length.sub(t) { "\(number(($0.group(1) ?? "").replacingOccurrences(of: " ", with: "-")) ?? 0) \($0.group(2) ?? "")" }
        t = past.sub(t) { m in
            let all = m.group(0) ?? ""
            guard var h = number(m.group(3)), (1...12).contains(h) else { return all }
            let w = m.group(1) ?? ""
            guard let mins = w == "half" ? 30 : w.hasSuffix("quarter") ? 15 : w.hasPrefix("twenty") && w.count > 6 ? 25 : number(w), (1...59).contains(mins) else { return all }
            let to = m.group(2) == "to" || m.group(2) == "till"
            if to { h = h == 1 ? 12 : h - 1 }
            let mm = to ? 60 - mins : mins
            return "\(h):" + (mm < 10 ? "0\(mm)" : "\(mm)")
        }
        t = half.sub(t) { m in number(m.group(2)).map { "\(m.group(1) ?? "at") \($0):30" } ?? (m.group(0) ?? "") }
        t = spoken.sub(t) { m in
            let mm = number((m.group(2) ?? "").replacingOccurrences(of: " ", with: "-")) ?? 0
            return "\(number(m.group(1)) ?? 0):\(mm)"
        }
        t = oclock.sub(t) { m in number(m.group(1)).map { "\($0):00" } ?? "" }
        t = wordedAm.sub(t) { m in "\(number(m.group(1)) ?? 0)\((m.group(2) ?? "").replacingOccurrences(of: ".", with: ""))" }
        t = worded.sub(t) { m in "\(m.group(1) ?? "at") \(number(m.group(2)) ?? 0)" }
        return span.sub(t) { m in
            guard let a = m.group(1), let b = m.group(3), let from = Double(a.split(separator: ":")[0]), let to = Double(b.split(separator: ":")[0]),
                  from <= 23, to <= 23, from >= 1 else { return m.group(0) ?? "" }
            // "11 to 1pm" starts in the morning, "6 to 7pm" in the evening
            let half = m.group(2) ?? (m.group(4).map { $0 == "pm" && from != 12 && from > to ? "am" : $0 } ?? "")
            return "at \(a)\(half) "
        }
    }

    /// "At weekends I don't rush, I get up at 9:30": what they don't do comes first, and names no day or time.
    static let dont = PyRe(#"\b(?:i|we)\s+(?:don't|do\s+not|never|hardly|rarely)\s+([^,.;\d]*),\s*(?:so\s+|but\s+)?(?=(?:i|we)\b)"#)
    /// "since I retired", "ever since my op".
    static let since = PyRe(#"\b(?:ever\s+)?since\s+(?:i|my|the|we|our|last)\b[^,\d]*?(?=\s*,|\s+(?:i|we)\b|\s*$)\s*,?"#)
    /// "while she's in there", "when it's quiet", "before anyone else is up", "unless it rains": to the end or the next comma.
    static let meanwhile = PyRe(#"\s*,?\s*\b(?:(?:while|whilst|when|before|once|as|until)\s+(?:it|it's|she|she's|he|he's|they|they're|the|everyone|everybody|anyone|anybody|nobody|no\s+one|there|there's|my|our|i|i'm|we)\b(?!\s+(?:shift|run|walk|class|swim|commute|meeting|show|news|gym)\b)|unless|except\s+when|weather\s+permitting|depending)\b[^,\d]*(?=,|$)"#)
    static let trade = PyRe(#"^\s*(?:(?:being|as)\s+(?:an?|the)\s+(?!(?:kid|child|teen\w*|student|boy|girl|joke|treat)\b)[^,\d]*?|for\s+(?:work|my\s+job|my\s+sins)|(?:my\s+)?doctor's\s+orders)\s*(?:,|(?=\b(?:i|we)\b))\s*"#)
    /// "Fencing! I do it every Monday": it is what they named.
    static let topic = PyRe(#"^\s*((?:the\s+|my\s+)?[a-z]+(?:\s+[a-z]+)?)\s*[!.,:;-]+\s*((?:i|we)\s+(?:do|have|play|go))\s+(?:it|that|this|there|to\s+it)\b"#)

    /// "My gym days are Monday and Friday", "Tuesday evenings are choir", "bedtime is 10:30", "my mornings go like this:".
    static let itsDays = PyRe(#"\bmy\s+(\w+)\s+(?:days?|nights?|evenings?|mornings?)\s+(?:is|are)\s+(?:on\s+)?(?="# + RoutineTold.dayName + ")")
    static let dayIs = PyRe(#"\b((?:"# + RoutineTold.dayName + #"|week)\s*(?:s|mornings?|evenings?|nights?|afternoons?)|"# + RoutineTold.dayName + #")\s+(?:is|are|means?)\s+(?:for\s+|always\s+)*(?="# + RoutineClause.activity.pattern.dropFirst() + ")")
    static let bedtime = PyRe(#"\b(?:my\s+|our\s+)?bed\s?time(?:\s+for\s+me)?\s+is\s+(?:always\s+|usually\s+)?(?:at\s+)?(?=\d)"#)
    static let goes = PyRe(#"\b(?:my\s+)?(morning|evening|night)s?\s+(?:go(?:es)?|run|runs|looks?|are|is)\s+(?:pretty\s+much\s+|always\s+)?(?:like\s+this|the\s+same|simple)\s*:"#)

    static func said(_ s: String) -> String {
        var t = itsDays.sub(s) { "i go to \($0.group(1) ?? "") on " }
        t = dayIs.sub(t) { m in
            let day = m.group(1) ?? ""
            return RoutineTold.oneDay.search(day)?.group(0) == day ? "every \(day) i go to " : "\(day) i go to "
        }
        return goes.sub(bedtime.sub(t, "i go to bed at ")) { "my \($0.group(1) ?? "") routine:" }
    }

    /// Whether the past or a dream in it is only an aside ("since I retired").
    static func asides(_ s: String) -> String {
        var t = said(since.sub(s, " "))
        t = dont.sub(t) { RoutineTold.recurring.found($0.group(1) ?? "") ? ($0.group(0) ?? "") : "" }
        t = trade.sub(t, "")
        t = topic.sub(t) { "\($0.group(2) ?? "") \($0.group(1) ?? "")" }
        return RoutineClause.past.found(t) || RoutineClause.unreal.found(t) ? t : meanwhile.sub(t, "")
    }
}
