import Foundation

// The three pieces the channel drives: her mind (the model), her memory and her turn (context → recall → prompt →
// model → gates → spoken). phone-mind, phone-memory and phone-turn build the real ones in AmikaCore; until they land
// on the lead branch, the stubs below stand in, and `hello` names which pieces ran, so no score is taken for hers.

public struct Message: Equatable, Sendable {
    public var role: String
    public var content: String
    public init(role: String, content: String) { self.role = role; self.content = content }
    public var json: JSON { ["role": .string(role), "content": .string(content)] }
}

public struct MindReply: Sendable {
    public var raw: String
    /// Ollama's names, so the harness reads them as it reads Python's: eval_count, prompt_eval_count, eval_duration
    /// and prompt_eval_duration (nanoseconds).
    public var stats: [String: JSON]
    /// The text as the model wrote it, piece by piece (her turn reads it as it streams); one piece when not streamed.
    public var pieces: [String]
    public init(raw: String, stats: [String: JSON] = [:], pieces: [String]? = nil) {
        self.raw = raw; self.stats = stats; self.pieces = pieces ?? [raw]
    }
}

public struct MindError: Error, CustomStringConvertible {
    public var description: String
    public init(_ description: String) { self.description = description }
}

public protocol EvalMind: AnyObject {
    var name: String { get }
    func reply(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindReply
}

public struct StoredTurn: Codable, Equatable, Sendable {
    public var id, user, reply, raw, kind: String
    public var at: Double
    public init(id: String, user: String, reply: String, raw: String, kind: String, at: Double) {
        self.id = id; self.user = user; self.reply = reply; self.raw = raw; self.kind = kind; self.at = at
    }
}

public struct StoredFact: Codable, Equatable, Sendable {
    public var key, kind, text: String
    public var at: Double
    public var eventOn: String?
    public var person: String?
    public init(key: String, kind: String, text: String, at: Double, eventOn: String? = nil, person: String? = nil) {
        self.key = key; self.kind = kind; self.text = text; self.at = at; self.eventOn = eventOn; self.person = person
    }
    public var json: JSON {
        ["key": .string(key), "kind": .string(kind), "text": .string(text), "at": .number(at),
         "event_on": eventOn.map(JSON.string) ?? .null, "person": person.map(JSON.string) ?? .null]
    }
}

public protocol EvalMemory: AnyObject {
    var name: String { get }
    func addTurn(_ turn: StoredTurn) throws
    func learn(key: String, kind: String, text: String, at: Double) throws
    /// What their words plainly state, kept as facts. Returns how many.
    func learnFrom(_ text: String, at: Double) throws -> Int
    /// The block that goes into her context (empty when nothing fits). `mark` false: a follow-up stays unasked.
    func recall(_ text: String, skipRecent: Int, note: Bool, mark: Bool, now: Double) throws -> String
    func recentTurns(_ count: Int) throws -> [StoredTurn]
    func facts() throws -> [StoredFact]
    func history() throws -> [StoredFact]
    /// What she knows of them, by kind (MemoryKnows): her card and her answer to "What do you know about me?".
    func profile() throws -> [JSON]
    func threads() throws -> [JSON]
    func counts() throws -> [String: Int]
    func deleteAll() throws -> [String: Int]
    func close() throws
}

/// What a turn gives the harness: her spoken segments, the model's raw text, the messages it was given and its stats.
public struct TurnResult: Sendable {
    public var segments: [(text: String, tone: String)]
    public var error: String
    public var raw: String
    public var prompt: [Message]
    public var stats: [String: JSON]
    /// The app's route for the turn (RouteMirror): nil for a turn that has none (a note of hers, the stub turn), read
    /// as her mind's.
    public var routed: RoutedTurn?
    public init(segments: [(text: String, tone: String)] = [], error: String = "", raw: String = "", prompt: [Message] = [],
                stats: [String: JSON] = [:], routed: RoutedTurn? = nil) {
        self.segments = segments; self.error = error; self.raw = raw; self.prompt = prompt; self.stats = stats
        self.routed = routed
    }
}

public protocol EvalTurn: AnyObject {
    var name: String { get }
    var maxTurns: Int { get }
    /// Times each gate changed a reply, by the Python brain's names (honesty, crisis, recall, story, canon, day, name).
    var fired: [String: Int] { get }
    /// One turn: their words (or a note she is given) with the Bridge's context line, at `now` (her context's minute)
    /// with her memory writing at `storeNow`. The finished turn is archived, as the Bridge's `speech_done` does.
    func turn(text: String, context: String, note: Bool, now: Date, storeNow: Double, seed: Int) throws -> TurnResult
    /// A finished exchange archived as her brain archives it (and, for a Talk, what their words state learned).
    func archive(id: String, user: String, reply: String, raw: String, storeNow: Double) throws
    /// Delete All: her memory and her history gone.
    func deleteAll() throws -> [String: Int]
    /// brain.py `learn`: after a Talk is archived, her mind is asked what the exchange says about them (the learn call).
    /// `asksTheMind` false, as the app: what waits is taken off with no call, her knowledge is what their words say.
    func startLearning(_ on: Bool, asksTheMind: Bool) throws
    /// An archived Talk waits for its learn call.
    var learnWaiting: Bool { get }
    /// brain.py `_learn`: the waiting learn calls, at the mind's minute `now`; what each answered is kept.
    func learnNow(now: Date) throws -> [String: JSON]
}

public extension EvalMemory {
    func profile() throws -> [JSON] { throw MindError("no op profile: \(name) keeps no knowledge") }
}

public extension EvalTurn {
    /// A turn without a learn call refuses learn=on, so a run with it off is never reported as on.
    func startLearning(_ on: Bool, asksTheMind: Bool) throws { if on { throw MindError("\(name) has no learn call") } }
    var learnWaiting: Bool { false }
    func learnNow(now: Date) throws -> [String: JSON] { [:] }
}

// ------------------------------------------------------------------------------------------------ stubs
/// A mind that answers without a model: her tone tag and a fixed sentence with the seed, for testing the channel.
public final class EchoMind: EvalMind {
    public let name = "echo (stub)"
    public init() {}
    public func reply(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindReply {
        let last = messages.last?.content ?? ""
        let words = last.split(whereSeparator: { $0 == "\n" }).last.map(String.init) ?? ""
        return MindReply(raw: "[casual_neutral]\"I heard: \(words.prefix(60)). Seed \(seed).\"",
                         stats: ["eval_count": 9, "prompt_eval_count": .number(Double(last.count / 4))])
    }
}

/// Her memory as a JSON file at the store's path (not phone-memory's SQLite). Words-only recall in the Python block's
/// format; "my X is called Y" learned as a fact. Kept on disk at `close`, read back at `init`, so memory-long's copy
/// of the seeded store and week's memory-off (the file deleted) work as with the Python store.
public final class StubMemory: EvalMemory {
    public let name = "json words (stub)"
    struct Saved: Codable { var turns: [StoredTurn] = []; var facts: [StoredFact] = [] }
    let path: URL
    var saved = Saved()

