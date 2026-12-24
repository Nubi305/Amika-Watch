import Foundation
import Synchronization
import Testing
@testable import AmikaCore

/// Parity with her Python memory (amika-brain/amika_brain/memory.py): every call the brain's memory tests and the
/// week, follow-up and memory-long evals made on a MemoryStore, and every word rule a test called, replayed on the
/// Swift port. After each call the rows must be the same (a SHA-256 of every row, ids and timestamps included, the
/// clock fixed to the call's), and what the call returned must be the same. Vectors: tools/memory_vectors.py.
@Suite("Her memory on the iPhone: parity with memory.py")
struct MemoryParityTests {
    struct Vectors: Decodable { let scenarios: [Scenario] }
    struct Scenario: Decodable { let id: String; let tz: String; let ops: [Op] }
    struct Op: Decodable {
        let op: String
        let store: Int?
        let name: String?
        let path: String?
        let keep_turns: Int?
        let max_facts: Int?
        let budget_tokens: Int?
        let now: Double?
        let seed_sql: String?
        let args: [MemoryJSON]?
        let kwargs: [String: MemoryJSON]?
        let ret: MemoryJSON?
        let dump: String?
        let raises: String?
        let embed: Bool?
        let rows: [String: [[String]]]?
        let dump_text: String?
        let fresh: Bool?
        private enum CodingKeys: String, CodingKey {
            case op, store, name, path, keep_turns, max_facts, budget_tokens, now, seed_sql, args, kwargs, ret, dump, raises, embed, rows
            case dump_text, fresh
        }
        let hasRet: Bool
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            op = try c.decode(String.self, forKey: .op)
            store = try c.decodeIfPresent(Int.self, forKey: .store)
            name = try c.decodeIfPresent(String.self, forKey: .name)
            path = try c.decodeIfPresent(String.self, forKey: .path)
            keep_turns = try c.decodeIfPresent(Int.self, forKey: .keep_turns)
            max_facts = try c.decodeIfPresent(Int.self, forKey: .max_facts)
            budget_tokens = try c.decodeIfPresent(Int.self, forKey: .budget_tokens)
            now = try c.decodeIfPresent(Double.self, forKey: .now)
            seed_sql = try c.decodeIfPresent(String.self, forKey: .seed_sql)
            args = try c.decodeIfPresent([MemoryJSON].self, forKey: .args)
            kwargs = try c.decodeIfPresent([String: MemoryJSON].self, forKey: .kwargs)
            hasRet = c.contains(.ret)
            ret = hasRet ? try c.decode(MemoryJSON.self, forKey: .ret) : nil
            dump = try c.decodeIfPresent(String.self, forKey: .dump)
            raises = try c.decodeIfPresent(String.self, forKey: .raises)
            embed = try c.decodeIfPresent(Bool.self, forKey: .embed)
            rows = try c.decodeIfPresent([String: [[String]]].self, forKey: .rows)
            dump_text = try c.decodeIfPresent(String.self, forKey: .dump_text)
            fresh = try c.decodeIfPresent(Bool.self, forKey: .fresh)
        }

