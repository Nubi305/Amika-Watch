// LearnCost: her learn call's cost per turn on the phone's engine (a runner proxy, not the iPhone).
// Two passes over the same made-up Talks, each on a fresh engine and prefix folder:
// - "learn": her turn, then the learn call on the turn she kept (as BrainLearner asks it once he is quiet);
// - "control": her turns alone.
// Printed: each learn call's prompt tokens (all read: it has no prefix), tokens written, seconds, and whether it parsed;
// each turn's prompt, cached and read tokens and first-token time in both passes, so a learn call that pushes her
// persona's prefix out of the engine shows as more tokens read on her next turn.
// Usage: LearnCost --model <gguf> --sha <sha256> --persona <folder> [--threads N] [--out file.json]
//        LearnCost --stop-latency [--trials N] ...: round 6, a barge-in while the learn call is mid-prefill (stopLatency).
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
    let model = BrainMindModel(governor, prefixCount: persona.prefixMessages) { @Sendable messages, prefix in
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

/// Her turn's model, timed: the wall-clock moment her first token came out.
final class FirstToken: BrainModel, @unchecked Sendable {
    let inner: BrainModel
    private let lock = NSLock()
    private var _at: Date?
    var at: Date? { lock.lock(); defer { lock.unlock() }; return _at }
    init(_ inner: BrainModel) { self.inner = inner }
    func reset() { lock.lock(); _at = nil; lock.unlock() }
    func mark() { lock.lock(); if _at == nil { _at = Date() }; lock.unlock() }
    func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        let s = inner.stream(messages)
        return AsyncThrowingStream { go in
            Task {
                do {
                    for try await t in s {
                        self.mark()
                        go.yield(t)
                    }
                    go.finish()
                } catch { go.finish(throwing: error) }
            }
        }
    }
}

final class LearnRun: @unchecked Sendable {
    let done = DispatchSemaphore(value: 0)
    private let stopLock = NSLock()
    private var _stop = false
    var stopped: Bool { stopLock.lock(); defer { stopLock.unlock() }; return _stop }
    func stop() { stopLock.lock(); _stop = true; stopLock.unlock() }
    private let lock = NSLock()
    private var _started: Date?, _counts: MindCounts?, _end: MindStop?, _error: String?
    var started: Date? { lock.lock(); defer { lock.unlock() }; return _started }
    var result: (MindCounts?, MindStop?, String?) { lock.lock(); defer { lock.unlock() }; return (_counts, _end, _error) }
    func run(_ governor: MindGovernor, _ request: MindRequest) {
        Thread {
            self.lock.lock(); self._started = Date(); self.lock.unlock()
            do {
                let (c, e) = try governor.reply(request) { _ in !self.stopped }
                self.lock.lock(); (self._counts, self._end) = (c, e); self.lock.unlock()
            } catch {
                self.lock.lock(); self._error = "\(error)"; self.lock.unlock()
            }
            self.done.signal()
        }.start()
    }
}

func median(_ xs: [Double]) -> Double {
    let s = xs.sorted(); guard !s.isEmpty else { return 0 }
    return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
}