    public init(path: URL) {
        self.path = path
        if let data = try? Data(contentsOf: path), let s = try? JSONDecoder().decode(Saved.self, from: data) { saved = s }
    }

    public func addTurn(_ turn: StoredTurn) {
        saved.turns.removeAll { $0.id == turn.id }
        saved.turns.append(turn)
    }

    public func learn(key: String, kind: String, text: String, at: Double) {
        saved.facts.removeAll { $0.key == key }
        saved.facts.append(StoredFact(key: key, kind: kind, text: text, at: at))
    }

    public func learnFrom(_ text: String, at: Double) -> Int {
        let pattern = #"\bmy ([a-z]+(?: [a-z]+)?)(?:'s name is| is called| is named) ([A-Z][\w'\-]{0,30})"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return 0 }
        let ns = text as NSString
        var count = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let who = ns.substring(with: match.range(at: 1)).lowercased()
            let name = ns.substring(with: match.range(at: 2))
            learn(key: "named:\(who)", kind: "said", text: "His \(who) is called \(name).", at: at)
            count += 1
        }
        return count
    }

    static func words(_ text: String) -> Set<String> {
        Set(text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" })
            .map(String.init).filter { $0.count >= 3 })
    }

    public func recall(_ text: String, skipRecent: Int, note: Bool, mark: Bool, now: Double) -> String {
        let asked = Self.words(text)
        let facts = saved.facts.filter { !Self.words($0.text).isDisjoint(with: asked) }.prefix(12)
        let older = saved.turns.sorted { $0.at < $1.at }.dropLast(skipRecent)
        let moments = older.filter { !Self.words($0.user).isDisjoint(with: asked) }.suffix(2)
        var lines: [String] = []
        if !facts.isEmpty { lines.append("What you remember about him:"); lines += facts.map { "- \($0.text)" } }
        if !moments.isEmpty {
            lines.append("Earlier conversations this reminds you of:")
            lines += moments.map { "- He said: \"\($0.user)\" You said: \"\($0.reply)\"" }
        }
        return lines.joined(separator: "\n")
    }