        /// What differs between the Swift rows and the Python rows: the first lines that are not the same, or, without
        /// the Python rows (only recorded with MEMORY_VECTORS_TEXT=1), the row count.
        func difference(_ mine: String) -> String {
            guard let theirs = dump_text else { return "rows differ (\(mine.split(separator: "\n").count) lines in Swift)" }
            let a = mine.split(separator: "\n", omittingEmptySubsequences: false)
            let b = theirs.split(separator: "\n", omittingEmptySubsequences: false)
            var out: [String] = []
            var section = ""
            for i in 0..<max(a.count, b.count) {
                let x = i < a.count ? String(a[i]) : "<none>", y = i < b.count ? String(b[i]) : "<none>"
                if x.hasPrefix("#") { section = x }
                if x != y { out.append("  \(section) swift  \(x)\n  \(section) python \(y)"); if out.count >= 3 { break } }
            }
            return "rows differ\n" + out.joined(separator: "\n")
        }
    }

    /// Recorded recalls asked again with every fact proposed: how many, how many lines meaning added, and any that lost
    /// a word row, a moment or the follow-up (none may).
    static let proposals = Mutex<(calls: Int, added: Int, displaced: [String])>((0, 0, []))

    struct Tally {
        var compared = 0, rows = 0, returns = 0, functions = 0, embedSkipped = 0, notApplicable = 0, mismatches: [String] = []
        mutating func fail(_ message: String) { mismatches.append(message) }
    }

    static func load(_ name: String) throws -> Vectors {
        if let dir = ProcessInfo.processInfo.environment["MEMORY_PARITY_VECTORS"] {  // debugging: vectors with rows
            return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: URL(fileURLWithPath: "\(dir)/\(name).json")))
        }
        let url = try #require(Bundle.module.url(forResource: "Fixtures/memory/\(name)", withExtension: "json"))
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    // MARK: values

    static func json(_ v: String?) -> MemoryJSON { v.map { .string($0) } ?? .null }
    static func json(_ v: Double?) -> MemoryJSON { v.map { .number($0) } ?? .null }
    static func json(_ f: MemoryFact) -> MemoryJSON {
        .object(["key": .string(f.key), "kind": .string(f.kind), "text": .string(f.text), "at": .number(f.at),
                 "event_on": json(f.eventOn), "person": json(f.person)])
    }
    static func json(_ t: MemoryThread) -> MemoryJSON {
        .object(["key": .string(t.key), "text": .string(t.text), "said_at": .number(t.saidAt), "event_on": json(t.eventOn),
                 "state": .string(t.state), "asked_at": json(t.askedAt), "settled_at": json(t.settledAt)])
    }
    static func json(_ p: MemoryPromise) -> MemoryJSON {
        .object(["turn_id": .string(p.turnId), "n": .number(Double(p.n)), "text": .string(p.text), "said_at": .number(p.saidAt),
                 "state": .string(p.state), "at": json(p.at)])
    }
    static func promise(_ j: MemoryJSON) -> MemoryPromise? {
        guard case .object(let o) = j else { return nil }
        func num(_ k: String) -> Double? { if case .number(let d)? = o[k] { return d }; return nil }
        return MemoryPromise(turnId: o["turn_id"]?.string ?? "", n: Int(num("n") ?? 0), text: o["text"]?.string ?? "",
                             saidAt: num("said_at") ?? 0, state: o["state"]?.string ?? "", at: num("at"))
    }
    static func json(_ day: MemoryDay?) -> MemoryJSON { day.map { .object(["date": .string($0.iso)]) } ?? .null }
    static func json(_ r: MemoryRecall) -> MemoryJSON {
        .object(["facts": .array(r.facts.map { .string($0) }), "moments": .array(r.moments.map { .string($0) }),
                 "follow_up": .string(r.followUp), "check": .string(r.check), "say": strings(r.say), "block": .string(r.block())])
    }
    static func strings(_ list: [String]) -> MemoryJSON { .array(list.map { .string($0) }) }

    static func thread(_ j: MemoryJSON) -> MemoryThread? {
        guard case .object(let o) = j else { return nil }
        func num(_ k: String) -> Double? { if case .number(let d)? = o[k] { return d }; return nil }
        return MemoryThread(key: o["key"]?.string ?? "", text: o["text"]?.string ?? "", saidAt: num("said_at") ?? 0,
                            eventOn: o["event_on"]?.string, state: o["state"]?.string ?? "", askedAt: num("asked_at"),
                            settledAt: num("settled_at"))
    }

    static func day(_ j: MemoryJSON?) -> MemoryDay? {
        guard case .object(let o)? = j, let iso = o["date"]?.string else { return nil }
        return MemoryDay.fromISO(iso)
    }

    static func cell(_ s: String) -> MemoryValue {
        let tag = s.first, body = String(s.dropFirst())
        func bytes() -> [UInt8] {
            var out: [UInt8] = []
            var i = body.startIndex
            while i < body.endIndex {
                let j = body.index(i, offsetBy: 2)
                out.append(UInt8(body[i..<j], radix: 16)!)
                i = j
            }
            return out
        }
        switch tag {
        case "i": return .int(Int64(body)!)
        case "f": return .real(Double(bitPattern: UInt64(body, radix: 16)!))
        case "s": return .text(String(decoding: bytes(), as: UTF8.self))
        case "b": return .blob(bytes())
        default: return .null
        }
    }

    /// Positional and keyword arguments by name, as Python binds them.
    struct Args {
        var values: [String: MemoryJSON] = [:]
        init(_ names: [String], _ args: [MemoryJSON], _ kwargs: [String: MemoryJSON]) {
            for (name, value) in zip(names, args) { values[name] = value }
            for (name, value) in kwargs { values[name] = value }
        }
        func str(_ k: String) -> String? { values[k]?.string }
        func num(_ k: String) -> Double? { if case .number(let d)? = values[k] { return d }; return nil }
        func int(_ k: String) -> Int? { num(k).map { Int($0) } }
        func bool(_ k: String) -> Bool? { if case .bool(let b)? = values[k] { return b }; return nil }
        subscript(_ k: String) -> MemoryJSON? { values[k] }
    }

    // MARK: replay

    static func call(_ store: MemoryStore, _ name: String, _ a: Args) throws -> MemoryJSON? {
        switch name {
        case "add_turn":
            try store.addTurn(turnId: a.str("turn_id") ?? "", userText: a.str("user_text") ?? "", replyText: a.str("reply_text") ?? "",
                              replyRaw: a.str("reply_raw") ?? "", kind: a.str("kind") ?? "talk", at: a.num("at"))
            return .null
        case "cut_turn":
            try store.cutTurn(turnId: a.str("turn_id") ?? "", replyText: a.str("reply_text") ?? "", replyRaw: a.str("reply_raw") ?? "")
            return .null
        case "drop_turn":
            try store.dropTurn(turnId: a.str("turn_id") ?? "")
            return .null
        case "recent_turns":
            return .array(try store.recentTurns(a.int("count") ?? 0).map {
                .object(["turn_id": .string($0.turnId), "at": .number($0.at), "kind": .string($0.kind), "user_text": .string($0.userText),
                         "reply_text": .string($0.replyText), "reply_raw": .string($0.replyRaw)])
            })
        case "learn":
            return .bool(try store.learn(key: a.str("key") ?? "", kind: a.str("kind") ?? "", text: a.str("text") ?? "", at: a.num("at"),
                                         eventOn: a.str("event_on"), person: a.str("person"), turnId: a.str("turn_id")))
        case "why":
            guard let w = try store.why(key: a.str("key") ?? "") else { return .null }
            return .object(["key": .string(w.key), "kind": .string(w.kind), "text": .string(w.text), "said_at": .number(w.saidAt),
                            "valid_from": .number(w.validFrom), "turn_id": json(w.turnId), "turn": json(w.turn),
                            "seen": .number(Double(w.seen)), "used": .number(Double(w.used)), "used_at": json(w.usedAt),
                            "sure": .string(w.sure), "event_on": json(w.eventOn),
                            "before": .array(w.before.map { .object(["text": .string($0.text), "valid_from": .number($0.validFrom),
                                                                     "valid_until": .number($0.validUntil), "why": .string($0.why)]) })])
        case "retire":
            return .bool(try store.retire(key: a.str("key") ?? "", at: a.num("at"), why: a.str("why") ?? "retired"))
        case "history":
            return .array(try store.history().map { json(MemoryFact(key: $0.key, kind: $0.kind, text: $0.text, at: $0.at)) })
        case "people":
            return .object(Dictionary(try store.people().map { ($0.name, MemoryJSON.string($0.relation)) }, uniquingKeysWith: { $1 }))
        case "learn_from":
            return .number(Double(try store.learnFrom(a.str("user_text") ?? "", at: a.num("at"), turnId: a.str("turn_id"))))
        case "threads":
            return .array(try store.threads().map(json))
        case "forget_thread":
            return .bool(try store.forgetThread(at: a.num("at")))
        case "is_forget":
            return .bool(try store.isForget(a.str("text") ?? "", at: a.num("at")))
        case "forget_spoken":
            guard let f = try store.forgetSpoken(a.str("text") ?? "", at: a.num("at"), turnId: a.str("turn_id"), before: a.str("before"),
                                                     care: a["care"] == .bool(true)) else { return .null }
            func list(_ s: [String]) -> MemoryJSON { .array(s.map { .string($0) }) }
            return .object(["state": .string(f.state.rawValue), "quote": .string(f.quote), "private": .bool(f.isPrivate),
                            "left": .number(Double(f.left)), "turns": list(f.turns), "texts": list(f.texts)])
        case "flag_turn":
            return strings(try store.flagTurn(turnId: a.str("turn_id") ?? "").ids)
        case "mark_care":
            try store.markCare(turnId: a.str("turn_id") ?? "")
            return .null
        case "due_thread":
            return try store.dueThread(today: day(a["today"])).map(json) ?? .null
        case "mark_asked":
            try store.markAsked(key: a.str("key") ?? "", at: a.num("at"))
            return .null
        case "nightly":
            let n = try store.nightly(at: a.num("at"))
            return .object(["expired": .number(Double(n.expired)), "settled": .number(Double(n.settled)),
                            "merged": .number(Double(n.merged)), "marks": .number(Double(n.marks))])
        case "promises":
            return .array(try store.promises(at: a.num("at")).map(json))
        case "due_promise":
            return try store.duePromise(at: a.num("at")).map(json) ?? .null
        case "mark_promise":
            return .bool(try store.markPromise(turnId: a.str("turn_id") ?? "", n: a.int("n") ?? 0, state: a.str("state") ?? "", at: a.num("at")))
        case "learn_inferred":
            guard case .array(let items)? = a["sentences"] else { return .number(0) }
            return .number(Double(try store.learnInferred(items, at: a.num("at"), said: a.str("said"), turnId: a.str("turn_id"))))
        case "facts":
            return .array(try store.facts().map(json))
        case "recall":
            // Meaning's proposals never displace (docs/MEANING.md, the wiring): every fact proposed, before the recorded
            // call (mark false: nothing written), keeps each line, moment and follow-up the call itself gives.
            let message = a.str("message") ?? "", skip = a.int("skip_recent") ?? 12, most = a.int("max_facts") ?? 12
            let moments = a.int("max_moments") ?? 2, budget = a.int("budget_tokens"), note = a.bool("note") ?? false
            let all = try store.facts().enumerated().map { MemoryProposal(key: $0.element.key, closeness: Float(($0.offset * 7919) % 101) / 100) }
            let proposed = try store.recall(message, skipRecent: skip, maxFacts: most, maxMoments: moments, budgetTokens: budget,
                                            note: note, mark: false, calm: a.bool("calm") ?? true, proposed: all)
            let found = try store.recall(message, skipRecent: skip, maxFacts: most, maxMoments: moments, budgetTokens: budget,
                                         note: note, mark: a.bool("mark") ?? true, calm: a.bool("calm") ?? true, proposed: [])  // none: memory.py's recall
            Self.proposals.withLock {
                $0.calls += 1
                $0.added += proposed.facts.count - found.facts.count
                let lost = found.facts.filter { !proposed.facts.contains($0) }
                if !lost.isEmpty || proposed.moments != found.moments || proposed.followUp != found.followUp {
                    $0.displaced.append("\(message.prefix(80)): lost \(lost.prefix(2))")
                }
            }
            return json(found)
        case "counts":
            let c = try store.counts()
            return .object(["turns": .number(Double(c.turns)), "facts": .number(Double(c.facts))])
        case "wipe":
            let c = try store.wipe()
            return .object(["turns": .number(Double(c.turns)), "facts": .number(Double(c.facts))])
        case "close":
            store.close()
            return .null
        case "fill_vectors":
            return .number(0)  // no embedding model on the iPhone (recall by meaning is off)
        default:
            return nil
        }
    }

    static let signatures: [String: [String]] = [
        "add_turn": ["turn_id", "user_text", "reply_text", "reply_raw", "kind", "at"],
        "cut_turn": ["turn_id", "reply_text", "reply_raw"], "drop_turn": ["turn_id"], "recent_turns": ["count"],
        "learn": ["key", "kind", "text", "at", "event_on", "person", "turn_id"], "retire": ["key", "at", "why"],
        "learn_from": ["user_text", "at", "turn_id"], "why": ["key"],
        "forget_thread": ["at"], "forget_spoken": ["text", "at", "turn_id", "before", "care"], "is_forget": ["text", "at"], "flag_turn": ["turn_id"], "mark_care": ["turn_id"], "due_thread": ["today"], "mark_asked": ["key", "at"], "promises": ["at"], "nightly": ["at"], "due_promise": ["at"], "mark_promise": ["turn_id", "n", "state", "at"],
        "promises_in": ["reply_text"], "promise_line": ["promise"], "learn_inferred": ["sentences", "at", "said", "turn_id"],
        "recall": ["message", "skip_recent", "max_facts", "max_moments", "budget_tokens", "note", "mark", "calm"], "fill_vectors": ["limit"],
        // module functions
        "stem": ["word"], "stems": ["text"], "words": ["text"], "one_line": ["text", "limit"], "tokens": ["text"],
        "event_date": ["text", "said"], "event_day": ["text", "said"], "when_label": ["day", "today"], "is_diet": ["text"],
        "diet_rank": ["text"], "asks_about_food": ["message"], "chunks_from": ["user_text", "limit", "skip"],
        "facts_from": ["user_text"], "thread_of": ["chunk", "said_on"], "opens_with_greeting": ["message"],
        "follow_up_moment": ["message"], "thread_due": ["thread", "today"], "follow_up_line": ["thread", "today"],
        "people_from": ["user_text", "known"], "unsaid": ["text", "said", "initial"], "stated_name": ["user_text"],
        "topics_asked": ["message"], "names_of_roles": ["text"], "is_anothers": ["text"], "whose": ["text"], "days_asked": ["message", "today"],
    ]

    static func function(_ name: String, _ a: Args, zone: TimeZone) -> MemoryJSON? {
        let R = MemoryRules.self
        switch name {
        case "stem": return .string(R.stem(a.str("word") ?? ""))
        case "stems": return strings(R.stems(a.str("text") ?? "").sorted())
        case "words": return strings(R.words(a.str("text") ?? "").sorted())
        case "one_line": return .string(R.oneLine(a.str("text") ?? "", limit: a.int("limit") ?? R.maxFactChars))
        case "tokens": return .number(Double(R.tokens(a.str("text") ?? "")))
        case "event_date": return json(day(a["said"]).flatMap { R.eventDate(a.str("text") ?? "", said: $0) })
        case "event_day": return json(day(a["said"]).flatMap { R.eventDay(a.str("text") ?? "", said: $0) })
        case "when_label":
            guard let d = day(a["day"]), let t = day(a["today"]) else { return nil }
            return .string(R.whenLabel(d, today: t))
        case "is_diet": return .bool(R.isDiet(a.str("text") ?? ""))
        case "diet_rank": return .number(Double(R.dietRank(a.str("text") ?? "")))
        case "asks_about_food": return .bool(R.asksAboutFood(a.str("message") ?? ""))
        case "chunks_from":
            var skip: [String] = []
            if case .array(let list)? = a["skip"] { skip = list.compactMap(\.string) }
            return strings(R.chunksFrom(a.str("user_text") ?? "", limit: a.int("limit") ?? 200, skip: skip))
        case "facts_from":
            return .array(R.factsFrom(a.str("user_text") ?? "").map { .array([.string($0.key), .string($0.kind), .string($0.text)]) })
        case "thread_of":
            guard let said = day(a["said_on"]) else { return nil }
            return R.threadOf(a.str("chunk") ?? "", saidOn: said).map { .array([json($0.day), .string($0.why.rawValue)]) } ?? .null
        case "opens_with_greeting": return .bool(R.opensWithGreeting(a.str("message") ?? ""))
        case "promises_in": return strings(R.promisesIn(a.str("reply_text") ?? ""))
        case "promise_line":
            guard let p = a["promise"].flatMap(promise) else { return nil }
            return .string(R.promiseLine(p))
        case "follow_up_moment": return R.followUpMoment(a.str("message") ?? "").map { .string($0.rawValue) } ?? .null
        case "thread_due":
            guard let t = a["thread"].flatMap(thread), let today = day(a["today"]) else { return nil }
            return .bool(R.threadDue(t, today: today, zone: zone))
        case "follow_up_line":
            guard let t = a["thread"].flatMap(thread), let today = day(a["today"]) else { return nil }
            return .string(R.followUpLine(t, today: today, zone: zone))
        case "people_from":
            var known: [String: String] = [:]
            if case .object(let o)? = a["known"] { for (k, v) in o { known[k] = v.string ?? "" } }
            return .array(R.peopleFrom(a.str("user_text") ?? "", known: known).map { .array([.string($0.name), .string($0.relation)]) })
        case "unsaid": return strings(R.unsaid(a.str("text") ?? "", said: a.str("said") ?? "", initial: a.bool("initial") ?? false))
        case "stated_name": return .string(R.statedName(a.str("user_text") ?? ""))
        case "topics_asked": return strings(R.topicsAsked(a.str("message") ?? "").sorted())
        case "names_of_roles": return .array(R.namesOfRoles(a.str("text") ?? "").map { .array([.string($0.role), .string($0.name)]) })
        case "is_anothers": return .bool(R.isAnothers(a.str("text") ?? ""))
        case "whose": return .string(R.whose(a.str("text") ?? ""))
        case "days_asked":
            guard let today = day(a["today"]) else { return nil }
            return R.daysAsked(a.str("message") ?? "", today: today).map { .array([json($0.first), json($0.last)]) } ?? .null
        default: return nil
        }
    }

    /// The brain's tests that check the Mac and not her memory: each is left out here, by name, with why; the
    /// second one's behaviour has its own Swift test (MemoryStoreTests).
    static let notOnThePhone: [String: String] = [
        "tests/test_memory.py::test_it_refuses_to_live_in_the_repository":
            "the Mac's guard against a memory file inside the git checkout; the iPhone app has no checkout",
        "tests/test_memory.py::test_a_wipe_that_cannot_remove_the_file_still_leaves_her_a_memory_that_works":
            "patches Python's Path.unlink to fail; MemoryStoreTests makes the Swift remover fail the same way",
        "tests/test_forget_that.py::test_a_delete_that_fails_says_so_and_keeps_everything":
            "patches a Python function to fail; ForgetSaidTests makes the disk refuse the delete",
        "tests/test_forget_that.py::test_a_read_that_still_finds_it_is_a_failure":
            "patches Python functions to delete nothing; ForgetSaidTests puts the words back with a trigger",
    ]

    static func replay(_ scenario: Scenario, _ tally: inout Tally) throws {
        // these empty the Mac's take-back tables with SQL, and the phone's record is another table: ForgetSaidTests
        // `whatItChangedIsAsItWas` asks for the same with the phone's record emptied
        let noRecord = scenario.id.hasPrefix("tests/test_forget_that.py::test_what_it_changed_is_as_it_was[") && scenario.id.hasSuffix("-False]")
        if noRecord || notOnThePhone[scenario.id] != nil { tally.notApplicable += 1; return }
        let zone = try #require(TimeZone(identifier: scenario.tz))
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("amika-memory-parity-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        var stores: [Int: MemoryStore] = [:]
        var broken = Set<Int>()
        for (index, op) in scenario.ops.enumerated() {
            let at = "\(scenario.id) op \(index) \(op.op) \(op.name ?? "")"
            switch op.op {
            case "open":
                let file = home.appendingPathComponent("\(op.path ?? "p")/memory.sqlite3")
                if op.seed_sql != nil || op.fresh == true {
                    for suffix in ["", "-wal", "-shm", "-journal"] { try? FileManager.default.removeItem(atPath: file.path + suffix) }
                }
                if let sql = op.seed_sql {
                    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                    let db = try MemoryDB(path: file.path)
                    try db.script(sql)
                    db.close()
                }
                let now = op.now ?? 0
                do {
                    let store = try MemoryStore(path: file, keepTurns: op.keep_turns ?? 5000, maxFacts: op.max_facts ?? 2000,
                                                clock: { now }, budgetTokens: op.budget_tokens ?? 140, zone: zone)
                    if op.raises != nil { tally.fail("\(at): Python raised \(op.raises!), Swift opened"); broken.insert(op.store!); continue }
                    stores[op.store!] = store
                    if let dump = op.dump {
                        tally.rows += 1
                        let mine = MemorySHA256.hex(try store.canonicalDump().utf8)
                        if mine != dump { tally.fail("\(at): after open " + op.difference(try store.canonicalDump())) }
                    }
                } catch {
                    if op.raises == nil { tally.fail("\(at): Swift threw \(error)") }
                    broken.insert(op.store!)
                }
            case "load":
                guard let store = stores[op.store!] else { continue }
                var rows: [String: [[MemoryValue]]] = [:]
                for (table, list) in op.rows ?? [:] { rows[table] = list.map { $0.map(cell) } }
                try store.load(rows: rows)
            case "call":
                guard let n = op.store, !broken.contains(n), let store = stores[n], let name = op.name else { continue }
                if op.embed == true { tally.embedSkipped += 1; continue }
                let now = op.now ?? 0
                store.clock = { now }
                let a = Args(signatures[name] ?? [], op.args ?? [], op.kwargs ?? [:])
                tally.compared += 1
                var got: MemoryJSON?
                do {
                    got = try call(store, name, a)
                    if op.raises != nil { tally.fail("\(at): Python raised \(op.raises!), Swift did not") }
                } catch {
                    if op.raises == nil { tally.fail("\(at): Swift threw \(error)") }
                    continue
                }
                if op.hasRet, op.raises == nil {
                    tally.returns += 1
                    if got != op.ret { tally.fail("\(at): returned\n  swift  \(String(describing: got))\n  python \(String(describing: op.ret))") }
                }
                if let dump = op.dump, name != "close" {
                    tally.rows += 1
                    let mine = try store.canonicalDump()
                    if MemorySHA256.hex(mine.utf8) != dump { tally.fail("\(at): " + op.difference(mine)) }
                }
            case "fn":
                guard let name = op.name else { continue }
                let a = Args(signatures[name] ?? [], op.args ?? [], op.kwargs ?? [:])
                tally.functions += 1
                let got = function(name, a, zone: zone)
                if got != op.ret { tally.fail("\(at): returned\n  swift  \(String(describing: got))\n  python \(String(describing: op.ret))") }
            default:
                tally.fail("\(at): unknown op")
            }
        }
        for store in stores.values { store.close() }
    }

    static func run(_ file: String) throws -> Tally {
        var tally = Tally()
        var firsts: [String] = []
        for scenario in try load(file).scenarios {
            let before = tally.mismatches.count
            try replay(scenario, &tally)
            if tally.mismatches.count > before { firsts.append(tally.mismatches[before]) }
        }
        print("MEMORY-PARITY \(file): \(tally.compared) store calls, \(tally.rows) row checks, \(tally.returns) returns, "
              + "\(tally.functions) rule calls, \(tally.embedSkipped) skipped (recall by meaning), "
              + "\(tally.notApplicable) scenarios not for the phone, \(tally.mismatches.count) mismatches")
        print("MEMORY-PARITY \(file): \(firsts.count) scenarios differ; the first mismatch of each:")
        for m in firsts.prefix(40) { print("MISMATCH \(m.prefix(1500))") }
        return tally
    }

    @Test("the brain's memory tests: every call and every row the same as memory.py")
    func brainTests() throws {
        let tally = try MemoryParityTests.run("brain")
        #expect(tally.compared > 1000)
        #expect(tally.mismatches.count == 0)
        let p = Self.proposals.withLock { $0 }
        print("MEMORY-PROPOSALS \(p.calls) recalls asked again with every fact proposed; \(p.added) lines added; \(p.displaced.count) displaced")
        #expect(p.calls > 0 && p.displaced.isEmpty, "\(p.displaced.prefix(5))")
    }

    @Test("the week, follow-up and memory-long evals: every call and every row the same as memory.py")
    func evalScripts() throws {
        let tally = try MemoryParityTests.run("evals")
        #expect(tally.compared > 1000)
        #expect(tally.mismatches.count == 0)
        let p = Self.proposals.withLock { $0 }
        #expect(p.calls > 0 && p.displaced.isEmpty, "\(p.displaced.prefix(5))")
    }
}
