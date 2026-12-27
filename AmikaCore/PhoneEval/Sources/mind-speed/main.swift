import AmikaCore
import Foundation
import MindLlama

// speed-root (docs/briefs/speed-root.md): how fast her words are written, on one machine, for one prompt and one seed,
//   (a) by the engine alone (MindLlamaEngine.reply),
//   (b) through MindGovernor.reply,
//   (c) through her whole turn as the phone builds it (PhoneHerMind.prepareIfReady: BrainMindModel, her bound, the
//       fitting model, the reply gate, BrainSession and its checks on streamed text, her memory's keep).
//   mind-speed --gguf PATH --sha HEX --persona DIR [--threads N] [--reps N] [--say TEXT] [--busy N] [--first-load N] [--out FILE]
// `--first-load N`: her model is first loaded with N threads, as the pocket loads it for a Watch turn, and that turn
// is answered, before anything is measured: what the turns after it write on (the policy's `--threads`).
// `--busy N`: N threads of this process spin while she writes (what else the app runs on her cores).
// Prints one line per reply and a summary; `--out` gets the numbers as JSON. Never her words or theirs but their count.

func arg(_ name: String, _ fallback: String? = nil) -> String {
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: "--\(name)"), i + 1 < args.count { return args[i + 1] }
    if let fallback { return fallback }
    FileHandle.standardError.write(Data("mind-speed: missing --\(name)\n".utf8))
    exit(2)
}

let gguf = arg("gguf"), sha = arg("sha")
let cores = ProcessInfo.processInfo.activeProcessorCount
let threads = Int(arg("threads", String(MindPolicy(cores: cores).threads(thermal: .nominal)))) ?? 1
let reps = Int(arg("reps", "3")) ?? 3
let busy = Int(arg("busy", "0")) ?? 0
let say = arg("say", "Tell me about your whole day, from the morning on, with every detail you can think of.")
let personaFolder = URL(fileURLWithPath: arg("persona"))
let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("mind-speed-\(ProcessInfo.processInfo.processIdentifier)")
try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: scratch) }

final class Box<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: T
    init(_ value: T) { _value = value }
    var value: T {
        get { lock.lock(); defer { lock.unlock() }; return _value }
        set { lock.lock(); _value = newValue; lock.unlock() }
    }
    func change(_ body: (inout T) -> Void) { lock.lock(); body(&_value); lock.unlock() }
}

func now() -> Double { ProcessInfo.processInfo.systemUptime }

/// What else runs on her cores: `n` threads that spin until `stop`.
final class Busy: @unchecked Sendable {
    private let on = Box(true)
    init(_ n: Int) {
        for _ in 0..<n {
            let t = Thread { [on] in
                var x = 1.0
                while on.value { for _ in 0..<20_000 { x = (x * 1.000001).truncatingRemainder(dividingBy: 97) + 1 } }
                _ = x
            }
            t.start()
        }
    }
    func stop() { on.value = false }
}

struct Run: Codable {
    var mode: String
    var tokens: Int
    /// The engine's own count for the reply: tokens after the first, a second (MindCounts.decodeTokensPerSecond).
    var engineRate: Double
    /// Tokens after the first over the wall clock from the first token to the reply's end as the caller saw it.
    var seenRate: Double
    var readTokens: Int
    var firstTokenMs: Double
    /// (c) only: seconds from the model's last token to the turn's end (her checks at the reply's end, her keep).
    var tailSeconds: Double
    /// The threads the engine's record says the reply computed on.
    var threads: Int
}

func config() -> MindLlamaConfig {
    MindLlamaConfig(modelPath: gguf, modelSHA256: sha, stateFolder: scratch.appendingPathComponent("state"))
}

let persona = try BrainPersona(folder: personaFolder, userName: "Sam", city: "Miami")
let prefix = persona.prefixMessages

