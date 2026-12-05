import Foundation

// Her mind on the iPhone (docs/PHONE_FIRST.md, docs/briefs/phone-mind.md): a local model through llama.cpp, the same
// GGUF the eval scores. This file is the contract between her brain and whatever runs the model:
// - a prompt in (her messages, the count of leading ones that never change: persona and examples), tokens out as
//   they come, Stop, and llama.cpp's own counts of what was read, reused and generated;
// - the sampling her brain uses with Ollama (amika-brain/amika_brain/ollama.py): temperature 0.8, at most 220
//   tokens, the seed the eval sets.
// The engine itself (MindLlama, AmikaCore/MindLlama) is not in AmikaCore: AmikaCore stays Foundation only. Which
// engine runs where, and when the GPU may be used, is MindGovernor's (MindGovernor.swift).

/// One chat message as her brain sends it to Ollama's /api/chat: role "system", "user" or "assistant".
public struct MindMessage: Codable, Sendable, Equatable {
    public var role: String
    public var content: String

    public init(role: String, content: String) {
        self.role = role
        self.content = content
    }
}

/// How the next token is picked. Her brain's settings (ollama.py `body`): temperature 0.8, num_predict 220, the
/// eval's seed. gemma3:4b's own Ollama parameters add top_k 64 and top_p 0.95 (its Modelfile; checked on the runner
/// by tools/mind/ollama_tokens.py). Temperature 0 is greedy: the same prompt always gives the same reply.
public struct MindSampling: Codable, Sendable, Equatable {
    public var temperature: Double
    public var maxTokens: Int
    public var seed: UInt32
    public var topK: Int
    public var topP: Double
    public var minP: Double
    /// 1 is off.
    public var repeatPenalty: Double
    public var repeatLastN: Int
    /// A GBNF grammar the reply must follow (root rule `root`), as Ollama's format "json" does; nil: free text.
    public var grammar: String?

    public init(temperature: Double = 0.8, maxTokens: Int = MindSampling.answerTokens, seed: UInt32 = 0,
                topK: Int = 64, topP: Double = 0.95, minP: Double = 0, repeatPenalty: Double = 1, repeatLastN: Int = 64,
                grammar: String? = nil) {
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.seed = seed
        self.topK = topK
        self.topP = topP
        self.minP = minP
        self.repeatPenalty = repeatPenalty
        self.repeatLastN = repeatLastN
        self.grammar = grammar
    }

    /// ollama.py ANSWER_TOKENS: one to three short spoken segments.
    public static let answerTokens = 220

    /// Her reply's sampling (ollama.py): temperature 0.8, 220 tokens, gemma3's top_k 64 / top_p 0.95.
    public static func her(seed: UInt32) -> MindSampling { MindSampling(seed: seed) }

    /// Always the most likely token: for parity tests and the fact finder.
    public static func greedy(maxTokens: Int = MindSampling.answerTokens) -> MindSampling {
        MindSampling(temperature: 0, maxTokens: maxTokens, topK: 0, topP: 1)
    }

    /// One JSON object and nothing around it, greedy: her memory's learn call (Ollama's format "json" at
    /// temperature 0), so gemma3 cannot wrap it in ``` fences.
    public static func json(maxTokens: Int = MindSampling.answerTokens) -> MindSampling {
        var s = greedy(maxTokens: maxTokens)
        s.grammar = jsonObjectGrammar
        return s
    }

