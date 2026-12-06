import AmikaCore
import Foundation

// Her own pieces behind the channel: AmikaCore's MemoryStore (phone-memory: SQLite, equal to memory.py) and her turn,
// BrainSession (phone-turn: brain.py's prompt, reading and gates), with the eval's mind as her model. The glue here is
// the eval's own: the turn's seed and options on each model call. Her BrainMemory is AmikaCore's MemoryStoreBrainMemory
// (brain.py `_archive`), the one the app uses (the lead's decision). Not phone-turn's or phone-memory's files.

/// Her memory: AmikaCore's MemoryStore on the store's path, its clock the eval's (`clock.store`).
public final class CoreMemory: EvalMemory {
    public let name = "MemoryStore (AmikaCore, SQLite: phone-memory)"
    public let store: MemoryStore

    public init(path: URL) throws {
        let box = NowBox()
        store = try MemoryStore(path: path, clock: { box.value })
        self.box = box
    }

    private let box: NowBox
    private final class NowBox: @unchecked Sendable {
        private let lock = NSLock()
        private var _value = Date().timeIntervalSince1970
        var value: Double {
            get { lock.lock(); defer { lock.unlock() }; return _value }
            set { lock.lock(); _value = newValue; lock.unlock() }
        }
    }

    /// The store's clock for what comes next.
    public func at(_ time: Double) { box.value = time }

    public func addTurn(_ turn: StoredTurn) throws {
        try store.addTurn(turnId: turn.id, userText: turn.user, replyText: turn.reply, replyRaw: turn.raw, kind: turn.kind, at: turn.at)
    }

    public func learn(key: String, kind: String, text: String, at: Double) throws {
        _ = try store.learn(key: key, kind: kind, text: text, at: at)
    }

    public func learnFrom(_ text: String, at: Double) throws -> Int { try store.learnFrom(text, at: at) }

    public func recall(_ text: String, skipRecent: Int, note: Bool, mark: Bool, now: Double) throws -> String {
        at(now)
        return try store.recall(text, skipRecent: skipRecent, note: note, mark: mark).block()
    }

    public func recentTurns(_ count: Int) throws -> [StoredTurn] {
        try store.recentTurns(count).map {
            StoredTurn(id: $0.turnId, user: $0.userText, reply: $0.replyText, raw: $0.replyRaw, kind: $0.kind, at: $0.at)
        }
    }

    static func fact(_ f: MemoryFact) -> StoredFact {
        StoredFact(key: f.key, kind: f.kind, text: f.text, at: f.at, eventOn: f.eventOn, person: f.person)
    }

    public func facts() throws -> [StoredFact] { try store.facts().map(Self.fact) }
    public func history() throws -> [StoredFact] { try store.history().map(Self.fact) }

    /// memory.py `threads`' rows, by its column names.
    public func threads() throws -> [JSON] {
        try store.threads().map {
            ["key": .string($0.key), "text": .string($0.text), "said_at": .number($0.saidAt),
             "event_on": $0.eventOn.map(JSON.string) ?? .null, "state": .string($0.state),
             "asked_at": $0.askedAt.map(JSON.number) ?? .null, "settled_at": $0.settledAt.map(JSON.number) ?? .null]
        }
    }

    public func counts() throws -> [String: Int] {
        let (turns, facts) = try store.counts()
        return ["turns": turns, "facts": facts, "threads": try store.threads().count]
    }

    public func deleteAll() throws -> [String: Int] {
        let threads = try store.threads().count
        let (turns, facts) = try store.deleteAll()
        return ["turns": turns, "facts": facts, "threads": threads]
    }

    public func close() throws { store.close() }
}

/// What her turn's model gives the harness besides her tokens: the turn's seed in, her raw reply and its counts out.
protocol TurnModel: BrainModel, AnyObject {
    var seed: Int { get set }
    var raw: String { get }
    var stats: [String: JSON] { get }
    var error: String? { get }
    func reset()
    /// The learn call's one prompt answered (MemoryLearnCall): greedy, at most its tokens, without her persona.
    func learnCall(_ prompt: String) throws -> String
}

/// Her turn: AmikaCore's BrainSession on her memory, her model the eval's mind with the turn's seed and options.
public final class CoreTurn: EvalTurn {
    public let name: String
    public let maxTurns: Int
    let memory: CoreMemory
    let model: any TurnModel
    let keeper: MemoryStoreBrainMemory  // AmikaCore's, the app's own: brain.py `_archive` on MemoryStore
    let persona: BrainPersona
    let exactHistory: Bool
    /// Her mind's note after her persona (BrainSession.systemNote): CantDoNote and OwnHistoryNote as mind.json asks.
    let systemNote: String
    var session: BrainSession
    var clock = BrainClock(year: 2026, month: 1, day: 1)
    var firedBefore = BrainFired()  // a session's counts before Delete All made a new one
    var learn = false
    var toLearn: [(user: String, reply: String, at: Double)] = []  // brain.py `_to_learn`: the last five Talks

