import Foundation

/// Her persona as a prompt (amika-brain persona.py `Persona`), read from the same files amika-brain ships
/// (amika-brain/amika_brain/persona/), bundled in the app as data and never retyped: persona.md, format.md,
/// scenes.json, examples.json and now.md.
public final class BrainPersona: @unchecked Sendable {
    public let character: String
    public let format: String
    public let examples: [(String, String)]
    public let nowTemplate: String
    let periods: [(String, Int, Int)]
    let mood: String
    let today: [String: [String]]
    let scene: [String: String]
    /// What her day holds as things, by slot (scenes.json `things`, round H): the day rule's closed list.
    let things: [String: [String]]
    /// The scenes file as read (the day rule and the recall of names read its words: `scenesText`).
    let scenesText: String
    /// His name in her prompt ("" when none is set); a name he states fills it (`BrainSession.userName`).
    public var userName: String
    public var city: String

    public enum Failure: Error, Equatable { case missing(String), malformed(String) }

    /// The persona the app carries: project.yml copies amika-brain's `persona/` into its resources as "persona".
    public static func bundled(_ bundle: Bundle = .main, userName: String = "", city: String = "") throws -> BrainPersona {
        guard let folder = bundle.url(forResource: "persona", withExtension: nil) else { throw Failure.missing("persona") }
        return try BrainPersona(folder: folder, userName: userName, city: city)
    }

