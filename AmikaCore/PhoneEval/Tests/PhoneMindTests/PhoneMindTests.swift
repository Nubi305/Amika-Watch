import AmikaCore
import AmikaPhoneTurnKit
import Foundation
import MindLlama
import Testing
@testable import PhoneMind

/// The executable's mind: the app's governor on MindLlamaEngine's config, named for the run's report.
@Suite struct PhoneMindTests {
    final class FakeEngine: MindEngine, @unchecked Sendable {
        var loaded: MindCompute?
        var loads: [(MindCompute, Int)] = []
        func load(compute: MindCompute, threads: Int) throws { loaded = compute; loads.append((compute, threads)) }
        func unload() { loaded = nil }
        func cancel() {}
        func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
            _ = onToken("\"Hi.\"")
            return (MindCounts(promptTokens: 10, cachedTokens: 0, readTokens: 10, generatedTokens: 2,
                               firstTokenMs: 1, decodeTokensPerSecond: 10), .end)
        }
    }

    @Test func theMindIsTheGovernorOnTheGivenGGUFOnTheCPUAndItsNameSaysSo() throws {
        let sha = String(repeating: "ab", count: 32)
        var config: MindLlamaConfig?
        let engine = FakeEngine()
        let mind = PhoneMind.make(gguf: "/models/her-q4.gguf", sha: sha, state: URL(fileURLWithPath: "/tmp/s"), threads: 3,
                                  contextTokens: 4096, engine: { config = $0; return engine })
        #expect(config?.modelPath == "/models/her-q4.gguf" && config?.modelSHA256 == sha && config?.contextTokens == 4096)
        #expect(mind.name.contains("llama.cpp \(MindLlamaConfig.llamaBuild) her-q4.gguf sha256 abababababab"))
        #expect(mind.name.contains("BrainMindModel") && mind.name.contains("3 threads, ctx 4096, reuse across turns off"))
        #expect(config?.reuseAcrossTurns == false)  // the app's default
        // the governor loads its engine on the CPU with the given threads at the first reply
        let request = MindRequest(messages: [MindMessage(role: "user", content: "Hi")], prefixCount: 0, sampling: .her(seed: 1))
        _ = try mind.governor.reply(request) { _ in true }
        #expect(engine.loads.count == 1 && engine.loads[0].0 == .cpu && engine.loads[0].1 == 3)
    }

    @Test func reuseAcrossTurnsIsTheEnginesOwnSwitchAndItsNameSaysSo() {
        var config: MindLlamaConfig?
        let mind = PhoneMind.make(gguf: "/models/her-q4.gguf", sha: String(repeating: "cd", count: 32),
                                  state: URL(fileURLWithPath: "/tmp/s"), threads: 2, contextTokens: 4096, reuse: true,
                                  engine: { config = $0; return FakeEngine() })
        #expect(config?.reuseAcrossTurns == true && mind.name.hasSuffix("ctx 4096, reuse across turns on)"))
    }
}