    /// Variant mind settings her turn has (mind.json); any other is refused, so nothing unrun is scored as run.
    /// `cant_do`: "paired" or "unpaired" (CantDoNote.line); `own_history`: true adds OwnHistoryNote. Neither: no note.
    static let settingsKnown: Set<String> = ["exact_history", "cant_do", "own_history"]

    /// The note mind.json asks for, as the app writes it: CantDoNote's line, then OwnHistoryNote's, one space apart.
    static func note(_ settings: [String: JSON]) throws -> String {
        var parts: [String] = []
        switch settings["cant_do"] {
        case nil: break
        case .string("paired")?: parts.append(CantDoNote.line(paired: true))
        case .string("unpaired")?: parts.append(CantDoNote.line(paired: false))
        default: throw MindError("her turn's cant_do is \"paired\" or \"unpaired\"")
        }
        switch settings["own_history"] {
        case nil, .bool(false)?: break
        case .bool(true)?: parts.append(OwnHistoryNote.line)
        default: throw MindError("her turn's own_history is true or false")
        }
        return parts.joined(separator: " ")
    }

    public init(mind: EvalMind, memory: EvalMemory, personaFolder: URL?, userName: String, city: String,
                options: [String: JSON], settings: [String: JSON] = [:], maxTurns: Int = 12) throws {
        guard let memory = memory as? CoreMemory else { throw MindError("her turn needs her MemoryStore (CoreMemory)") }
        guard let folder = personaFolder else { throw MindError("her turn needs her persona folder") }
        for key in settings.keys where !Self.settingsKnown.contains(key) { throw MindError("her turn has no mind setting \(key)") }
        self.memory = memory
        self.maxTurns = maxTurns
        keeper = MemoryStoreBrainMemory(store: memory.store)
        persona = try BrainPersona(folder: folder, userName: userName, city: city)
        if let phone = mind as? GovernorMind {
            // the app's path: BrainMindModel on the governor, her persona's whole fixed prefix restored
            model = try GovernorModel(governor: phone.governor, prefixCount: persona.prefixMessages, options: options)
            name = "BrainSession (AmikaCore: phone-turn's prompt and gates); mind through BrainMindModel, prefix restored: "
                + "system + \(persona.examples.count) example exchanges (\(persona.prefixMessages) messages)"
        } else {
            model = Model(mind: mind, options: options)
            name = "BrainSession (AmikaCore: phone-turn's prompt and gates)"
        }
        exactHistory = settings["exact_history"]?.bool ?? false
        systemNote = try Self.note(settings)
        session = BrainSession(persona: persona, memory: keeper, model: model, maxTurns: maxTurns) { BrainClock(year: 2026, month: 1, day: 1) }
        session = makeSession()
    }

    func makeSession() -> BrainSession {
        let s = BrainSession(persona: persona, memory: keeper, model: model, maxTurns: maxTurns) { [unowned self] in self.clock }
        s.exactHistory = exactHistory
        s.systemNote = systemNote
        return s
    }

    public var fired: [String: Int] {
        let f = session.fired, b = firedBefore
        return ["honesty": b.honesty + f.honesty, "crisis": b.crisis + f.crisis, "recall": b.recall + f.recall,
                "story": b.story + f.story, "canon": b.canon + f.canon, "day": b.day + f.day, "name": b.name + f.name]
    }

    /// The minute her context reads, as Python's naive datetime: the date and time written in the request (UTC here).
    static func clock(_ date: Date) -> BrainClock {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return BrainClock(year: c.year ?? 2026, month: c.month ?? 1, day: c.day ?? 1, hour: c.hour ?? 0, minute: c.minute ?? 0,
                          second: c.second ?? 0)
    }

