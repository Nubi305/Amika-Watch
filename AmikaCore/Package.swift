// swift-tools-version: 6.2
// AmikaCore: the plain-Swift logic shared by the Watch app, the iPhone app and the complication.
// Foundation only, so it builds and is tested on Linux too (`swift test`). docs/DECISIONS.md D-07.
import PackageDescription

let package = Package(
    name: "AmikaCore",
    platforms: [.iOS("26.0"), .watchOS("26.0"), .macOS("15.0")],
    products: [.library(name: "AmikaCore", targets: ["AmikaCore"]),
               .library(name: "AmikaPhoneTurnKit", targets: ["AmikaPhoneTurnKit"])],  // phone-eval: PhoneEval/ builds on it
    targets: [
        // given_names.txt: the closed list of given names memory.py reads too (MemoryRules.givenNames; tools/given_names.py)
        .target(name: "AmikaCore", resources: [.copy("Resources/given_names.txt")]),
        .testTarget(name: "AmikaCoreTests", dependencies: ["AmikaCore"], resources: [.copy("Fixtures")]),
        // Latency lab (docs/PERF.md): not shipped in the apps. `swift run AmikaSim` drives a real Bridge over HTTP.
        .target(name: "AmikaSimKit", dependencies: ["AmikaCore"]),
        .executableTarget(name: "AmikaSim", dependencies: ["AmikaSimKit", "AmikaCore"]),
        .testTarget(name: "AmikaSimTests", dependencies: ["AmikaSimKit", "AmikaCore"]),
        // The character eval's Swift brain (docs/briefs/phone-eval.md): `swift build -c release --product amika-phone-turn`;
        // the harness drives it over JSON lines (testkit/evals/amika_evals/character/brains.py). Not shipped in the apps.
        .target(name: "AmikaPhoneTurnKit", dependencies: ["AmikaCore"]),
        .executableTarget(name: "amika-phone-turn", dependencies: ["AmikaPhoneTurnKit"], path: "Sources/amika-phone-turn"),
        .testTarget(name: "AmikaPhoneTurnTests", dependencies: ["AmikaPhoneTurnKit"]),
    ]
)
