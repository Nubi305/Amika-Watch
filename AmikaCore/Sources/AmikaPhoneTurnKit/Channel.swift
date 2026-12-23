import AmikaCore
import Foundation

/// The character eval's channel (testkit/evals/amika_evals/character/brains.py): one JSON request a line on stdin, one
/// answer a line on stdout, in order. Every request carries her clock (`clock.mind`: the minute her context says;
/// `clock.store`: when her memory writes, null for now) and the seed for her next model call. The ops and their
/// arguments are brains.py's PROTOCOL; test_brains.py checks this file answers exactly those.
public final class Channel {
    public static let protocolVersion = 1
    public static let firedNames = ["honesty", "crisis", "recall", "story", "canon", "day", "name"]

    /// Builds the pieces at `open`/`start`; a test hands in its own.
    public struct Pieces {
        public var mind: (_ url: String, _ model: String) -> EvalMind
        public var memory: (_ path: URL) throws -> EvalMemory
        /// `options`: the variant's model options; `settings`: its mind's (mind.json, e.g. exact_history).
        public var turn: (_ mind: EvalMind, _ memory: EvalMemory, _ persona: URL?, _ user: String, _ city: String,
                          _ options: [String: JSON], _ settings: [String: JSON], _ maxTurns: Int) throws -> EvalTurn
        public init(mind: @escaping (String, String) -> EvalMind, memory: @escaping (URL) throws -> EvalMemory,
                    turn: @escaping (EvalMind, EvalMemory, URL?, String, String, [String: JSON], [String: JSON], Int) throws -> EvalTurn) {
            self.mind = mind; self.memory = memory; self.turn = turn
        }

        /// A mind by URL: llama-server (or Ollama's OpenAI endpoint) at `url`, or the echo mind for "" or "echo".
        public static func urlMind(_ url: String, _ model: String) -> EvalMind {
            if url.isEmpty || url == "echo" { return EchoMind() }
            return LlamaServerMind(baseURL: URL(string: url) ?? URL(string: "http://127.0.0.1:8080")!, model: model)
        }

        /// For the channel's tests: the stubs (no gates, a JSON memory), with the mind by URL.
        public static var stubs: Pieces { Pieces(
            mind: urlMind,
            memory: { StubMemory(path: $0) },
            turn: { mind, memory, persona, user, city, options, _, maxTurns in
                StubTurn(mind: mind, memory: memory, personaFolder: persona, userName: user, city: city, options: options,
                         maxTurns: maxTurns) }) }

        /// Hers: AmikaCore's turn (BrainSession, phone-turn's gates) on AmikaCore's MemoryStore (phone-memory's
        /// SQLite), with the mind by URL (the executables swap in the phone's engine).
        public static var core: Pieces { Pieces(
            mind: urlMind,
            memory: { try CoreMemory(path: $0) },
            turn: { mind, memory, persona, user, city, options, settings, maxTurns in
                try CoreTurn(mind: mind, memory: memory, personaFolder: persona, userName: user, city: city, options: options,
                             settings: settings, maxTurns: maxTurns) }) }
    }

    let pieces: Pieces
    var mind: EvalMind?
    var memory: EvalMemory?
    var brain: EvalTurn?
    var persona: URL?
    var userName = "", city = ""
    var options: [String: JSON] = [:]
    var settings: [String: JSON] = [:]
    var now = Date(timeIntervalSince1970: 0)
    var storeNow: Double?
    var seed = 0
    /// The route op's own route state (RouteMirror), for a brain that has none.
    var router: RouteMirror?

    /// A turn's route fields; a turn with no route (a note of hers, the stub turn) is her mind's.
    static func routeFields(_ routed: RoutedTurn?) -> [String: JSON] {
        routed?.fields ?? ["path": "her", "acted": false, "acted_by": "", "actions": .array([])]
    }

    public init(pieces: Pieces = .stubs) { self.pieces = pieces }

