import AmikaCore
import Foundation
import MindLlama

// MindBench: her mind's engine (MindLlamaEngine, the phone's code) as a command-line tool (docs/briefs/phone-mind.md).
//
//   MindBench tokens --vocab GGUF --turns eval_turns.json --out tokens.json
//       each recorded eval turn rendered with the GGUF's template and tokenized: for the parity with Ollama's ids
//   MindBench parity --model GGUF --sha SHA256 --turns eval_turns.json --count 20 [--threads N] [--out JSON]
//       greedy (temperature 0) replies with a restored prefix against a cold prefill of the whole prompt
//   MindBench speed --model GGUF --sha SHA256 --turns eval_turns.json [--runs 5] [--new 250] [--threads 2] [--out JSON]
//       one cold turn, then a restored prefix and 250 new tokens read: restore, prefill, first token, decode (the runner proxy)
//   MindBench chat --model GGUF --sha SHA256 --turns eval_turns.json [--reuse 1] [--side 1] [--side-ctx 512]
//                  [--learn 1] [--state DIR] [--chat-turns 14] [--max 32] [--out JSON]
//       a made-up 14-turn chat as BrainSession lays it out, with or without cross-turn KV reuse: per-turn first token,
//       tokens kept and read, prefill tok/s, a hash of each reply (to compare the two modes), peak RSS, n_ctx, KV bytes
//   MindBench look --model GGUF --sha SHA256 --mmproj GGUF [--threads 4] [--gpu 0] [--out JSON]
//       her eyes (docs/briefs/phone-look.md): the projector loaded beside her mind, then a made-up picture (LookMadeUp,
//       drawn from shapes) described and answered: load times, first token with an image, prefill, peak RSS
//
// Numbers only: no words of the user's. The recorded turns are the eval's made-up conversations.

struct Turns: Decodable {
    struct Turn: Decodable {
        let call: Int
        let seed: UInt32?
        let tail: [MindMessage]
    }
    let prefix: [MindMessage]
    let turns: [Turn]
}

func arg(_ name: String, _ fallback: String? = nil) -> String {
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: "--\(name)"), i + 1 < args.count { return args[i + 1] }
    if let fallback { return fallback }
    FileHandle.standardError.write(Data("missing --\(name)\n".utf8))
    exit(2)
}

func loadTurns() throws -> Turns {
    try JSONDecoder().decode(Turns.self, from: Data(contentsOf: URL(fileURLWithPath: arg("turns"))))
}

func write(_ object: Any) throws {
    let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    if let out = CommandLine.arguments.firstIndex(of: "--out").map({ CommandLine.arguments[$0 + 1] }) {
        try data.write(to: URL(fileURLWithPath: out))
    } else {
        print(String(decoding: data, as: UTF8.self))
    }
}

/// llama.cpp's system info on stderr, once per run: the CPU features this build of llama.cpp uses here.
func printSystemInfo() {
    FileHandle.standardError.write(Data("system_info: \(MindLlamaEngine.systemInfo)\n".utf8))
}

func config(_ stateFolder: URL?) -> MindLlamaConfig {
    var config = MindLlamaConfig(modelPath: arg("model"), modelSHA256: arg("sha"), stateFolder: stateFolder,
                                 cpuRepack: arg("repack", "0") == "1")
    config.swaFull = arg("swa-full", "0") == "1"
    config.reuseAcrossTurns = arg("reuse", "0") == "1"  // MindBench keeps reuse=0/1 explicit (default 0), whatever the engine's default
    return config
}

func engine(stateFolder: URL?) throws -> MindLlamaEngine {
    let config = config(stateFolder)
    let e = MindLlamaEngine(config: config)
    try e.load(compute: .cpu, threads: Int(arg("threads", "4")) ?? 4)
    return e
}

func reply(_ e: MindLlamaEngine, _ request: MindRequest) throws -> (String, MindCounts, MindStop) {
    var text = ""
    let (counts, stop) = try e.reply(request) { text += $0; return true }
    return (text, counts, stop)
}

func tokens() throws {
    let turns = try loadTurns()
    let vocab = try MindLlamaVocab(vocabOnlyFrom: arg("vocab"))
    var rows: [[String: Any]] = []
    for turn in turns.turns {
        let messages = turns.prefix + turn.tail
        let rendered = try vocab.render(messages, addAssistant: true)
        rows.append(["call": turn.call, "rendered": rendered, "ids": vocab.tokenize(rendered).map(Int.init)])
    }
    try write(["engine": MindLlamaConfig.llamaBuild, "turns": rows])
}

