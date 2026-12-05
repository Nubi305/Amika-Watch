// LearnCost: her learn call's cost per turn on the phone's engine (a runner proxy, not the iPhone).
// Two passes over the same made-up Talks, each on a fresh engine and prefix folder:
// - "learn": her turn, then the learn call on the turn she kept (as BrainLearner asks it once he is quiet);
// - "control": her turns alone.
// Printed: each learn call's prompt tokens (all read: it has no prefix), tokens written, seconds, and whether it parsed;
// each turn's prompt, cached and read tokens and first-token time in both passes, so a learn call that pushes her
// persona's prefix out of the engine shows as more tokens read on her next turn.
// Usage: LearnCost --model <gguf> --sha <sha256> --persona <folder> [--threads N] [--out file.json]
import AmikaCore
import Foundation
import MindLlama

func arg(_ name: String, _ fallback: String? = nil) -> String {
    let all = CommandLine.arguments
    if let i = all.firstIndex(of: "--\(name)"), i + 1 < all.count { return all[i + 1] }
    if let fallback { return fallback }
    FileHandle.standardError.write("missing --\(name)\n".data(using: .utf8)!)
    exit(2)
}

/// Made up for this measure: no real person's details.
let talks = [
    "My brother Teo just got a puppy, a beagle called Biscuit.",
    "I'm taking the night train to Lisbon on January 9 for my friend Ines's wedding.",
    "Work was long. I fix lifts for a living and two broke on the same street today.",
    "I've decided I really don't like coriander. It tastes like soap to me.",
]

struct TurnCost: Codable { var pass: String; var index: Int; var prompt: Int; var cached: Int; var read: Int; var firstTokenMs: Double }
struct LearnCostRow: Codable { var index: Int; var prompt: Int; var cached: Int; var read: Int; var generated: Int; var seconds: Double; var parsed: Bool; var facts: Int }
struct Report: Codable { var threads: Int; var turns: [TurnCost]; var learns: [LearnCostRow] }

let threads = Int(arg("threads", "4")) ?? 4
let persona = try BrainPersona(folder: URL(fileURLWithPath: arg("persona")))
let root = FileManager.default.temporaryDirectory.appendingPathComponent("learncost-\(UUID().uuidString)")
defer { try? FileManager.default.removeItem(at: root) }

func run(pass: String, learn: Bool) async throws -> ([TurnCost], [LearnCostRow]) {
    let folder = root.appendingPathComponent(pass)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let engine = MindLlamaEngine(config: MindLlamaConfig(modelPath: arg("model"), modelSHA256: arg("sha"),
                                                         stateFolder: folder.appendingPathComponent("state")))
    let governor = MindGovernor(engine: engine, policy: MindPolicy(threads: threads, hotThreads: threads, gpuAvailable: false))
    let model = BrainMindModel(governor, prefixCount: persona.prefixMessages) { messages, prefix in
        MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix,
                    sampling: .greedy())
    }
    let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"))
    let session = BrainSession(persona: persona, memory: MemoryStoreBrainMemory(store: store), model: model, maxTurns: 12) {
        BrainClock(year: 2026, month: 12, day: 5, hour: 19)
    }
    let mind = MindGovernorLearnMind(governor)
    var turns: [TurnCost] = [], learns: [LearnCostRow] = []
    for (i, text) in talks.enumerated() {
        let got = await session.turn(text, context: "[Context: time 19:00, Saturday]")
        for case .error(let e) in got.events { print("turn \(pass) \(i) error: \(e)") }
        let c = model.last?.counts ?? MindCounts()
        turns.append(TurnCost(pass: pass, index: i, prompt: c.promptTokens, cached: c.cachedTokens, read: c.readTokens, firstTokenMs: c.firstTokenMs))
        print("turn \(pass) \(i) prompt=\(c.promptTokens) cached=\(c.cachedTokens) read=\(c.readTokens) first_token_ms=\(Int(c.firstTokenMs))")
        guard learn, let kept = got.kept else { continue }
        let prompt = MemoryLearnCall.prompt(userText: kept.text, replyText: kept.reply, now: Date(timeIntervalSince1970: 1_796_500_800))
        let reply = try mind.learn(prompt: prompt, maxTokens: MemoryLearnCall.maxTokens) { true }
        let found = MemoryLearnCall.parseChecked(reply.text)
        if let found { _ = try store.learnInferred(found.map(MemoryJSON.string), said: kept.text) }
        learns.append(LearnCostRow(index: i, prompt: reply.promptTokens, cached: reply.cachedTokens, read: reply.readTokens,
                                   generated: reply.generatedTokens, seconds: reply.seconds, parsed: found != nil, facts: found?.count ?? 0))
        print("learn \(i) prompt=\(reply.promptTokens) cached=\(reply.cachedTokens) read=\(reply.readTokens) generated=\(reply.generatedTokens) seconds=\(String(format: "%.2f", reply.seconds)) parsed=\(found != nil) facts=\(found?.count ?? 0)")
    }
    engine.unload()
    return (turns, learns)
}

if CommandLine.arguments.contains("--smoke") {  // one learn call alone: the wiring on any small model
    let engine = MindLlamaEngine(config: MindLlamaConfig(modelPath: arg("model"), modelSHA256: arg("sha"), stateFolder: nil))
    let mind = MindGovernorLearnMind(MindGovernor(engine: engine, policy: MindPolicy(threads: threads, gpuAvailable: false)))
    do {
        let reply = try mind.learn(prompt: MemoryLearnCall.prompt(userText: talks[0], replyText: "A beagle!", now: Date()),
                                   maxTokens: 40) { true }
        print("smoke prompt=\(reply.promptTokens) read=\(reply.readTokens) generated=\(reply.generatedTokens) text=\(reply.text.prefix(80))")
    } catch {
        print("smoke error: \(error)")
    }
    exit(0)
}

let (learnTurns, learns) = try await run(pass: "learn", learn: true)
let (controlTurns, _) = try await run(pass: "control", learn: false)
for (a, b) in zip(learnTurns, controlTurns) where a.index > 0 {
    print("next-turn \(a.index) after_learn read=\(a.read) first_token_ms=\(Int(a.firstTokenMs)) | control read=\(b.read) first_token_ms=\(Int(b.firstTokenMs))")
}
let n = Double(max(learns.count, 1))
print(String(format: "summary learn_calls=%d mean_prompt_tokens=%.0f mean_read_tokens=%.0f mean_generated=%.0f mean_seconds=%.2f parsed=%d/%d threads=%d",
             learns.count, Double(learns.map(\.prompt).reduce(0, +)) / n, Double(learns.map(\.read).reduce(0, +)) / n,
             Double(learns.map(\.generated).reduce(0, +)) / n, learns.map(\.seconds).reduce(0, +) / n,
             learns.filter(\.parsed).count, learns.count, threads))
if let out = CommandLine.arguments.firstIndex(of: "--out").map({ CommandLine.arguments[$0 + 1] }) {
    let data = try JSONEncoder().encode(Report(threads: threads, turns: learnTurns + controlTurns, learns: learns))
    try data.write(to: URL(fileURLWithPath: out))
}
