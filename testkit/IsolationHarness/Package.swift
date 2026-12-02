// swift-tools-version: 6.2
// The judge for the Swift 6 callback-isolation shape (docs/ISOLATION.md). FrameworkStandIn is a Swift 5 module, as
// Apple's frameworks are to the apps: its callback parameters are not @Sendable and it calls them on a background
// queue. IsolationProbe is Swift 6 code in the apps' shapes; the tests run each shape in a subprocess and assert
// which ones trap. Not part of the apps. Linux and macOS.
import PackageDescription

let package = Package(
    name: "IsolationHarness",
    platforms: [.macOS("15.0")],
    targets: [
        .target(name: "FrameworkStandIn", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "IsolationProbe", dependencies: ["FrameworkStandIn"],
                          swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "IsolationHarnessTests", dependencies: ["IsolationProbe"],
                    swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