/// (c): her turn as PhoneHerMind.prepareIfReady makes it, on `governor`, with a new memory. `seed` for its one reply.
func wholeTurn(_ governor: MindGovernor, seed: UInt32, rep: Int, sent: Box<MindRequest?>) async throws -> Run {
    let store = try MemoryStore(path: scratch.appendingPathComponent("memory-\(rep)-\(seed).sqlite3"))
    defer { store.close() }
    let model = BrainMindModel(governor, prefixCount: prefix) { @Sendable messages, prefix in
        let request = MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix,
                                  sampling: .her(seed: seed))
        sent.value = request
        return request
    }
    let bounded = BoundedBrainModel(model, bound: MindBound.onDevice)
    let fitting = BrainFittingModel(bounded, prefixCount: prefix)
    let hers = ReplyStopModel(fitting, stop: ReplyStop(persona: persona))
    let turn = BrainOnIPhone.turn(persona: persona, store: store, model: hers, screen: BrainPhraseScreen(), learnsAtKeep: false) {
        BrainClock(year: 2026, month: 1, day: 5, hour: 15)
    }
    let marks = Box<[String: Double]>([:])
    TurnStages.sink = { line in
        let parts = line.split(separator: " ")
        guard parts.count >= 2 else { return }
        let at = now()
        marks.change { if $0[String(parts[1])] == nil || parts[1] == "mind-done" { $0[String(parts[1])] = at } }
    }
    defer { TurnStages.sink = nil }
    TurnStages.begin("turn")
    _ = await turn.talk(say, context: BrainTalkContext(time: "2026-01-05T15:00:00", device: "iphone"))
    let end = now()
    // Her turn can end before her model's thread has left the engine (the reply gate cut it): wait for its last mark.
    let limit = now() + 600
    while marks.value["mind-done"] == nil && marks.value["mind-error"] == nil && now() < limit { try await Task.sleep(nanoseconds: 5_000_000) }
    guard let last = model.last, let first = marks.value["first-token"], let done = marks.value["mind-done"] else {
        throw MindError.loadFailed("the turn's model wrote nothing")
    }
    let read = marks.value["reply-read"] ?? end
    let n = last.counts.generatedTokens
    return Run(mode: "c turn", tokens: n, engineRate: last.counts.decodeTokensPerSecond,
               seenRate: n > 1 ? Double(n - 1) / (read - first) : 0, readTokens: last.counts.readTokens,
               firstTokenMs: last.counts.firstTokenMs, tailSeconds: max(0, end - done), threads: governor.lastTurn?.threads ?? 0)
}

func direct(_ mode: String, _ request: MindRequest, reply: (MindRequest, (String) -> Bool) throws -> (MindCounts, MindStop)) throws -> Run {
    var first: Double?
    let (counts, _) = try reply(request) { _ in
        if first == nil { first = now() }
        return true
    }
    let end = now()
    let n = counts.generatedTokens
    return Run(mode: mode, tokens: n, engineRate: counts.decodeTokensPerSecond,
               seenRate: n > 1 && first != nil ? Double(n - 1) / (end - first!) : 0, readTokens: counts.readTokens,
               firstTokenMs: counts.firstTokenMs, tailSeconds: 0, threads: engine.lastTurn?.threads ?? 0)
}

func line(_ r: Run) {
    print(String(format: "%@  tokens=%d engine=%.1f/s seen=%.1f/s threads=%d read=%d firstMs=%.0f tail=%.2fs", r.mode.padding(toLength: 10, withPad: " ", startingAt: 0),
                 r.tokens, r.engineRate, r.seenRate, r.threads, r.readTokens, r.firstTokenMs, r.tailSeconds))
}

func median(_ xs: [Double]) -> Double {
    let s = xs.sorted()
    return s.isEmpty ? 0 : s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
}

print("mind-speed: \(URL(fileURLWithPath: gguf).lastPathComponent) cores=\(cores) threads=\(threads) busy=\(busy) reps=\(reps)")
print(MindLlamaEngine.systemInfo.trimmingCharacters(in: .whitespacesAndNewlines))