func parity() throws {
    let turns = try loadTurns()
    let count = Int(arg("count", "20")) ?? 20
    let maxTokens = Int(arg("max", "\(MindSampling.answerTokens)")) ?? MindSampling.answerTokens
    let showTexts = arg("texts", "0") == "1"
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("mindbench-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    // Three ways to the same reply: the prefix restored from its file; the engine's own cold path (no file yet:
    // the prefix read, saved, then the rest), in a fresh folder each turn; and the whole prompt read in one pass.
    let restoredFolder = root.appendingPathComponent("kept")
    let cached = try engine(stateFolder: restoredFolder)
    let cold = try engine(stateFolder: nil)
    cached.keepPromptLogits = true
    cold.keepPromptLogits = true
    var rows: [[String: Any]] = []
    var sameAsCold = 0, sameAsOnePass = 0, onlyNew = 0, restoredCount = 0
    for turn in turns.turns.prefix(count) {
        let request = MindRequest(messages: turns.prefix + turn.tail, prefixCount: turns.prefix.count, sampling: .greedy(maxTokens: maxTokens))
        // Make sure the kept folder has the prefix (the first turn builds it), then reply with it restored.
        if cached.prefixStateBytes == 0 { _ = try reply(cached, request) }
        let (warmText, warmCounts, _) = try reply(cached, request)
        let use = cached.lastPrefixUse
        let restoreMs = (cached.lastRestoreSeconds * 1000).rounded()
        // The cold path: a new folder, so the prefix is read now and saved.
        let fresh = MindLlamaEngine(config: config(root.appendingPathComponent("cold-\(turn.call)")))
        try fresh.load(compute: .cpu, threads: Int(arg("threads", "4")) ?? 4)
        fresh.keepPromptLogits = true
        let warmLogits = cached.promptLogits
        let (coldText, coldCounts, _) = try reply(fresh, request)
        let coldLogits = fresh.promptLogits
        let coldUse = fresh.lastPrefixUse
        fresh.unload()
        let (onePassText, onePassCounts, _) = try reply(cold, request)
        let onePassLogits = cold.promptLogits
        let equalCold = coldText == warmText
        let equalOnePass = onePassText == warmText
        if equalCold { sameAsCold += 1 }
        if equalOnePass { sameAsOnePass += 1 }
        if use == .restored { restoredCount += 1 }
        let newTokens = warmCounts.promptTokens - warmCounts.cachedTokens
        if use == .restored && warmCounts.readTokens == newTokens { onlyNew += 1 }
        var row: [String: Any] = ["call": turn.call, "equal_cold": equalCold, "equal_one_pass": equalOnePass, "prefix": use.rawValue,
                                  "cold_prefix": coldUse.rawValue, "prompt_tokens": warmCounts.promptTokens,
                                  "cached_tokens": warmCounts.cachedTokens, "new_tokens": newTokens,
                                  "read_tokens_restored": warmCounts.readTokens, "read_tokens_cold": coldCounts.readTokens,
                                  "read_tokens_one_pass": onePassCounts.readTokens, "generated": warmCounts.generatedTokens,
                                  "restore_ms": restoreMs,
                                  "first_logits_vs_cold": logitGap(warmLogits, coldLogits),
                                  "first_logits_vs_one_pass": logitGap(warmLogits, onePassLogits),
                                  "first_divergence_vs_cold": divergence(warmText, coldText),
                                  "first_divergence_vs_one_pass": divergence(warmText, onePassText)]
        if showTexts { row["texts"] = ["restored": warmText, "cold": coldText, "one_pass": onePassText] }
        rows.append(row)
        FileHandle.standardError.write(Data("call \(turn.call): restored == cold \(equalCold), == one pass \(equalOnePass); read \(warmCounts.readTokens) of \(warmCounts.promptTokens) (cold \(coldCounts.readTokens), one pass \(onePassCounts.readTokens)); \(warmCounts.generatedTokens) generated\n".utf8))
    }
    try write(["engine": MindLlamaConfig.llamaBuild, "turns": rows, "equal_cold": sameAsCold, "equal_one_pass": sameAsOnePass,
               "of": rows.count, "restored": restoredCount, "restored_reading_only_new": onlyNew,
               "prefix_state_bytes": cached.prefixStateBytes, "threads": Int(arg("threads", "4")) ?? 4, "max_tokens": maxTokens])
}

/// How far two logit vectors are: the largest difference, and whether their top token is the same.
func logitGap(_ a: [Float], _ b: [Float]) -> [String: Any] {
    guard a.count == b.count, !a.isEmpty else { return ["compared": false] }
    var maxDiff: Float = 0
    for i in 0..<a.count { maxDiff = max(maxDiff, abs(a[i] - b[i])) }
    let top = { (v: [Float]) in v.indices.max { v[$0] < v[$1] } ?? -1 }
    let spread = (a.max() ?? 0) - (a.min() ?? 0)
    return ["max_abs_diff": Double(maxDiff), "logit_spread": Double(spread), "same_top": top(a) == top(b)]
}

/// The character where two replies first differ (-1: the same).
func divergence(_ a: String, _ b: String) -> Int {
    if a == b { return -1 }
    return zip(a, b).prefix { $0 == $1 }.count
}

func speed() throws {
    let turns = try loadTurns()
    let runs = Int(arg("runs", "5")) ?? 5
    let newTokens = Int(arg("new", "250")) ?? 250
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mindbench-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let loadStart = Date()
    let e = try engine(stateFolder: folder)
    let loadSeconds = Date().timeIntervalSince(loadStart)
    guard let vocab = e.tokenizer else { return }
    // A made-up message of about `newTokens` tokens after her prefix (the eval's own words, repeated).
    let filler = turns.turns.compactMap { $0.tail.last?.content }.joined(separator: " ")
    var message = ""
    for word in filler.split(separator: " ") {
        let next = message.isEmpty ? String(word) : message + " " + word
        let probe = turns.prefix + [MindMessage(role: "user", content: next)]
        let all = vocab.tokenize(try vocab.render(probe, addAssistant: true)).count
        let prefix = vocab.tokenize(try vocab.render(turns.prefix, addAssistant: false)).count
        if all - prefix > newTokens { break }
        message = next
    }
    let messages = turns.prefix + [MindMessage(role: "user", content: message)]
    var sampling = MindSampling.her(seed: 1)
    sampling.maxTokens = Int(arg("max", "64")) ?? 64
    // The first reply builds the prefix state; the timed ones restore it. One cold turn (no prefix: every token read)
    // runs in the same process first, so the breakdown shows what the restore saves.
    let (_, buildCounts, _) = try reply(e, MindRequest(messages: messages, prefixCount: turns.prefix.count, sampling: sampling))
    var rows: [[String: Any]] = []
    for run in 0...runs {
        let cold = run == 0
        sampling.seed = UInt32(max(run, 1))
        let t0 = Date()
        let (_, counts, _) = try reply(e, MindRequest(messages: messages, prefixCount: cold ? 0 : turns.prefix.count, sampling: sampling))
        let label = cold ? "cold" : "\(run)"
        let prefillTps = e.lastPrefillSeconds > 0 ? Double(counts.readTokens) / e.lastPrefillSeconds : 0
        rows.append(["run": label, "prefix": e.lastPrefixUse.rawValue, "first_token_ms": counts.firstTokenMs.rounded(),
                     "restore_ms": (e.lastRestoreSeconds * 1000).rounded(), "read_tokens": counts.readTokens,
                     "prefill_ms": (e.lastPrefillSeconds * 1000).rounded(), "prefill_tps": (prefillTps * 10).rounded() / 10,
                     "decode_tps": (counts.decodeTokensPerSecond * 100).rounded() / 100, "cached_tokens": counts.cachedTokens,
                     "generated": counts.generatedTokens, "total_ms": (Date().timeIntervalSince(t0) * 1000).rounded()])
        let line = "run \(label) (\(e.lastPrefixUse.rawValue)): restore \(Int(e.lastRestoreSeconds * 1000)) ms, read \(counts.readTokens) "
            + "(cached \(counts.cachedTokens)) in \(Int(e.lastPrefillSeconds * 1000)) ms = \(String(format: "%.1f", prefillTps)) tok/s, "
            + "first token \(Int(counts.firstTokenMs)) ms, decode \(String(format: "%.2f", counts.decodeTokensPerSecond)) tok/s\n"
        FileHandle.standardError.write(Data(line.utf8))
    }
    let budget = e.budget
    try write(["engine": MindLlamaConfig.llamaBuild, "threads": Int(arg("threads", "4")) ?? 4, "runs": rows,
               "load_s": (loadSeconds * 100).rounded() / 100, "prefix_tokens_built": buildCounts.readTokens,
               "prefix_state_bytes": e.prefixStateBytes,
               "budget": ["weights": budget?.weightsBytes ?? 0, "kv": budget?.kvBytes ?? 0, "compute": budget?.computeBytes ?? 0,
                          "total": budget?.totalBytes ?? 0]])
}

/// Peak resident memory of this process so far, in bytes (getrusage: bytes on macOS, KiB on Linux).
/// Her eyes on a made-up meadow (LookMadeUp): the projector's load, then two looks, as the phone makes them: a plain
/// description and her reply in her voice. Every number goes to stdout as one `look ...` line too (the job log).
func look() throws {
    printSystemInfo()
    let threads = Int(arg("threads", "4")) ?? 4
    let gpu = arg("gpu", "0") == "1"
    let rssBefore = peakRSS()
    let mindStart = Date()
    // --after 1: a text turn with her prefix before the looks and after them (her prefix file, as the app keeps it), so
    // the log says what a look costs the next text turn; and the resident memory with and without her eyes.
    let after = arg("after", "0") == "1"
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mindbench-look-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let e = MindLlamaEngine(config: config(after ? folder : nil))
    try e.load(compute: gpu ? .gpu : .cpu, threads: threads)
    let mindLoad = Date().timeIntervalSince(mindStart)
    let rssMind = peakRSS()
    var textTurns: [[String: Any]] = []
    func textTurn(_ label: String) throws {
        let (_, counts, _) = try reply(e, MindRequest(messages: lookBenchPrefix + [MindMessage(role: "user", content: "How was your day?")],
                                                      prefixCount: lookBenchPrefix.count, sampling: .greedy(maxTokens: 8)))
        textTurns.append(["turn": label, "prefix": e.lastPrefixUse.rawValue, "first_token_ms": counts.firstTokenMs.rounded(),
                          "restore_ms": (e.lastRestoreSeconds * 1000).rounded(), "read_tokens": counts.readTokens,
                          "resident_bytes": residentBytes()])
        print(String(format: "look text %@ (%@): first token %.0f ms, restore %.0f ms, read %d tokens, resident %.0f MB", label,
                     e.lastPrefixUse.rawValue, counts.firstTokenMs, e.lastRestoreSeconds * 1000, counts.readTokens,
                     Double(residentBytes()) / 1e6))
    }
    if after {
        try textTurn("first")  // builds her prefix
        try textTurn("before-look")  // her prefix ready, as after the app's read-ahead (D-27836)
    }
    let residentMind = residentBytes()
    let eyes = MindLook(engine: e, projectorPath: arg("mmproj"))
    try eyes.load(threads: threads)
    let rssEyes = peakRSS()
    let picture = LookMadeUp.meadow()
    var out: [String: Any] = ["engine": MindLlamaConfig.llamaBuild, "threads": threads, "gpu": gpu,
                              "mind_load_s": mindLoad, "projector_load_s": eyes.loadSeconds,
                              "picture": "\(picture.width)x\(picture.height) made-up meadow"]
    var calls: [[String: Any]] = []
    let asks: [(String, [MindMessage], Int)] = [
        ("describe", [MindMessage(role: "user", content: "\(MindLook.marker)\nDescribe this picture in one or two plain sentences.")], 64),
        ("reply", [MindMessage(role: "system", content: "You are Amika, a warm companion. Answer in one or two short sentences, as yourself."),
                   MindMessage(role: "user", content: "\(MindLook.marker)\nLook at this! What do you think?")], 64),
    ]
    for (label, messages, maxTokens) in asks {
        var sampling = MindSampling()
        sampling.temperature = 0
        sampling.maxTokens = maxTokens
        var text = ""
        let (counts, stop) = try eyes.reply(MindRequest(messages: messages, prefixCount: 0, sampling: sampling), image: picture) {
            text += $0
            return true
        }
        let seen = LookMadeUp.meadowWords.filter { text.lowercased().contains($0) }
        calls.append(["call": label, "first_token_ms": counts.firstTokenMs, "prefill_s": eyes.lastTiming.prefillSeconds,
                      "prompt_tokens": counts.promptTokens, "generated": counts.generatedTokens,
                      "decode_tok_s": counts.decodeTokensPerSecond, "stop": "\(stop)", "text": text, "meadow_words": seen])
        print(String(format: "look %@: first token %.0f ms, prefill %.2f s, %d prompt tokens, %d words out at %.1f tok/s, stop %@, meadow words %@",
                     label, counts.firstTokenMs, eyes.lastTiming.prefillSeconds, counts.promptTokens, counts.generatedTokens,
                     counts.decodeTokensPerSecond, "\(stop)", seen.joined(separator: ",")))
        print("look \(label) text: \(text.replacingOccurrences(of: "\n", with: " "))")
    }
    out["calls"] = calls
    let residentEyes = residentBytes()
    if after {
        e.unloadEyes()  // the app frees her eyes after each look (PhoneMind.look)
        try textTurn("after-look")
        out["text_turns"] = textTurns
        out["resident_mind_bytes"] = residentMind
        out["resident_with_eyes_bytes"] = residentEyes
        print(String(format: "look memory: resident %.0f MB with her mind, %.0f MB with her eyes too after both looks, %.0f MB once her eyes are freed",
                     Double(residentMind) / 1e6, Double(residentEyes) / 1e6, Double(residentBytes()) / 1e6))
    }
    out["peak_rss_bytes"] = peakRSS()
    out["peak_rss_mind_bytes"] = rssMind
    out["peak_rss_mind_and_projector_bytes"] = rssEyes
    print(String(format: "look load: mind %.2f s, projector %.2f s; peak RSS before %.0f MB, mind %.0f MB, + projector %.0f MB, after both looks %.0f MB",
                 mindLoad, eyes.loadSeconds, Double(rssBefore) / 1e6, Double(rssMind) / 1e6, Double(rssEyes) / 1e6, Double(peakRSS()) / 1e6))
    try write(out)
}

func peakRSS() -> Int64 {
    var usage = rusage()
    #if os(Linux)
    getrusage(RUSAGE_SELF.rawValue, &usage)
    return Int64(usage.ru_maxrss) * 1024
    #else
    getrusage(RUSAGE_SELF, &usage)
    return Int64(usage.ru_maxrss)
    #endif
}

/// The process's resident memory now, in bytes (Linux: /proc/self/statm; elsewhere -1, not measured).
func residentBytes() -> Int64 {
    #if os(Linux)
    guard let text = try? String(contentsOfFile: "/proc/self/statm", encoding: .utf8) else { return -1 }
    let fields = text.split(separator: " ")
    guard fields.count > 1, let pages = Int64(fields[1]) else { return -1 }
    return pages * Int64(sysconf(Int32(_SC_PAGESIZE)))
    #else
    return -1
    #endif
}

/// A made-up prefix of the size of hers (a persona of about 500 tokens), for look --after.
let lookBenchPrefix: [MindMessage] = [MindMessage(role: "system", content: String(repeating:
    "You are Amika, a warm companion who lives on this iPhone. You speak in short, kind sentences, you remember what "
    + "matters to the person, and you never pretend to be a human. ", count: 12))]

/// A short stable hash of a reply (FNV-1a, 64 bit): two runs' replies compared without printing their words.
func fnv(_ text: String) -> String {
    var h: UInt64 = 0xcbf29ce484222325
    for b in text.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }
    return String(h, radix: 16)
}

