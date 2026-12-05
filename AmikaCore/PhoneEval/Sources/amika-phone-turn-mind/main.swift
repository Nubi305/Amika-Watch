import AmikaCore
import AmikaPhoneTurnKit
import Foundation
import MindLlama
import PhoneEngineMind

// The character eval's Swift brain on her phone's engine (docs/briefs/phone-eval.md):
//   amika-phone-turn-mind --gguf PATH --sha HEX [--state DIR] [--threads N] [--ctx N]
// The channel (stdin/stdout JSON lines) is AmikaPhoneTurnKit's, the same as amika-phone-turn's; only her mind differs:
// MindLlamaEngine on the CPU through MindGovernor, her persona's prefix saved and restored as on the phone.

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
let config = MindLlamaConfig(modelPath: gguf, modelSHA256: sha, stateFolder: state,
                             contextTokens: Int32(arg("ctx", "4096")) ?? 4096)
let governor = MindGovernor(engine: MindLlamaEngine(config: config),
                            policy: MindPolicy(threads: threads, hotThreads: threads, gpuAvailable: false))
let name = "MindLlamaEngine llama.cpp \(MindLlamaConfig.llamaBuild) \(URL(fileURLWithPath: gguf).lastPathComponent) "
    + "sha256 \(sha.prefix(12)) (restored prefix: the phone's engine path; CPU, \(threads) threads, ctx \(config.contextTokens))"
var pieces = Channel.Pieces.core
pieces.mind = { _, _ in EngineMind(governor: governor, name: name) }
Channel(pieces: pieces).run(read: { readLine() }, write: { line in
    FileHandle.standardOutput.write(Data((line + "\n").utf8))
})
