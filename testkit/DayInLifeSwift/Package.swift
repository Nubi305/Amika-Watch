// swift-tools-version: 6.2
// The day-in-life driver (docs/DAY_IN_LIFE.md): a virtual Apple Watch and iPhone that run AmikaCore's real logic
// against a running Bridge. Linux and macOS; no device APIs.
import PackageDescription

let package = Package(
    name: "DayInLifeSwift",
    platforms: [.macOS("15.0")],
    dependencies: [.package(path: "../../AmikaCore")],
    targets: [
        .executableTarget(name: "DayInLifeSwift", dependencies: [.product(name: "AmikaCore", package: "AmikaCore")]),
    ]
)
