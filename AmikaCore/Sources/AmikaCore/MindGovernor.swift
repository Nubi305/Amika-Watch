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

    public init(idleUnloadSeconds: Double = 300, threads: Int = 4, hotThreads: Int = 2, gpuAvailable: Bool = true,
                resignWaitSeconds: Double = 2) {
        self.idleUnloadSeconds = idleUnloadSeconds
        self.threads = threads
        self.hotThreads = hotThreads
        self.gpuAvailable = gpuAvailable
        self.resignWaitSeconds = resignWaitSeconds
    }

    /// GPU only when the app is active, the GPU exists, and the phone is not hot.
    public func compute(appActive: Bool, thermal: MindThermal) -> MindCompute {
        appActive && gpuAvailable && thermal < .serious ? .gpu : .cpu
    }

    public func threads(thermal: MindThermal) -> Int {
        max(1, thermal >= .serious ? hotThreads : threads)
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
}

/// One mind for the app. Every call is safe from any thread; replies run one at a time.
public final class MindGovernor: @unchecked Sendable {
    public let engine: MindEngine
    public let policy: MindPolicy
    private let clock: @Sendable () -> Date
    private let cond = NSCondition()
    private var appActive: Bool
    private var thermal: MindThermal = .nominal
    private var busy = false
    /// Set while a reply is inside engine.reply, to what it runs on.
    private var inEngine: MindCompute?
    private var resigning = false
    private var cutByResign = false
    private var lastUse: Date
    private var _stats = MindGovernorStats()
    private var _lastTurn: MindTurnRecord?

    public init(engine: MindEngine, policy: MindPolicy = MindPolicy(), appActive: Bool = true,
                clock: @escaping @Sendable () -> Date = { Date() }) {
        self.engine = engine
        self.policy = policy
        self.appActive = appActive
        self.clock = clock
        self.lastUse = clock()
    }

    public var stats: MindGovernorStats { cond.lock(); defer { cond.unlock() }; return _stats }
    /// The engine's record of the last reply that returned (a Talk or the learn call: `isTalk` tells them apart);
    /// nil before one, or when that reply threw or the engine keeps none. A reply retried on the CPU after resign-active
    /// cut it on the GPU gives the retry's record.
    public var lastTurn: MindTurnRecord? { cond.lock(); defer { cond.unlock() }; return _lastTurn }
    /// What the next reply would run on now.
    public var nextCompute: MindCompute { cond.lock(); defer { cond.unlock() }; return policy.compute(appActive: appActive, thermal: thermal) }

