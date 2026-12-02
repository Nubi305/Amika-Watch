// swift-tools-version: 6.2
// The cross-language leg of the talk loop (docs/TALK_LOOP.md): AmikaCore's real BridgeClient, over the real
// network (URLSession; FoundationNetworking on Linux), against a running Bridge. Not part of the apps.
import PackageDescription

let package = Package(
    name: "TalkLoopSwift",
    platforms: [.macOS("15.0")],
    dependencies: [.package(path: "../../AmikaCore")],
    targets: [
        .executableTarget(name: "TalkLoopSwift", dependencies: [.product(name: "AmikaCore", package: "AmikaCore")]),
    ]
)