    public func recentTurns(_ count: Int) -> [StoredTurn] { Array(saved.turns.sorted { $0.at < $1.at }.suffix(count)) }
    public func facts() -> [StoredFact] { saved.facts }
    public func history() -> [StoredFact] { [] }
    public func threads() -> [JSON] { [] }
    public func counts() -> [String: Int] { ["turns": saved.turns.count, "facts": saved.facts.count, "threads": 0] }

    public func deleteAll() -> [String: Int] {
        let gone = counts()
        saved = Saved()
        try? FileManager.default.removeItem(at: path)
        return gone
    }

    public func close() throws {
        try JSONEncoder().encode(saved).write(to: path, options: .atomic)
    }
}

/// Her turn without her gates: her persona files as the system message, the newest turns as history, then the
/// context line, the clock, what recall found and their words. Not phone-turn's prompt: its replies score nothing of hers.
public final class StubTurn: EvalTurn {
    public let name = "persona + recall, no gates (stub)"
    public let maxTurns: Int
    public private(set) var fired: [String: Int] = Dictionary(uniqueKeysWithValues: Channel.firedNames.map { ($0, 0) })
    let mind: EvalMind
    let memory: EvalMemory
    let system: String
    let options: [String: JSON]
    private var counter = 0

    public init(mind: EvalMind, memory: EvalMemory, personaFolder: URL?, userName: String, city: String,
                options: [String: JSON], maxTurns: Int = 12) {
        self.mind = mind
        self.memory = memory
        self.options = options
        self.maxTurns = maxTurns
        var parts: [String] = []
        if let folder = personaFolder, let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) {
            for name in names.sorted() where name.hasSuffix(".md") && name != "README.md" {
                if let text = try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8) { parts.append(text) }
            }
        }
        parts.append("\(userName) calls you Amika. He lives in \(city).")
        system = parts.joined(separator: "\n\n")
    }

    static func clockLine(_ now: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "EEEE HH:mm"
        return "It is \(f.string(from: now))."
    }

    /// `[tone]"words"` segments, as her persona asks for them; a reply without tags is one untagged segment.
    public static func segments(_ raw: String) -> [(text: String, tone: String)] {
        guard let regex = try? NSRegularExpression(pattern: #"\[([a-z_]+)\]\s*"([^"]*)""#) else { return [] }
        let ns = raw as NSString
        let matches = regex.matches(in: raw, range: NSRange(location: 0, length: ns.length))
        if !matches.isEmpty {  // tagged: her segments, the empty ones dropped
            return matches.map {
                (text: ns.substring(with: $0.range(at: 2)).trimmingCharacters(in: .whitespaces), tone: ns.substring(with: $0.range(at: 1)))
            }.filter { !$0.text.isEmpty }
        }
        let plain = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return plain.isEmpty ? [] : [(text: plain, tone: "")]
    }

    public func turn(text: String, context: String, note: Bool, now: Date, storeNow: Double, seed: Int) throws -> TurnResult {
        var messages = [Message(role: "system", content: system)]
        for t in try memory.recentTurns(maxTurns) {
            messages.append(Message(role: "user", content: t.user))
            messages.append(Message(role: "assistant", content: t.raw))
        }
        let recalled = try memory.recall(text, skipRecent: maxTurns, note: note, mark: true, now: storeNow)
        let lead = note ? "[A note for you to tell him:]" : "[He says:]"
        var last = [context]
        if !recalled.isEmpty { last.append(recalled) }
        last += [Self.clockLine(now), lead, text]
        messages.append(Message(role: "user", content: last.joined(separator: "\n")))
        let reply: MindReply
        do {
            reply = try mind.reply(messages, seed: seed, options: options)
        } catch {
            return TurnResult(error: "\(error)", prompt: messages)
        }
        let segments = Self.segments(reply.raw)
        let spoken = segments.map(\.text).joined(separator: " ")
        if !spoken.isEmpty {
            counter += 1
            try memory.addTurn(StoredTurn(id: "swift-\(counter)-\(Int(storeNow))", user: text, reply: spoken, raw: reply.raw,
                                      kind: note ? "note" : "talk", at: storeNow))
            if !note { _ = try memory.learnFrom(text, at: storeNow) }
        }
        return TurnResult(segments: segments, raw: reply.raw, prompt: messages, stats: reply.stats)
    }

    public func archive(id: String, user: String, reply: String, raw: String, storeNow: Double) throws {
        try memory.addTurn(StoredTurn(id: id, user: user, reply: reply, raw: raw, kind: "talk", at: storeNow))
        _ = try memory.learnFrom(user, at: storeNow)
    }

    public func deleteAll() throws -> [String: Int] { try memory.deleteAll() }
}
