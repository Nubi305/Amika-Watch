import AmikaCore
import AmikaPhoneTurnKit
import Foundation

/// Her mind for the character eval on the phone's own engine: MindGovernor over a MindEngine (MindLlamaEngine in the
/// executable, a fake in tests). Her leading system messages (persona) are the fixed prefix the engine saves and
/// restores, as the phone does; the rest is read each turn. Sampling is the phone's (MindSampling.her) with the eval's
/// seed for the turn, and the variant's options where MindSampling has them; any other option is refused, so nothing
/// the phone would not run is scored as if it did.
public final class EngineMind: EvalMind {
    public let name: String
    let governor: MindGovernor

    public init(governor: MindGovernor, name: String) {
        self.governor = governor
        self.name = name
    }

    /// Options the context fixes, not the sampler: accepted and left to the engine's config.
    static let contextOptions: Set<String> = ["num_ctx", "seed"]

    public static func sampling(seed: Int, options: [String: JSON]) throws -> MindSampling {
        var s = MindSampling.her(seed: UInt32(truncatingIfNeeded: seed))
        for (key, value) in options.sorted(by: { $0.key < $1.key }) {
            switch key {
            case "temperature": s.temperature = try number(key, value)
            case "num_predict": s.maxTokens = Int(try number(key, value))
            case "top_k": s.topK = Int(try number(key, value))
            case "top_p": s.topP = try number(key, value)
            case "min_p": s.minP = try number(key, value)
            case "repeat_penalty": s.repeatPenalty = try number(key, value)
            case "repeat_last_n": s.repeatLastN = Int(try number(key, value))
            case _ where contextOptions.contains(key): continue
            default: throw AmikaPhoneTurnKit.MindError("the phone's engine has no option \(key)")
            }
        }
        return s
    }

    static func number(_ key: String, _ value: JSON) throws -> Double {
        guard let n = value.double else { throw AmikaPhoneTurnKit.MindError("option \(key) is not a number") }
        return n
    }

    /// Her messages as the engine's request: the leading system messages are the prefix it keeps.
    public static func request(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindRequest {
        let mind = messages.map { MindMessage(role: $0.role, content: $0.content) }
        let prefix = mind.prefix(while: { $0.role == "system" }).count
        return MindRequest(messages: mind, prefixCount: prefix, sampling: try sampling(seed: seed, options: options))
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

    public func reply(_ messages: [Message], seed: Int, options: [String: JSON]) throws -> MindReply {
        let request = try Self.request(messages, seed: seed, options: options)
        var pieces: [String] = []
        do {
            let (counts, stop) = try governor.reply(request) { pieces.append($0); return true }
            return MindReply(raw: pieces.joined(), stats: Self.stats(counts, stop), pieces: pieces)
        } catch let error as AmikaCore.MindError {
            throw AmikaPhoneTurnKit.MindError("the phone's engine failed: \(error)")
        }
    }
}
