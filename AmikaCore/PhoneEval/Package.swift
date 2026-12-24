// swift-tools-version: 6.2
// PhoneEval: the character eval's Swift brain on her phone's own engine (docs/briefs/phone-eval.md). The channel and
// its pieces are AmikaCore's AmikaPhoneTurnKit; her mind is MindLlama's MindLlamaEngine under MindGovernor, read by her
// turn through BrainMindModel as the app reads it, her persona's whole prefix restored. A package of
// its own because MindLlama depends on AmikaCore, so AmikaCore cannot depend on MindLlama.
import Foundation
import PackageDescription

// MindLlama's Linux llama.cpp (tools/mind/build_llama_linux.sh): found at run time beside the package, as MindLlama's own.
let llamaLib = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../MindLlama/.llama/lib").standardized.path
#if os(Linux)
let linkLlama: [LinkerSetting] = [.unsafeFlags(["-L\(llamaLib)", "-Xlinker", "-rpath", "-Xlinker", llamaLib])]
#else
let linkLlama: [LinkerSetting] = []
#endif

let package = Package(
    name: "PhoneEval",
    platforms: [.macOS("15.0")],
    dependencies: [.package(path: ".."), .package(path: "../MindLlama")],
    targets: [
        .target(name: "PhoneMind", dependencies: [
            .product(name: "AmikaPhoneTurnKit", package: "AmikaCore"), .product(name: "AmikaCore", package: "AmikaCore"),
            .product(name: "MindLlama", package: "MindLlama")]),
        .executableTarget(name: "amika-phone-turn-mind", dependencies: ["PhoneMind",
            .product(name: "AmikaPhoneTurnKit", package: "AmikaCore")],
                         linkerSettings: linkLlama),
        // speed-root: her write speed from the engine alone, through the governor, and through her whole turn.
        .executableTarget(name: "mind-speed", dependencies: [
            .product(name: "AmikaCore", package: "AmikaCore"), .product(name: "MindLlama", package: "MindLlama")],
                         linkerSettings: linkLlama),
        .testTarget(name: "PhoneMindTests", dependencies: ["PhoneMind",
            .product(name: "AmikaPhoneTurnKit", package: "AmikaCore"), .product(name: "AmikaCore", package: "AmikaCore"),
            .product(name: "MindLlama", package: "MindLlama")],
                    linkerSettings: linkLlama),
    ]
)
