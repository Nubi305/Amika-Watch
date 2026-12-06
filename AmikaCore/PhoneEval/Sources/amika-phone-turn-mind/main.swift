import AmikaCore
import AmikaPhoneTurnKit
import Foundation
import PhoneMind

// The character eval's Swift brain on her phone's engine (docs/briefs/phone-eval.md):
//   amika-phone-turn-mind --gguf PATH --sha HEX [--state DIR] [--threads N] [--ctx N] [--reuse 0|1]
// The channel (stdin/stdout JSON lines) is AmikaPhoneTurnKit's, the same as amika-phone-turn's; only her mind differs:
// MindLlamaEngine on the CPU under MindGovernor, read by her turn through BrainMindModel as the app reads it.

func arg(_ name: String, _ fallback: String? = nil) -> String {
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: "--\(name)"), i + 1 < args.count { return args[i + 1] }
    if let fallback { return fallback }
    FileHandle.standardError.write(Data("amika-phone-turn-mind: missing --\(name)\n".utf8))
    exit(2)
}

let gguf = arg("gguf"), sha = arg("sha")
let threads = Int(arg("threads", String(ProcessInfo.processInfo.activeProcessorCount))) ?? 4
let state = URL(fileURLWithPath: arg("state", FileManager.default.temporaryDirectory.appendingPathComponent("amika-mind").path))
try? FileManager.default.createDirectory(at: state, withIntermediateDirectories: true)
let reuse = arg("reuse", "0")
guard reuse == "0" || reuse == "1" else { FileHandle.standardError.write(Data("amika-phone-turn-mind: --reuse is 0 or 1\n".utf8)); exit(2) }
let mind = PhoneMind.make(gguf: gguf, sha: sha, state: state, threads: threads, contextTokens: Int32(arg("ctx", "4096")) ?? 4096,
                          reuse: reuse == "1")
var pieces = Channel.Pieces.core
pieces.mind = { _, _ in mind }
Channel(pieces: pieces).run(read: { readLine() }, write: { line in
    FileHandle.standardOutput.write(Data((line + "\n").utf8))
})
