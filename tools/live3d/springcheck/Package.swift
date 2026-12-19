// swift-tools-version:6.0
// The live 3D look's spring bones, measured on Linux against MOTION_SPEC (docs/briefs/live-3d.md, step 3): VRMKit's own
// springs, driven by AmikaCore's MotionDirector through the same retarget the app uses. The app pins VRMKit in
// project.yml; this package pins the same versions, both exactly (spec 17.2).
import PackageDescription

let package = Package(
    name: "springcheck",
    platforms: [.macOS("15.0")],
    dependencies: [
        .package(url: "https://github.com/tattn/VRMKit.git", exact: "0.12.0"),
        .package(url: "https://github.com/tattn/swift-simd-compat", exact: "0.1.2"),
        .package(path: "../../../AmikaCore"),
    ],
    targets: [
        .testTarget(name: "SpringCheckTests", dependencies: [
            .product(name: "VRMKitRuntime", package: "VRMKit"),
            .product(name: "AmikaCore", package: "AmikaCore"),
            .product(name: "SIMDCompat", package: "swift-simd-compat"),
        ]),
    ]
)
