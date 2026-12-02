// swift-tools-version: 6.2
// AmikaCore: the plain-Swift logic shared by the Watch app, the iPhone app and the complication.
// Foundation only, so it builds and is tested on Linux too (`swift test`). docs/DECISIONS.md D-07.
import PackageDescription

let package = Package(
    name: "AmikaCore",
    platforms: [.iOS("26.5"), .watchOS("26.5"), .macOS("15.0")],
    products: [.library(name: "AmikaCore", targets: ["AmikaCore"])],
    targets: [
        .target(name: "AmikaCore"),
        .testTarget(name: "AmikaCoreTests", dependencies: ["AmikaCore"], resources: [.copy("Fixtures")]),
    ]
)
