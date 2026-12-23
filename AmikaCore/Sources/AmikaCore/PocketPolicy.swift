import Foundation

// phone-pocket (docs/briefs/phone-pocket.md, docs/PHONE_FIRST.md): which engine answers a Watch Talk on the iPhone,
// from the app's state. Foundation only, so every case is tested on Linux (PocketPolicyTests). The iPhone reads the
// inputs (PhonePocket.swift) and drives phone-mind's engines with the plan.
//
// What it rests on (F-phone-01): a backgrounded app's new Metal command buffers fail, so no GPU in the background;
// iOS 27 needs com.apple.developer.background-tasks.continued-processing.inference for any Neural Engine use in the
// background (Apple's entitlement page); a suspended app over 150-200 MB is a prime jetsam target, so the model must
// expect to be reloaded; Foundation Models works in the background but is rate-limited and small ("lite", last).

/// Where her model runs. `foundationLite` is Apple's on-device model, labelled "lite" wherever it shows.
public enum PocketEngine: String, Codable, Sendable, CaseIterable {
    case gpu
    case cpu
    case neuralEngine = "neural_engine"
    case foundationLite = "foundation_lite"
    /// No engine can answer now: the turn takes the existing no-brain path (the Mac, or her fixed line).
    case none

    /// Her own model (the same weights on any of these), as opposed to Apple's or nothing.
    public var isHerModel: Bool { self == .gpu || self == .cpu || self == .neuralEngine }
}

public enum PocketAppState: String, Codable, Sendable {
    case foreground
    case background
}

/// ProcessInfo.ThermalState, as plain values so Linux tests can name them.
public enum PocketThermal: Int, Codable, Sendable, Comparable, CaseIterable {
    case nominal = 0, fair, serious, critical
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    public var name: String { ["nominal", "fair", "serious", "critical"][rawValue] }
}

/// The entitlements signed into this build (read from the app's own signature, never assumed).
public struct PocketEntitlements: OptionSet, Codable, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    /// com.apple.developer.kernel.increased-memory-limit
    public static let increasedMemoryLimit = PocketEntitlements(rawValue: 1)
    /// com.apple.developer.background-tasks.continued-processing.inference (iOS 27)
    public static let backgroundInference = PocketEntitlements(rawValue: 2)

    public static let keys: [(String, PocketEntitlements)] = [
        ("com.apple.developer.kernel.increased-memory-limit", .increasedMemoryLimit),
        ("com.apple.developer.background-tasks.continued-processing.inference", .backgroundInference),
    ]
}

/// Everything the policy reads. Unknown readings are nil and never guessed.
public struct PocketConditions: Sendable, Equatable {
    public var app: PocketAppState
    public var thermal: PocketThermal
    /// os_proc_available_memory(): bytes the app may still allocate before its limit; nil when unknown (simulator, Linux).
    public var availableMemory: UInt64?
    public var entitlements: PocketEntitlements
    /// The engines this build has a backend for (phone-mind's Mind; Foundation Models only where Apple Intelligence is on).
    public var backends: Set<PocketEngine>
    /// The engine her model is loaded on now, nil when it is not loaded (a relaunch after eviction, or never loaded).
    public var loaded: PocketEngine?
    /// 0...1, nil when unknown (UIDevice battery monitoring off, simulator).
    public var battery: Double?
    public var charging: Bool
    public var lowPower: Bool
    /// Active processor count.
    public var cores: Int
    /// What loading her model adds to the footprint (weights the engine keeps resident, the KV cache, the prefix).
    public var modelBytes: UInt64
    /// What a turn needs on top once the model is loaded (KV growth, audio, the reply's voice).
    public var turnBytes: UInt64

    public init(app: PocketAppState, thermal: PocketThermal = .nominal, availableMemory: UInt64? = nil,
                entitlements: PocketEntitlements = [], backends: Set<PocketEngine> = [.gpu, .cpu, .foundationLite],
                loaded: PocketEngine? = nil, battery: Double? = nil, charging: Bool = false, lowPower: Bool = false,
                cores: Int = 6, modelBytes: UInt64 = PocketPolicy.defaultModelBytes, turnBytes: UInt64 = PocketPolicy.defaultTurnBytes) {
        self.app = app
        self.thermal = thermal
        self.availableMemory = availableMemory
        self.entitlements = entitlements
        self.backends = backends
        self.loaded = loaded
        self.battery = battery
        self.charging = charging
        self.lowPower = lowPower
        self.cores = cores
        self.modelBytes = modelBytes
        self.turnBytes = turnBytes
    }
}

