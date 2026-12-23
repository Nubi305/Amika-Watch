// docs/briefs/her-sense.md part 1: "Forget what I said about wanting to bake bread." names what goes. The rule used to
// read it as "Forget that" and took the thread spoken of last, whatever it was, and left the sentence they named. Now
// a Forget that names a thing takes what they said of that thing and nothing else: the sentence goes from her facts,
// her threads, her history and her transcript; the other sentences of the same row stay. Nothing of the ask itself is
// kept either, for it says the words again. When nothing they told her matches, nothing goes and she says so.
// memory.py `forget_topic_of`/`forget_topic` are the same rules.
import Foundation

/// What a Forget named: the stems of the thing, and whether they asked for all of it ("everything I said about …").
public struct ForgetTopic: Sendable, Equatable {
    public var want: Set<String>
    public var all: Bool

    /// Whether a sentence says it: every stem of the thing.
    func says(_ sentence: String) -> Bool { !want.isEmpty && want.isSubset(of: MemoryRules.stems(sentence)) }

    /// One plain word ("my mum") reaches only what they said of it last, unless they asked for everything; two or more
    /// ("wanting to bake bread") name the thing wherever it was said.
    var reachesAll: Bool { all || want.count >= 2 }
}

extension ForgetSpoken {
    /// Nothing they told her matches: nothing goes, and she never says it did.
    public static let notFound = "I couldn't find that in what you've told me, so nothing is forgotten. You can check in Memory on your iPhone."

