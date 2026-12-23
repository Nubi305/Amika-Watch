import Foundation

// Her mind on the iPhone (docs/PHONE_FIRST.md, docs/briefs/phone-mind.md): a local model through llama.cpp, the same
// GGUF the eval scores. This file is the contract between her brain and whatever runs the model:
// - a prompt in (her messages, the count of leading ones that never change: persona and examples), tokens out as
//   they come, Stop, and llama.cpp's own counts of what was read, reused and generated;
// - the sampling her brain uses with Ollama (amika-brain/amika_brain/ollama.py): temperature 0.8, at most 220
//   tokens, the seed the eval sets.
// The engine itself (MindLlama, AmikaCore/MindLlama) is not in AmikaCore: AmikaCore stays Foundation only. Which
// engine runs where, and when the GPU may be used, is MindGovernor's (MindGovernor.swift).

/// One reply's handle on MindGovernor: `stop(ticket)` cuts that reply and no other.
public struct MindTicket: Hashable, Sendable {
    let id: Int
}

/// Where the learn call runs on the phone (MindLlamaConfig.sideContextTokens). In her context, her next turn reads
/// her whole conversation again; in a context of its own, `tokens` long, her next turn reads only what is new.
/// Measured before (Mind run 47581414656 and the Linux preview F-phone-mind-80402): peak memory 1.0313x, every reply
/// the same. Why it is on where there is memory for it (the lead, 2026-12-23): on the product bar (Stability
/// 51255795556, the simulator on 2 threads) her first word came 7 s after Send on turn 3, 15 s on turn 20 and 26 s on
/// turn 35, the conversation read again each time, while 92 to 93% of a turn's prompt is the turn before's.
/// The Lab's switch, once touched, decides either way. Read once, when her mind is made: a change takes effect at
/// the next launch. Not measured: an iPhone (the Device day report, switch off then on, is still the measure there).
public enum MindLearnContext {
    public static let defaultsKey = "lab.mind.learnInOwnContext"
    public static let tokens: Int32 = 512
    /// 6.5 GB: over every 6 GB iPhone's own count and under every 8 GB one's.
    public static let memoryForOwnContext: UInt64 = 13 << 29
    /// The engine's sideContextTokens for the switch: 0 off, `tokens` on.
    public static func contextTokens(on: Bool) -> Int32 { on ? tokens : 0 }
    /// What the Lab's switch was set to, nil when nobody touched it.
    public static func stored(_ defaults: UserDefaults) -> Bool? { defaults.object(forKey: defaultsKey) as? Bool }
    /// The switch as her mind is made: what the Lab says when it was ever set, else on where the device has
    /// `memoryForOwnContext` or more.
    public static func isOn(stored: Bool?, physicalMemory: UInt64) -> Bool { stored ?? (physicalMemory >= memoryForOwnContext) }
    /// `isOn` for this device now.
    public static func isOnHere(_ defaults: UserDefaults = .standard) -> Bool {
        isOn(stored: stored(defaults), physicalMemory: ProcessInfo.processInfo.physicalMemory)
    }
}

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

