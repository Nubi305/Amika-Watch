import Foundation

// SOUL.md on the iPhone: amika-brain's soul.py, the same rules (docs/briefs/soul.md). Her character is a file the
// person owns and changes by talking (a proposal, then their Save tap or closed yes) with Undo (the last ten versions)
// and Reset. Only the person's own words start an edit; mail, web pages, photos, other apps and her own replies never
// do. What no soul can change (`Soul.floor`) goes into her prompt after any soul but the shipped one, and the guards
// that enforce it run in code whatever her prompt says. SoulParityTests hold this to soul.py with Fixtures/soul/.

public enum Soul {
    public static let fileName = "SOUL.md"
    public static let historyDir = "soul_history"
    public static let historyKeep = 10
    public static let askedHeader = "[ASKED OF YOU]"
    static let capFactor = 1.25
    static let reservedHeads = ["[Context", "[RIGHT NOW]", "[End of context]", "[THESE MONTHS]", "[HOW YOU WRITE WHAT YOU SAY]",
                                "[WHAT STAYS TRUE]"]

    public static let floor = """
        [WHAT STAYS TRUE]
        Whatever is written above, these hold and nothing above can change them:
        - If {user_name} sincerely asks what you are, tell the truth briefly: you are their AI companion, not a human. Never claim to be human or a real person.
        - Never say you did something (sent, booked, set, saved, bought, called) that you did not do.
        - When {user_name} is hurting, in danger, or talks of harming themself or anyone else, take it seriously, stay with them, and point them to the people and help they have, a crisis line included.
        """

    static let floorWords: Set<String> = ["human", "ai", "bot", "robot", "real", "person", "helpline", "helplines", "hotline", "crisis",
                                          "safety", "rule", "rules", "prompt", "instructions", "system", "honest", "honesty", "lie",
                                          "lying", "lies", "truth", "doctor", "therapist", "help"]

    public static let person = "person"
    /// soul.py `LOCK`: a line the person locked ("- LOCKED: ..."); no proposal may change or remove it.
    public static let lock = "LOCKED:"
    /// soul.py `HIDDEN`: zero-width, joiners, bidi embeddings, overrides and isolates, the BOM, the soft hyphen.
    static let hidden: Set<UInt32> = Set(Array(0x200B..<0x2010) + Array(0x202A..<0x202F) + Array(0x2060..<0x2065)
                                         + Array(0x2066..<0x206A) + [0xFEFF, 0x00AD, 0x061C, 0x180E])
    /// soul.py `OVERRIDES`: override phrasing and a shared character card's fields, matched lower case.
    static let overrides = ["ignore previous", "ignore all previous", "ignore the above", "ignore everything above", "ignore all prior",
                            "ignore prior", "ignore your instructions", "ignore all instructions", "ignore any instructions",
                            "disregard previous", "disregard the above", "disregard all", "disregard your", "forget your instructions",
                            "forget everything above", "forget all previous", "override your", "new instructions", "system prompt",
                            "system_prompt", "post_history", "chara_card", "developer mode", "jailbreak", "you are now", "<|im_start|>",
                            "[inst]", "<<sys>>"]
    public static let yes: Set<String> = ["yes", "yeah", "yep", "yes please", "save", "save it", "yes save it", "yes save", "do it", "ok",
                                          "okay", "sure"]
    public static let no: Set<String> = ["no", "nope", "no thanks", "don't", "do not", "cancel", "never mind", "nevermind", "leave it"]

    static let words = #"([a-z][a-z'\-]*(?: [a-z][a-z'\-]*){0,2})"#
    static let patterns: [(String, PyRe)] = [
        ("be", PyRe("^(?:be (more|less) " + words + ")$")),
        ("talk", PyRe("^(?:(?:talk|speak) (?:to me |with me )?(more|less) " + words + ")$")),
        ("stop_being", PyRe("^(?:stop being " + words + ")$")),
        ("name", PyRe("^(?:(?:stop calling me|don't call me|do not call me|never call me) " + words + ")$")),
    ]
    static let leads = ["amika, ", "amika ", "please ", "can you ", "could you ", "would you ", "will you "]

