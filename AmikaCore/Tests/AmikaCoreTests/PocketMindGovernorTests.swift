import Foundation
import Testing
@testable import AmikaCore

// phone-pocket <-> phone-mind: the real MindGovernor behind PocketMindAdapter, on phone-mind's RecordingMindEngine
// (MindGovernorTests.swift), the fake llama.cpp.

@Suite("Pocket: the adapter on phone-mind's MindGovernor")
struct PocketMindGovernorTests {
    @Test func theTypesMapBothWays() {
        #expect(PocketThermal.allCases.map(\.mindThermal) == [.nominal, .fair, .serious, .critical])
        #expect(PocketEngine.gpu.mindCompute == .gpu && PocketEngine.cpu.mindCompute == .cpu)
        #expect(PocketEngine.neuralEngine.mindCompute == nil && PocketEngine.foundationLite.mindCompute == nil)
        #expect(PocketEngine(MindCompute.gpu) == .gpu && PocketEngine(MindCompute.cpu) == .cpu)
    }

    @Test func inFrontTheGPUInTheBackgroundTheCPU() async throws {
        let engine = RecordingMindEngine()
        let adapter = PocketMindAdapter(governor: MindGovernor(engine: engine))
        #expect(adapter.backends(liteAvailable: true) == [.gpu, .cpu, .foundationLite])
        let front = try await adapter.load(.gpu, threads: 4)
        #expect(front == .gpu)
        await adapter.leaveGPU()  // resign-active: no GPU work after this
        let back = try await adapter.load(.gpu, threads: 2)  // the governor refuses the GPU now
        let loaded = await adapter.loadedEngine()
        #expect(back == .cpu && loaded == .cpu)
        #expect(engine.calls.contains(.load(.gpu, 4)) && engine.calls.contains(.load(.cpu, 2)))
        #expect(adapter.modelBytes == 2_900_000_000)  // llama.cpp's own size, from the governor
    }

    @Test func heatKeepsItOffTheGPU() async throws {
        let engine = RecordingMindEngine()
        let adapter = PocketMindAdapter(governor: MindGovernor(engine: engine))
        adapter.setThermal(.serious)
        _ = await adapter.loadedEngine()  // the same serial queue: the heat is set first
        let got = try await adapter.load(.gpu, threads: 2)
        #expect(got == .cpu)
    }

    @Test func notPhoneMindsEnginesThrow() async {
        let adapter = PocketMindAdapter(governor: MindGovernor(engine: RecordingMindEngine()))
        await #expect(throws: PocketMindError.notAMindEngine(.neuralEngine)) { try await adapter.load(.neuralEngine, threads: 2) }
    }

    /// The first background Talk after an eviction, through the policy, the reload path and the real governor.
    @Test func theFirstTalkAfterEviction() async {
        let engine = RecordingMindEngine()
        let adapter = PocketMindAdapter(governor: MindGovernor(engine: engine, appActive: false))
        let backends = adapter.backends(liteAvailable: true)
        let loaded = await adapter.loadedEngine()
        let plan = PocketPolicy.plan(PocketConditions(app: .background, backends: backends, loaded: loaded, modelBytes: adapter.modelBytes))
        // A clock that stands still: this checks the path, not the time. On the real clock a full suite's load (a task
        // can wait over 30 s to resume) passed loadBudget's 20 s and fell back to Lite (phone-eval, check_all on 71117b8b).
        let ready = await PocketReload.prepare(plan, mind: adapter, backends: backends, now: { 0 })
        #expect(plan.engine == .cpu && ready.engine == .cpu && !ready.fellBack)
        #expect(engine.calls == [.load(.cpu, plan.threads)])
    }
}
