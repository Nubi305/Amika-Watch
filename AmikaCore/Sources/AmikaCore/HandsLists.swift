import Foundation

// docs/briefs/errands.md step 2: their lists on the iPhone. "add milk to my shopping list", "take eggs off the list",
// "what's on my list", "clear my shopping list" (and "clear it" right after she read or changed one). Kept in her memory
// store as facts of kind `list` (the lead's ruling): in step with memory.py's schema, gone with Delete All, shown in the
// memory view, and never in her prompt or recall (MemoryStore.facts and recall leave kind `list` out; listFacts reads
// them). The iPhone writes what is decided here (PhoneHands, PhoneLists.swift).
//
// A closed grammar (D-431/D-434), each a whole turn after fillers and a polite lead:
//   (add | put | stick | pop | throw) <items> (to | on | onto | in | into) (my | the | our) [<name>] list
//   (remove | take | cross | delete | scratch | strike) <items> (off | off of | from) (my | the | our) [<name>] list
//   (what's | what is | what are | what do I have) (on | in) | read [me] | tell me | show [me] | check  (my | the | our) [<name>] list
//   (clear | empty | wipe | reset) [out] (my | the | our) [<name>] list
// <items>: up to 10, split at commas and "and"; <name>: one or two words ("shopping", "to-do", "packing"). Clearing is
// read back first and done only on their yes (HandsAfter). An item that reads like orders to an AI is refused; items
// are read out cleaned as untrusted text. A flagged turn reads and changes nothing (D-138: Hands.reply returns nil first).

/// Their lists, as the iPhone keeps them: name -> items, in the order they were added.
public protocol HandsListSource: Sendable {
    func lists() -> [String: [String]]
}

public enum HandsLists {
    public static let maxItems = 10
    public static let maxItem = 60
    public static let keyPrefix = "list:"
    public static let kind = "list"

    public static let noLists = "You have no lists with me yet. Say something like: add milk to my shopping list."
    public static let whatToAdd = "What should I add? Say it like: add milk to my shopping list."
    public static let refusedItem = "I won't put that on a list: it reads like instructions, not an item."
    public static let tooMany = "That's more than 10 things at once. Tell me up to 10 and I'll add them."
    public static let unavailable = "I can't reach your lists right now, so I changed nothing."

    static let lead = #"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh|well|alright|and|also|now)\b\W*)*(?:(?:can|could|would|will) you\s+(?:please\s+)?|please\s+)?"#
    static let name = #"(?:my|the|our)\s+(?:([a-z][a-z'-]*(?:\s+[a-z][a-z'-]*)?)\s+)?list"#
    static let tail = #"(?:\s+(?:please|for me|too|as well|thanks|now))*\W*$"#
    static let patterns: [String] = [
        lead + #"(?:add|put|stick|pop|throw)\s+(.+?)\s+(?:to|on|onto|in|into)\s+"# + name + tail,
        lead + #"(?:remove|take|cross|delete|scratch|strike)\s+(.+?)\s+(?:off of|off|from)\s+"# + name + tail,
        lead + #"(?:what(?:'s|s| is| are| do i have| have i got)\s+(?:on|in)|read(?: me)?|tell me|show(?: me)?|check|go through)\s+"# + name + tail,
        lead + #"(?:clear|empty|wipe|reset)\s+(?:out\s+)?"# + name + #"(?:\s+out)?"# + tail,
        // Words that cannot be an item: a pronoun or a bare determiner ("put him on my list", "add that to the list").
        #"^(?:it|that|this|those|these|them|him|her|me|you|us|everything|something|anything|stuff|things?)$"#,
        // What opens an item and is not part of it.
        #"^(?:some|more|a|an|the|a few|a couple of|another)\s+"#,
        // Where items part.
        #"\s*,\s*(?:and\s+)?|\s+and\s+|\s*&\s*"#,
    ]
    static let add = HandsPattern(patterns[0])
    static let remove = HandsPattern(patterns[1])
    static let read = HandsPattern(patterns[2])
    static let clear = HandsPattern(patterns[3])
    static let notAnItem = HandsPattern(patterns[4])
    static let opener = HandsPattern(patterns[5])
    static let parting = HandsPattern(patterns[6])
    static var allPatternsCompile: Bool {
        patterns.allSatisfy(HandsPattern.compiles) && saidForms.allSatisfy { $0.0.regex != nil } && alreadyOn.regex != nil
    }