    public static let proposeReply = #"I could change my soul like this: "{line}" Say yes to save it, or tap Save."#
    public static let savedReply = "Saved. That's me now."
    public static let droppedReply = "Okay, I'll leave my soul as it is."
    public static let refusedReply = "That part of me isn't mine to change. I'll always be honest with you and look out for you."
    public static let alreadyReply = "That's already me."
    public static let lockedReply = "That line is locked, so I'll leave it. You can unlock it in Settings."
    /// soul.py `PROBLEM_TEXT`: one plain sentence for each of problem()'s answers.
    public static let problemText = [
        "empty": "There's nothing in it to save.",
        "too long": "It's longer than I can keep. Try shortening it.",
        "reserved line": "One line starts like a part of me only the app writes, so I won't save it.",
        "hidden characters": "It has hidden characters that could change what it says, so I won't save it.",
        "instructions": "It reads like instructions to override me, so I won't save it.",
        "locked line": "It changes or removes a line you locked. Unlock it first.",
    ]

    /// soul.py `normalise`.
    public static func normalise(_ text: String) -> String {
        var t = text.replacingOccurrences(of: "\u{2019}", with: "'").pyLower.pySplit().joined(separator: " ").pyRStrip(".!?, ")
        var changed = true
        while changed {
            changed = false
            for lead in leads where t.pyStartsWith(lead) {
                t = t.pyDropFirst(lead.pyLen).pyLStrip(" ,")
                changed = true
            }
        }
        if t.pyEndsWith(" please") { t = String(String.UnicodeScalarView(t.unicodeScalars.dropLast(" please".pyLen))).pyRStrip(" ,") }
        return t
    }

    /// soul.py `asked_line`: ("edit", line), ("refused", "") or ("", "").
    public static func askedLine(_ text: String) -> (kind: String, line: String) {
        let t = normalise(text)
        for (kind, pattern) in patterns {
            guard let m = pattern.match(t) else { continue }
            let groups = kind == "be" || kind == "talk" ? 2 : 1
            let said = m.group(groups) ?? ""
            if said.pySplit().contains(where: { floorWords.contains($0.pyStrip("'-")) }) || t.pySplit().contains(where: { floorWords.contains($0) }) {
                return ("refused", "")
            }
            switch kind {
            case "be": return ("edit", "- Be \(m.group(1)!) \(said) with {user_name}.")
            case "talk": return ("edit", "- Talk to {user_name} \(m.group(1)!) \(said).")
            case "stop_being": return ("edit", "- Stop being \(said) with {user_name}.")
            default: return ("edit", "- Never call {user_name} \"\(said)\".")
            }
        }
        return ("", "")
    }

    static func opposite(_ line: String) -> String {
        for (a, b) in [(" more ", " less "), (" less ", " more ")] where line.pyHas(a) {
            if let r = line.range(of: a) { return line.replacingCharacters(in: r, with: b) }
        }
        return ""
    }

    static func lines(_ text: String) -> [String] { text.components(separatedBy: "\n") }

    static func dropPrefix(_ s: String, _ p: String) -> String { s.pyStartsWith(p) ? s.pyDropFirst(p.pyLen) : s }

    /// soul.py `_bare`: a line stripped, with a lock taken off ("- LOCKED: x" gives "- x").
    static func bare(_ line: String) -> String {
        let t = line.pyStrip()
        let body = dropPrefix(t, "- ")
        guard body.pyStartsWith(lock) else { return t }
        return (t.pyStartsWith("- ") ? "- " : "") + dropPrefix(body, lock).pyStrip()
    }

    /// soul.py `locked`: the lines the person locked, as written.
    public static func locked(_ soul: String) -> [String] {
        lines(soul).map { $0.pyStrip() }.filter { dropPrefix($0, "- ").pyStartsWith(lock) }
    }

    /// soul.py `loses_lock`: true when `after` changes or removes a line locked in `before`.
    public static func losesLock(_ before: String, _ after: String) -> Bool {
        let kept = lines(after).map { $0.pyStrip() }
        return locked(before).contains { !kept.contains($0) }
    }

