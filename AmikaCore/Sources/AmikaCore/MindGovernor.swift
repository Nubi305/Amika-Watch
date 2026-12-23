import Foundation

// Which engine her mind runs on, and when it lets go (docs/PHONE_FIRST.md section 5):
// - In the foreground the GPU (Metal). iPhone apps get no GPU in the background (F-phone-01), and ggml aborts if
//   Metal is revoked mid-work (whisper.cpp #3531). So on resign-active the reply in progress on the GPU is cut, the
//   governor waits for llama.cpp to return, and frees the GPU model before the app leaves the foreground.
// - A turn while the app is not active (a Watch Talk with the phone locked) runs the same model on the CPU, from
//   the memory-mapped file and the saved prefix.
// - On the simulator there is no GPU for it at all (F-phone-03): CPU always.
// - Hot (`.serious` or worse): the CPU with fewer threads, never the GPU. phone-pocket feeds the thermal state.
// - Unused for `idleUnloadSeconds`, or on a memory warning while idle: unloaded. The next Talk loads it again.
// Everything here is tested on Linux with a fake engine that records each call (MindGovernorTests).

/// ProcessInfo.ThermalState, as AmikaCore sees it (Foundation's enum is not on Linux).
public enum MindThermal: Int, Codable, Sendable, Comparable {
    case nominal, fair, serious, critical
    public static func < (a: MindThermal, b: MindThermal) -> Bool { a.rawValue < b.rawValue }
}

public struct MindPolicy: Sendable, Equatable {
    /// Unload after this long without a Talk.
    public var idleUnloadSeconds: Double
    /// CPU threads for the CPU engine; with the GPU, llama.cpp's own CPU work uses them too.
    public var threads: Int
    /// Threads when hot (`.serious` and up).
    public var hotThreads: Int
    /// The GPU may be used at all: false on the simulator.
    public var gpuAvailable: Bool
    /// How long resign-active waits for a GPU reply to stop before it frees the model.
    public var resignWaitSeconds: Double
    /// The device's cores. Her mind's threads leave one of them to the screen (crash-hunt stall step 1: on a 3-core
    /// runner her 4 threads kept the app's main thread from running for 15-38 s at a time, about 600 s of a 700 s
    /// reply; F-crash-hunt-56407). The app passes its own count; `.max` (the default) caps nothing.
    public var cores: Int

    public init(idleUnloadSeconds: Double = 300, threads: Int = 4, hotThreads: Int = 2, gpuAvailable: Bool = true,
                resignWaitSeconds: Double = 2, cores: Int = .max) {
        self.idleUnloadSeconds = idleUnloadSeconds
        self.threads = threads
        self.hotThreads = hotThreads
        self.gpuAvailable = gpuAvailable
        self.resignWaitSeconds = resignWaitSeconds
        self.cores = cores
    }

    /// GPU only when the app is active, the GPU exists, and the phone is not hot.
    public func compute(appActive: Bool, thermal: MindThermal) -> MindCompute {
        appActive && gpuAvailable && thermal < .serious ? .gpu : .cpu
    }

    public func threads(thermal: MindThermal) -> Int {
        max(1, min(cores - 1, thermal >= .serious ? hotThreads : threads))
    }
}

/// What the governor did, for the Lab and the tests (numbers only, never her words or the user's).
public struct MindGovernorStats: Sendable, Equatable {
    public var loads: [MindCompute] = []
    public var unloads = 0
    /// GPU replies cut by resign-active.
    public var cutByResign = 0
    /// Of those, retried on the CPU because nothing had been said yet.
    public var retriedOnCPU = 0
    /// Resign-active gave up waiting for a GPU reply to stop (the model could not be freed in time).
    public var resignTimeouts = 0
    public var idleUnloads = 0
    /// Loads made ahead of a message (`loadAhead`) that landed.
    public var loadsAhead = 0
    /// Times her fixed prefix was read ahead of a message (`prime`) to its end.
    public var primes = 0
    /// Loads the loadCheck refused (mind-up's memory guard): the model file was not loaded.
    public var refusedLoads = 0
}

