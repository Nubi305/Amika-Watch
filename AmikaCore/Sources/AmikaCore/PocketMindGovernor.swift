import Foundation

// phone-pocket <-> phone-mind: MindGovernor seen as PocketGovernorPort (PocketMindAdapter.swift). MindCompute is
// {gpu, cpu}; the Neural Engine and Apple's lite model are not phone-mind's, so asking it for one throws.

extension PocketEngine {
    /// phone-mind's compute for this engine; nil for the engines phone-mind does not have.
    public var mindCompute: MindCompute? {
        switch self {
        case .gpu: .gpu
        case .cpu: .cpu
        case .neuralEngine, .foundationLite, .none: nil
        }
    }

    public init(_ compute: MindCompute) {
        switch compute {
        case .gpu: self = .gpu
        case .cpu: self = .cpu
        }
    }
}

extension PocketThermal {
    public var mindThermal: MindThermal { MindThermal(rawValue: rawValue) ?? .critical }
}

extension MindGovernor: PocketGovernorPort {
    public var pocketAvailable: [PocketEngine] { availableCompute.map(PocketEngine.init) }
    public var pocketLoaded: PocketEngine? { loadedCompute.map(PocketEngine.init) }
    public var pocketResidentBytes: Int64? { residentBytes }

    public func pocketLoad(_ engine: PocketEngine, threads: Int) throws -> PocketEngine {
        guard let compute = engine.mindCompute else { throw PocketMindError.notAMindEngine(engine) }
        return PocketEngine(try load(compute, threads: threads))
    }

    public func pocketLeaveGPU() { leaveGPU() }
    public func pocketSetThermal(_ thermal: PocketThermal) { setThermal(thermal.mindThermal) }
}
