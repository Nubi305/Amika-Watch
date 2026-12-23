import Foundation
import Testing
@testable import AmikaCore

// speed-root: her engine's thread count follows the policy on every reply. It kept the count of whoever loaded her
// model first until the model was unloaded: after a Watch turn (the pocket's cores less two: 1 of 3) every phone turn
// wrote on 1 thread, a model loaded hot stayed on 2 threads once cool, and one loaded cool stayed on 4 once hot.
@Suite("Her mind's threads follow the policy on each reply")
struct MindGovernorThreadsTests {
    static let request = MindRequest(messages: [MindMessage(role: "user", content: "hi")], prefixCount: 0, sampling: .greedy(maxTokens: 4))

    @Test("after the pocket's load with 1 thread, its own turn runs on 1 and the next turn on the policy's 2, with no reload")
    func pocketCountDoesNotStick() throws {
        let engine = RecordingMindEngine()
        let g = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false, cores: 3))
        #expect(try g.load(.cpu, threads: 1) == .cpu)  // PocketPolicy.threadCount on 3 cores
        _ = try g.reply(Self.request) { _ in true }    // the Watch turn the pocket loaded for
        _ = try g.reply(Self.request) { _ in true }    // a phone turn after it
        _ = try g.reply(Self.request) { _ in true }
        #expect(engine.replyThreads == [1, 2, 2])
        #expect(engine.threadSets == [2])  // set once, in place
        #expect(engine.calls.filter { if case .load = $0 { true } else { false } } == [.load(.cpu, 1)])
    }

    @Test("the pocket's count for a turn is kept when her model was loaded already")
    func pocketAsksOnALoadedModel() throws {
        let engine = RecordingMindEngine()
        let g = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false, cores: 6))
        _ = try g.reply(Self.request) { _ in true }    // loads with the policy's 4
        #expect(try g.load(.cpu, threads: 2) == .cpu)  // the pocket, in Low Power Mode: nothing is loaded again
        _ = try g.reply(Self.request) { _ in true }
        _ = try g.reply(Self.request) { _ in true }
        #expect(engine.replyThreads == [4, 2, 4])
        #expect(engine.calls.filter { if case .load = $0 { true } else { false } } == [.load(.cpu, 4)])
    }

    @Test("hot, a loaded CPU model writes on the hot count; cool again, on the full one")
    func followsTheHeat() throws {
        let engine = RecordingMindEngine()
        let g = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false, cores: 6))
        _ = try g.reply(Self.request) { _ in true }
        g.setThermal(.serious)
        _ = try g.reply(Self.request) { _ in true }
        g.setThermal(.nominal)
        _ = try g.reply(Self.request) { _ in true }
        #expect(engine.replyThreads == [4, 2, 4])
        #expect(engine.calls.filter { if case .load = $0 { true } else { false } }.count == 1)
    }

    @Test("her prefix is read ahead on the policy's count too")
    func primeFollows() throws {
        let engine = RecordingMindEngine()
        let g = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false, cores: 3))
        #expect(try g.load(.cpu, threads: 1) == .cpu)
        _ = try g.prime(Self.request)
        #expect(engine.replyThreads == [2])
    }

    @Test("an engine that cannot change its count keeps it: nothing is reloaded and nothing is claimed")
    func engineThatCannot() throws {
        let engine = RecordingMindEngine()
        engine.canSetThreads = false
        let g = MindGovernor(engine: engine, policy: MindPolicy(gpuAvailable: false, cores: 3))
        #expect(try g.load(.cpu, threads: 1) == .cpu)
        _ = try g.reply(Self.request) { _ in true }
        _ = try g.reply(Self.request) { _ in true }
        #expect(engine.replyThreads == [1, 1])
        #expect(engine.calls.filter { if case .load = $0 { true } else { false } }.count == 1)
    }

    @Test("through the app's crash guard too: the governor holds the guarded engine, and her threads still follow")
    func throughTheCrashGuard() throws {
        let engine = RecordingMindEngine()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("threads-guard-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let guarded = GuardedMindEngine(engine, crashGuard: MindCrashGuard(folder: folder, build: "1"))
        let g = MindGovernor(engine: guarded, policy: MindPolicy(gpuAvailable: false, cores: 3))
        #expect(try g.load(.cpu, threads: 1) == .cpu)
        _ = try g.reply(Self.request) { _ in true }
        _ = try g.reply(Self.request) { _ in true }
        #expect(engine.replyThreads == [1, 2])
    }

    @Test("the wrote line: tokens, the engine's own speed, threads, cores, the longest gap and the caller's time")
    func wroteLine() {
        var r = MindTurnRecord(prefixCount: 5, prefixUse: .reused, promptTokens: 100, cachedTokens: 90, readTokens: 10,
                               generatedTokens: 42, keepMs: 0, restoreMs: 0, prefillMs: 10, llamaPrefillMs: 9, firstTokenMs: 30,
                               decodeTokensPerSecond: 21.26, compute: .cpu, metal: false, kvBytes: 1, sideSequence: false, stop: .end)
        #expect(MindGovernor.wroteDetail(r, cores: 3) == "n=42 tps=21.3 threads=? cores=3 maxGapMs=? onTokenMs=? stop=end")
        (r.threads, r.maxGapMs, r.onTokenMs) = (2, 412.6, 3.4)
        #expect(MindGovernor.wroteDetail(r, cores: 3) == "n=42 tps=21.3 threads=2 cores=3 maxGapMs=413 onTokenMs=3 stop=end")
        #expect(MindGovernor.wroteDetail(nil, cores: 3) == "record=none cores=3")
    }
}