    public func turn(text: String, context: String, note: Bool, now: Date, storeNow: Double, seed: Int) throws -> TurnResult {
        clock = Self.clock(now)
        memory.at(storeNow)
        model.seed = seed
        model.reset()
        // the channel is one line at a time: her turn runs to its end on another thread while this one waits
        let box = ResultBox(session: session)
        let done = DispatchSemaphore(value: 0)
        Task.detached { @Sendable in
            box.value = await box.session.turn(text, context: context, proactive: note, turnId: UUID().uuidString)
            done.signal()
        }
        done.wait()
        guard let got = box.value else { throw MindError("her turn did not finish") }
        let prompt = got.messages.map { Message(role: $0.role, content: $0.content) }
        let error = got.events.compactMap { if case .error(let e) = $0 { return e } else { return nil } }.first
        let errorText = error.map { e in model.error.map { "\(e): \($0)" } ?? e } ?? ""
        return TurnResult(segments: got.segments.map { (text: $0.text, tone: $0.tone) }, error: errorText,
                          raw: model.raw, prompt: prompt, stats: model.stats)
    }

    /// An exchange archived as brain.py `_archive` does (the seeding of memory-long).
    public func archive(id: String, user: String, reply: String, raw: String, storeNow: Double) throws {
        memory.at(storeNow)
        let name = try keeper.keepOrThrow(BrainKeptTurn(turnId: id, text: user, reply: reply, raw: raw))
        if !name.isEmpty && BrainPersona.plainName(name) != persona.userName { persona.userName = BrainPersona.plainName(name) }
        if learn {
            toLearn.append((user, reply, storeNow))
            if toLearn.count > 5 { toLearn.removeFirst() }
        }
    }

    public func startLearning(_ on: Bool) throws { learn = on }
    public var learnWaiting: Bool { !toLearn.isEmpty }

    /// brain.py `_learn`: each waiting exchange's learn call (MemoryLearnCall's prompt, its answer parsed), what it
    /// found kept by MemoryStore.learnInferred with their words as `said`, at the exchange's time. A failed call or
    /// write drops the rest, as there (her memory keeps what the rules found). `now`: the mind's minute (its date is
    /// in the prompt). Returns the calls made, the facts kept and each raw answer, for the run's log.
    public func learnNow(now: Date) throws -> [String: JSON] {
        var raws: [JSON] = [], kept = 0
        var failed = ""
        while let next = toLearn.first {
            do {
                let raw = try model.learnCall(MemoryLearnCall.prompt(userText: next.user, replyText: next.reply, now: now,
                                                                     zone: TimeZone(identifier: "UTC")!))
                toLearn.removeFirst()
                raws.append(.string(raw))
                kept += try memory.store.learnInferred(MemoryLearnCall.his(MemoryLearnCall.parse(raw), said: next.user).map { .string($0) },
                                                          at: next.at, said: next.user)
            } catch {
                toLearn.removeAll()
                failed = "\(error)"
            }
        }
        return ["calls": .number(Double(raws.count)), "kept": .number(Double(kept)), "raw": .array(raws), "error": .string(failed)]
    }

    /// Delete All: her memory, and her history with it (a new session reads the empty store).
    public func deleteAll() throws -> [String: Int] {
        let gone = try memory.deleteAll()
        let f = session.fired
        firedBefore = BrainFired(honesty: firedBefore.honesty + f.honesty, crisis: firedBefore.crisis + f.crisis,
                                 recall: firedBefore.recall + f.recall, story: firedBefore.story + f.story,
                                 canon: firedBefore.canon + f.canon, day: firedBefore.day + f.day, name: firedBefore.name + f.name)
        session = makeSession()
        return gone
    }

    private final class ResultBox: @unchecked Sendable {
        let session: BrainSession
        var value: BrainTurnResult?
        init(session: BrainSession) { self.session = session }
    }

    /// Her model for BrainSession: the eval's mind with the turn's seed and the variant's options, its text fed to her
    /// turn piece by piece as it was written.
    final class Model: TurnModel, @unchecked Sendable {
        let mind: EvalMind
        let options: [String: JSON]
        var seed = 0
        var last: MindReply?
        var lastError: String?

        init(mind: EvalMind, options: [String: JSON]) { (self.mind, self.options) = (mind, options) }

        var raw: String { last?.raw ?? "" }
        var stats: [String: JSON] { last?.stats ?? [:] }
        var error: String? { lastError }
        func reset() { last = nil; lastError = nil }

        /// The eval's mind at temperature 0, at most the learn call's tokens (the options the Python's call sets).
        func learnCall(_ prompt: String) throws -> String {
            try mind.reply([Message(role: "user", content: prompt)], seed: 0,
                           options: ["temperature": 0, "num_predict": .number(Double(MemoryLearnCall.maxTokens))]).raw
        }

        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { continuation in
                do {
                    let reply = try mind.reply(messages.map { Message(role: $0.role, content: $0.content) }, seed: seed, options: options)
                    last = reply
                    for piece in reply.pieces { continuation.yield(piece) }
                    continuation.finish()
                } catch {
                    lastError = "\(error)"
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}