let chatMessages = ["Morning! I slept badly, the neighbours had a party.", "I think I'll walk to the bakery first.",
                   "They were out of rye bread, so I got a baguette.", "My sister called, she's coming on Sunday.",
                   "Should I make soup or pasta for her?", "Pasta it is. I need tomatoes and basil.",
                   "The market was busy but I found everything.", "I'm a bit tired now, maybe a short nap.",
                   "Nap done. My knee hurts a little after the walk.", "I'll put some ice on it.",
                   "Watching a documentary about whales now.", "Did you know blue whales can be 30 metres long?",
                   "Time to start cooking, wish me luck.", "Dinner was good. Going to bed early tonight."]

/// Turn `turn`'s request in the made-up chat: her prefix, the history window, a made-up now-block and the message.
func chatRequest(_ prefix: [MindMessage], kept: [(user: String, reply: String)], first: inout Int?, turn: Int,
                 maxTokens: Int) -> (request: MindRequest, window: Int, text: String) {
    let window = brainHistoryWindow(kept, first: first, maxTurns: 12)
    first = window.first
    let history = window.turns.flatMap { [MindMessage(role: "user", content: $0.user), MindMessage(role: "assistant", content: $0.reply)] }
    let minute = String(format: "%02d", (turn * 17) % 60)
    let now = "[Now: Saturday, \(8 + turn):\(minute). Her own day: she has been reading about tide pools and wants to "
        + "visit the coast next month. Steps so far \(1200 + turn * 650), heart rate \(64 + turn % 9), "
        + "weather mild with light wind. Nothing is due today.]"
    let text = chatMessages[turn % chatMessages.count]
    let request = MindRequest(messages: prefix + history + [MindMessage(role: "user", content: now + "\n\n" + text)],
                              prefixCount: prefix.count, sampling: .greedy(maxTokens: maxTokens))
    return (request, window.turns.count, text)
}

