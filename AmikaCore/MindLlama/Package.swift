// swift-tools-version: 6.2
// MindLlama: her mind's llama.cpp engine (docs/briefs/phone-mind.md). One Swift engine, three places:
// - iOS and macOS: llama.cpp's XCFramework, pinned by build and SHA-256 (the binary target `llama`, Vendor/);
// - Linux: the same llama.cpp build from source (tools/mind/build_llama_linux.sh), as the system library `llama`.
// The module name is `llama` in both, so MindLlamaEngine.swift is the same file everywhere: the score CI gives is
// the phone's engine's score. A package of its own, apart from AmikaCore: AmikaCore stays Foundation only, and the
// Watch, Mac and widgets never fetch llama.cpp.
import Foundation
import PackageDescription

let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path

#if os(Linux)
let llama: Target = .systemLibrary(name: "llama", path: "Sources/llama")
let linkLlama: [LinkerSetting] = [.unsafeFlags(["-L\(here)/.llama/lib", "-Xlinker", "-rpath", "-Xlinker", "\(here)/.llama/lib"])]
#else
// llama.cpp b13004 (a105b192467c08611c1a00aec4f322bb947275ee), MIT: Vendor/llama.xcframework, made by
// tools/mind/fetch_llama_xcframework.sh (git-ignored): the release zip's ios-arm64 and macOS slices, pinned by
// SHA-256, and a simulator slice built from the same commit (the release has none, F-phone-06; D-271).
let llama: Target = .binaryTarget(name: "llama", path: "Vendor/llama.xcframework")
let linkLlama: [LinkerSetting] = []
#endif

let package = Package(
    name: "MindLlama",
    platforms: [.iOS("26.0"), .macOS("15.0")],
    products: [.library(name: "MindLlama", targets: ["MindLlama"])],
    dependencies: [.package(path: "..")],
    targets: [
        llama,
        .target(name: "MindLlama", dependencies: ["llama", .product(name: "AmikaCore", package: "AmikaCore")],
                linkerSettings: linkLlama),
        // The runner proxy (docs/briefs/phone-mind.md): the same engine as a command-line tool, CPU only.
        .executableTarget(name: "MindBench", dependencies: ["MindLlama", .product(name: "AmikaCore", package: "AmikaCore"),
                                                          .product(name: "AmikaPhoneTurnKit", package: "AmikaCore")],
                          linkerSettings: linkLlama),
        .testTarget(name: "MindLlamaTests", dependencies: ["MindLlama", .product(name: "AmikaCore", package: "AmikaCore")],
                    resources: [.copy("Fixtures")], linkerSettings: linkLlama),
    ]
)
