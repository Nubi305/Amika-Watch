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

func config(_ stateFolder: URL?) -> MindLlamaConfig {
    var config = MindLlamaConfig(modelPath: arg("model"), modelSHA256: arg("sha"), stateFolder: stateFolder,
                                 cpuRepack: arg("repack", "0") == "1")
    config.swaFull = arg("swa-full", "0") == "1"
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
    switch CommandLine.arguments.dropFirst().first {
    case "diag": try diag()
    case "tokens": try tokens()
    case "parity": try parity()
    case "speed": try speed()
    default:
        FileHandle.standardError.write(Data("usage: MindBench tokens|parity|speed ...\n".utf8))
        exit(2)
    }
} catch {
    FileHandle.standardError.write(Data("MindBench: \(error)\n".utf8))
    exit(1)
}
