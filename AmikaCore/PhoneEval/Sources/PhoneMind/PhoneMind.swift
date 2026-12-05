import AmikaCore
import AmikaPhoneTurnKit
import Foundation
import MindLlama

/// The character eval's mind as the app builds it: MindLlamaEngine under a MindGovernor, read by her turn through
/// BrainMindModel (AmikaPhoneTurnKit's GovernorMind). `engine` is MindLlamaEngine's by default; tests give a fake.
public enum PhoneMind {
    public static func make(gguf: String, sha: String, state: URL, threads: Int, contextTokens: Int32,
                            engine: ((MindLlamaConfig) -> any MindEngine)? = nil) -> GovernorMind {
        let config = MindLlamaConfig(modelPath: gguf, modelSHA256: sha, stateFolder: state, contextTokens: contextTokens)
        let governor = MindGovernor(engine: engine?(config) ?? MindLlamaEngine(config: config),
                                    policy: MindPolicy(threads: threads, hotThreads: threads, gpuAvailable: false))
        return GovernorMind(governor: governor, name: name(gguf: gguf, sha: sha, threads: threads, contextTokens: contextTokens))
    }

    /// What the run's report names as her mind: the engine and its llama.cpp build, the GGUF and its hash, the machine.
    public static func name(gguf: String, sha: String, threads: Int, contextTokens: Int32) -> String {
        "MindLlamaEngine llama.cpp \(MindLlamaConfig.llamaBuild) \(URL(fileURLWithPath: gguf).lastPathComponent) "
            + "sha256 \(sha.prefix(12)) under MindGovernor, read through BrainMindModel (the app's path; CPU, "
            + "\(threads) threads, ctx \(contextTokens))"
    }
}
