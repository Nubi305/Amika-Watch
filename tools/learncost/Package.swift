// swift-tools-version: 6.2
// LearnCost (phone-turn round 5): what her learn call costs on the phone's engine, as a runner proxy. Her real
// session (BrainSession on MemoryStore, her persona) and her learn call (BrainLearner's MindGovernorLearnMind) on
// MindLlamaEngine with her pinned GGUF, CPU only. A package of its own beside MindLlama (phone-mind's), which it uses
// as is. Run by .github/workflows/learn-cost.yml; on Linux, llama.cpp from tools/mind/build_llama_linux.sh.
import PackageDescription

let package = Package(
    name: "LearnCost",
    platforms: [.macOS("15.0")],
    dependencies: [.package(path: "../../AmikaCore/MindLlama"), .package(path: "../../AmikaCore")],
    targets: [
        .executableTarget(name: "LearnCost", dependencies: [
            .product(name: "MindLlama", package: "MindLlama"),
            .product(name: "AmikaCore", package: "AmikaCore"),
        ]),
    ]
)
