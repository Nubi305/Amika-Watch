// swift-tools-version:6.0
// The live 3D look's spring bones, measured on Linux against MOTION_SPEC (docs/briefs/live-3d.md, step 3): VRMKit's own
// springs, driven by AmikaCore's MotionDirector through the same retarget the app uses. The app pins VRMKit in
// project.yml; this package pins the same versions, both exactly (spec 17.2).
//
// Live3DTune (round 3) is the spring tuner: the app links it to tune the person's own model on import, and
// `springcheck --tune IN.vrm OUT.vrm` runs it from the command line.
import PackageDescription

let package = Package(
    name: "springcheck",
    platforms: [.macOS("15.0"), .iOS("26.0")],
    products: [
        .library(name: "Live3DTune", targets: ["Live3DTune"]),
        .executable(name: "springcheck", targets: ["springcheck"]),
    ],
    dependencies: [
        .package(url: "https://github.com/tattn/VRMKit.git", exact: "0.12.0"),
        .package(url: "https://github.com/tattn/swift-simd-compat", exact: "0.1.2"),
        .package(path: "../../../AmikaCore"),
    ],
    targets: [
        .target(name: "Live3DTune", dependencies: [
            .product(name: "VRMKit", package: "VRMKit"),
            .product(name: "VRMKitRuntime", package: "VRMKit"),
            .product(name: "AmikaCore", package: "AmikaCore"),
            .product(name: "SIMDCompat", package: "swift-simd-compat"),
        ]),
        .executableTarget(name: "springcheck", dependencies: ["Live3DTune", .product(name: "AmikaCore", package: "AmikaCore")]),
        .testTarget(name: "SpringCheckTests", dependencies: [
            "Live3DTune",
            "springcheck",
            .product(name: "VRMKitRuntime", package: "VRMKit"),
            .product(name: "AmikaCore", package: "AmikaCore"),
            .product(name: "SIMDCompat", package: "swift-simd-compat"),
        ]),
    ]
)
