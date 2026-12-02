// swift-tools-version: 6.2
// AmikaVoiceKit: the one place the iPhone app touches FluidAudio (Apache-2.0, docs/REUSE.md section 1 item 2):
// Kokoro speech on the Neural Engine for Lite Amika, and Silero VAD for barge-in. Only FluidAudio's TTS trait is on
// (VAD needs no trait): no NeMo text normalizer, no Diarizer (Sortformer), and Parakeet EOU is never called.
// XcodeGen can't pass package traits, hence this wrapper. Exact version: 0.18.5 is the one read and checked.
// Apple frameworks only (CoreML): built by the macOS CI, not on Linux.
import PackageDescription

let package = Package(
    name: "AmikaVoiceKit",
    platforms: [.iOS("26.5"), .macOS("15.0")],
    products: [.library(name: "AmikaVoiceKit", targets: ["AmikaVoiceKit"])],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.5", traits: ["TTS"]),
    ],
    targets: [
        .target(name: "AmikaVoiceKit", dependencies: [.product(name: "FluidAudio", package: "FluidAudio")]),
    ]
)
