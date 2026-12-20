// "Smarter requests (experimental)" (D-66002): the router's model on the phone's own engine. Two greedy asks per turn,
// as evals/real_tasks/run_router.py makes them: the request check (yes or no, the first token's 40 likeliest read raw)
// and the call, held to the shortlist's grammar (HandsRouter.grammar), each token's raw probability kept. Its GGUF is
// the free Granite 4.0 1B (Apache-2.0), downloaded only when the setting is on. Off the main thread; one turn at a time.
import AmikaCore
import Foundation

public final class HandsRouterMind: @unchecked Sendable {
    public let engine: MindLlamaEngine
    private let lock = NSLock()

    public init(engine: MindLlamaEngine) { self.engine = engine }

    /// The engine's settings for the router: the request check runs in the side sequence, so the tools' prompt it
    /// keeps in the first is read again only from where it changed (llama-server's cache_prompt, as the bench ran).
    public static func config(modelPath: String, sha256: String) -> MindLlamaConfig {
        var config = MindLlamaConfig(modelPath: modelPath, modelSHA256: sha256, stateFolder: nil)
        config.reuseAcrossTurns = true
        config.sideSequence = true
        return config
    }

    /// What the model read in one turn.
    public struct Reading: Sendable, Equatable {
        public var shortlist: [String]
        public var request: Double
        public var calls: [HandsRouter.Call]
        public var outcome: HandsRouter.Outcome
        public var seconds: Double
    }

    /// The turn's reading. `heard`: their words with those of the turn her follow-up answered (the gate's own words).
    public func read(_ ask: HandsRouter.Ask) throws -> Reading {
        lock.lock(); defer { lock.unlock() }
        let started = Date()
        let asked = ask.history.last?.did ?? ""
        let only = HandsRouter.shortlist(ask.said, asked: asked)
        var check = MindSampling.greedy(maxTokens: 1)
        check.grammar = HandsRouter.requestGrammar
        check.probes = 40
        let recent = Array(ask.history.suffix(2))
        _ = try engine.reply(MindRequest(messages: HandsRouter.messages(system: HandsRouter.requestPrompt, history: recent, said: ask.said),
                                         prefixCount: 0, sampling: check)) { _ in true }
        let request = HandsRouter.request(top: engine.lastFirstTop)
        var calls: [HandsRouter.Call] = []
        // Under the request gate nothing the call says can act: it is not asked (the bench asks it, and gates it after).
        if request >= HandsRouter.requestThreshold {
            var sampling = MindSampling.greedy(maxTokens: HandsRouter.maxTokens)
            sampling.grammar = HandsRouter.grammar(only: only)
            sampling.probes = 1
            let system = HandsRouter.systemPrompt(state: HandsRouter.state(ask.items))
            // Its system message is the prefix the first sequence keeps (prefixCount 1); the check has none (side).
            _ = try engine.reply(MindRequest(messages: HandsRouter.messages(system: system, history: ask.history, said: ask.said),
                                             prefixCount: 1, sampling: sampling)) { _ in true }
            calls = HandsRouter.calls(engine.lastPicked)
        }
        let outcome = HandsRouter.outcome(calls: calls, request: request, said: ask.heard, items: ask.items)
        return Reading(shortlist: only, request: request, calls: calls, outcome: outcome, seconds: Date().timeIntervalSince(started))
    }
}