    /// The persona files in `folder`: persona.md, format.md, scenes.json, and optionally examples.json and now.md.
    public init(folder: URL, userName: String = "", city: String = "") throws {
        func read(_ name: String) throws -> String {
            guard let text = try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8) else { throw Failure.missing(name) }
            return text
        }
        func optional(_ name: String) -> String? { try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8) }
        character = try read("persona.md").pyStrip()
        format = try read("format.md").pyStrip()
        let scenesRaw = try read("scenes.json")
        guard let scenes = try? JSONSerialization.jsonObject(with: Data(scenesRaw.utf8)) as? [String: Any] else { throw Failure.malformed("scenes.json") }
        for needed in ["periods", "today", "scene", "mood"] where scenes[needed] == nil { throw Failure.malformed("scenes.json has no \(needed)") }
        guard let periodMap = scenes["periods"] as? [String: [Int]], let mood = scenes["mood"] as? String,
              let today = scenes["today"] as? [String: [String]], let scene = scenes["scene"] as? [String: String] else {
            throw Failure.malformed("scenes.json")
        }
        // the file's order (Python's dict order): the first period that holds an hour wins
        let order = BrainPersona.keyOrder(scenesRaw, of: "periods")
        periods = periodMap.compactMap { name, range in range.count == 2 ? (name, range[0], range[1]) : nil }
            .sorted { (order[$0.0] ?? Int.max, $0.0) < (order[$1.0] ?? Int.max, $1.0) }
        (self.mood, self.today, self.scene, scenesText) = (mood, today, scene, scenesRaw)
        things = scenes["things"] as? [String: [String]] ?? [:]
        if let raw = optional("examples.json") {
            guard let rows = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [[String]],
                  rows.allSatisfy({ $0.count == 2 && $0.allSatisfy { !$0.pyStrip().isEmpty } }) else {
                throw Failure.malformed("examples.json must be a list of [his words, her reply] pairs")
            }
            examples = rows.map { ($0[0].pyStrip(), $0[1].pyStrip()) }
        } else {
            examples = []
        }
        nowTemplate = optional("now.md")?.pyStrip() ?? ""
        self.userName = BrainPersona.plainName(userName)
        self.city = BrainPersona.plainName(city)
    }

    /// The persona AmikaCore's test bundle and the app carry: `Persona/` beside the code that reads it.
    static func keyOrder(_ json: String, of object: String) -> [String: Int] {
        guard let start = json.range(of: "\"\(object)\"") else { return [:] }
        let rest = String(json[start.upperBound...])
        guard let open = rest.firstIndex(of: "{"), let close = rest.firstIndex(of: "}") else { return [:] }
        let inner = String(rest[open..<close])
        var order: [String: Int] = [:]
        for (i, m) in PyRe(#""([^"]+)"\s*:"#).finditer(inner).enumerated() where order[m.group(1)!] == nil { order[m.group(1)!] = i }
        return order
    }

    /// A name that goes into her prompt: letters, digits, spaces and a few marks, 40 characters at most.
    public static func plainName(_ name: String) -> String {
        let spaced = PyRe(#"\s"#).sub(name, " ")
        return PyRe(#"[^\w .'\-]"#).sub(spaced, "").pySplit().joined(separator: " ").pyPrefix(40)
    }

    /// `{user_name}` and `{city}` filled in; with no name, he is "the person you talk to".
    func fill(_ text: String, userName given: String? = nil) -> String {
        let plain = BrainPersona.plainName(given ?? "")
        let name = plain.isEmpty ? userName : plain
        var t = text
        if name.isEmpty {
            t = PyRe(#"(^|[.!?]\s+|\n\s*)\{user_name\}"#).sub(t) { ($0.group(1) ?? "") + "The person you talk to" }
        }
        return t.replacingOccurrences(of: "{user_name}", with: name.isEmpty ? BrainRules.noName : name, options: .literal)
            .replacingOccurrences(of: "{city}", with: city.isEmpty ? "his city" : city, options: .literal)
    }

    func period(_ now: BrainClock) -> String {
        for (name, start, end) in periods where (start <= now.hour && now.hour < end) || (start <= now.hour + 24 && now.hour + 24 < end) {
            return name
        }
        return "night"
    }

    func slot(_ now: BrainClock) -> String { "\(now.weekday >= 5 ? "weekend" : "weekday")/\(period(now))" }

    func todayLine(_ now: BrainClock) -> String {
        let options = today[slot(now)] ?? [""]
        return options[now.ordinal % max(1, options.count)]
    }

    /// Her day so far and where she is (persona.py `moment`).
    func moment(_ now: BrainClock, mood withMood: Bool = true) -> String {
        let key = slot(now), clock = "It is \(now.dayName), \(now.hhmm)."
        return withMood ? "\(clock) \(mood)\n\(todayLine(now)) \(scene[key] ?? "")" : "\(clock) \(todayLine(now)) \(scene[key] ?? "")"
    }

    /// Her character and her reply format: the same text on every turn.
    public func stablePrompt() -> String {
        fill(character + "\n\n[THESE MONTHS]\n" + mood + "\n\n" + format)
    }

    /// What changes from turn to turn, in front of his newest message (persona.py `now_block`).
    public func nowBlock(_ now: BrainClock, context: String = "", uptoClock: Bool = false, clockNow: Bool = false) -> String {
        guard !nowTemplate.isEmpty else {
            var parts = ["[Context for this moment; you simply know it, he did not say it]", moment(now, mood: false)]
            if !context.pyStrip().isEmpty { parts.append(context.pyStrip()) }
            parts.append("[End of context]")
            return fill(parts.joined(separator: "\n"))
        }
        let key = slot(now)
        var template = nowTemplate
        if uptoClock {
            let lines = BrainPersona.pyLines(template)
            let atClock = lines.firstIndex { $0.pyHas("{clock") } ?? 0
            template = lines.prefix(atClock).joined(separator: "\n")
        }
        var filled = fill(template)
        var said: BrainClock?, lean = "", splitTime: BrainClock?, settled = "", fresh = ""
        if filled.pyHas("{context_lean}") { (said, lean) = BrainContext.lean(context) }
        if filled.pyHas("{context_settled}") || filled.pyHas("{context_fresh}") { (splitTime, settled, fresh) = BrainContext.split(context) }
        let at = clockNow ? now : (said ?? splitTime ?? now)
        for (name, value) in [("{clock}", "It is \(now.dayName), \(now.hhmm)."), ("{clock_short}", "\(at.dayName) \(at.hhmm)."),
                              ("{today}", fill(todayLine(now))), ("{scene}", fill(scene[key] ?? ""))] {
            filled = filled.replacingOccurrences(of: name, with: value, options: .literal)
        }
        filled = filled.replacingOccurrences(of: "{context_lean}", with: lean, options: .literal).replacingOccurrences(of: "{context_settled}", with: settled, options: .literal)
            .replacingOccurrences(of: "{context_fresh}", with: fresh, options: .literal).replacingOccurrences(of: "{context}", with: context.pyStrip(), options: .literal)
        return BrainPersona.pyLines(filled).filter { !$0.pyStrip().isEmpty }.map { $0.pyRStrip() }.joined(separator: "\n")
    }

    /// Python's `str.splitlines()` for the line breaks a text file holds.
    static func pyLines(_ text: String) -> [String] {
        var lines: [String] = [], line = String.UnicodeScalarView()
        var scalars = Array(text.unicodeScalars)[...]
        while let s = scalars.first {
            scalars = scalars.dropFirst()
            switch s.value {
            case 0x0D:
                if scalars.first == "\n" { scalars = scalars.dropFirst() }
                lines.append(String(line)); line = String.UnicodeScalarView()
            case 0x0A, 0x0B, 0x0C, 0x1C, 0x1D, 0x1E, 0x85, 0x2028, 0x2029:
                lines.append(String(line)); line = String.UnicodeScalarView()
            default:
                line.append(s)
            }
        }
        if !line.isEmpty { lines.append(String(line)) }
        return lines
    }

    /// Her words in her persona, for the rules that read them (`_persona_texts`): her character, her scenes (as
    /// Python's `json.dumps(..., ensure_ascii=False)` writes them would read for capitalised words), his name, his city.
    func texts() -> [String] { [character, scenesText, userName, city] }

    /// The sections of her persona by heading ("[WHO YOU ARE]"...), as persona.py `simple` and story_care read them.
    func sections() -> [String: String] {
        var found: [String: String] = [:]
        for m in PyRe(#"^\[([A-Z' ]+)\]\n(.*?)(?=^\[[A-Z' ]+\]\n|\z)"#, [.s, .m]).finditer(character) { found[m.group(1)!] = m.group(2)! }
        return found
    }

    /// The scenes' words for one slot (day_care `day_words` reads every option of the slot and its scene).
    /// Her day's things for `now` (scenes.json `things`, round H); nil when the scene has none.
    func slotThings(_ now: BrainClock) -> [String]? {
        things["\(now.weekday >= 5 ? "weekend" : "weekday")/\(periodOrEmpty(now))"]
    }

    func slotTexts(_ now: BrainClock) -> [String] {
        let key = "\(now.weekday >= 5 ? "weekend" : "weekday")/\(periodOrEmpty(now))"
        return (today[key] ?? []) + [scene[key] ?? ""]
    }

    func periodOrEmpty(_ now: BrainClock) -> String {
        for (name, start, end) in periods where (start <= now.hour && now.hour < end) || (start <= now.hour + 24 && now.hour + 24 < end) {
            return name
        }
        return ""
    }
}

/// The Bridge's context line as her prompt gives it (persona.py `lean_context`, `split_context`): fewer tokens, and
/// the parts that stay the same between Talks apart from those that change.
public enum BrainContext {
    static func sentence(_ parts: [String]) -> String {
        let first = parts.joined(separator: "; ")
        guard let head = first.unicodeScalars.first else { return "" }
        return String(head).uppercased() + String(String.UnicodeScalarView(first.unicodeScalars.dropFirst())) + "."
    }

    static func splitOutsideQuotes(_ inner: String) -> [String] {
        var parts: [String] = [], current = String.UnicodeScalarView(), quoted = false
        var chars = Array(inner.unicodeScalars)[...]
        while let ch = chars.first {
            if ch == "\"" {
                quoted.toggle()
                current.append(ch)
                chars = chars.dropFirst()
            } else if !quoted && ch == ";" && chars.dropFirst().first == " " {
                parts.append(String(current))
                current = String.UnicodeScalarView()
                chars = chars.dropFirst(2)
            } else {
                current.append(ch)
                chars = chars.dropFirst()
            }
        }
        parts.append(String(current))
        return parts
    }

    static func leanParts(_ context: String) -> (BrainClock?, [String], String, [String])? {
        let lines = BrainPersona.pyLines(context.pyStrip())
        guard let first = lines.first, first.pyStartsWith("[Context: "), first.pyHas("]") else { return nil }
        let afterLabel = first.pyDropFirst("[Context: ".pyLen)
        let label = afterLabel as NSString, close = label.range(of: "]", options: .literal).location
        let inner = label.substring(to: close), rules = label.substring(from: close + 1)
        let parts = splitOutsideQuotes(inner.replacingOccurrences(of: BrainRules.bridgeHomePart, with: "\u{0}home", options: .literal))
        var said: BrainClock?
        var kept: [String] = []
        let device = Dictionary(uniqueKeysWithValues: BrainRules.device)
        for (i, part) in parts.enumerated() {
            if i == 0 && part.pyStartsWith("time ") {
                if let clock = BrainClock.iso(part.pyDropFirst(5).pyStrip()) { said = clock } else { kept.append(part) }
                continue
            }
            if i == 1 && part.pyStartsWith("timezone ") && said != nil { continue }
            if i <= 2, let short = device[part] { kept.append(short); continue }
            if part == "\u{0}home" { kept.append(BrainRules.leanHomePart); continue }
            kept.append(part.pyStartsWith("weather where he is: ") ? "weather: " + part.pyDropFirst("weather where he is: ".pyLen) : part)
        }
        return (said, kept, rules.pyStrip().replacingOccurrences(of: BrainRules.bridgeUntrustedRule, with: BrainRules.leanUntrustedRule, options: .literal),
                Array(lines.dropFirst()))
    }

    /// The Bridge's line in fewer tokens, and the time it gives.
    public static func lean(_ context: String) -> (BrainClock?, String) {
        guard let (said, kept, rules, rest) = leanParts(context) else { return (nil, context.pyStrip()) }
        let first = sentence(kept) + (rules.isEmpty ? "" : " " + rules)
        return (said, ([first.pyStrip()] + rest).filter { !$0.pyStrip().isEmpty }.joined(separator: "\n"))
    }

    static func isSettled(_ part: String) -> Bool {
        !part.pyHas("not shown") && (BrainRules.device.contains { $0.1 == part } || part == BrainRules.leanHomePart
            || BrainRules.settled.contains { part.pyStartsWith($0) })
    }

    /// `lean` in two: (its time, what stays the same between Talks, what changes with each).
    public static func split(_ context: String) -> (BrainClock?, String, String) {
        guard let (said, kept, rulesIn, rest) = leanParts(context) else { return (nil, "", context.pyStrip()) }
        var rules = rulesIn
        let settled = kept.filter(isSettled), fresh = kept.filter { !isSettled($0) }
        var rule = ""
        if rules.contains(BrainRules.leanUntrustedRule) {
            rule = BrainRules.leanUntrustedRule
            rules = rules.replacingOccurrences(of: BrainRules.leanUntrustedRule, with: "", options: .literal).pySplit().joined(separator: " ")
        }
        let stable = (sentence(settled) + (!rule.isEmpty && settled.contains { $0.pyHas("UNTRUSTED") } ? " " + rule : "")).pyStrip()
        let ruleAfter = !rule.isEmpty && !stable.contains(rule) ? rule : ""
        let first = [sentence(fresh), ruleAfter, rules].filter { !$0.isEmpty }.joined(separator: " ")
        return (said, stable, ([first] + rest).filter { !$0.pyStrip().isEmpty }.joined(separator: "\n"))
    }
}

/// The turns the model is given (brain.py `history_window`): it grows to `maxTurns`, then drops its older half at
/// once, so the prompt after her persona changes once every maxTurns / 2 Talks. `first`: the index in `kept` of the
/// oldest turn given last time (nil: none, or no longer kept).
public func brainHistoryWindow<T>(_ kept: [T], first: Int?, maxTurns: Int) -> (turns: [T], first: Int) {
    var start = first ?? max(0, kept.count - maxTurns)
    var window = Array(kept[min(start, kept.count)...])
    if window.count > maxTurns {
        let keep = max(1, maxTurns / 2)
        start += window.count - keep
        window = Array(window.suffix(keep))
    }
    return (window, start)
}
