// Alive Amika (D-27): the players. What she does each instant is decided in AmikaCore (AliveDirector, LipSync,
// AliveManifest; tested on Linux); this file only draws it.
//
// - AliveFace: the code-drawn AmikaFace, alive (natural blinks, breath, sway, gaze, lip-sync). What CI tests.
// - AliveSpritePlayer: the private layered art (git-ignored PrivateAssets.xcassets, D-009) composited from the
//   manifest `amika_alive_<target>_manifest` (schema "amika-alive/1", art/MANIFEST.md): base + patches per target.
// - VoiceMouth: her voice's mouth track, fed by the audio players as chunks arrive, read by the faces at play time.
// Complications and widgets keep still frames (AmikaFace(animated: false)).
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if os(watchOS)
import WatchKit
#endif
import AmikaCore

/// Her voice's mouth: the audio player appends each PCM16 chunk before it plays and says where playback is.
@MainActor
final class VoiceMouth {
    static let shared = VoiceMouth()

    private var track = MouthTrack(profile: AliveArt.lipSyncProfile)
    private var startedAt: Date?
    /// Seconds of audio appended so far (the track's own clock).
    private var appended: TimeInterval = 0
    /// Seconds of audio played so far, from the player node (exact). nil = not playing.
    var position: (@MainActor () -> TimeInterval?)?
    /// The audio output latency (AVAudioSession.outputLatency): the mouth waits for the sound to leave the speaker.
    var outputLatency: TimeInterval = 0

    /// A new reply starts.
    func begin() {
        track = MouthTrack(profile: AliveArt.lipSyncProfile)
        startedAt = nil
        appended = 0
    }

    func append(_ chunk: Data) {
        track.append(pcm16: chunk)
        appended += Double(chunk.count / 2) / Double(AudioFormat.sampleRate)
    }

    func append(samples: [Int16]) {
        track.append(samples: samples)
        appended += Double(samples.count) / Double(AudioFormat.sampleRate)
    }

    /// The player ran dry and kept its clock going (a gap between sentences): pad the track with silence up to the
    /// play position, so the next chunk's mouth lines up with when it is heard.
    func alignToPosition() {
        guard let played = position?(), played > appended else { return }
        append(samples: [Int16](repeating: 0, count: Int((played - appended) * Double(AudioFormat.sampleRate))))
    }

    /// Playback started now (used when the player cannot report its position).
    func playing(since date: Date = Date()) {
        if startedAt == nil { startedAt = date }
    }

    func finish() { track.finish() }

    func stop() {
        track = MouthTrack(profile: AliveArt.lipSyncProfile)
        startedAt = nil
        appended = 0
        position = nil
    }

    var speaking: Bool { startedAt != nil || position?() != nil }

    /// The mouth now; nil when no analysed voice is playing (the face then flaps gently while she talks).
    func shape(at date: Date) -> MouthShape? {
        guard let played = position?() ?? startedAt.map({ date.timeIntervalSince($0) }), !track.keyframes.isEmpty else { return nil }
        return track.shape(at: played - outputLatency)
    }
}

/// Holds one face's director across frames (a TimelineView body is re-evaluated, the director must persist).
@MainActor
final class AliveDirectorBox {
    var director = AliveDirector(start: Date().timeIntervalSinceReferenceDate)
    /// Set by the Lab while it measures; every drawn frame is recorded.
    var onFrame: (@MainActor (TimeInterval) -> Void)?

    func frame(at date: Date, state: PetState, conditions: AliveConditions) -> AliveFrame {
        let speech = state == .talking ? VoiceMouth.shared.shape(at: date) : nil
        var frame = director.frame(at: date.timeIntervalSinceReferenceDate, state: state, speech: speech, conditions: conditions)
        #if DEBUG
        if AliveDebug.blinkTest { frame = AliveDebug.blinkOnly(frame, at: date) }
        #endif
        onFrame?(date.timeIntervalSinceReferenceDate)
        return frame
    }
}

/// Reduce Motion, Always On (luminance reduced), Low Power: from the environment and the system.
struct AliveEnvironment {
    static func conditions(reduceMotion: Bool, luminanceReduced: Bool) -> AliveConditions {
        AliveConditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced,
                        lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
}

/// The drawn Amika, alive.
struct AliveFace: View {
    let state: PetState
    var size: CGFloat = 120
    var box: AliveDirectorBox?

    @State private var ownBox = AliveDirectorBox()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced

    var body: some View {
        let conditions = AliveEnvironment.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced)
        let interval = AliveDebug.interval(AliveDirector.frameInterval(state: state, speaking: VoiceMouth.shared.speaking, conditions: conditions))
        TimelineView(.animation(minimumInterval: interval ?? 1, paused: interval == nil)) { context in
            let alive = (box ?? ownBox).frame(at: context.date, state: state, conditions: conditions)
            AmikaDrawing(state: state, frame: Self.petFrame(alive, state: state, date: context.date), dimmed: luminanceReduced, alive: alive)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }

    /// The drawing's PetFrame, with the alive numbers in place of the fixed timings; extras (gear, dots, z) keep
    /// PetFrame's own motion.
    static func petFrame(_ alive: AliveFrame, state: PetState, date: Date) -> PetFrame {
        var frame = PetFrame.at(date.timeIntervalSinceReferenceDate, state: state, reduceMotion: alive.still || AliveDebug.blinkTest)
        frame.scale = alive.scale
        frame.bounce = alive.bobY
        frame.blinking = alive.eyeOpenness <= 0.05 && !AliveDirector.eyesClosedFor(state)
        frame.mouthOpen = state == .talking ? alive.mouthOpen : frame.mouthOpen
        return frame
    }
}

/// The private layered art, composited from the manifest. Same accessibility as the drawn face.
struct AliveSpritePlayer: View {
    let state: PetState
    var size: CGFloat = 120
    let manifest: AliveManifest

    @State private var box = AliveDirectorBox()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced

    var body: some View {
        let conditions = AliveEnvironment.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced)
        let interval = AliveDirector.frameInterval(state: state, speaking: VoiceMouth.shared.speaking, conditions: conditions)
        TimelineView(.animation(minimumInterval: interval ?? 1, paused: interval == nil)) { context in
            let alive = box.frame(at: context.date, state: state, conditions: conditions)
            composite(alive)
                .opacity(luminanceReduced ? 0.7 : 1)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }

    /// Base, then the patches (eyes, brows, mouth, blush), scaled from canvas pixels to the view; breath and sway are
    /// transforms around the manifest's pivot.
    private func composite(_ alive: AliveFrame) -> some View {
        let k = size / CGFloat(manifest.canvas.width)
        let height = CGFloat(manifest.canvas.height) * k
        let anchor = UnitPoint(x: manifest.anchor.x, y: manifest.anchor.y)
        return ZStack(alignment: .topLeading) {
            image(manifest.baseAsset).frame(width: size, height: height)
            ForEach(Array(manifest.patches(for: alive).enumerated()), id: \.offset) { _, patch in
                if let name = manifest.asset(patch) {
                    image(name)
                        .frame(width: CGFloat(patch.width) * k, height: CGFloat(patch.height) * k)
                        .offset(x: CGFloat(patch.x) * k, y: CGFloat(patch.y) * k)
                }
            }
        }
        .frame(width: size, height: height, alignment: .topLeading)
        .scaleEffect(alive.scale, anchor: anchor)
        .rotationEffect(.degrees(alive.swayDegrees), anchor: anchor)
        .offset(y: CGFloat(alive.bobY) * size / 100)
    }

    private func image(_ name: String) -> some View {
        Image(name).resizable().interpolation(.high)
    }
}

/// The private manifest for this device, read once from the asset catalog. nil without private art (CI), when it
/// does not validate, or when its base image is missing.
@MainActor
enum AliveArt {
    static let manifest: AliveManifest? = {
        #if canImport(UIKit)
        for target in targets {
            guard let data = NSDataAsset(name: AliveManifest.manifestAsset(target: target))?.data,
                  var manifest = try? AliveManifest.decode(data) else { continue }
            if manifest.target == nil { manifest.target = target }
            if AmikaArt.has(manifest.baseAsset) { return manifest }
        }
        return nil
        #else
        return nil
        #endif
    }()

    /// The lip-sync profile calibrated on her voice (private catalog), else the synthetic default.
    static let lipSyncProfile: LipSyncProfile = {
        #if canImport(UIKit)
        if let data = NSDataAsset(name: LipSyncProfile.assetName)?.data, let profile = try? LipSyncProfile.decode(data) {
            return profile
        }
        #endif
        return .default
    }()

    /// The targets to try, best first: the iPhone's set, or the Watch sets nearest to this screen's width.
    static var targets: [String] {
        #if os(watchOS)
        let device = WKInterfaceDevice.current()
        return AliveManifest.watchTargets(forScreenWidthPixels: Double(device.screenBounds.width * device.screenScale))
        #else
        return [AliveManifest.phoneTarget]
        #endif
    }
}

/// UI tests: `-AmikaAliveBlinkTest` keeps everything still except the eyes, which close for 0.6 s every 1.2 s, so
/// screenshots taken over time differ only in the eye region (the CI judge for blinking on the drawn fallback).
enum AliveDebug {
    #if DEBUG
    static let blinkTest = ProcessInfo.processInfo.arguments.contains("-AmikaAliveBlinkTest")
    #else
    static let blinkTest = false
    #endif

    static func interval(_ interval: TimeInterval?) -> TimeInterval? { blinkTest ? 0.1 : interval }

    static func blinkOnly(_ frame: AliveFrame, at date: Date) -> AliveFrame {
        var f = AliveDirector.still(frame.state)
        f.still = false
        let closed = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) < 0.6
        f.eyeOpenness = closed ? 0 : 1
        f.eyes = closed ? .closed : f.eyes
        return f
    }
}