/// A made-up 14-turn chat laid out as BrainSession lays it out: her prefix (the eval's), the history window
/// (brainHistoryWindow: 12 turns, then the newest 6), then a made-up now-block and the message. Greedy replies.
/// --reuse 1 keeps the KV across turns (longest common prefix); 0 restores her prefix each turn (today's path).
/// One process per mode, so each peak RSS is its own.
func chat() throws {
    let turns = try loadTurns()
    let count = Int(arg("chat-turns", "14")) ?? 14
    let maxTokens = Int(arg("max", "32")) ?? 32
    // --state DIR keeps her prefix file across processes (the first one builds it); else a folder of its own.
    let shared = arg("state", "")
    let folder = shared.isEmpty ? FileManager.default.temporaryDirectory.appendingPathComponent("mindbench-\(UUID().uuidString)")
        : URL(fileURLWithPath: shared)
    defer { if shared.isEmpty { try? FileManager.default.removeItem(at: folder) } }
    var c = config(folder)
    c.reuseAcrossTurns = arg("reuse", "0") == "1"
    c.sideSequence = arg("side", "0") == "1"
    c.sideContextTokens = Int32(arg("side-ctx", "0")) ?? 0  // > 0: the learn call in a context of its own, this size
    let learn = arg("learn", "0") == "1"  // the learn call after each turn but the last (the app's prompt, JSON grammar)
    let loadStart = Date()
    let e = MindLlamaEngine(config: c)
    try e.load(compute: .cpu, threads: Int(arg("threads", "4")) ?? 4)
    let loadSeconds = Date().timeIntervalSince(loadStart)
    guard let vocab = e.tokenizer else { return }
    var kept: [(user: String, reply: String)] = []
    var first: Int? = nil
    var rows: [[String: Any]] = []
    var mismatches = 0
    for turn in 0..<count {
        let (request, windowTurns, text) = chatRequest(turns.prefix, kept: kept, first: &first, turn: turn, maxTokens: maxTokens)
        let t0 = Date()
        let (reply, counts, _) = try reply(e, request)
        let retokenized = vocab.tokenize(reply, addSpecial: false)
        let same = retokenized == e.lastReplyTokens
        if !same { mismatches += 1 }
        let prefillTps = e.lastPrefillSeconds > 0 ? Double(counts.readTokens) / e.lastPrefillSeconds : 0
        var row: [String: Any] = ["turn": turn + 1, "use": e.lastPrefixUse.rawValue, "prompt_tokens": counts.promptTokens]
        row["kept_tokens"] = e.lastReusedTokens
        row["cached_tokens"] = counts.cachedTokens
        row["read_tokens"] = counts.readTokens
        row["first_token_ms"] = counts.firstTokenMs.rounded()
        row["restore_ms"] = (e.lastRestoreSeconds * 1000).rounded()
        row["prefill_ms"] = (e.lastPrefillSeconds * 1000).rounded()
        row["prefill_tps"] = (prefillTps * 10).rounded() / 10
        row["decode_tps"] = (counts.decodeTokensPerSecond * 100).rounded() / 100
        row["generated"] = counts.generatedTokens
        row["window_turns"] = windowTurns
        row["reply_hash"] = fnv(reply)
        row["retokenizes_same"] = same
        row["total_ms"] = (Date().timeIntervalSince(t0) * 1000).rounded()
        rows.append(row)
        let line = "turn \(turn + 1) (\(e.lastPrefixUse.rawValue)): prompt \(counts.promptTokens), kept \(e.lastReusedTokens), "
            + "cached \(counts.cachedTokens), read \(counts.readTokens) in \(Int(e.lastPrefillSeconds * 1000)) ms = "
            + "\(String(format: "%.1f", prefillTps)) tok/s, first token \(Int(counts.firstTokenMs)) ms, window \(windowTurns), "
            + "reply \(fnv(reply)), retokenizes \(same ? "same" : "differently")\n"
        FileHandle.standardError.write(Data(line.utf8))
        kept.append((text, reply))
        if learn && turn < count - 1 {
            let learnRequest = MindRequest(messages: [MindMessage(role: "user", content: MemoryLearnCall.prompt(
                userText: text, replyText: reply, now: Date(timeIntervalSince1970: 1_796_000_000 + Double(turn) * 600),
                zone: TimeZone(identifier: "UTC")!))], prefixCount: 0, sampling: .json(maxTokens: MemoryLearnCall.maxTokens))
            let l0 = Date()
            let (_, learnCounts, _) = try MindBench.reply(e, learnRequest)
            let learnMs = Date().timeIntervalSince(l0) * 1000
            rows[rows.count - 1]["learn_ms"] = learnMs.rounded()
            rows[rows.count - 1]["learn_read"] = learnCounts.readTokens
            rows[rows.count - 1]["learn_generated"] = learnCounts.generatedTokens
            rows[rows.count - 1]["learn_side"] = e.lastSideSequence
            FileHandle.standardError.write(Data("learn after turn \(turn + 1) (\(e.lastSideSequence ? (c.sideContextTokens > 0 ? "side context" : "side sequence") : "first sequence")): read \(learnCounts.readTokens), generated \(learnCounts.generatedTokens), \(Int(learnMs)) ms\n".utf8))
        }
    }
    let size = e.contextSize
    let budget = e.budget
    var out: [String: Any] = ["engine": MindLlamaConfig.llamaBuild, "reuse": c.reuseAcrossTurns, "turns": rows,
                              "side": c.sideSequence, "side_ctx": Int(c.sideContextTokens), "learn": learn]
    out["threads"] = Int(arg("threads", "4")) ?? 4
    out["load_s"] = (loadSeconds * 100).rounded() / 100
    out["retokenize_mismatches"] = mismatches
    out["n_ctx"] = size?.tokens ?? 0
    out["kv_held_bytes_at_end"] = size?.heldBytes ?? 0
    out["peak_rss_bytes"] = peakRSS()
    out["prefix_state_bytes"] = e.prefixStateBytes
    let kv: Int64 = budget?.kvBytes ?? 0, weights: Int64 = budget?.weightsBytes ?? 0, compute: Int64 = budget?.computeBytes ?? 0
    out["budget"] = ["weights": weights, "kv": kv, "compute": compute]
    try write(out)
}