/// One mind for the app. Every call is safe from any thread; replies run one at a time.
///
/// No call waits for a model load (fable-review-app finding 5): a load runs with the lock released, so stop(),
/// resign-active, the thermal state, the memory warning and the idle unload return at once while one is in progress.
/// Resign-active cuts a GPU load (MindEngine.cancelLoad) and has it unloaded if it lands anyway; a load the policy no
/// longer wants when it lands (hot now, or in the background) is unloaded and the right one loaded; a Stop during a
/// load ends that reply before the engine runs it. What is loaded is the governor's own record (`loadedNow`), so no
/// call here waits on the engine's lock either, which a running reply holds.
///
/// Whose reply a stop() can cut: only the one inside the engine, or the one holding the governor while it loads.
/// A reply still waiting for its turn is never stopped by it. Her learn call (MindGovernorLearnMind) is cut with
/// `stop(ticket)`, which reaches its own reply only, wherever it is: a cut while it waits behind her Talk leaves her
/// Talk whole, and one after it ended does nothing (MindGovernorStatusTests).
public final class MindGovernor: @unchecked Sendable {
    public let engine: MindEngine
    public let policy: MindPolicy
    private let clock: @Sendable () -> Date
    private let cond = NSCondition()
    private var appActive: Bool
    private var thermal: MindThermal = .nominal
    /// Held by the reply (or the warm-up load) that has the engine, from start to end.
    private var busy = false
    /// Set while a reply is inside engine.reply, to what it runs on.
    private var inEngine: MindCompute?
    /// Set while a load runs with the lock released, to what it loads.
    private var loading: MindCompute?
    /// Resign-active came during a GPU load: what lands is unloaded.
    private var loadCut = false
    /// stop() came while the busy reply was loading or between its steps: it ends before the engine runs it.
    private var stopPending = false
    /// `busy` is held by a load ahead (`loadAhead`), not by a reply: there is no reply of hers to stop.
    private var ahead = false
    /// A memory warning, or her mind being replaced, came during a load ahead: what lands is freed.
    private var aheadUnwanted = false
    /// Nothing has been read since her model was loaded: set as a load lands, cleared as a reply (or a prime) reads.
    private var nothingReadSinceLoad = false
    /// `busy` is held by a prime (`prime`), nobody's reply: it never goes on in the background.
    private var priming = false
    /// Tickets handed out and not yet ended (stop(ticket) does nothing for any other), the busy reply's, and those
    /// stopped before their reply got the engine.
    private var nextTicket = 0
    private var liveTickets: Set<MindTicket> = []
    private var current: MindTicket?
    private var stoppedTickets: Set<MindTicket> = []
    /// Delete All came while busy: the engine forgets, and these files go again, when the reply or load ends.
    private var forgetPending: (@Sendable () -> Void)?
    /// What the engine has loaded, as this governor loaded it (never read from the engine while it may be busy).
    private var loadedNow: MindCompute?
    private var residentNow: Int64?
    /// The CPU threads the loaded engine computes on now (speed-root): what it was loaded with, or last set to.
    private var threadsNow: Int?
    /// `load(_:threads:)` asked for this count for the turn that follows it (the pocket's, for a Watch turn): the next
    /// reply runs on it, and it is forgotten when that reply ends.
    private var threadsAsked: Int?
    private var resigning = false
    private var cutByResign = false
    /// Crash-hunt (review-62 SHOULD 2): when the reply now holding the engine was told to stop (nil: it was not).
    private var stopAskedAt: Date?
    /// When the reply in the engine began reading its prompt; nil once its first token came (review-62 SHOULD 3).
    private var readingFrom: Date?
    private var lastUse: Date
    private var _stats = MindGovernorStats()
    private var _lastTurn: MindTurnRecord?
    /// Tests: runs between engine.reply returning and the reply leaving the engine (the late-Stop race).
    var afterEngineReply: (@Sendable () -> Void)?
    /// Asked before every load of the model file, after what this governor had loaded is unloaded (so the reading
    /// does not count its own old model): an error refuses the load and is thrown to the reply (mind-up's memory guard,
    /// MindLoadGuard). Runs with the lock released, on the reply's thread.
    private let loadCheck: (@Sendable () -> Error?)?