/// Round 6: her turn starts while the learn call (187 tokens, no prefix) is mid-prefill. Per trial, three runs on the
/// same engine, in turn: "control" (no learn call), "today" (the stop BrainLearner.turnStarted sets: checked per token,
/// so the prefill runs to its end), "abort" (the same stop plus MindGovernor.stop(): llama.cpp's abort callback, which
/// MindLlamaEngine already sets, so the prefill is cut). Timed: from heard() (the stop) to her first token.
func stopLatency(trials: Int) async throws {
    let folder = root.appendingPathComponent("stop")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let engine = MindLlamaEngine(config: MindLlamaConfig(modelPath: arg("model"), modelSHA256: arg("sha"),
                                                         stateFolder: folder.appendingPathComponent("state")))
    let governor = MindGovernor(engine: engine, policy: MindPolicy(threads: threads, hotThreads: threads, gpuAvailable: false))
    let her = FirstToken(BrainMindModel(governor, prefixCount: persona.prefixMessages) { @Sendable messages, prefix in
        MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix,
                    sampling: .greedy(maxTokens: 1))
    })
    let said = talks[0], reply = "A beagle called Biscuit! How is Teo getting on with him?"
    let learnRequest = MindGovernorLearnMind.request(
        MemoryLearnCall.prompt(userText: said, replyText: reply, now: Date(timeIntervalSince1970: 1_796_500_800)),
        maxTokens: MemoryLearnCall.maxTokens)
    var n = 0
    /// Her turn on a fresh memory and session, so every run's prompt is the same; returns ms from `t0` to her first token.
    func herTurn(from t0: Date) async throws -> (Double, Int) {
        n += 1
        let store = try MemoryStore(path: folder.appendingPathComponent("memory-\(n).sqlite3"))
        let session = BrainSession(persona: persona, memory: MemoryStoreBrainMemory(store: store), model: her, maxTurns: 12) {
            BrainClock(year: 2026, month: 12, day: 5, hour: 19)
        }
        her.reset()
        let got = await session.turn(talks[1], context: "[Context: time 19:00, Saturday]")
        for case .error(let e) in got.events { print("stoplat turn error: \(e)") }
        guard let at = her.at else { return (-1, 0) }
        return (at.timeIntervalSince(t0) * 1000, 1)
    }
    _ = try await herTurn(from: Date())  // builds and saves her prefix
    let (solo, _) = try governor.reply(learnRequest) { _ in true }
    let prefillMs = solo.firstTokenMs
    print("stoplat learn_alone prompt=\(solo.promptTokens) read=\(solo.readTokens) prefill_ms=\(Int(prefillMs)) threads=\(threads)")
    var control: [Double] = [], today: [Double] = [], abort: [Double] = [], missed = 0
    for trial in 0..<trials {
        let (c, _) = try await herTurn(from: Date())
        var rows: [String] = []
        var ms: [Double] = []
        for cut in [false, true] {
            let learn = LearnRun()
            learn.run(governor, learnRequest)
            while learn.started == nil { try await Task.sleep(for: .milliseconds(2)) }
            try await Task.sleep(for: .milliseconds(Int(prefillMs / 2)))
            let t0 = Date()  // heard(): BrainLearner.turnStarted
            learn.stop()
            if cut { governor.stop() }
            let (m, got) = try await herTurn(from: t0)
            learn.done.wait()
            let (counts, end, error) = learn.result
            if got == 0 { missed += 1 }
            ms.append(m)
            rows.append("\(cut ? "abort" : "today")_ms=\(Int(m)) learn_read=\(counts?.readTokens ?? -1) learn_generated=\(counts?.generatedTokens ?? -1) learn_end=\(end.map { "\($0)" } ?? error ?? "?")")
        }
        control.append(c); today.append(ms[0]); abort.append(ms[1])
        print("stoplat trial \(trial) control_ms=\(Int(c)) " + rows.joined(separator: " "))
    }
    let (mc, mt, ma) = (median(control), median(today), median(abort))
    print(String(format: "stoplat summary trials=%d learn_prefill_ms=%.0f median_control_ms=%.0f median_today_ms=%.0f median_abort_ms=%.0f today_later_ms=%.0f abort_later_ms=%.0f bar_ms=300 today_meets=%@ abort_meets=%@ her_turns_without_a_token=%d threads=%d",
                 trials, prefillMs, mc, mt, ma, mt - mc, ma - mc, mt - mc <= 300 ? "yes" : "no", ma - mc <= 300 ? "yes" : "no", missed, threads))
    engine.unload()
}

if CommandLine.arguments.contains("--stop-latency") {
    try await stopLatency(trials: Int(arg("trials", "10")) ?? 10)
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
