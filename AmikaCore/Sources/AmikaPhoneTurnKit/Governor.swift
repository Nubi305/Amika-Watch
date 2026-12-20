import AmikaCore
import Foundation

// Her mind for the character eval as the app runs it (the lead's decision: one adapter each, eval = app): a
// MindGovernor (phone-mind) read by her turn through BrainMindModel (phone-turn), her persona's whole fixed prefix
// (system prompt and example exchanges, `BrainPersona.prefixMessages`) saved and restored, sampling MindSampling.her
// with the eval's seed for the turn. The executable gives the governor its engine (MindLlamaEngine); tests a fake one.

/// A MindGovernor as the eval's mind. Her turn (CoreTurn) reads it through BrainMindModel, never through `reply`.
public final class GovernorMind: EvalMind {
    public let name: String
    public let governor: MindGovernor

    public init(governor: MindGovernor, name: String) { (self.governor, self.name) = (governor, name) }

    /// Only her turn reads this mind (the app's path): a turn of another kind would measure something the app never runs.
    public func reply(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindReply {
        throw MindError("the phone's mind is read by her turn (BrainMindModel), not on its own")
    }

    /// Options the context fixes, not the sampler: the app sets them in the engine's config.
    static let contextOptions: Set<String> = ["num_ctx", "seed"]

    /// The app's sampling for a turn. A variant's sampling option is refused: the app has none, so a variant that
    /// changed one would be scored as if the phone ran it.
    public static func sampling(seed: Int, options: [String: JSON]) throws -> MindSampling {
        for key in options.keys.sorted() where !contextOptions.contains(key) {
            throw MindError("the phone's mind has no option \(key) (the app samples with MindSampling.her)")
        }
        return MindSampling.her(seed: UInt32(truncatingIfNeeded: seed))
    }

    /// llama.cpp's counts under Ollama's names (as the harness reads Python's), and the prefix's own.
    public static func stats(_ c: MindCounts, _ stop: MindStop) -> [String: JSON] {
        var stats: [String: JSON] = ["eval_count": .number(Double(c.generatedTokens)),
                                     "prompt_eval_count": .number(Double(c.promptTokens)),
                                     "prompt_read": .number(Double(c.readTokens)),
                                     "prompt_cached": .number(Double(c.cachedTokens)),
                                     "first_token_ms": .number(c.firstTokenMs.rounded()),
                                     "done_reason": .string(stop == .end ? "stop" : stop.rawValue)]
        if c.decodeTokensPerSecond > 0 {
            stats["eval_duration"] = .number((Double(c.generatedTokens) / c.decodeTokensPerSecond * 1e9).rounded())
        }
        return stats
    }
}

/// BrainMindModel on the governor, as the app builds it, with the turn's seed; what it wrote is kept for the harness
/// (her raw reply, its counts). The tap only reads the stream BrainMindModel gives her turn.
final class GovernorModel: TurnModel, @unchecked Sendable {
    let inner: BrainMindModel<MindGovernor>
    private let lock = NSLock()
    private var _raw = "", _error: String?

    init(governor: MindGovernor, prefixCount: Int, options: [String: JSON]) throws {
        _ = try GovernorMind.sampling(seed: 0, options: options)  // refused now, not at the first turn
        let box = Box()
        inner = BrainMindModel(governor, prefixCount: prefixCount) { @Sendable messages, prefix in
            MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix,
                        sampling: MindSampling.her(seed: UInt32(truncatingIfNeeded: box.seed)))
        }
        self.box = box
    }

    private let box: Box
    private final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var _seed = 0
        var seed: Int {
            get { lock.lock(); defer { lock.unlock() }; return _seed }
            set { lock.lock(); _seed = newValue; lock.unlock() }
        }
    }

    var seed: Int { get { box.seed } set { box.seed = newValue } }
    var raw: String { lock.lock(); defer { lock.unlock() }; return _raw }
    var error: String? { lock.lock(); defer { lock.unlock() }; return _error }
    var stats: [String: JSON] { inner.last.map { GovernorMind.stats($0.counts, $0.stop) } ?? [:] }

    func reset() { lock.lock(); _raw = ""; _error = nil; lock.unlock() }

    /// The learn call on the governor as one request of its own: no prefix (her persona is not in it), greedy under
    /// llama.cpp's JSON grammar (MindSampling.json, the counterpart of the Python's Ollama `format: "json"`), at most
    /// MemoryLearnCall.maxTokens (the cap also ends a string the model never closes).
    func learnCall(_ prompt: String) throws -> String {
        var text = ""
        _ = try inner.backend.reply(MindRequest(messages: [MindMessage(role: "user", content: prompt)], prefixCount: 0,
                                                sampling: .json(maxTokens: MemoryLearnCall.maxTokens))) { text += $0; return true }
        return text
    }
    private func tap(_ token: String) { lock.lock(); _raw += token; lock.unlock() }
    private func failed(_ why: String) { lock.lock(); _error = why; lock.unlock() }

    func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        let source = inner.stream(messages)
        return AsyncThrowingStream { go in
            let task = Task { [self] in
                do {
                    for try await token in source {
                        tap(token)
                        go.yield(token)
                    }
                    go.finish()
                } catch {
                    failed("the phone's engine failed: \(error)")
                    go.finish(throwing: error)
                }
            }
            go.onTermination = { _ in task.cancel() }
        }
    }
}