/// Where reuse's prefill time goes (the lead's question after run 47528450478: 15-16 tok/s with reuse, 24-28
/// without, for about the same tokens read). One process, two engines on the same GGUF and prefix file, so the
/// runner's speed drifting between processes cancels out:
/// - A, reuse: the reuse engine after `--warm` real turns (its cells laid out as a chat leaves them), rewound to
///   the common prefix with the next prompt, then reads the rest (seq_rm, then prefill);
/// - B, restore: the reuse-off engine restores her prefix and reads the rest (today's path);
/// - C, the reuse engine's own context with what it holds forgotten: cleared, prefix restored, the rest read.
/// A and B alternate `--trials` times, then C and B. Each trial replies with one token: the first token's cost only.
func reuseCost() throws {
    let turns = try loadTurns()
    let warm = Int(arg("warm", "3")) ?? 3
    let trials = Int(arg("trials", "6")) ?? 6
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mindbench-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    var onConfig = config(folder)
    onConfig.reuseAcrossTurns = true
    let threads = Int(arg("threads", "4")) ?? 4
    let on = MindLlamaEngine(config: onConfig)
    try on.load(compute: .cpu, threads: threads)
    var kept: [(user: String, reply: String)] = []
    var first: Int? = nil
    for turn in 0..<warm {
        let (request, _, text) = chatRequest(turns.prefix, kept: kept, first: &first, turn: turn, maxTokens: 32)
        let (reply, counts, _) = try reply(on, request)
        FileHandle.standardError.write(Data("warm turn \(turn + 1) (\(on.lastPrefixUse.rawValue)): read \(counts.readTokens), first token \(Int(counts.firstTokenMs)) ms\n".utf8))
        kept.append((text, reply))
    }
    let off = MindLlamaEngine(config: config(folder))  // the same prefix file: it restores, no second build
    try off.load(compute: .cpu, threads: threads)
    let next = chatRequest(turns.prefix, kept: kept, first: &first, turn: warm, maxTokens: 1).request
    // The common prefix of the next prompt with what the reuse engine holds (the same rule the engine uses).
    guard let vocab = on.tokenizer else { return }
    let prompt = vocab.tokenize(try vocab.render(next.messages, addAssistant: true))
    var rows: [[String: Any]] = []
    func trial(_ label: String, _ e: MindLlamaEngine, prepare: () -> Void) throws {
        prepare()
        let t0 = Date()
        let (_, counts, _) = try reply(e, next)
        let wall = Date().timeIntervalSince(t0)
        let tps = e.lastPrefillSeconds > 0 ? Double(counts.readTokens) / e.lastPrefillSeconds : 0
        var row: [String: Any] = ["path": label, "use": e.lastPrefixUse.rawValue, "read_tokens": counts.readTokens]
        row["keep_ms"] = (e.lastKeepSeconds * 1000 * 10).rounded() / 10
        row["restore_ms"] = (e.lastRestoreSeconds * 1000).rounded()
        row["prefill_ms"] = (e.lastPrefillSeconds * 1000).rounded()
        row["llama_prefill_ms"] = e.lastLlamaPrefillMs.rounded()
        row["prefill_tps"] = (tps * 10).rounded() / 10
        row["first_token_ms"] = counts.firstTokenMs.rounded()
        row["wall_ms"] = (wall * 1000).rounded()
        rows.append(row)
        let line = "\(label) (\(e.lastPrefixUse.rawValue)): read \(counts.readTokens), keep+seq_rm \(String(format: "%.1f", e.lastKeepSeconds * 1000)) ms, "
            + "restore \(Int(e.lastRestoreSeconds * 1000)) ms, prefill \(Int(e.lastPrefillSeconds * 1000)) ms "
            + "(llama.cpp \(Int(e.lastLlamaPrefillMs)) ms) = \(String(format: "%.1f", tps)) tok/s, first token \(Int(counts.firstTokenMs)) ms\n"
        FileHandle.standardError.write(Data(line.utf8))
    }
    // The first A finds the common prefix itself; its kept count is where each later A is rewound to.
    try trial("A reuse", on) {}
    let lcp = on.lastReusedTokens
    for _ in 0..<trials {
        try trial("B restore", off) {}
        try trial("A reuse", on) { _ = on.rewind(to: lcp) }
    }
    for _ in 0..<max(1, trials / 2) {
        try trial("C forget", on) { on.forgetHeld() }
        try trial("B restore", off) {}
    }
    // Medians per path (the lead's bar: medians, not one turn): first token, prefill ms and tok/s.
    func median(_ xs: [Double]) -> Double {
        let v = xs.sorted()
        return v.isEmpty ? 0 : (v.count % 2 == 1 ? v[v.count / 2] : (v[v.count / 2 - 1] + v[v.count / 2]) / 2)
    }
    var medians: [String: Any] = [:]
    for path in ["A reuse", "B restore", "C forget"] {
        let mine = rows.filter { ($0["path"] as? String) == path }
        let first = median(mine.compactMap { $0["first_token_ms"] as? Double })
        let prefill = median(mine.compactMap { $0["prefill_ms"] as? Double })
        let tps = median(mine.compactMap { $0["prefill_tps"] as? Double })
        medians[path] = ["first_token_ms": first, "prefill_ms": prefill, "prefill_tps": tps, "trials": mine.count]
        let line = "median \(path): first token \(Int(first)) ms, prefill \(Int(prefill)) ms, \(String(format: "%.1f", tps)) tok/s over \(mine.count) trials\n"
        FileHandle.standardError.write(Data(line.utf8))
    }
    try write(["engine": MindLlamaConfig.llamaBuild, "threads": threads, "warm": warm, "prompt_tokens": prompt.count,
               "kept": lcp, "rows": rows, "medians": medians])
}