    public init(engine: MindEngine, policy: MindPolicy = MindPolicy(), appActive: Bool = true,
                clock: @escaping @Sendable () -> Date = { Date() }, loadCheck: (@Sendable () -> Error?)? = nil) {
        self.engine = engine
        self.loadCheck = loadCheck
        self.policy = policy
        self.appActive = appActive
        self.clock = clock
        self.lastUse = clock()
        self.loadedNow = engine.loaded
        self.residentNow = engine.loaded == nil ? nil : engine.residentBytes
    }

    public var stats: MindGovernorStats { cond.lock(); defer { cond.unlock() }; return _stats }
    /// The engine's record of the last reply that returned (a Talk or the learn call: `isTalk` tells them apart);
    /// nil before one, or when that reply threw, was stopped before the engine ran it, or the engine keeps none. A
    /// reply retried on the CPU after resign-active cut it on the GPU gives the retry's record.
    public var lastTurn: MindTurnRecord? { cond.lock(); defer { cond.unlock() }; return _lastTurn }
    /// What the next reply would run on now.
    public var nextCompute: MindCompute { cond.lock(); defer { cond.unlock() }; return policy.compute(appActive: appActive, thermal: thermal) }

    /// One reply, on the GPU or the CPU as the app's state allows. A GPU reply cut by resign-active before it said
    /// anything is run again on the CPU; one cut after it started speaking ends `.stopped` with what was said.
    public func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        try reply(request, ticket: nil, onToken: onToken)
    }

    /// The same, with a `ticket` (from `ticket()`): `stop(ticket)` cuts this reply only.
    public func reply(_ request: MindRequest, ticket: MindTicket?, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        cond.lock()
        if busy || resigning { TurnStages.mark("engine-wait", "busy=\(busy) resigning=\(resigning) learn=\(ticket != nil)") }
        while busy || resigning {
            if let ticket, stoppedTickets.contains(ticket) { break }
            cond.wait()
        }
        TurnStages.mark("engine-free", "learn=\(ticket != nil)")
        if let ticket, stoppedTickets.contains(ticket) {
            stoppedTickets.remove(ticket)
            liveTickets.remove(ticket)
            _lastTurn = nil
            cond.unlock()
            return (MindCounts(), .stopped)  // stopped while it waited: it never had the engine
        }
        busy = true
        current = ticket
        stopPending = false
        cond.unlock()
        defer {
            cond.lock()
            if let ticket { liveTickets.remove(ticket) }
            current = nil
            stopAskedAt = nil
            readingFrom = nil
            threadsAsked = nil
            busy = false
            stopPending = false
            forgetIfPending()
            lastUse = clock()
            cond.broadcast()
            cond.unlock()
        }
        var spoke = false
        var attempt = 0
        while true {
            attempt += 1
            guard let (compute, loadMs) = try enterEngine() else {
                TurnStages.mark("engine-stopped-in-load")
                cond.lock(); _lastTurn = nil; cond.unlock()
                return (MindCounts(), .stopped)  // stopped while it loaded: the engine never ran it
            }
            TurnStages.mark("engine-in", "compute=\(compute) loadMs=\(loadMs.map { String(Int($0)) } ?? "none") attempt=\(attempt)")
            cond.lock(); readingFrom = clock(); nothingReadSinceLoad = false; cond.unlock()
            let result: (MindCounts, MindStop)
            do {
                result = try engine.reply(request) { piece in
                    if !spoke {
                        cond.lock(); readingFrom = nil; cond.unlock()
                        spoke = true
                    }
                    return onToken(piece)
                }
            } catch {
                cond.lock(); _lastTurn = nil; cond.unlock()
                _ = leaveEngine()
                throw error
            }
            afterEngineReply?()
            var record = engine.lastTurn  // the engine is ours until leaveEngine: no other reply has run since
            record?.loadMs = loadMs
            cond.lock(); _lastTurn = record; readingFrom = nil; cond.unlock()
            TurnStages.mark("prompt-read", Self.promptReadDetail(record, compute: compute, attempt: attempt))
            TurnStages.mark("wrote", Self.wroteDetail(record, cores: ProcessInfo.processInfo.activeProcessorCount))
            let cut = leaveEngine()
            if cut && compute == .gpu && !spoke && attempt == 1 {
                cond.lock(); _stats.retriedOnCPU += 1; cond.unlock()
                TurnStages.mark("cpu-retry", "reads her prompt again on the CPU")
                continue
            }
            return result
        }
    }

    /// Loads the engine for the compute the app's state allows now (the lock released while it loads), and marks
    /// the reply as inside it. Waits while resign-active is freeing the GPU. Nil: stop() came first.
    private func enterEngine() throws -> (compute: MindCompute, loadMs: Double?)? {
        cond.lock()
        defer { cond.unlock() }
        var loadMs: Double?
        while true {
            while resigning { cond.wait() }
            if stopPending { return nil }
            let compute = policy.compute(appActive: appActive, thermal: thermal)
            // speed-root: her threads are the policy's for the heat there is now, or what the pocket asked for this
            // turn, whoever loaded her model and when (it kept the first loader's count until it was unloaded: a
            // Watch turn's 1 of 3 cores for every phone turn after it, a hot load's 2 after it cooled, 4 once hot).
            let threads = threadsAsked ?? policy.threads(thermal: thermal)
            if loadedNow == compute {
                followThreads(threads)
                inEngine = compute
                return (compute, loadMs)
            }
            TurnStages.mark("engine-load", "compute=\(compute) threads=\(threads)")
            if let ms = try loadUnlocked(compute, threads: threads, wanted: { self.policy.compute(appActive: self.appActive, thermal: self.thermal) }) {
                loadMs = (loadMs ?? 0) + ms
                TurnStages.mark("engine-loaded", "ms=\(Int(ms))")
            } else {
                TurnStages.mark("engine-load-cut", "wanted=\(policy.compute(appActive: appActive, thermal: thermal))")
            }
        }
    }

    /// With `cond` locked and `busy` held, her model loaded and no reply inside the engine: it computes on `threads`
    /// from here on, set in place (no reload). An engine that cannot keeps its count.
    private func followThreads(_ threads: Int) {
        guard let now = threadsNow, now != threads else { return }
        guard engine.setThreads(threads) else { return }
        threadsNow = threads
        TurnStages.mark("engine-threads", "threads=\(threads) was=\(now)")
    }

    /// With `cond` locked and `busy` held: unloads what is there and loads `compute` with the lock released, so no
    /// other call waits for it. Returns with `cond` locked: the load's milliseconds, or nil when resign-active cut
    /// it or `wanted` no longer gives `compute` once it landed (it is unloaded; the caller chooses again).
    private func loadUnlocked(_ compute: MindCompute, threads: Int, wanted: () -> MindCompute) throws -> Double? {
        let start = clock()
        let hadModel = loadedNow != nil
        loading = compute
        loadCut = false
        loadedNow = nil
        residentNow = nil
        threadsNow = nil
        cond.unlock()
        var failure: Error?
        if hadModel { engine.unload() }
        let refused = loadCheck?()
        if let refused { failure = refused } else {
            do { try engine.load(compute: compute, threads: threads) } catch { failure = error }
        }
        let bytes = failure == nil ? engine.residentBytes : nil  // the engine is idle: this reply holds it
        cond.lock()
        loading = nil
        if hadModel { _stats.unloads += 1 }
        let cut = loadCut
        loadCut = false
        cond.broadcast()
        if let failure {
            if refused != nil { _stats.refusedLoads += 1; throw failure }  // never loaded: no retry on another compute
            if cut { return nil }  // resign-active cancelled it: choose again (the CPU now)
            throw failure
        }
        _stats.loads.append(compute)
        if cut || wanted() != compute {
            engine.unload()  // landed after resign-active, or the phone got hot: no GPU model of hers stays
            _stats.unloads += 1
            return nil
        }
        loadedNow = compute
        residentNow = bytes
        threadsNow = threads
        nothingReadSinceLoad = true
        return clock().timeIntervalSince(start) * 1000
    }

    /// The reply is out of the engine. Returns whether resign-active cut it; waits for resign-active to finish.
    private func leaveEngine() -> Bool {
        cond.lock()
        defer { cond.unlock() }
        inEngine = nil
        // A Stop that landed after engine.reply cleared its own cancel, but before this, would cut the next reply
        // before its first token (phone-turn round 6): no reply is inside now, so any cancel left is stale.
        engine.clearCancel()
        cond.broadcast()
        while resigning { cond.wait() }
        // Resign-active timed out waiting for this GPU reply (llama.cpp was in work that does not poll the abort
        // flag): free the GPU model now that the reply is out, so nothing of hers stays on the GPU (review B-2).
        if !appActive, loadedNow == .gpu {
            engine.unload()
            loadedNow = nil
            residentNow = nil
            threadsNow = nil
            _stats.unloads += 1
        }
        let cut = cutByResign
        cutByResign = false
        if cut { _stats.cutByResign += 1 }
        return cut
    }

    /// Stop the reply in progress (Stop, barge-in): the one inside the engine, or the one loading (it ends before
    /// the engine runs it). Nothing when no reply holds the governor, so a late Stop does not cut the next Talk.
    /// Returns at once.
    public func stop() {
        cond.lock()
        defer { cond.unlock() }
        if ahead { return }  // only a load ahead holds the governor: no reply to stop, nothing left set for the next
        if inEngine != nil { engine.cancel() } else if busy { stopPending = true }
        if busy, stopAskedAt == nil { stopAskedAt = clock(); markCutWhileReading() }
    }

    /// Crash-hunt review-62 SHOULD 3: seconds the reply in the engine has spent reading its prompt (prefill) with no
    /// token yet; nil when no reply is reading one. Her first-token bound (MindBound) covers waiting, loading and this
    /// reading together; this says how much of it is the reading, on the stage log at every cut.
    public var readingPrompt: TimeInterval? {
        cond.lock(); defer { cond.unlock() }
        return readingFrom.map { clock().timeIntervalSince($0) }
    }

    /// With `cond` held: a cut that lands while her prompt is being read says so, and for how long it read.
    private func markCutWhileReading() {
        guard let from = readingFrom else { return }
        TurnStages.mark("cut-reading-prompt", String(format: "s=%.1f", clock().timeIntervalSince(from)))
    }

    /// The prompt-read line: how much of her prompt the engine read and how long it took (from its record), how her
    /// prefix was used (none, built, restored, reused) and whether the call ran beside her conversation (`side`: on a
    /// learn call, true means her next turn keeps what she had read; false, with the learn call's own context on,
    /// means its prompt and reply room did not fit that context and her next turn reads everything again).
    static func promptReadDetail(_ record: MindTurnRecord?, compute: MindCompute, attempt: Int) -> String {
        guard let r = record else { return "compute=\(compute) attempt=\(attempt) record=none" }
        return "compute=\(compute) attempt=\(attempt) prompt=\(r.promptTokens) cached=\(r.cachedTokens) read=\(r.readTokens) "
            + "prefix=\(r.prefixUse.rawValue) side=\(r.sideSequence) "
            + String(format: "prefillMs=%.0f firstTokenMs=%.0f", r.prefillMs, r.firstTokenMs)
            + Self.prefixTimes(r)
    }

    /// speed-root: on a reply that built or restored her prefix, where the time before `prefillMs` went: reading the
    /// prefix's own tokens (`buildMs`), saving its state and reading it back (`saveMs`), reading the state file
    /// (`restoreMs`). Nothing on any other reply, so those lines read as they did.
    static func prefixTimes(_ r: MindTurnRecord) -> String {
        var s = ""
        if let build = r.prefixBuildMs { s += String(format: " buildMs=%.0f", build) }
        if let save = r.prefixSaveMs { s += String(format: " saveMs=%.0f", save) }
        if r.prefixUse == .restored || r.prefixUse == .built { s += String(format: " restoreMs=%.0f", r.restoreMs) }
        return s
    }

    /// The wrote line (speed-root): how many tokens her engine wrote and how fast by its own clock, on how many
    /// threads of how many cores, the longest wait between two tokens, and the time her tokens spent in the caller's
    /// own work on the engine's thread. Read beside the `token` marks (the same tokens as her turn saw them come).
    static func wroteDetail(_ record: MindTurnRecord?, cores: Int) -> String {
        guard let r = record else { return "record=none cores=\(cores)" }
        return "n=\(r.generatedTokens) " + String(format: "tps=%.1f", r.decodeTokensPerSecond)
            + " threads=\(r.threads.map(String.init) ?? "?") cores=\(cores) "
            + "maxGapMs=\(r.maxGapMs.map { String(Int($0.rounded())) } ?? "?") onTokenMs=\(r.onTokenMs.map { String(Int($0.rounded())) } ?? "?")"
            + " stop=\(r.stop.rawValue)"
    }

    /// Crash-hunt breaker (review-62 SHOULD 2): a reply told to stop still holds the engine `stuckAfter` seconds
    /// later (llama.cpp in work that does not read its abort flag). Every reply after it would wait behind it, each
    /// for its whole first-token bound; while this is true her turns go to the next rung (Lite) instead. It clears
    /// when that reply leaves the engine.
    public var stuck: Bool {
        cond.lock(); defer { cond.unlock() }
        guard busy, let at = stopAskedAt else { return false }
        return clock().timeIntervalSince(at) >= Self.stuckAfter
    }

    /// Seconds a stopped reply may take to leave the engine: llama.cpp reads its abort flag between graph nodes, well
    /// under a second for her model; a load, which it does not interrupt, is waited for as a load (MindBound).
    public static let stuckAfter: TimeInterval = 10

    /// Delete All (review P-2): `files` (the app's prefix state files) are deleted now, and the engine forgets every
    /// token of her last prompt and reply it holds. With no reply in the engine it forgets now; during one, the reply
    /// is stopped (her prompt held what she remembered of him) and, once it is out, the engine forgets and `files`
    /// runs again, for a state file a reply already writing has saved. Returns at once.
    public func forget(files: @escaping @Sendable () -> Void = {}) {
        cond.lock()
        defer { cond.unlock() }
        files()
        if busy {
            forgetPending = files
            if inEngine != nil { engine.cancel() } else { stopPending = true }
        } else {
            engine.forget()
        }
    }

    /// With `cond` locked, as the reply or load that held `busy` ends.
    private func forgetIfPending() {
        guard let files = forgetPending else { return }
        forgetPending = nil
        engine.forget()
        files()
    }

    /// A ticket for one reply: pass it to `reply(_:ticket:onToken:)`, and `stop(_:)` with it cuts that reply only.
    public func ticket() -> MindTicket {
        cond.lock(); defer { cond.unlock() }
        nextTicket += 1
        let ticket = MindTicket(id: nextTicket)
        liveTickets.insert(ticket)
        return ticket
    }

    /// Stop one reply (the learn call's cut): the one holding `ticket`, whether it is in the engine, loading, or
    /// still waiting for the engine (it then ends `.stopped` before it reads anything). Nothing when that reply has
    /// ended, and never another reply, so a cut of the learn call that waits behind her Talk leaves her Talk whole.
    /// Returns at once.
    public func stop(_ ticket: MindTicket) {
        cond.lock()
        defer { cond.unlock() }
        guard liveTickets.contains(ticket) else { return }
        if current == ticket {
            if inEngine != nil { engine.cancel() } else { stopPending = true }
            if stopAskedAt == nil { stopAskedAt = clock(); markCutWhileReading() }
        } else {
            stoppedTickets.insert(ticket)
            cond.broadcast()
        }
    }

    /// UIApplication.willResignActiveNotification: from here on, no GPU work. Cuts a GPU reply, waits for llama.cpp
    /// to return (at most `resignWaitSeconds`), then frees the GPU model, all before returning. A GPU load in
    /// progress is cancelled and unloaded when it lands, without waiting for it.
    public func appWillResignActive() {
        cond.lock()
        appActive = false
        if loading == .gpu {
            loadCut = true
            engine.cancelLoad()
        }
        if priming, inEngine == .cpu { engine.cancel() }  // a prime is nobody's reply: on the CPU too it ends as they leave
        resigning = true
        if inEngine == .gpu {
            cutByResign = true
            engine.cancel()
            let deadline = Date().addingTimeInterval(policy.resignWaitSeconds)
            while inEngine == .gpu {
                if !cond.wait(until: deadline) { break }
            }
        }
        if loadedNow == .gpu {
            if inEngine == .gpu {
                // llama.cpp did not return in time: freeing the context under a running graph would crash. Leave
                // it; the reply thread finishes, and the next reply loads the CPU (the policy says so now).
                _stats.resignTimeouts += 1
            } else {
                engine.unload()
                loadedNow = nil
                residentNow = nil
                threadsNow = nil
                _stats.unloads += 1
            }
        }
        resigning = false
        cond.broadcast()
        cond.unlock()
    }

    /// The backends this phone gives her: the GPU (Metal) when the policy says it exists, and always the CPU.
    public var availableCompute: [MindCompute] { policy.gpuAvailable ? [.gpu, .cpu] : [.cpu] }

    /// What the engine is loaded on now (nil: not loaded, or a load still running).
    public var loadedCompute: MindCompute? { cond.lock(); defer { cond.unlock() }; return loadedNow }

    /// What the loaded model holds in memory (weights, KV, compute buffers); nil when not loaded.
    public var residentBytes: Int64? { cond.lock(); defer { cond.unlock() }; return loadedNow == nil ? nil : residentNow }

    /// Load ahead of a Talk (phone-pocket's warm-up), with `threads` CPU threads. The GPU only while the app is
    /// active, the GPU exists and the phone is not hot: otherwise the CPU. Waits for a running reply to end. Returns
    /// what it loaded on. Her prefix state is read at the first reply (tens of milliseconds), not here.
    @discardableResult
    public func load(_ wanted: MindCompute, threads: Int) throws -> MindCompute {
        cond.lock()
        while busy || resigning { cond.wait() }
        busy = true
        defer {
            busy = false
            stopPending = false
            forgetIfPending()
            lastUse = clock()
            cond.broadcast()
            cond.unlock()
        }
        let choose = { () -> MindCompute in
            wanted == .gpu && self.policy.compute(appActive: self.appActive, thermal: self.thermal) == .gpu ? .gpu : .cpu
        }
        threadsAsked = max(1, threads)  // for the turn this load is ahead of, also when her model is loaded already
        while true {
            while resigning { cond.wait() }
            let compute = choose()
            if loadedNow == compute { return compute }
            _ = try loadUnlocked(compute, threads: max(1, threads), wanted: choose)
        }
    }

    /// Loads her model ahead of the first message, on what a reply would choose now (enterEngine's compute and
    /// threads), so the first reply after the app comes to the front does not begin with the load (the lead,
    /// D-27832: on the product bar the load was 41.9 s of the first turn's 101 s, Stability 51255795556; on an
    /// iPhone her GPU model is freed at every resign-active, so each return to the app paid it again).
    /// Only while the app is active: nothing of hers is loaded ahead in the background, and a load that
    /// resign-active cuts is not made again on the CPU (`load`, the pocket's, does that: its turn is coming).
    /// Returns at once, nil, while a reply or a load holds the governor: that one loads what it needs. A reply
    /// that comes during it waits for it and finds her model loaded. A Stop during it stops nothing and leaves
    /// nothing set. A memory warning during it frees what lands. Unused for `idleUnloadSeconds`, it is unloaded as
    /// after a Talk. Returns what is loaded when it ends.
    @discardableResult
    public func loadAhead() throws -> MindCompute? {
        cond.lock()
        guard appActive, !busy, !resigning else { cond.unlock(); return nil }
        busy = true
        ahead = true
        aheadUnwanted = false
        defer {
            busy = false
            ahead = false
            aheadUnwanted = false
            stopPending = false
            forgetIfPending()
            lastUse = clock()
            cond.broadcast()
            cond.unlock()
        }
        let wanted = { self.policy.compute(appActive: self.appActive, thermal: self.thermal) }
        while true {
            while resigning { cond.wait() }
            if aheadUnwanted {
                if loadedNow != nil {
                    engine.unload()
                    loadedNow = nil
                    residentNow = nil
                    threadsNow = nil
                    _stats.unloads += 1
                }
                return nil
            }
            guard appActive else { return loadedNow }  // they left meanwhile: nothing more is loaded for the background
            let compute = wanted()
            if loadedNow == compute { return compute }
            let threads = policy.threads(thermal: thermal)
            TurnStages.mark("ahead-load", "compute=\(compute) threads=\(threads)")
            if let ms = try loadUnlocked(compute, threads: threads, wanted: wanted) {
                _stats.loadsAhead += 1
                TurnStages.mark("ahead-loaded", "ms=\(Int(ms))")
            } else {
                TurnStages.mark("ahead-load-cut")
            }
        }
    }

    /// Reads her fixed prefix ahead of their first message (the lead, D-27836): `request` is her prefix and one short
    /// message of nobody's (BrainPersona.primeRequest), asked for one token. The engine builds her prefix's state and
    /// saves it, or restores it, and the first real message then reads only its own words (on the product bar the
    /// first turn after install read 2,664 tokens, 39 s on the simulator, Stability 51292323551).
    /// Only on a model that is loaded and has read nothing since it was loaded (after `loadAhead`), so it never takes
    /// a conversation her engine holds out of it; only while the app is active; it never loads, is never moved to the
    /// CPU when resign-active cuts it, and resign-active cuts it on the CPU too. Returns at once, nil, when any of that
    /// does not hold or a reply or a load holds the governor. A reply that comes during it waits for it. Cut before
    /// its end, it may be asked again. Returns the engine's record of what it read.
    @discardableResult
    public func prime(_ request: MindRequest) throws -> MindTurnRecord? {
        cond.lock()
        guard appActive, !busy, !resigning, nothingReadSinceLoad, let compute = loadedNow,
              compute == policy.compute(appActive: appActive, thermal: thermal) else { cond.unlock(); return nil }
        busy = true
        priming = true
        nothingReadSinceLoad = false
        followThreads(policy.threads(thermal: thermal))
        inEngine = compute
        cond.unlock()
        defer {
            cond.lock()
            priming = false
            stopAskedAt = nil
            busy = false
            stopPending = false
            forgetIfPending()
            lastUse = clock()
            cond.broadcast()
            cond.unlock()
        }
        TurnStages.mark("prime-in", "compute=\(compute)")
        let read: (MindCounts, MindStop)
        do {
            read = try engine.reply(request) { _ in false }
        } catch {
            _ = leaveEngine()
            throw error
        }
        let record = engine.lastTurn  // the engine is ours until leaveEngine
        TurnStages.mark("prime-read", Self.promptReadDetail(record, compute: compute, attempt: 1))
        _ = leaveEngine()
        cond.lock()
        if read.1 == .stopped && read.0.generatedTokens == 0 {
            // cut while her prefix was being read: the engine holds nothing of it, so it may be asked again
            if loadedNow == compute { nothingReadSinceLoad = true }
        } else {
            _stats.primes += 1
        }
        cond.unlock()
        return record
    }

    /// Resign-active by another name (phone-pocket's leaveGPU): no GPU work of hers when it returns.
    public func leaveGPU() { appWillResignActive() }

    /// UIApplication.didBecomeActiveNotification: the GPU may be used again from the next reply.
    public func appDidBecomeActive() {
        cond.lock(); appActive = true; cond.unlock()
    }

    /// ProcessInfo.thermalStateDidChangeNotification (phone-pocket's thermal policy feeds it). A load in progress
    /// that the new state does not allow is unloaded when it lands.
    public func setThermal(_ state: MindThermal) {
        cond.lock(); thermal = state; cond.unlock()
    }

    /// Call now and then (a timer, a background refresh): unloads after `idleUnloadSeconds` without a Talk.
    /// False at once while a reply or a load holds the governor.
    @discardableResult
    public func unloadIfIdle() -> Bool {
        cond.lock()
        defer { cond.unlock() }
        guard !busy, !resigning, loadedNow != nil, clock().timeIntervalSince(lastUse) >= policy.idleUnloadSeconds else { return false }
        engine.unload()
        loadedNow = nil
        residentNow = nil
        threadsNow = nil
        _stats.unloads += 1
        _stats.idleUnloads += 1
        return true
    }

    /// Her mind is being replaced (Settings > Her mind): its model goes now, before the next one's memory is read.
    /// False while a reply or a load holds the governor (the model then goes with the governor once that ends).
    @discardableResult
    public func release() -> Bool { memoryWarning() }

    /// UIApplication.didReceiveMemoryWarningNotification: let go now if no reply is running. False at once while a
    /// reply or a load holds the governor.
    @discardableResult
    public func memoryWarning() -> Bool {
        cond.lock()
        defer { cond.unlock() }
        if ahead { aheadUnwanted = true }  // nobody asked for that load yet: what lands is freed (loadAhead)
        guard !busy, !resigning, loadedNow != nil else { return false }
        engine.unload()
        loadedNow = nil
        residentNow = nil
        threadsNow = nil
        _stats.unloads += 1
        return true
    }
}
