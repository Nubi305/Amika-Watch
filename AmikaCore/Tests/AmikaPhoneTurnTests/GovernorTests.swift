import AmikaCore
import Foundation
import Testing
@testable import AmikaPhoneTurnKit

/// Her mind as the app runs it (GovernorMind): a MindGovernor read by her turn through BrainMindModel, her persona's
/// whole fixed prefix restored, MindSampling.her with the turn's seed. A fake engine records what it is asked.
@Suite struct GovernorTests {
    final class FakeEngine: MindEngine, @unchecked Sendable {
        var loaded: MindCompute?
        var loads: [(MindCompute, Int)] = []
        var seen: [MindRequest] = []
        var fail: AmikaCore.MindError?
        func load(compute: MindCompute, threads: Int) throws { loaded = compute; loads.append((compute, threads)) }
        func unload() { loaded = nil }
        func cancel() {}
        func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
            seen.append(request)
            if let fail { throw fail }
            for piece in ["[casual_smile]", "\"Pepper.\""] { _ = onToken(piece) }
            return (MindCounts(promptTokens: 900, cachedTokens: 700, readTokens: 200, generatedTokens: 8,
                               firstTokenMs: 412.4, decodeTokensPerSecond: 16), .end)
        }
    }

    func mind(_ engine: FakeEngine) -> GovernorMind {
        GovernorMind(governor: MindGovernor(engine: engine, policy: MindPolicy(threads: 3, gpuAvailable: false)), name: "fake")
    }

    func channel(_ mind: GovernorMind, options: JSON = [:]) async -> (Channel, JSON) {
        var pieces = Channel.Pieces.core
        pieces.mind = { _, _ in mind }
        let c = Channel(pieces: pieces)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("phone-governor-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let open: JSON = ["id": 1, "op": "open", "persona": ["user_name": "Sam", "city": "Portland", "folder": nil,
                                                             "shipped": .string(CoreTests.persona.path)],
                          "variant": ["name": "shipped", "options": options, "mind": [:]], "model": "gguf",
                          "num_ctx": 4096, "mind_url": "", "store": .string(dir.appendingPathComponent("memory.sqlite").path)]
        return (c, await answer(c, open))
    }

    func ask(_ c: Channel, _ request: JSON) async -> JSON { await answer(c, request) }

    @Test func herTurnReadsTheGovernorThroughBrainMindModelWithHerWholePrefixRestored() async throws {
        let engine = FakeEngine()
        let (c, opened) = await channel(mind(engine))
        #expect(opened["ok"] == true, "\(opened.line())")
        let persona = try BrainPersona(folder: CoreTests.persona, userName: "Sam", city: "Portland")
        let started = await ask(c, ["id": 2, "op": "start"])
        let name = started["pieces"]?["turn"]?.string ?? ""
        #expect(name.contains("BrainMindModel") && name.contains("(\(persona.prefixMessages) messages)"), "\(name)")
        let got = await ask(c, ["id": 3, "op": "turn", "seed": 77, "text": "Dog's name?", "context": ""])
        #expect(got["error"] == "" && got["segments"] == [["text": "Pepper.", "tone": "casual_smile"]], "\(got.line())")
        #expect(got["raw"] == "[casual_smile]\"Pepper.\"")
        let asked = try #require(engine.seen.last)
        // the persona's system message and every example exchange: the app's prefix, not the system message alone
        #expect(persona.prefixMessages == 1 + 2 * persona.examples.count && persona.prefixMessages > 1)
        #expect(asked.prefixCount == persona.prefixMessages)
        #expect(asked.messages.count == got["prompt"]?.array?.count && asked.messages.last?.content.hasSuffix("Dog's name?") == true)
        #expect(asked.sampling == MindSampling.her(seed: 77))
        #expect(engine.loads.count == 1 && engine.loads[0].0 == .cpu && engine.loads[0].1 == 3)
        // the next turn's seed is its own, and its raw reply starts empty
        let again = await ask(c, ["id": 4, "op": "turn", "seed": 0x0ab_cdef, "text": "And the cat?", "context": ""])
        #expect(engine.seen.last?.sampling == MindSampling.her(seed: 0x0ab_cdef) && again["raw"] == "[casual_smile]\"Pepper.\"")
    }

    @Test func llamaCppsCountsReadAsOllamasStats() async {
        let (c, _) = await channel(mind(FakeEngine()))
        _ = await ask(c, ["id": 2, "op": "start"])
        let stats = await ask(c, ["id": 3, "op": "turn", "seed": 1, "text": "Hi", "context": ""])["stats"]
        #expect(stats?["eval_count"] == 8 && stats?["prompt_eval_count"] == 900)
        #expect(stats?["prompt_read"] == 200 && stats?["prompt_cached"] == 700)
        #expect(stats?["first_token_ms"] == 412 && stats?["eval_duration"] == 500_000_000)
        #expect(stats?["done_reason"] == "stop")
    }

    @Test func aSamplingOptionIsRefusedWhenHerTurnIsMadeTheContextsAreNot() async throws {
        let engine = FakeEngine()
        let (c, _) = await channel(mind(engine), options: ["top_k": 20])
        let refused = await ask(c, ["id": 2, "op": "start"])
        #expect(engine.seen.isEmpty && refused["ok"] != true && (refused["error"]?.string ?? "").contains("top_k"), "\(refused.line())")
        #expect(try GovernorMind.sampling(seed: 5, options: ["num_ctx": 8192, "seed": 9]) == MindSampling.her(seed: 5))
        #expect(throws: AmikaPhoneTurnKit.MindError.self) { try GovernorMind.sampling(seed: 1, options: ["temperature": 0]) }
    }

    @Test func anEngineFailureIsThatTurnsError() async {
        let engine = FakeEngine()
        engine.fail = .tooLong(tokens: 5000, context: 4096)
        let (c, _) = await channel(mind(engine))
        _ = await ask(c, ["id": 2, "op": "start"])
        let got = await ask(c, ["id": 3, "op": "turn", "seed": 1, "text": "Hi", "context": ""])
        #expect((got["error"]?.string ?? "").contains("the phone's engine failed"), "\(got.line())")
    }

    @Test func theMindIsNeverReadOutsideHerTurn() async {
        #expect(throws: AmikaPhoneTurnKit.MindError.self) { try mind(FakeEngine()).reply([], seed: 1, options: [:]) }
    }

    @Test func theHarnessSeedIsTheOneMindSamplingDerivesForTheCase() async {
        // harness.py seed_for: the first 7 hex of SHA-256("case/turn/base"); MindSampling.evalSeed is the same rule
        #expect(MindSampling.evalSeed(caseID: "advice-t1", turn: 0, base: 1) == 0x5c3_5438)  // harness.seed_for, checked in Python
    }
}