    /// The minute her context says, read as given (no zone), as the Python harness's naive datetimes are.
    static func minute(_ text: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm"] {
            f.dateFormat = format
            if let d = f.date(from: text) { return d }
        }
        return nil
    }

    /// Answers until `bye` or the end of input.
    public func run(read: () -> String?, write: (String) -> Void) {
        while let line = read() {
            if line.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            let (answer, last) = handle(line)
            write(answer.line())
            if last { break }
        }
        try? memory?.close()
    }

    /// One request line → its answer, and whether it was the last.
    public func handle(_ line: String) -> (JSON, Bool) {
        let request: JSON
        do { request = try JSON.parse(line) } catch { return (["id": nil, "ok": false, "error": "not JSON"], false) }
        let id = request["id"] ?? nil
        if let clock = request["clock"] {
            if let m = clock["mind"]?.string, let d = Self.minute(m) { now = d }
            storeNow = clock["store"]?.double
        }
        if let s = request["seed"]?.int { seed = s }
        let op = request["op"]?.string ?? ""
        do {
            var answer = try perform(op, request)
            answer["id"] = id
            answer["ok"] = true
            return (.object(answer), op == "bye")
        } catch {
            return (["id": id, "ok": false, "error": .string("\(error)")], false)
        }
    }

    struct Refused: Error, CustomStringConvertible { let description: String }

    func need<T>(_ value: T?, _ op: String) throws -> T {
        guard let value else { throw Refused(description: "\(op) before open/start") }
        return value
    }

    var at: Double { storeNow ?? Date().timeIntervalSince1970 }

    func perform(_ op: String, _ r: JSON) throws -> [String: JSON] {
        switch op {
        // ops:
        case "hello":
            return ["brain": "swift", "protocol": .number(Double(Self.protocolVersion)),
                    "pieces": ["turn": .string(brain?.name ?? "not started"), "memory": .string(memory?.name ?? "not open"),
                               "mind": .string(mind?.name ?? "not open")]]
        case "open":
            userName = r["persona"]?["user_name"]?.string ?? ""
            city = r["persona"]?["city"]?.string ?? ""
            persona = (r["persona"]?["folder"]?.string ?? r["persona"]?["shipped"]?.string).map { URL(fileURLWithPath: $0) }
            options = r["variant"]?["options"]?.object ?? [:]
            settings = r["variant"]?["mind"]?.object ?? [:]
            router = nil
            let made = pieces.mind(r["mind_url"]?.string ?? "", r["model"]?.string ?? "")
            mind = made
            memory = try pieces.memory(URL(fileURLWithPath: try need(r["store"]?.string, op)))
            return ["pieces": ["mind": .string(made.name), "memory": .string(memory!.name)]]
        case "start":
            let made = try pieces.turn(try need(mind, op), try need(memory, op), persona, userName, city, options, settings,
                                   r["max_turns"]?.int ?? 12)
            try made.startLearning(r["learn"]?.bool ?? false)
            brain = made
            router = nil
            return ["max_turns": .number(Double(made.maxTurns)), "pieces": ["turn": .string(made.name)]]
        case "turn":
            let got = try need(brain, op).turn(text: r["text"]?.string ?? "", context: r["context"]?.string ?? "",
                                               note: r["note"]?.bool ?? false, now: now, storeNow: at, seed: seed)
            return ["segments": .array(got.segments.map { ["text": .string($0.text), "tone": .string($0.tone)] }),
                    "error": .string(got.error), "raw": .string(got.raw), "prompt": .array(got.prompt.map(\.json)),
                    "stats": .object(got.stats), "spliced": ""].merging(Self.routeFields(got.routed)) { $1 }
        case "route":
            // The app's route alone, no model asked (phone-eval: the Python brain takes the same route). A case's
            // first line resets it (`reset`), as does open/start; `mac` as mind.json's, else the variant's.
            if r["reset"]?.bool == true || router == nil { router = try RouteMirror(setting: r["mac"] ?? settings["mac"]) }
            var mirror = try need(router, op)
            let got = mirror.route(r["text"]?.string ?? "", now: now)
            router = mirror
            return Self.routeFields(got).merging(["line": got.route.line.map(JSON.string) ?? .null]) { $1 }
        case "speaks_first":
            // speaks-first: her first word written ahead as the app writes it (CoreTurn.speaksFirst); her turn only.
            guard let core = try need(brain, op) as? CoreTurn else { throw Refused(description: "speaks_first needs her turn (CoreTurn)") }
            let asked = Set((r["asked"]?.array ?? []).compactMap(\.string))
            if r["kind"]?.string == "plan" {
                return try core.speaksFirstPlan(now: now, storeNow: at, seed: seed, asked: asked,
                                                eventLines: r["event_lines"]?.bool ?? SpeaksFirstPlan.eventLinesDefault)
            }
            guard let kind = r["kind"]?.string.flatMap(SpeaksFirstKind.init(rawValue:)) else {
                throw Refused(description: "speaks_first: kind is morning, follow_up, check_in or plan")
            }
            guard let fireAt = r["fire_at"]?.string.flatMap(Self.minute) else { throw Refused(description: "speaks_first: fire_at") }
            return try core.speaksFirst(kind: kind, fireAt: fireAt, now: now, storeNow: at, seed: seed,
                                        closedMorning: r["closed_morning"]?.bool ?? false, asked: asked)
        case "speaks_up":
            // speaks-up: a made-up day on one kept ledger (SpeaksUpDay): plan (the app's write-ahead), heard, rung.
            guard let core = try need(brain, op) as? CoreTurn else { throw Refused(description: "speaks_up needs her turn (CoreTurn)") }
            // (its steps are not ops of the channel: matched without `case` lines, which the harness's op list reads)
            let step = r["do"]?.string ?? ""
            if step == "plan" {
                return try core.speaksUpPlan(now: now, storeNow: at, seed: seed,
                                             settings: CoreTurn.daySettings(quiet: r["quiet"]?.string, budget: r["budget"]?.int),
                                             eventLines: r["event_lines"]?.bool ?? SpeaksFirstPlan.eventLinesDefault)
            }
            if step == "heard" {
                return try core.speaksUpHeard(r["text"]?.string ?? "", flagged: r["flagged"]?.bool ?? false, now: now, storeNow: at)
            }
            if step == "rung" { return core.speaksUpRung(now: now, storeNow: at) }
            if step == "reset" { core.day = SpeaksUpDay(); return [:] }
            throw Refused(description: "speaks_up: do is plan, heard, rung or reset")
        case "recall":
            return ["block": .string(try need(memory, op).recall(r["text"]?.string ?? "", skipRecent: r["max_turns"]?.int ?? 12,
                                                                 note: r["note"]?.bool ?? false, mark: r["mark"]?.bool ?? true,
                                                                 now: at))]
        case "fired":
            let fired = brain?.fired ?? [:]
            return Dictionary(uniqueKeysWithValues: Self.firedNames.map { ($0, JSON.number(Double(fired[$0] ?? 0))) })
        case "archive":
            try need(brain, op).archive(id: r["turn_id"]?.string ?? "", user: r["user"]?.string ?? "",
                                        reply: r["reply"]?.string ?? "", raw: r["raw"]?.string ?? "", storeNow: at)
            return ["learning": .bool(brain?.learnWaiting ?? false)]
        case "wait_learning":
            return try brain?.learnNow(now: now) ?? [:]
        case "add_turn":
            try need(memory, op).addTurn(StoredTurn(id: r["turn_id"]?.string ?? "", user: r["user"]?.string ?? "",
                                                    reply: r["reply"]?.string ?? "", raw: r["raw"]?.string ?? "",
                                                    kind: r["kind"]?.string ?? "talk", at: r["at"]?.double ?? at))
            return [:]
        case "learn":
            try need(memory, op).learn(key: r["key"]?.string ?? "", kind: r["kind"]?.string ?? "said",
                                       text: r["text"]?.string ?? "", at: r["at"]?.double ?? at)
            return [:]
        case "learn_from":
            return ["count": .number(Double(try need(memory, op).learnFrom(r["text"]?.string ?? "", at: r["at"]?.double ?? at)))]
        case "facts":
            return ["facts": .array(try need(memory, op).facts().map(\.json))]
        case "history":
            return ["facts": .array(try need(memory, op).history().map(\.json))]
        case "threads":
            return ["threads": .array(try need(memory, op).threads())]
        case "counts":
            return ["counts": .object(try need(memory, op).counts().mapValues { .number(Double($0)) })]
        case "delete_all":
            let gone = try need(brain, op).deleteAll()
            return ["deleted": .object(gone.mapValues { .number(Double($0)) })]
        case "close_store":
            brain = nil
            try memory?.close()
            memory = nil
            return [:]
        case "stop":
            brain = nil
            return [:]
        case "bye":
            return [:]
        // end ops
        default:
            throw Refused(description: "no op \(op.isEmpty ? "(none)" : op)")
        }
    }
}