    /// One reply, on the GPU or the CPU as the app's state allows. A GPU reply cut by resign-active before it said
    /// anything is run again on the CPU; one cut after it started speaking ends `.stopped` with what was said.
    public func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        cond.lock()
        while busy || resigning { cond.wait() }
        busy = true
        cond.unlock()
        defer {
            cond.lock()
            busy = false
            lastUse = clock()
            cond.broadcast()
            cond.unlock()
        }
        var spoke = false
        var attempt = 0
        while true {
            attempt += 1
            let (compute, loadMs) = try enterEngine()
            let result: (MindCounts, MindStop)
            do {
                result = try engine.reply(request) { piece in
                    spoke = true
                    return onToken(piece)
                }
            } catch {
                cond.lock(); _lastTurn = nil; cond.unlock()
                _ = leaveEngine()
                throw error
            }
            var record = engine.lastTurn  // the engine is ours until leaveEngine: no other reply has run since
            record?.loadMs = loadMs
            cond.lock(); _lastTurn = record; cond.unlock()
            let cut = leaveEngine()
            if cut && compute == .gpu && !spoke && attempt == 1 {
                cond.lock(); _stats.retriedOnCPU += 1; cond.unlock()
                continue
            }
            return result
        }
    }

    /// Loads the engine for the compute the app's state allows now, and marks the reply as inside it. Waits while
    /// resign-active is freeing the GPU.
    private func enterEngine() throws -> (compute: MindCompute, loadMs: Double?) {
        cond.lock()
        while resigning { cond.wait() }
        let compute = policy.compute(appActive: appActive, thermal: thermal)
        let threads = policy.threads(thermal: thermal)
        defer { cond.unlock() }
        var loadMs: Double?
        if engine.loaded != compute {
            let loadStart = clock()
            if engine.loaded != nil {
                engine.unload()
                _stats.unloads += 1
            }
            try engine.load(compute: compute, threads: threads)
            _stats.loads.append(compute)
            loadMs = clock().timeIntervalSince(loadStart) * 1000
        }
        inEngine = compute
        return (compute, loadMs)
    }

    /// The reply is out of the engine. Returns whether resign-active cut it; waits for resign-active to finish.
    private func leaveEngine() -> Bool {
        cond.lock()
        defer { cond.unlock() }
        inEngine = nil
        cond.broadcast()
        while resigning { cond.wait() }
        let cut = cutByResign
        cutByResign = false
        if cut { _stats.cutByResign += 1 }
        return cut
    }

    /// Stop the reply in progress (Stop, barge-in). Nothing when no reply is inside the engine, so a late Stop
    /// does not cut the next Talk.
    public func stop() {
        cond.lock()
        defer { cond.unlock() }
        if inEngine != nil { engine.cancel() }
    }

    /// UIApplication.willResignActiveNotification: from here on, no GPU work. Cuts a GPU reply, waits for llama.cpp
    /// to return (at most `resignWaitSeconds`), then frees the GPU model, all before returning.
    public func appWillResignActive() {
        cond.lock()
        appActive = false
        resigning = true
        if inEngine == .gpu {
            cutByResign = true
            engine.cancel()
            let deadline = Date().addingTimeInterval(policy.resignWaitSeconds)
            while inEngine == .gpu {
                if !cond.wait(until: deadline) { break }
            }
        }
        if engine.loaded == .gpu {
            if inEngine == .gpu {
                // llama.cpp did not return in time: freeing the context under a running graph would crash. Leave
                // it; the reply thread finishes, and the next reply loads the CPU (the policy says so now).
                _stats.resignTimeouts += 1
            } else {
                engine.unload()
                _stats.unloads += 1
            }
        }
        resigning = false
        cond.broadcast()
        cond.unlock()
    }

    /// The backends this phone gives her: the GPU (Metal) when the policy says it exists, and always the CPU.
    public var availableCompute: [MindCompute] { policy.gpuAvailable ? [.gpu, .cpu] : [.cpu] }

    /// What the engine is loaded on now (nil: not loaded).
    public var loadedCompute: MindCompute? { cond.lock(); defer { cond.unlock() }; return engine.loaded }

    /// What the loaded model holds in memory (weights, KV, compute buffers); nil when not loaded.
    public var residentBytes: Int64? { cond.lock(); defer { cond.unlock() }; return engine.loaded == nil ? nil : engine.residentBytes }

    /// Load ahead of a Talk (phone-pocket's warm-up), with `threads` CPU threads. The GPU only while the app is
    /// active, the GPU exists and the phone is not hot: otherwise the CPU. Waits for a running reply to end. Returns
    /// what it loaded on. Her prefix state is read at the first reply (tens of milliseconds), not here.
    @discardableResult
    public func load(_ wanted: MindCompute, threads: Int) throws -> MindCompute {
        cond.lock()
        while busy || resigning { cond.wait() }
        defer { cond.unlock() }
        let allowed = policy.compute(appActive: appActive, thermal: thermal)
        let compute: MindCompute = wanted == .gpu && allowed == .gpu ? .gpu : .cpu
        if engine.loaded != compute {
            if engine.loaded != nil {
                engine.unload()
                _stats.unloads += 1
            }
            try engine.load(compute: compute, threads: max(1, threads))
            _stats.loads.append(compute)
        }
        lastUse = clock()
        return compute
    }

    /// Resign-active by another name (phone-pocket's leaveGPU): no GPU work of hers when it returns.
    public func leaveGPU() { appWillResignActive() }

    /// UIApplication.didBecomeActiveNotification: the GPU may be used again from the next reply.
    public func appDidBecomeActive() {
        cond.lock(); appActive = true; cond.unlock()
    }

    /// ProcessInfo.thermalStateDidChangeNotification (phone-pocket's thermal policy feeds it).
    public func setThermal(_ state: MindThermal) {
        cond.lock(); thermal = state; cond.unlock()
    }

    /// Call now and then (a timer, a background refresh): unloads after `idleUnloadSeconds` without a Talk.
    @discardableResult
    public func unloadIfIdle() -> Bool {
        cond.lock()
        defer { cond.unlock() }
        guard !busy, !resigning, engine.loaded != nil, clock().timeIntervalSince(lastUse) >= policy.idleUnloadSeconds else { return false }
        engine.unload()
        _stats.unloads += 1
        _stats.idleUnloads += 1
        return true
    }

    /// UIApplication.didReceiveMemoryWarningNotification: let go now if no reply is running.
    @discardableResult
    public func memoryWarning() -> Bool {
        cond.lock()
        defer { cond.unlock() }
        guard !busy, !resigning, engine.loaded != nil else { return false }
        engine.unload()
        _stats.unloads += 1
        return true
    }
}
