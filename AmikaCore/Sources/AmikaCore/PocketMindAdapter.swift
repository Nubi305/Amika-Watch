import Foundation

// phone-pocket: phone-mind's MindGovernor as phone-pocket's PocketMindHost. The governor is synchronous and blocks
// (it waits for a running reply or a resign-active to finish), so every call here runs on a background queue, never
// on the caller's thread (the iPhone calls from the main actor).
//
// The governor is seen through PocketGovernorPort, in phone-pocket's own types, so this adapter builds and is tested
// without phone-mind's code. The port's conformance for MindGovernor (MindCompute <-> PocketEngine, MindThermal) is
// AmikaCore/Integration/phone-mind/PocketMindGovernor.swift, moved into Sources when the two branches meet.

/// What phone-pocket uses of phone-mind's MindGovernor, in phone-pocket's types. MindCompute is {gpu, cpu}: the
/// Neural Engine and Apple's lite model are not phone-mind's (lite stays phone-pocket's own path).
public protocol PocketGovernorPort: AnyObject, Sendable {
    /// MindGovernor.availableCompute.
    var pocketAvailable: [PocketEngine] { get }
    /// MindGovernor.loadedCompute.
    var pocketLoaded: PocketEngine? { get }
    /// MindGovernor.residentBytes: weights, KV and compute buffers by llama.cpp's own sizes; nil when not loaded.
    var pocketResidentBytes: Int64? { get }
    /// MindGovernor.load(_:threads:): blocks; returns what it loaded on (the CPU when the GPU is not allowed).
    func pocketLoad(_ engine: PocketEngine, threads: Int) throws -> PocketEngine
    /// MindGovernor.leaveGPU(): blocks until no GPU work of hers runs.
    func pocketLeaveGPU()
    /// MindGovernor.setThermal(_:).
    func pocketSetThermal(_ thermal: PocketThermal)
}

public enum PocketMindError: Error, Equatable {
    /// The policy asked for an engine phone-mind does not have (the Neural Engine, Apple's lite model, none).
    case notAMindEngine(PocketEngine)
}

public final class PocketMindAdapter: PocketMindHost, @unchecked Sendable {
    public let governor: PocketGovernorPort
    private let queue = DispatchQueue(label: "amika.pocket.mind", qos: .userInitiated)
    private let lock = NSLock()
    private var knownResident: Int64?

    public init(governor: PocketGovernorPort) {
        self.governor = governor
    }

    /// The engines to tell the policy about: phone-mind's, plus Apple's lite model when the app has it.
    public func backends(liteAvailable: Bool) -> Set<PocketEngine> {
        var set = Set(governor.pocketAvailable.filter(\.isHerModel))
        if liteAvailable { set.insert(.foundationLite) }
        return set
    }

    /// What loading her model costs, for PocketConditions.modelBytes: the last resident size phone-mind measured,
    /// or the policy's default before her model was ever loaded in this run.
    public var modelBytes: UInt64 {
        let measured = lock.withLock { knownResident } ?? governor.pocketResidentBytes
        guard let measured, measured > 0 else { return PocketPolicy.defaultModelBytes }
        return UInt64(measured)
    }

    public func loadedEngine() async -> PocketEngine? {
        await run { $0.pocketLoaded }
    }

    @discardableResult
    public func load(_ engine: PocketEngine, threads: Int) async throws -> PocketEngine {
        guard engine == .gpu || engine == .cpu else { throw PocketMindError.notAMindEngine(engine) }
        let got = try await runThrowing { try $0.pocketLoad(engine, threads: threads) }
        if let bytes = governor.pocketResidentBytes { lock.withLock { knownResident = bytes } }
        return got
    }

    public func leaveGPU() async {
        await run { $0.pocketLeaveGPU() }
    }

    public func setThermal(_ thermal: PocketThermal) {
        queue.async { [governor] in governor.pocketSetThermal(thermal) }
    }

    private func run<T: Sendable>(_ body: @escaping @Sendable (PocketGovernorPort) -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { [governor] in continuation.resume(returning: body(governor)) }
        }
    }

    private func runThrowing<T: Sendable>(_ body: @escaping @Sendable (PocketGovernorPort) throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [governor] in continuation.resume(with: Result { try body(governor) }) }
        }
    }
}