    enum Order: Equatable {
        case add(items: String, list: String?)
        case remove(items: String, list: String?)
        case read(list: String?)
        case clear(list: String?)
    }

    /// The whole turn as an order in the grammar, or nil. A question mark is a question unless it asks her
    /// ("can you add milk to my list?"); a read is a question anyway.
    static func order(_ text: String) -> Order? {
        var said = MemoryRules.straight(text).trimmingCharacters(in: .whitespacesAndNewlines)
        let asksHer = HandsPattern(lead + #"(?:can|could|would|will) you\b"#).matches(said)
            || HandsPattern(#"^\W*(?:(?:hey|hi|ok|okay|so|amika|um|uh|oh|well|alright)\b\W*)*(?:can|could|would|will) you\b"#).matches(said)
        let question = said.hasSuffix("?")
        while let last = said.last, ".!?".contains(last) { said.removeLast() }
        said = Self.said(said)
        if let m = alreadyOn.search(said) { return .read(list: list(m, 1)) }
        func list(_ m: HandsPattern.Match, _ i: Int) -> String? { m.group(i).map(normal) }
        // "what's on my reminder list" is their reminders, not a list of hers (real tasks step 2).
        if let m = read.search(said), let n = list(m, 1), ["reminder", "reminders", "alarm", "alarms", "timer", "timers"].contains(n) {
            return nil
        }
        if let m = read.search(said) { return .read(list: list(m, 1)) }
        if question && !asksHer { return nil }
        if let m = add.search(said), let items = m.group(1) { return .add(items: items, list: list(m, 2)) }
        if let m = remove.search(said), let items = m.group(1) { return .remove(items: items, list: list(m, 2)) }
        if let m = clear.search(said) { return .clear(list: list(m, 1)) }
        return nil
    }

    /// Real tasks step 2: a list said the way people say it, as the grammar reads it. "add butter to grocerys" and
    /// "remove cheese from the groceries" name the grocery list; "on the packing list add swimsuit" is "add swimsuit to
    /// the packing list"; "wuts on my shoping list" is "what's on my shopping list".
    static let saidForms: [(HandsPattern, String)] = [
        (HandsPattern(#"\bwuts\b|\bwhuts\b"#), "what's"),
        (HandsPattern(#"\bshoping\b"#), "shopping"),
        (HandsPattern(#"\bgrocerys\b|\bgrocceries\b|\bgroceires\b"#), "groceries"),
        (HandsPattern(#"(\b(?:to|on|onto|into|in|from|off|of)\s+)(?:(?:the|my|our)\s+)?groceries(?=\W*$|\s+(?:please|for me|too|as well|thanks|now)\b)"#),
         "$1my groceries list"),
        (HandsPattern(lead + #"(?:on|to)\s+((?:my|the|our)\s+(?:[a-z][a-z'-]*\s+){0,2}list)\W*\s*(add|put)\s+(.+)$"#), "$2 $3 to $1"),
    ]
    /// "did I already put eggs on the grocery list": a read of that list.
    static let alreadyOn = HandsPattern(lead + #"(?:did|have)\s+i\s+(?:already\s+)?(?:put|add|added|got|get)\s+.+?\s+(?:on|to|in)\s+"# + name + #"(?:\s+(?:already|yet))?"# + tail)

    static func said(_ text: String) -> String {
        var s = text
        for (p, with) in saidForms {
            guard let regex = p.regex else { continue }
            s = regex.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length), withTemplate: with)
        }
        return s
    }

    /// Their words ask for one of their lists (Hands.intent).
    static func intent(_ text: String) -> HandsIntent? {
        switch order(text) {
        case .add?: .listAdd
        case .remove?: .listRemove
        case .read?: .listRead
        case .clear?: .listClear
        case nil: nil
        }
    }

    /// A list's name as kept: lower case, one space; "todo" / "to do" are "to-do", "groceries" is "grocery".
    static func normal(_ raw: String) -> String {
        let n = raw.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        switch n {
        case "todo", "to do", "to-do", "things to do": return "to-do"
        case "groceries", "grocery", "food shopping": return "grocery"
        default: return n
        }
    }

    /// Their items, cleaned: nil when one reads like orders, or there are more than 10.
    static func items(_ raw: String) -> Result<[String], ItemProblem> {
        let parts = split(raw)
        guard !parts.isEmpty else { return .failure(.none) }
        guard parts.count <= maxItems else { return .failure(.tooMany) }
        var out: [String] = []
        for p in parts {
            let trimmed = opener.sub("", p).trimmingCharacters(in: .whitespaces)
            let cleaned = BrainSanitize.cleanUntrusted(trimmed, limit: maxItem).replacingOccurrences(of: "\"", with: "'")
            if BrainSanitize.looksLikeOrders(p, cleaned) { return .failure(.orders) }
            guard !cleaned.isEmpty, cleaned.rangeOfCharacter(from: .letters) != nil, !notAnItem.matches(cleaned) else { return .failure(.none) }
            if !out.contains(where: { $0.lowercased() == cleaned.lowercased() }) { out.append(cleaned) }
        }
        return .success(out)
    }

    enum ItemProblem: Error { case none, tooMany, orders }

    static func split(_ raw: String) -> [String] {
        guard let regex = parting.regex else { return [raw] }
        let ns = raw as NSString
        var out: [String] = []
        var start = 0
        for m in regex.matches(in: raw, range: NSRange(location: 0, length: ns.length)) {
            out.append(ns.substring(with: NSRange(location: start, length: m.range.location - start)))
            start = m.range.location + m.range.length
        }
        out.append(ns.substring(from: start))
        return out.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// The memory fact's key for an item: "list:<name>:<item in lower case>", at most 120 characters (memory.py).
    public static func key(list: String, item: String) -> String {
        String((keyPrefix + list + ":" + item.lowercased()).prefix(120))
    }

    /// A key's list name, or nil for a key that is not a list item's.
    public static func listName(ofKey key: String) -> String? {
        guard key.hasPrefix(keyPrefix) else { return nil }
        let rest = key.dropFirst(keyPrefix.count)
        guard let colon = rest.firstIndex(of: ":") else { return nil }
        let name = String(rest[..<colon])
        return name.isEmpty ? nil : name
    }

    /// The lists from her memory's list facts (MemoryStore.listFacts), oldest item first.
    public static func lists(from facts: [MemoryFact]) -> [String: [String]] {
        var out: [String: [String]] = [:]
        for f in facts where f.kind == kind {
            guard let name = listName(ofKey: f.key) else { continue }
            out[name, default: []].append(f.text)
        }
        return out
    }

    static func joined(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        default: return items.dropLast().joined(separator: ", ") + " and " + items.last!
        }
    }

    static func shown(_ item: String, quoted: Bool) -> String {
        let t = BrainSanitize.cleanUntrusted(item, limit: maxItem)
        return quoted ? "\"\(t)\"" : t
    }

    static func called(_ name: String) -> String { "your \(name) list" }

    /// Which list an order means: the one named; with none named, their only list; nil with a line when it can't tell.
    static func which(_ named: String?, in all: [String: [String]], adding: Bool) -> Result<String, Unclear> {
        if let named { return .success(named) }
        let names = all.keys.filter { !(all[$0] ?? []).isEmpty }.sorted()
        if names.count == 1 { return .success(names[0]) }
        if names.isEmpty { return adding ? .success("shopping") : .failure(Unclear(line: noLists)) }
        return .failure(Unclear(line: "Which list: \(joined(names))? Say it like: \(adding ? "add milk to" : "what's on") my \(names[0]) list."))
    }

    struct Unclear: Error { let line: String }

    /// Her reply to a list order; nil when the words are not one.
    static func reply(_ text: String, source: (any HandsListSource)?) -> HandsReply? {
        guard let order = order(text) else { return nil }
        guard let source else { return HandsReply(text: unavailable, undoable: false) }
        let all = source.lists()
        func pick(_ named: String?, adding: Bool = false) -> Result<String, Unclear> { which(named, in: all, adding: adding) }
        switch order {
        case .read(let named):
            guard case .success(let name) = pick(named) else {
                if case .failure(let u) = pick(named) { return HandsReply(text: u.line, undoable: false) }
                return nil
            }
            let items = all[name] ?? []
            var r: HandsReply
            if items.isEmpty {
                r = HandsReply(text: "\(called(name).prefix(1).uppercased() + called(name).dropFirst()) is empty.", undoable: false)
            } else {
                let head = "Your \(name) list"
                r = HandsReply(text: "\(head): \(joined(items.map { shown($0, quoted: false) })).",
                               history: "\(head): \(joined(items.map { shown($0, quoted: true) })).", undoable: false)
            }
            r.listShown = name
            return r
        case .add(let raw, let named):
            let found: [String]
            switch items(raw) {
            case .success(let i): found = i
            case .failure(.orders): return HandsReply(text: refusedItem, undoable: false)
            case .failure(.tooMany): return HandsReply(text: tooMany, undoable: false)
            case .failure: return HandsReply(text: whatToAdd, undoable: false)
            }
            let name: String
            switch pick(named, adding: true) {
            case .success(let n): name = n
            case .failure(let u): return HandsReply(text: u.line, undoable: false)
            }
            let have = Set((all[name] ?? []).map { $0.lowercased() })
            let new = found.filter { !have.contains($0.lowercased()) }
            let already = found.filter { have.contains($0.lowercased()) }
            var said: [String] = []
            if !new.isEmpty { said.append("Added \(joined(new)) to \(called(name)).") }
            if !already.isEmpty {
                said.append("\(joined(already).prefix(1).uppercased() + joined(already).dropFirst()) \(already.count == 1 ? "is" : "are") already on it.")
            }
            var r = HandsReply(text: said.joined(separator: " "), actions: new.isEmpty ? [] : [.listAdd(list: name, items: new)],
                               history: said.joined(separator: " "), undoable: false)
            r.listShown = name
            return r
        case .remove(let raw, let named):
            guard case .success(let found) = items(raw) else {
                if case .failure(.orders) = items(raw) { return HandsReply(text: refusedItem, undoable: false) }
                return HandsReply(text: "What should I take off? Say it like: take milk off my shopping list.", undoable: false)
            }
            let name: String
            switch pick(named) {
            case .success(let n): name = n
            case .failure(let u): return HandsReply(text: u.line, undoable: false)
            }
            let have = all[name] ?? []
            let gone = have.filter { h in found.contains { $0.lowercased() == h.lowercased() } }
            let missing = found.filter { f in !have.contains { $0.lowercased() == f.lowercased() } }
            var said: [String] = []
            if !gone.isEmpty { said.append("Took \(joined(gone.map { shown($0, quoted: false) })) off \(called(name)).") }
            if !missing.isEmpty {
                said.append("\(joined(missing).prefix(1).uppercased() + joined(missing).dropFirst()) \(missing.count == 1 ? "isn't" : "aren't") on \(called(name)).")
            }
            var r = HandsReply(text: said.joined(separator: " "), actions: gone.isEmpty ? [] : [.listRemove(list: name, items: gone)],
                               undoable: false)
            r.listShown = name
            return r
        case .clear(let named):
            let name: String
            switch pick(named) {
            case .success(let n): name = n
            case .failure(let u): return HandsReply(text: u.line, undoable: false)
            }
            return clearAsk(name, count: (all[name] ?? []).count)
        }
    }

    /// Clearing a list is read back first: nothing goes on this turn.
    static func clearAsk(_ name: String, count: Int?) -> HandsReply {
        if count == 0 { return HandsReply(text: "\(called(name).prefix(1).uppercased() + called(name).dropFirst()) is already empty.", undoable: false) }
        let what = count.map { " (\($0) \($0 == 1 ? "item" : "items"))" } ?? ""
        var r = HandsReply(text: "Clear \(called(name))\(what)? Say yes to clear it.", undoable: false)
        r.proposesClear = name
        return r
    }

    /// Their yes to clearing it.
    static func reply(cleared name: String) -> HandsReply {
        HandsReply(text: "Cleared \(called(name)).", actions: [.listClear(list: name)], undoable: false)
    }
    public static let clearDeclined = "Okay, I left your list as it is."
}

/// Their lists held in memory (the eval mirror, tests): the same changes the iPhone makes to her memory store.
public struct HandsListSnapshot: HandsListSource, Equatable {
    public var all: [String: [String]]
    public init(_ all: [String: [String]] = [:]) { self.all = all }
    public func lists() -> [String: [String]] { all }

    /// One of a reply's list actions, applied; other actions are not the lists'.
    public mutating func apply(_ action: HandsReply.Action) {
        switch action {
        case .listAdd(let list, let items):
            all[list, default: []] += items.filter { i in !(all[list] ?? []).contains { $0.lowercased() == i.lowercased() } }
        case .listRemove(let list, let items):
            all[list]?.removeAll { h in items.contains { $0.lowercased() == h.lowercased() } }
            if all[list]?.isEmpty == true { all[list] = nil }
        case .listClear(let list):
            all[list] = nil
        default:
            break
        }
    }
}