    static let topicLead = "^" + #"(?:(?:oh|ok|okay|actually|wait|no|hmm|um|amika|hey amika|please|so|right|sorry)\s)*"# + #"(?:(?:please\s|can you\s|could you\s|would you\s|just\s)*)forget "#
    /// Group 1: "everything", "anything" or "all"; group 2: the thing. `patterns[1]`: "forget (that) I said I want …".
    static let topicRules: [HandsPattern] = [
        HandsPattern(topicLead + #"(?:(everything|anything|all|all of it)|what|the things?|the part|that|ever|(?=i ))(?: that)? ?(?:i|i've|i have)(?: just| ever)? (?:said|told you|mentioned|say)(?: to you)?(?: anything| something)? about (.{2,90})$"#),
        HandsPattern(topicLead + #"(?:(\b\B)|(?:the part )?(?:where |that )?)(?:i|i've)(?: just)? (?:said|told you|mentioned)(?: that)? (i .{4,90}|my .{4,90}|we .{4,90})$"#),
    ]
    static let topicCloser = HandsPattern(#"(?:\s(?:please|amika|thanks|thank you|okay|ok|for me|for good|forever|completely|now))+$"#)
    /// Words that point back and name nothing: "forget what I said about it" is the plain Forget.
    static let pointers: Set<String> = ["it", "that", "this", "them", "those", "these", "all that", "all of it", "all this"]
    /// Words around the thing that are not the thing ("wanting to bake bread": bake, bread).
    static let topicFrames = MemoryRules.stems("want wanting wanted need needing like liking love loving think thinking plan planning hope hoping try trying get getting have having had go going be being thing things stuff")

    /// The thing a whole-sentence Forget names, or nil when it is no such Forget. `want` may be empty (only a day or
    /// small talk named): then nothing matches.
    static func topic(_ sentence: String) -> ForgetTopic? {
        var folded = MemoryRules.straight(sentence).lowercased()
            .replacingOccurrences(of: #"[^\p{L}\p{N}' -]+"#, with: " ", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
        folded = topicCloser.sub("", folded)
        for rule in topicRules {
            guard let m = rule.search(folded), let thing = m.group(2) else { continue }
            if pointers.contains(thing) { return nil }
            let stems = MemoryRules.topic(thing)
            let named = stems.subtracting(topicFrames)
            return ForgetTopic(want: named.isEmpty ? stems : named, all: m.group(1) != nil)
        }
        return nil
    }

    /// The Forgets of a message that name a thing, and the rest of it (what she may still learn from); nil: none does.
    static func topics(in text: String) -> (topics: [ForgetTopic], rest: String)? {
        var found: [ForgetTopic] = [], rest: [String] = []
        for s in MemoryRules.sentences(text) {
            if let t = topic(s) { found.append(t) } else { rest.append(s) }
        }
        return found.isEmpty ? nil : (found, rest.joined(separator: " "))
    }

    /// What is kept of a message that only names a thing to forget: never the name (memory.py `FORGET_PLAIN`).
    static let plainAsk = "Forget that."
    /// The name in her line for it: they named it themselves, and she does not say it back (memory.py `FORGET_NAMED`).
    static let named = "that"

    /// Whether the whole message is a Forget: the closed grammar, or one that only names a thing.
    public static func isWhole(_ text: String) -> Bool { isStrict(text) || namesOnly(text) }
    static func namesOnly(_ text: String) -> Bool { topics(in: text)?.rest.isEmpty ?? false }

    /// memory.py `forget_kept`: what may be kept of a message.
    static func kept(_ text: String) -> String {
        guard let named = topics(in: text) else { return text }
        return named.rest.isEmpty ? plainAsk : named.rest
    }

    /// The newest turn is a Forget that names the thing: the turns of this talk that say it leave the history her next
    /// prompt reads, and the ask itself no longer names it (brain.py `_drop_forgotten`). For one plain word only the
    /// last of them (`reachesAll`).
    static func dropTopics(from history: inout [BrainKeptTurn]) {
        guard let ask = history.last, let named = topics(in: ask.text) else { return }
        for topic in named.topics where !topic.want.isEmpty {
            let said = history.dropLast().filter { t in [t.text, t.reply].contains { MemoryRules.sentences($0).contains(where: topic.says) } }.map(\.turnId)
            let gone = Set(topic.reachesAll ? said : Array(said.suffix(1)))
            history.removeAll { gone.contains($0.turnId) && $0.turnId != ask.turnId }
        }
        history[history.count - 1].text = kept(ask.text)
        history[history.count - 1].sent = nil
    }

    static var topicPatternsCompile: Bool { topicRules.allSatisfy { $0.regex != nil } && topicCloser.regex != nil }
}

extension MemoryStore {
    /// Her facts of their own telling that say it, the ones a Forget of `topic` takes, oldest first. A list of theirs
    /// (kind "list") is theirs to clear, never a Forget's. "Everything I said about Bram" takes the row of who Bram is too.
    func topicKeys(_ topic: ForgetTopic, before at: Double) throws -> [String] {
        guard !topic.want.isEmpty else { return [] }
        let rows = try facts().filter { f in
            f.at <= at && f.kind != "list" && (topic.all || ["said", "learned"].contains(f.kind)) && MemoryRules.sentences(f.text).contains(where: topic.says)
        }.map { (key: $0.key, at: $0.at) }
        let known = Set(rows.map(\.key))
        let threads = try self.threads().filter { t in
            t.saidAt <= at && !known.contains(t.key) && MemoryRules.sentences(t.text).contains(where: topic.says)
        }.map { (key: $0.key, at: $0.saidAt) }
        let found = (rows + threads).enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element.key)
        return topic.reachesAll ? found : found.suffix(1).map { $0 }
    }

    /// "Forget what I said about …": every row that says it goes, with its history and the talk it was said in, and
    /// the ask's own turn; what else those rows held stays. Returns the sentences that went and the turns that did.
    /// Only `forgetNamed` calls it, inside its transaction.
    private func forgetTopic(_ topic: ForgetTopic, ask: String, rest: String, at: Double, turnId: String?) throws -> (gone: [String], ids: Set<String>, keys: [String]) {
        let keys = try topicKeys(topic, before: at)
        let before = try facts().filter { $0.kind == "said" }
        let open = Set(try threads().filter { $0.state == "open" }.map(\.key))
        var gone = try (facts().filter { keys.contains($0.key) }.map(\.text) + threads().filter { keys.contains($0.key) }.map(\.text))
            .flatMap(MemoryRules.sentences).filter(topic.says)
        var ids = Set<String>()
        for key in keys { ids.formUnion(try forget(key: key)?.turnIds ?? []) }
        if topic.reachesAll, !topic.want.isEmpty {
            for row in try read("SELECT id, text FROM fact_history") where MemoryRules.sentences(row[1].text ?? "").contains(where: topic.says) {
                try dropHistory("id = ?", [row[0]])
            }
        }
        // The other sentences of a row that went, and a row that went only with the talk it shared, stay hers.
        let left = Set(try facts().map(\.key))
        for f in before where !left.contains(f.key) {
            let rest = MemoryRules.oneLine(MemoryRules.sentences(f.text).filter { !topic.says($0) }.joined(separator: " "))
            guard !rest.isEmpty else { continue }
            let on = day(f.at), key = rest == f.text ? f.key : MemoryRules.keyFor(rest, "life")
            _ = try learn(key: key, kind: f.kind, text: rest, at: f.at, eventOn: rest == f.text ? f.eventOn : MemoryRules.eventDay(rest, said: on)?.iso)
            if open.contains(f.key), let found = MemoryRules.threadOf(rest, saidOn: on) { try openThread(key: key, text: rest, at: f.at, day: found.day) }
        }
        // The talk that says it, whichever turn: hers too ("You wanted to bake bread."), and the ask itself.
        for row in try read("SELECT id, turn_id, user_text, reply_text FROM turns WHERE at <= ?", [.real(at)]) {
            let said = row[2].text ?? "", hers = row[3].text ?? ""
            if said == Py.prefix(ask, 4000) || (turnId != nil && turnId == row[1].text) {
                if !rest.isEmpty {  // the ask came with other words of theirs: those stay their turn
                    try write("UPDATE turns SET user_text = ? WHERE id = ?", [.text(rest), row[0]])
                } else {
                    try write("DELETE FROM turns WHERE id = ?", [row[0]])
                    if let id = row[1].text { try write("INSERT OR IGNORE INTO forgotten_turns (turn_id) VALUES (?)", [.text(id)]) }
                }
            } else if topic.reachesAll, let id = row[1].text, MemoryRules.sentences(said + "\n" + hers).contains(where: topic.says) {
                ids.insert(id)
                gone += MemoryRules.sentences(said).filter(topic.says)
            }
        }
        return (gone, ids, keys)
    }

    /// memory.py `_holds_named`: a Forget that names a thing keeps the rule "Forget that." has (`forgetSpoken`): nothing goes
    /// by voice in a care episode, nor while a message that says it is a hard one.
    func holdsNamed(_ topics: [ForgetTopic], at: Double, care: Bool = false) throws -> Bool {
        if care || careUntil(at: at) != nil { return true }
        return try read("SELECT turn_id, user_text FROM turns WHERE kind = 'talk' AND at <= ?", [.real(at)]).contains { row in
            let said = row[1].text ?? ""
            guard topics.contains(where: { t in MemoryRules.sentences(said).contains(where: t.says) }) else { return false }
            return try isHard(row[0].text ?? "", said)
        }
    }

    /// memory.py `_forget_named`: a Forget that names what goes, in one transaction and read back: `gone`, or `missing`
    /// when nothing they told her says it. The listeners (Chat, the Watch, the outbox) hear of the turns once it commits.
    func forgetNamed(_ topics: [ForgetTopic], ask: String, rest: String, at: Double, turnId: String?) throws -> ForgetSaid {
        try atomically { try unrecorded {
            var gone: [String] = [], ids = Set<String>(), keys: [String] = []
            for topic in topics {
                let took = try forgetTopic(topic, ask: ask, rest: rest, at: at, turnId: turnId)
                gone += took.gone
                ids.formUnion(took.ids)
                keys += took.keys
            }
            if let turnId { ids.remove(turnId) }
            let held = Set(try read("SELECT key FROM facts UNION SELECT key FROM threads").compactMap { $0[0].text })
            if !gone.isEmpty || !ids.isEmpty {
                try forgetTurnsSaid(keys: keys.filter { !held.contains($0) }, words: gone, turnIds: ids, but: turnId)
                for id in ids.sorted() { try write("DELETE FROM promise_marks WHERE turn_id = ?", [.text(id)]) }
            }
            for topic in topics where topic.reachesAll {
                if try !topicKeys(topic, before: at).isEmpty { throw ForgetStillThere() }
            }
            if rest.isEmpty { try forgetMark(nil, at, nil, turnId) }
            forgetOwed = true
            guard !gone.isEmpty || !ids.isEmpty else { return ForgetSaid(state: .missing) }
            let want = topics.reduce(into: Set<String>()) { $0.formUnion($1.want) }
            let left = Set(try (facts().filter { $0.kind != "list" }.map(\.text) + threads().map(\.text))
                .filter { !want.isDisjoint(with: MemoryRules.stems($0)) }.map(ForgetSpoken.sameWords))
            return ForgetSaid(state: .gone, name: ForgetSpoken.named, left: left.count, turns: ids.sorted(), texts: gone)
        } }
    }
}