/// Where a restored prefix's logits come from: a fresh engine restoring, the same engine restoring after it built.
func diag() throws {
    let turns = try loadTurns()
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("mindbench-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let turn = turns.turns[0]
    var request = MindRequest(messages: turns.prefix + turn.tail, prefixCount: turns.prefix.count, sampling: .greedy(maxTokens: 8))
    if let n = Int(arg("short-prefix", "")) {  // a made-up prefix of n messages, under the 1,024-token window
        var msgs = [MindMessage(role: "system", content: "You are a calm, friendly helper who answers in two sentences.")]
        for i in 0..<n { msgs.append(MindMessage(role: i % 2 == 0 ? "user" : "assistant", content: "Message \(i): the garden had tomatoes, beans and a small lemon tree by the fence.")) }
        if msgs.last?.role == "user" { msgs.append(MindMessage(role: "assistant", content: "Noted.")) }
        let prefixCount = msgs.count
        msgs.append(MindMessage(role: "user", content: "What grew by the fence?"))
        request = MindRequest(messages: msgs, prefixCount: prefixCount, sampling: .greedy(maxTokens: 8))
    }
    let a = try engine(stateFolder: root); a.keepPromptLogits = true; a.keepPrefixState = true
    _ = try reply(a, request); let built = a.promptLogits; let useA = a.lastPrefixUse; let sBuilt = a.prefixState
    _ = try reply(a, request); let sameEngine = a.promptLogits; let useA2 = a.lastPrefixUse; let sRest = a.prefixState
    var firstDiff = -1, nDiff = 0
    for i in 0..<min(sBuilt.count, sRest.count) where sBuilt[i] != sRest[i] { if firstDiff < 0 { firstDiff = i }; nDiff += 1 }
    FileHandle.standardError.write(Data("STATE built \(sBuilt.count) restored \(sRest.count) differing bytes \(nDiff) first \(firstDiff)\n".utf8))
    a.unload()
    let b = try engine(stateFolder: root); b.keepPromptLogits = true
    _ = try reply(b, request); let freshEngine = b.promptLogits; let useB = b.lastPrefixUse
    _ = try reply(b, request); let freshAgain = b.promptLogits
    if let dump = Optional(arg("dump", "")), !dump.isEmpty {
        try built.withUnsafeBytes { try Data($0).write(to: URL(fileURLWithPath: dump + "-built.f32")) }
        try freshEngine.withUnsafeBytes { try Data($0).write(to: URL(fileURLWithPath: dump + "-restored.f32")) }
    }
    try write(["uses": [useA.rawValue, useA2.rawValue, useB.rawValue],
               "built_vs_same_engine_restore": logitGap(built, sameEngine),
               "built_vs_fresh_engine_restore": logitGap(built, freshEngine),
               "fresh_restore_vs_fresh_restore_again": logitGap(freshEngine, freshAgain),
               "same_engine_vs_fresh_engine": logitGap(sameEngine, freshEngine)])
}

do {
    printSystemInfo()
    switch CommandLine.arguments.dropFirst().first {
    case "look": try look()
    case "diag": try diag()
    case "tokens": try tokens()
    case "parity": try parity()
    case "speed": try speed()
    case "chat": try chat()
    case "reusecost": try reuseCost()
    default:
        FileHandle.standardError.write(Data("usage: MindBench tokens|parity|speed|chat|reusecost ...\n".utf8))
        exit(2)
    }
} catch {
    FileHandle.standardError.write(Data("MindBench: \(error)\n".utf8))
    exit(1)
}