    /// llama.cpp b13004's grammars/json.gbnf: a JSON object at the root.
    public static let jsonObjectGrammar = #"""
    root   ::= object
    value  ::= object | array | string | number | ("true" | "false" | "null") ws
    object ::= "{" ws ( string ":" ws value ("," ws string ":" ws value)* )? "}" ws
    array  ::= "[" ws ( value ("," ws value)* )? "]" ws
    string ::= "\"" ( [^"\\\x7F\x00-\x1F] | "\\" (["\\bfnrt] | "u" [0-9a-fA-F]{4}) )* "\"" ws
    number ::= ("-"? ([0-9] | [1-9] [0-9]{0,15})) ("." [0-9]+)? ([eE] [-+]? [0-9] [1-9]{0,15})? ws
    ws     ::= | " " | "\n" [ \t]{0,20}
    """#

    /// The seed the character eval gives a turn (testkit/evals/amika_evals/character/harness.py `seed_for`):
    /// the first 7 hex digits of SHA-256("case/turn/base").
    public static func evalSeed(caseID: String, turn: Int, base: Int) -> UInt32 {
        let hex = MindHash.sha256Hex(Array("\(caseID)/\(turn)/\(base)".utf8))
        return UInt32(hex.prefix(7), radix: 16) ?? 0
    }
}

/// One Talk for the mind: her messages, and how many leading ones are her fixed prefix (persona and examples, the
/// same in every call): those are read once, saved to disk and restored, so a Talk reads only the rest.
public struct MindRequest: Sendable, Equatable {
    public var messages: [MindMessage]
    public var prefixCount: Int
    public var sampling: MindSampling

    public init(messages: [MindMessage], prefixCount: Int, sampling: MindSampling) {
        self.messages = messages
        self.prefixCount = max(0, min(prefixCount, messages.count))
        self.sampling = sampling
    }

    public var prefix: [MindMessage] { Array(messages.prefix(prefixCount)) }
}

/// What a reply cost, in llama.cpp's own counts (llama_perf_context's n_p_eval and n_eval).
public struct MindCounts: Codable, Sendable, Equatable {
    /// Every token of the prompt, BOS included.
    public var promptTokens: Int
    /// Prompt tokens that came from the saved prefix, not read now.
    public var cachedTokens: Int
    /// Prompt tokens read for this reply (llama.cpp's n_p_eval).
    public var readTokens: Int
    /// Tokens generated (llama.cpp's n_eval, plus the first token sampled off the prompt's last read).
    public var generatedTokens: Int
    /// Milliseconds from the call to the first token, and decoding speed after it.
    public var firstTokenMs: Double
    public var decodeTokensPerSecond: Double

    public init(promptTokens: Int = 0, cachedTokens: Int = 0, readTokens: Int = 0, generatedTokens: Int = 0,
                firstTokenMs: Double = 0, decodeTokensPerSecond: Double = 0) {
        self.promptTokens = promptTokens
        self.cachedTokens = cachedTokens
        self.readTokens = readTokens
        self.generatedTokens = generatedTokens
        self.firstTokenMs = firstTokenMs
        self.decodeTokensPerSecond = decodeTokensPerSecond
    }
}

/// Why a reply ended.
public enum MindStop: String, Codable, Sendable, Equatable {
    /// The model ended its turn (gemma's <end_of_turn>).
    case end
    /// maxTokens reached.
    case length
    /// Stop was asked (barge-in, Stop, or the app leaving the foreground).
    case stopped
}

/// Where the model's arithmetic runs. iPhone apps get no GPU in the background (F-phone-01).
public enum MindCompute: String, Codable, Sendable, Equatable {
    case gpu, cpu
}

/// Why the mind could not answer.
public enum MindError: Error, Equatable, Sendable {
    /// No GGUF at the path (phone-ship's download has not finished), or llama.cpp could not load it.
    case modelMissing(String)
    case loadFailed(String)
    /// The prompt does not fit the context window.
    case tooLong(tokens: Int, context: Int)
    /// llama.cpp returned an error while reading or generating.
    case decodeFailed(Int32)
    /// The app is leaving the foreground and the turn was on the GPU: it is cut, not finished.
    case interrupted
    /// llama.cpp could not parse the sampling's grammar.
    case badGrammar
}

/// What runs the model. MindLlama's engine on the phone, the Mac and Linux; a fake in tests. Calls are blocking
/// and come from one caller at a time (MindGovernor), except `cancel`, which may come from any thread.
public protocol MindEngine: AnyObject, Sendable {
    /// Loaded, and on what.
    var loaded: MindCompute? { get }
    func load(compute: MindCompute, threads: Int) throws
    /// Frees the model and its context. After it returns, no GPU work of this engine is in flight.
    func unload()
    /// Ends the reply in progress at the next step (llama.cpp's abort callback), or the next reply when called just
    /// before it starts; the request clears when a reply ends. Returns at once.
    func cancel()
    /// One reply. `onToken` gets each piece of text; returning false stops the reply.
    func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop)
    /// What the loaded model holds in memory (weights, KV cache, compute buffers), nil when not loaded or unknown.
    var residentBytes: Int64? { get }
}

public extension MindEngine {
    var residentBytes: Int64? { nil }
}