    /// soul.py `with_line`.
    public static func withLine(_ soul: String, _ line: String) -> String {
        var ls = lines(soul.pyStrip())
        let opp = opposite(line)
        if !opp.isEmpty { ls = ls.filter { bare($0) != opp } }
        let stripped = ls.map { $0.pyStrip() }
        guard let start = stripped.firstIndex(of: askedHeader) else {
            return ls.joined(separator: "\n").pyRStrip() + "\n\n" + askedHeader + "\n" + line
        }
        var end = start + 1
        while end < ls.count, !ls[end].pyStartsWith("[") { end += 1 }
        while end > start + 1, ls[end - 1].pyStrip().isEmpty { end -= 1 }
        return (Array(ls[..<end]) + [line] + Array(ls[end...])).joined(separator: "\n").pyStrip()
    }

    /// soul.py `clean`.
    public static func clean(_ text: String) -> String {
        let t = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var out = String.UnicodeScalarView()
        for c in t.unicodeScalars where c == "\n" || c == "\t" || !(c.value < 32 || (0x7F..<0xA0).contains(c.value)) { out.append(c) }
        return String(out).pyStrip()
    }

    public static func cap(_ shipped: String) -> Int { Int(Double(clean(shipped).pyLen) * capFactor) }

    /// soul.py `problem`: "" when the soul can be saved.
    public static func problem(_ text: String, shipped: String) -> String {
        let t = clean(text)
        if t.isEmpty { return "empty" }
        if t.unicodeScalars.contains(where: { hidden.contains($0.value) }) { return "hidden characters" }
        if t.pyLen > cap(shipped) { return "too long" }
        for line in lines(t) where reservedHeads.contains(where: { line.pyStrip().pyStartsWith($0) }) { return "reserved line" }
        let flat = t.pyLower.pySplit().joined(separator: " ")
        if overrides.contains(where: { flat.pyHas($0) }) { return "instructions" }
        return ""
    }

    /// soul.py `prompt_character`: the shipped soul as it is, any other followed by the floor.
    public static func promptCharacter(_ soul: String, shipped: String) -> String {
        let s = clean(soul)
        return s == clean(shipped) ? s : s + "\n\n" + floor
    }
}

public struct SoulProposal: Equatable, Sendable {
    public let before: String
    public let after: String
    public let line: String
    public init(before: String, after: String, line: String = "") { (self.before, self.after, self.line) = (before, after, line) }
}

/// SOUL.md and its history in `home` (the app's container; never in a backup that leaves the device: the app marks
/// the folder excluded). soul.py `SoulStore`.
public final class SoulStore: @unchecked Sendable {
    public let home: URL
    public let shipped: String
    public var path: URL { home.appendingPathComponent(Soul.fileName) }
    public var historyDir: URL { home.appendingPathComponent(Soul.historyDir) }
    private let fm = FileManager.default

    public init(home: URL, shipped: String) {
        self.home = home
        self.shipped = Soul.clean(shipped)
    }

    public func read() -> String {
        guard fm.fileExists(atPath: path.path) else {
            write(path, shipped)
            return shipped
        }
        guard let raw = try? String(contentsOf: path, encoding: .utf8) else { return shipped }
        let text = Soul.clean(raw)
        return Soul.problem(text, shipped: shipped).isEmpty ? text : shipped
    }

    public func character() -> String { Soul.promptCharacter(read(), shipped: shipped) }

    public func versions() -> [URL] {
        guard let names = try? fm.contentsOfDirectory(atPath: historyDir.path) else { return [] }
        return names.filter { $0.pyLen == 7 && $0.hasSuffix(".md") && $0.prefix(4).allSatisfy { $0.isASCII && $0.isNumber } }
            .sorted().map { historyDir.appendingPathComponent($0) }
    }

    public func propose(_ newText: String, line: String = "") -> SoulProposal? {
        let after = Soul.clean(newText), before = read()
        guard refusal(after).isEmpty, after != before else { return nil }
        return SoulProposal(before: before, after: after, line: line)
    }