/// What a reply did with her fixed prefix (the Lab shows it per turn).
public enum MindPrefixUse: String, Codable, Sendable, Equatable {
    /// No prefix asked for, or the prompt does not start with it: every token read.
    case none
    /// Read now and saved to its file.
    case built
    /// Restored from its file: only the new tokens read.
    case restored
    /// Kept from the last reply (cross-turn reuse): only the tokens after the longest common prefix read.
    case reused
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

/// One reply as the engine ran it, for the app's readouts (the Lab, the Device day report) and MindBench: what was
/// done with her prefix, what was read, where the time went, and what it ran on. Numbers only, never words.
public struct MindTurnRecord: Codable, Sendable, Equatable {
    /// Leading messages of the request that are her fixed prefix; 0 for a request with none (the learn call).
    public var prefixCount: Int
    /// What the reply did with her prefix: restored from its file, reused from the last reply, built, or none.
    public var prefixUse: MindPrefixUse
    /// Every token of the prompt, BOS included.
    public var promptTokens: Int
    /// Prompt tokens not read now (restored or kept from the last reply).
    public var cachedTokens: Int
    /// Prompt tokens read for this reply (llama.cpp's n_p_eval).
    public var readTokens: Int
    public var generatedTokens: Int
    /// Cross-turn reuse: finding the common prefix with the KV held and dropping the rest (0 when reuse is off).
    public var keepMs: Double
    /// Reading her prefix's state file back (0 unless restored or built).
    public var restoreMs: Double
    /// Wall time reading the prompt tokens after the prefix (after the restored or kept part; all of them otherwise).
    public var prefillMs: Double
    /// llama.cpp's own time for every prompt token read this reply (its t_p_eval_ms; a built prefix included).
    public var llamaPrefillMs: Double
    /// From the engine's reply call to the first token: after any load (that is `loadMs`).
    public var firstTokenMs: Double
    /// Decoding speed after the first token; 0 with fewer than 2 tokens.
    public var decodeTokensPerSecond: Double
    /// What the engine was loaded for (the governor's choice: the GPU in the foreground, the CPU in the background).
    public var compute: MindCompute
    /// llama.cpp put the model's buffers on Metal (its load log names an MTL buffer). False on the CPU; nil on the GPU
    /// when the load log had no buffer line to read (its wording changed): unknown, never a guess.
    public var metal: Bool?
    /// The context's KV buffers as llama.cpp allocated them (both sequences when the side sequence is on).
    public var kvBytes: Int64
    /// The reply ran in the second sequence (a learn call beside her conversation's KV, MindLlamaConfig.sideSequence).
    public var sideSequence: Bool
    public var stop: MindStop
    /// The model load (or the unload and load to switch GPU and CPU) this reply waited for before the engine ran it;
    /// nil when it was already loaded. Set by MindGovernor; nil from the engine.
    public var loadMs: Double?
    /// speed-root: the CPU threads the reply computed on (llama.cpp's llama_n_threads); nil from an engine that does
    /// not say.
    public var threads: Int?
    /// speed-root: the longest wait between two of her tokens, as the engine wrote them; nil with fewer than 2.
    public var maxGapMs: Double?
    /// speed-root: all the time the reply's tokens spent in `onToken` (the caller's own work on her engine's thread).
    public var onTokenMs: Double?
    /// speed-root: reading her prefix's own tokens when the reply had to build it (`prefixUse` built), which
    /// `prefillMs` does not hold; nil when it was not built. On the product bar this was the 41 s nothing named.
    public var prefixBuildMs: Double?
    /// speed-root: saving the built prefix's state file and reading it back (`restoreMs` is inside it); nil when it
    /// was not built.
    public var prefixSaveMs: Double?

    public init(prefixCount: Int, prefixUse: MindPrefixUse, promptTokens: Int, cachedTokens: Int, readTokens: Int,
                generatedTokens: Int, keepMs: Double, restoreMs: Double, prefillMs: Double, llamaPrefillMs: Double,
                firstTokenMs: Double, decodeTokensPerSecond: Double, compute: MindCompute, metal: Bool?, kvBytes: Int64,
                sideSequence: Bool, stop: MindStop, loadMs: Double? = nil) {
        self.prefixCount = prefixCount
        self.prefixUse = prefixUse
        self.promptTokens = promptTokens
        self.cachedTokens = cachedTokens
        self.readTokens = readTokens
        self.generatedTokens = generatedTokens
        self.keepMs = keepMs
        self.restoreMs = restoreMs
        self.prefillMs = prefillMs
        self.llamaPrefillMs = llamaPrefillMs
        self.firstTokenMs = firstTokenMs
        self.decodeTokensPerSecond = decodeTokensPerSecond
        self.compute = compute
        self.metal = metal
        self.kvBytes = kvBytes
        self.sideSequence = sideSequence
        self.stop = stop
        self.loadMs = loadMs
    }

    /// Her own turn (her prefix asked for), not the learn call.
    public var isTalk: Bool { prefixCount > 0 }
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
    /// The prompt does not fit the context window with room for the whole reply (its maxTokens), even with every
    /// message between her prefix and the newest one left out.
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
    /// The last reply as it ran (MindTurnRecord); nil before one, after one that threw, or from an engine that
    /// does not keep one (a fake). Read by the governor right after `reply` returns.
    var lastTurn: MindTurnRecord? { get }
    /// Ends a `load` in progress as soon as it can (llama.cpp's load progress callback); it then throws. Returns at
    /// once, from any thread. Clears when the next load starts.
    func cancelLoad()
    /// Her next replies compute on `threads` CPU threads, without a reload (llama.cpp's llama_set_n_threads). Called by
    /// the governor only while no reply is inside the engine. False from an engine that cannot (it keeps the count it
    /// was loaded with).
    func setThreads(_ threads: Int) -> Bool
    /// Forgets a `cancel` no reply has taken (one that came after the reply ended). Called by the governor when the
    /// reply has left the engine, so a late Stop never cuts the next reply.
    func clearCancel()
    /// Delete All: forget every token of the last prompt and reply it holds (KV, held tokens); the model may stay
    /// loaded. Called by the governor only when no reply is inside the engine.
    func forget()
}

public extension MindEngine {
    func setThreads(_ threads: Int) -> Bool { false }
    var residentBytes: Int64? { nil }
    var lastTurn: MindTurnRecord? { nil }
    func cancelLoad() {}
    func clearCancel() {}
    func forget() {}
}
