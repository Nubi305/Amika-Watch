import AmikaCore
import AmikaPhoneTurnKit
import Foundation
import Testing
@testable import PhoneEngineMind

/// The eval's mind on the phone's engine path (MindGovernor over a MindEngine), with a fake engine: what it is asked
/// (prefix, sampling, seed) and how its counts come back to the harness.
@Suite struct EngineMindTests {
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

    func mind(_ engine: FakeEngine) -> EngineMind {
        EngineMind(governor: MindGovernor(engine: engine, policy: MindPolicy(threads: 3, gpuAvailable: false)), name: "fake")
    }

    let messages = [Message(role: "system", content: "You are Amika."), Message(role: "user", content: "Hi"),
                    Message(role: "assistant", content: "Hey."), Message(role: "user", content: "Dog's name?")]

    @Test func herPersonaIsThePrefixAndTheTurnGetsThePhonesSamplingWithTheEvalSeed() throws {
        let engine = FakeEngine()
        let reply = try mind(engine).reply(messages, seed: 0x0ab_cdef, options: [:])
        #expect(reply.raw == "[casual_smile]\"Pepper.\"")
        let asked = try #require(engine.seen.last)
        #expect(asked.prefixCount == 1 && asked.messages.count == 4 && asked.messages[3].content == "Dog's name?")
        #expect(asked.sampling == MindSampling.her(seed: 0x0ab_cdef))
        #expect(engine.loads.count == 1 && engine.loads[0].0 == .cpu && engine.loads[0].1 == 3)  // CPU on Linux
    }

    @Test func theHarnessSeedIsTheOneMindSamplingDerivesForTheCase() {
        // harness.py seed_for: the first 7 hex of SHA-256("case/turn/base"); MindSampling.evalSeed is the same rule
        #expect(MindSampling.evalSeed(caseID: "advice-t1", turn: 0, base: 1) == 0x5c3_5438)  // harness.seed_for, checked in Python
    }

    @Test func variantOptionsMapOntoTheSamplerAndAnyOtherIsRefused() throws {
        let s = try EngineMind.sampling(seed: 5, options: ["temperature": 0, "num_predict": 120, "top_k": 20, "top_p": 0.9,
                                                           "min_p": 0.05, "repeat_penalty": 1.1, "repeat_last_n": 32,
                                                           "num_ctx": 8192, "seed": 9])
        #expect(s.temperature == 0 && s.maxTokens == 120 && s.topK == 20 && s.topP == 0.9 && s.minP == 0.05)
        #expect(s.repeatPenalty == 1.1 && s.repeatLastN == 32 && s.seed == 5)  // the turn's seed, not the option
        #expect(throws: AmikaPhoneTurnKit.MindError.self) { try EngineMind.sampling(seed: 1, options: ["presence_penalty": 1]) }
        #expect(throws: AmikaPhoneTurnKit.MindError.self) { try EngineMind.sampling(seed: 1, options: ["top_k": "many"]) }
    }

    @Test func llamaCppsCountsReadAsOllamasStats() throws {
        let reply = try mind(FakeEngine()).reply(messages, seed: 1, options: [:])
        #expect(reply.stats["eval_count"] == 8 && reply.stats["prompt_eval_count"] == 900)
        #expect(reply.stats["prompt_read"] == 200 && reply.stats["prompt_cached"] == 700)
        #expect(reply.stats["first_token_ms"] == 412 && reply.stats["eval_duration"] == 500_000_000)
        #expect(reply.stats["done_reason"] == "stop")
    }

    @Test func anEngineFailureIsThatTurnsError() {
        let engine = FakeEngine()
        engine.fail = .tooLong(tokens: 5000, context: 4096)
        #expect(throws: AmikaPhoneTurnKit.MindError.self) { try mind(engine).reply(messages, seed: 1, options: [:]) }
    }

    @Test func throughTheChannelATurnRunsOnTheEngine() throws {
        let engine = FakeEngine()
        var pieces = Channel.Pieces.stubs
        let m = mind(engine)
        pieces.mind = { _, _ in m }
        let c = Channel(pieces: pieces)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("engine-mind-\(UUID().uuidString)")
        let open: JSON = ["id": 1, "op": "open", "persona": ["user_name": "Sam", "city": "Portland", "folder": nil],
                          "variant": ["name": "shipped", "options": [:], "mind": [:]], "model": "gguf", "num_ctx": 4096,
                          "mind_url": "", "store": .string(dir.appendingPathComponent("m.json").path)]
        #expect(c.handle(open.line()).0["pieces"]?["mind"] == "fake")
        _ = c.handle((["id": 2, "op": "start"] as JSON).line())
        let got = c.handle((["id": 3, "op": "turn", "seed": 77, "text": "Dog's name?", "context": ""] as JSON).line()).0
        #expect(got["error"] == "" && got["segments"] == [["text": "Pepper.", "tone": "casual_smile"]])
        #expect(engine.seen.last?.sampling.seed == 77 && engine.seen.last?.prefixCount == 1)
    }
}