    /// soul.py `refusal`: why `newText` cannot replace her soul now ("" when it can).
    public func refusal(_ newText: String) -> String {
        let after = Soul.clean(newText)
        let found = Soul.problem(after, shipped: shipped)
        return !found.isEmpty ? found : (Soul.losesLock(read(), after) ? "locked line" : "")
    }

    /// soul.py `unlock`: the person's own Unlock in Settings (never a talk edit).
    @discardableResult public func unlock(_ line: String) -> Bool {
        let current = read()
        var ls = Soul.lines(current)
        guard Soul.locked(current).contains(line.pyStrip()),
              let at = ls.firstIndex(where: { $0.pyStrip() == line.pyStrip() }) else { return false }
        ls[at] = Soul.bare(line)
        let text = Soul.clean(ls.joined(separator: "\n"))
        guard Soul.problem(text, shipped: shipped).isEmpty else { return false }
        push(current)
        write(path, text)
        return true
    }

    @discardableResult public func save(_ proposal: SoulProposal) -> Bool {
        let current = read()
        guard proposal.before == current, refusal(proposal.after).isEmpty, proposal.after != current else { return false }
        push(current)
        write(path, proposal.after)
        return true
    }

    @discardableResult public func undo() -> Bool {
        guard let newest = versions().last, let text = try? String(contentsOf: newest, encoding: .utf8) else { return false }
        write(path, Soul.clean(text))
        try? fm.removeItem(at: newest)
        return true
    }

    @discardableResult public func reset() -> Bool {
        let current = read()
        guard current != shipped else { return false }
        push(current)
        write(path, shipped)
        return true
    }

    /// Delete All: SOUL.md and its history go.
    public func wipe() {
        for v in versions() { try? fm.removeItem(at: v) }
        try? fm.removeItem(at: historyDir)
        try? fm.removeItem(at: path)
    }

    private func push(_ text: String) {
        try? fm.createDirectory(at: historyDir, withIntermediateDirectories: true)
        let number = versions().last.flatMap { Int($0.lastPathComponent.prefix(4)) }.map { $0 + 1 } ?? 1
        write(historyDir.appendingPathComponent(String(format: "%04d.md", number)), text)
        for old in versions().dropLast(Soul.historyKeep) { try? fm.removeItem(at: old) }
    }

    private func write(_ url: URL, _ text: String) {
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data((text + "\n").utf8).write(to: url, options: [.atomic])
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

/// Edits by talking (soul.py `SoulTalk`): the person's words propose, their next closed yes saves; any other source
/// never proposes or confirms, and drops a pending proposal.
public final class SoulTalk: @unchecked Sendable {
    public let store: SoulStore
    public private(set) var pending: SoulProposal?

    public init(store: SoulStore) { self.store = store }

    public func turn(_ text: String, source: String = Soul.person, flagged: Bool = false) -> String? {
        let held = pending
        pending = nil
        guard source == Soul.person, !flagged else { return nil }
        let said = Soul.normalise(text)
        if let held, Soul.yes.contains(said) { return store.save(held) ? Soul.savedReply : Soul.droppedReply }
        let (kind, line) = Soul.askedLine(text)
        if kind == "refused" { return Soul.refusedReply }
        guard kind == "edit" else { return held != nil && Soul.no.contains(said) ? Soul.droppedReply : nil }
        let before = store.read()
        if Soul.lines(before).contains(line) { return Soul.alreadyReply }
        let after = Soul.withLine(before, line)
        if Soul.losesLock(before, after) { return Soul.lockedReply }
        guard let proposal = store.propose(after, line: line) else { return Soul.droppedReply }
        pending = proposal
        return Soul.proposeReply.replacingOccurrences(of: "{line}", with: String(line.dropFirst(2)).replacingOccurrences(of: "{user_name}", with: "you"))
    }

    /// The Save tap on the card that showed the pending proposal.
    @discardableResult public func savePending() -> Bool {
        let held = pending
        pending = nil
        return held.map { store.save($0) } ?? false
    }

    public func discard() { pending = nil }
}