// One engine and one governor for all three, so each reads from the same loaded model; (a) asks the engine itself
// while no reply is in the governor.
// --her-turn 1: the checkup's whole-turn rows (CheckupHerTurn) on this machine, and nothing else. The first cold
// turn finds no state file and reads her whole prefix; the second round restores it.
if arg("her-turn", "0") == "1" {
    let governor = MindGovernor(engine: MindLlamaEngine(config: config()),
                                policy: MindPolicy(threads: threads, hotThreads: threads, gpuAvailable: false))
    let prime = persona.primeRequest()
    for round in 1...2 {
        for stage in CheckupHerStage.allCases {
            if stage == .back {  // on a phone the GPU model goes; here (CPU) only the wait and what a return finds
                governor.appWillResignActive()
                try await Task.sleep(nanoseconds: UInt64(CheckupHerStage.awaySeconds * 1_000_000_000))
                governor.appDidBecomeActive()
            }
            try CheckupHerTurn.prepare(stage, governor: governor, prime: prime)
            let n = try CheckupHerTurn.ask(stage, governor: governor, prime: prime, ticket: nil)
            for row in CheckupHerTurn.rows(stage, n) { print("round \(round): \(row.line)") }
        }
    }
    exit(0)
}

let engine = MindLlamaEngine(config: config())
let governor = MindGovernor(engine: engine, policy: MindPolicy(threads: threads, hotThreads: threads, gpuAvailable: false))
let firstLoad = Int(arg("first-load", String(threads))) ?? threads
_ = try governor.load(.cpu, threads: firstLoad)
_ = try governor.prime(persona.primeRequest())
if firstLoad != threads {  // the turn that load was for
    _ = try governor.load(.cpu, threads: firstLoad)
    _ = try governor.reply(MindRequest(messages: [MindMessage(role: "user", content: "Hi")], prefixCount: 0, sampling: .greedy(maxTokens: 2))) { _ in true }
}

let sent = Box<MindRequest?>(nil)
var runs: [Run] = []
// Warm: her prefix restored, and the request her turn sends captured for (a) and (b).
_ = try await wholeTurn(governor, seed: 1, rep: -1, sent: sent)
guard let captured = sent.value else { fatalError("no request captured") }
let spinner = busy > 0 ? Busy(busy) : nil
for rep in 0..<reps {
    let seed = UInt32(100 + rep)
    var request = captured
    request.sampling = .her(seed: seed)
    let a = try direct("a engine", request) { try engine.reply($0, onToken: $1) }
    line(a); runs.append(a)
    let b = try direct("b governor", request) { try governor.reply($0, onToken: $1) }
    line(b); runs.append(b)
    let c = try await wholeTurn(governor, seed: seed, rep: rep, sent: sent)
    line(c); runs.append(c)
}
spinner?.stop()

var summary: [String: [String: Double]] = [:]
for mode in ["a engine", "b governor", "c turn"] {
    let mine = runs.filter { $0.mode == mode }
    summary[mode] = ["engine": median(mine.map(\.engineRate)), "seen": median(mine.map(\.seenRate)),
                     "tokens": median(mine.map { Double($0.tokens) }), "tail": median(mine.map(\.tailSeconds))]
}
let a = summary["a engine"]!, b = summary["b governor"]!, c = summary["c turn"]!
print(String(format: "SUMMARY median tokens/s: a engine %.1f | b governor %.1f (%.0f%% of a) | c turn: engine's own %.1f (%.0f%%), as the turn saw it %.1f (%.0f%%), tail %.2f s",
             a["seen"]!, b["seen"]!, 100 * b["seen"]! / a["seen"]!, c["engine"]!, 100 * c["engine"]! / a["seen"]!,
             c["seen"]!, 100 * c["seen"]! / a["seen"]!, c["tail"]!))
if let out = CommandLine.arguments.firstIndex(of: "--out").map({ CommandLine.arguments[$0 + 1] }) {
    struct Report: Codable { var gguf: String; var cores: Int; var threads: Int; var busy: Int; var runs: [Run] }
    try JSONEncoder().encode(Report(gguf: URL(fileURLWithPath: gguf).lastPathComponent, cores: cores, threads: threads, busy: busy, runs: runs))
        .write(to: URL(fileURLWithPath: out))
}
