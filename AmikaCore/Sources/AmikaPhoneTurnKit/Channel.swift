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
        public var memory: (_ path: URL) -> EvalMemory
        public var turn: (_ mind: EvalMind, _ memory: EvalMemory, _ persona: URL?, _ user: String, _ city: String,
                          _ options: [String: JSON], _ maxTurns: Int) -> EvalTurn
        public init(mind: @escaping (String, String) -> EvalMind, memory: @escaping (URL) -> EvalMemory,
                    turn: @escaping (EvalMind, EvalMemory, URL?, String, String, [String: JSON], Int) -> EvalTurn) {
            self.mind = mind; self.memory = memory; self.turn = turn
        }

        /// Today's: the stubs, with llama-server as her mind (or the echo mind for `mind_url` "echo").
        public static var stubs: Pieces { Pieces(
            mind: { url, model in
                if url.isEmpty || url == "echo" { return EchoMind() }
                return LlamaServerMind(baseURL: URL(string: url) ?? URL(string: "http://127.0.0.1:8080")!, model: model)
            },
            memory: { StubMemory(path: $0) },
            turn: { StubTurn(mind: $0, memory: $1, personaFolder: $2, userName: $3, city: $4, options: $5, maxTurns: $6) }) }
    }

    let pieces: Pieces
    var mind: EvalMind?
    var memory: EvalMemory?
    var brain: EvalTurn?
    var persona: URL?
    var userName = "", city = ""
    var options: [String: JSON] = [:]
    var now = Date(timeIntervalSince1970: 0)
    var storeNow: Double?
    var seed = 0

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
            let made = pieces.mind(r["mind_url"]?.string ?? "", r["model"]?.string ?? "")
            mind = made
            memory = pieces.memory(URL(fileURLWithPath: try need(r["store"]?.string, op)))
            return ["pieces": ["mind": .string(made.name), "memory": .string(memory!.name)]]
        case "start":
            let made = pieces.turn(try need(mind, op), try need(memory, op), persona, userName, city, options,
                                   r["max_turns"]?.int ?? 12)
            brain = made
            return ["max_turns": .number(Double(made.maxTurns)), "pieces": ["turn": .string(made.name)]]
        case "turn":
            let got = try need(brain, op).turn(text: r["text"]?.string ?? "", context: r["context"]?.string ?? "",
                                               note: r["note"]?.bool ?? false, now: now, storeNow: at, seed: seed)
            return ["segments": .array(got.segments.map { ["text": .string($0.text), "tone": .string($0.tone)] }),
                    "error": .string(got.error), "raw": .string(got.raw), "prompt": .array(got.prompt.map(\.json)),
                    "stats": .object(got.stats), "spliced": ""]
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
            return ["learning": false]
        case "wait_learning":
            return [:]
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