/// Whether her model is loaded as the app comes to the front, ahead of the first message (the lead, D-27832;
/// MindGovernor.loadAhead does the load, PhonePocket.readyAhead asks).
public enum MindAhead {
    /// Only where the plan for this moment answers with her model (PocketPolicy: memory, heat and battery allow it),
    /// and not in Low Power Mode: a load nobody has asked for yet is work that mode asks an app to leave out.
    public static func wanted(plan: PocketPlan, lowPower: Bool) -> Bool { plan.engine.isHerModel && !lowPower }
}

/// The policy's answer for one turn.
public struct PocketPlan: Sendable, Equatable {
    public var engine: PocketEngine
    /// CPU threads for decoding (and for the CPU-side work of the other engines). 0 for `.none`.
    public var threads: Int
    /// Her model must be (re)loaded before this turn: not loaded, or loaded on another engine.
    public var reload: Bool
    /// The reasons, in order, as short codes for the Lab and the log (never the user's words).
    public var why: [String]

    /// "lite" wherever Foundation Models answers (the label the Watch and the chat show).
    public var isLite: Bool { engine == .foundationLite }
}

public enum PocketPolicy {
    /// A 4B model at Q4 (about 2.5 GB of weights) plus its prefix and KV cache: the default until phone-mind's
    /// Mind reports its own figure.
    public static let defaultModelBytes: UInt64 = 2_900 * 1_048_576
    public static let defaultTurnBytes: UInt64 = 200 * 1_048_576
    /// Battery at or below this, unplugged: her model is not loaded fresh for one turn (Apple's lite model answers).
    public static let lowBattery = 0.05

    public static func plan(_ c: PocketConditions) -> PocketPlan {
        var why: [String] = []
        let threads = threadCount(c, why: &why)
        for engine in order(c, why: &why) where usable(engine, c, why: &why) {
            let reload = engine.isHerModel && c.loaded != engine
            if reload { why.append(c.loaded == nil ? "reload:not_loaded" : "reload:from_\(c.loaded!.rawValue)") }
            return PocketPlan(engine: engine, threads: threads, reload: reload, why: why)
        }
        why.append("none_usable")
        return PocketPlan(engine: .none, threads: 0, reload: false, why: why)
    }

    /// The engines to try, best first.
    static func order(_ c: PocketConditions, why: inout [String]) -> [PocketEngine] {
        var order: [PocketEngine]
        switch c.app {
        case .foreground: order = [.gpu, .neuralEngine, .cpu, .foundationLite]
        case .background:
            why.append("background:no_gpu")
            order = [.neuralEngine, .cpu, .foundationLite]
        }
        // Critical heat: no fresh load of her model, and no GPU; one already resident on the CPU or Neural Engine may
        // still answer (one thread). Apple's lite model is the cooler choice.
        if c.thermal == .critical {
            why.append("thermal:critical")
            order = order.filter { $0 != .gpu }
            order.sort { rank($0, c) < rank($1, c) }
        }
        // Nearly empty and unplugged: loading 2.5 GB for one turn is the wrong spend; a resident model still answers.
        if let battery = c.battery, battery <= lowBattery, !c.charging, c.loaded == nil {
            why.append("battery:low")
            order.removeAll { $0 == .foundationLite }
            order.insert(.foundationLite, at: 0)
        }
        return order
    }

    private static func rank(_ engine: PocketEngine, _ c: PocketConditions) -> Int {
        if engine.isHerModel && c.loaded == engine { return 0 }
        if engine == .foundationLite { return 1 }
        return 2
    }

    static func usable(_ engine: PocketEngine, _ c: PocketConditions, why: inout [String]) -> Bool {
        guard engine != .none else { return false }
        guard c.backends.contains(engine) else {
            why.append("no_backend:\(engine.rawValue)")
            return false
        }
        if engine == .neuralEngine, c.app == .background, !c.entitlements.contains(.backgroundInference) {
            why.append("no_entitlement:neural_engine")
            return false
        }
        if engine.isHerModel, c.thermal == .critical, c.loaded != engine {
            why.append("thermal:no_fresh_load:\(engine.rawValue)")
            return false
        }
        if engine.isHerModel, let available = c.availableMemory {
            let need = c.turnBytes + (c.loaded == engine ? 0 : c.modelBytes)
            if available < need {
                why.append("memory:\(engine.rawValue)")
                return false
            }
        }
        return true
    }

    /// Decode threads: the cores less two (the UI, audio and WatchConnectivity keep theirs), at most 4; halved at
    /// `.serious` or in Low Power Mode, 1 at `.critical`.
    static func threadCount(_ c: PocketConditions, why: inout [String]) -> Int {
        let full = max(1, min(4, c.cores - 2))
        switch c.thermal {
        case .critical: return 1
        case .serious:
            why.append("thermal:serious")
            return max(1, full / 2)
        case .nominal, .fair:
            if c.lowPower {
                why.append("low_power")
                return max(1, full / 2)
            }
            return full
        }
    }
}
