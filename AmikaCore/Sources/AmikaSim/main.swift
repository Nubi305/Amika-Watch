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
} catch {
    FileHandle.standardError.write(Data("lab failed: \(error)\n".utf8))
    exit(1)
}
