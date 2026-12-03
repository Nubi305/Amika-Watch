// The latency lab (docs/PERF.md): drives a REAL Bridge over HTTP with AmikaCore's own message, chunking and client code,
// simulating the Watch <-> iPhone link and the home LAN. Results are simulated, not measured on devices.
//
//   swift run -c release AmikaSim --bridge http://127.0.0.1:8765 --key <lab key> --profile lan --runs 50 --out lab.json
import AmikaCore
import AmikaSimKit
import Foundation

func argument(_ name: String, _ fallback: String) -> String {
    let args = CommandLine.arguments
    guard let i = args.firstIndex(of: name), i + 1 < args.count else { return fallback }
    return args[i + 1]
}

let profileName = argument("--profile", "lan")
guard let profile = LinkProfile.all.first(where: { $0.name == profileName }) else {
    FileHandle.standardError.write(Data("unknown profile \(profileName); one of \(LinkProfile.all.map(\.name))\n".utf8))
    exit(2)
}
let policy: RelayPolicy = switch argument("--policy", "current") {
case "v1": .v1
case "reviewed": .reviewed  // as reviewed at 8b52e1c (docs/reviews/v15-perf.md), to show the gate catches B1/B2
case "skip-on-gap-seen": .skipOnGapSeen  // as at 244c9a5: the skip clock starts when a gap shows (re-review B1)
default: .current
}
let lengths = argument("--lengths", "1,3,10,15").split(separator: ",").compactMap { Double($0) }
let runs = Int(argument("--runs", "50")) ?? 50
let seed = UInt64(argument("--seed", "1")) ?? 1
let out = argument("--out", "lab.json")
guard let url = URL(string: argument("--bridge", "http://127.0.0.1:8765")) else { exit(2) }

var lab = Lab(baseURL: url, apiKey: argument("--key", "latency-lab-key-" + String(repeating: "0", count: 32)), profile: profile,
              policy: policy, seed: seed)
lab.endpoint = argument("--endpoint", "/audio")
do {
    let result = try await lab.run(lengths: lengths, runs: runs) { print($0) }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(result).write(to: URL(fileURLWithPath: out))
    print("wrote \(out) (\(result.runs.count) runs, profile \(profile.name), policy \(argument("--policy", "current")))")
    if CommandLine.arguments.contains("--presence") { presenceReport(result) }
} catch {
    FileHandle.standardError.write(Data("lab failed: \(error)\n".utf8))
    exit(1)
}

/// Presence (docs/PRESENCE.md): end of his message to her first sound, without and with the acknowledgment clip.
/// With it, the first sound is the clip: the Watch's own decision (AmikaCore Presence.choose, timed here on this
/// machine) and opening the clip file, both measured; the audio output's own start latency on a Watch is NOT
/// modelled. A clip plays only when the rule allows one (here: a 3 s spoken turn, defaults, a slow Mac).
func presenceReport(_ result: AmikaSimKit.LabResult) {
    let clip = FileManager.default.temporaryDirectory.appendingPathComponent("presence-lab-mm.wav")
    try? Data(count: 44 + 19_200).write(to: clip)  // a 0.4 s clip's size
    var settings = AmikaSettings()
    settings.quietHours.enabled = false
    var withClip: [Double] = []
    var without: [Double] = []
    for run in result.runs {
        guard let total = run.totalMs else { continue }
        without.append(total)
        let start = DispatchTime.now().uptimeNanoseconds
        let moment = PresenceMoment(settings: settings, now: Date(), fast: false)
        let choice = Presence.choose(.spoken(seconds: run.utteranceS), moment)
        let opened = choice.clip != nil ? ((try? Data(contentsOf: clip))?.count ?? 0) : 0
        let decided = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
        withClip.append(opened > 0 ? min(total, decided) : total)
    }
    func p(_ xs: [Double], _ q: Double) -> Double {
        let s = xs.sorted()
        return s.isEmpty ? -1 : s[min(s.count - 1, Int(Double(s.count - 1) * q + 0.5))]
    }
    print(String(format: "PRESENCE first sound ms, without: p50 %.0f p95 %.0f max %.0f (n=%d)", p(without, 0.5), p(without, 0.95),
                 p(without, 1), without.count))
    print(String(format: "PRESENCE first sound ms, with:    p50 %.3f p95 %.3f max %.3f (decision + opening the clip file; output latency not modelled)",
                 p(withClip, 0.5), p(withClip, 0.95), p(withClip, 1)))
}
