// Alive Amika (D-27): the players. What she does each instant is decided in AmikaCore (AliveDirector, LipSync,
// AliveManifest; tested on Linux); this file only draws it.
//
// - AliveFace: the code-drawn AmikaFace, alive (natural blinks, breath, sway, gaze, lip-sync). What CI tests.
// - AliveSpritePlayer: the private layered art composited from its manifest (schema "amika-alive/1",
//   art/MANIFEST.md): base + patches per target. The art comes from the pack downloaded from the PC, else the
//   git-ignored PrivateAssets.xcassets of a local build (D-009); see ArtPackDisplay.swift.
// - VoiceMouth: her voice's mouth track, fed by the audio players (Watch AudioManager, iPhone PhoneVoice), read by the
//   faces at play time.
// Complications and widgets keep still frames (AmikaStill, ArtPackDisplay.swift).
import Observation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if os(watchOS)
import WatchKit
#endif
import AmikaCore

/// Her mouth's one feed (AmikaCore VoiceFeed; docs/briefs/mouth-everywhere.md). Every path that makes her speak feeds
/// it: a PCM player appends each chunk before it plays and says where playback is (`position`); a whole clip is
/// handed over with its player (MouthSpeech.swift `follow`); the system voice reports each word (MouthSpeech.swift
/// `MouthSpeech`). While any of it plays she is talking (`speaking`, which the faces show as her talking state); she
/// nods when a spoken note starts and at sentence ends (through AliveCue, so a calm face drops it).
@MainActor
@Observable
final class VoiceMouth {
    static let shared = VoiceMouth()

    /// Something of hers is playing or about to (observed: a paused face, Reduce Motion, wakes for it).
    private(set) var on = false
    @ObservationIgnored private var feed = VoiceFeed(profile: AliveArt.lipSyncProfile)
    /// Seconds of audio played so far, from the player (exact). nil = not playing.
    @ObservationIgnored var position: (@MainActor () -> TimeInterval?)?
    /// The audio output latency (AVAudioSession.outputLatency): the mouth waits for the sound to leave the speaker.
    @ObservationIgnored var outputLatency: TimeInterval = 0

    /// Whose audio feeds her now (a player, a MouthSpeech); nil for a player that did not say. A late "ended" from
    /// another one (the hourly's synthesizer finishing after a Talk reply began) is not acted on.
    @ObservationIgnored private var owner: ObjectIdentifier?

    private static var now: TimeInterval { Date().timeIntervalSinceReferenceDate }

    private func isCurrent(_ who: ObjectIdentifier?) -> Bool { who == nil || who == owner }

    /// A new reply or clip of her voice starts: a spoken note, so she nods (`nod: false` for the Lab's measuring run).
    func begin(nod: Bool = true, owner: ObjectIdentifier? = nil) {
        position = nil
        self.owner = owner
        feed.beginPCM(at: Self.now, nod: nod)
        cueNods()
    }

    func append(_ chunk: Data) { feed.append(pcm16: chunk) }

    func append(samples: [Int16]) { feed.append(samples: samples) }

    /// The player ran dry and kept its clock going (a gap between sentences): pad the track with silence up to the
    /// play position, so the next chunk's mouth lines up with when it is heard.
    func alignToPosition() {
        guard let played = position?() else { return }
        feed.align(toPlayed: played)
    }

    /// Playback started now (used when the player cannot report its position).
    func playing(since date: Date = Date()) { feed.playing(since: date.timeIntervalSinceReferenceDate) }

    func finish() { feed.finishPCM() }

    /// Her audio ended by itself: she stops talking (and nods if the system voice was reading a sentence).
    func ended(owner who: ObjectIdentifier? = nil) {
        guard isCurrent(who) else { return }
        position = nil
        owner = nil
        feed.end(at: Self.now)
        cueNods()
    }

    /// Stopped (Stop, a new turn, Delete All): she stops talking, no nod. With `owner`: only if that one feeds her.
    func stop(owner who: ObjectIdentifier? = nil) {
        guard isCurrent(who) else { return }
        feed.stop()
        position = nil
        owner = nil
        cueNods()
    }

    // The system voice (MouthSpeech.swift).
    /// The synthesizer starts an utterance: with its `text` and `rate` the whole utterance is planned word by word
    /// (AmikaCore WordPlan), so her mouth keeps moving between word callbacks and if they stop coming.
    func wordsBegan(text: String? = nil, rate: Double = WordMouth.defaultRate, owner who: ObjectIdentifier? = nil) {
        position = nil
        owner = who
        feed.beginWords(at: Self.now, text: text, rate: rate)
        cueNods()
    }

    /// The synthesizer started `text` (didStart): re-anchors the plan begun at `speak`, or begins a new one.
    func wordsStarted(text: String, rate: Double, owner who: ObjectIdentifier? = nil) {
        if who != owner { position = nil; owner = who }
        feed.startWords(at: Self.now, text: text, rate: rate)
        cueNods()
    }

    func word(_ text: String, rate: Double, endsSentence: Bool, location: Int? = nil, owner who: ObjectIdentifier? = nil) {
        if who != nil, who != owner || feed.source != .words { wordsBegan(owner: who) }
        feed.word(text, at: Self.now, rate: rate, endsSentence: endsSentence, location: location)
        cueNods()
    }

    @ObservationIgnored private var pausedAt: TimeInterval = 0

    func wordsPaused(owner who: ObjectIdentifier? = nil) {
        guard isCurrent(who) else { return }
        pausedAt = Self.now
        feed.pauseWords()
    }

    func wordsContinued(owner who: ObjectIdentifier? = nil) {
        guard isCurrent(who) else { return }
        feed.continueWords(at: Self.now, pausedAt: pausedAt)
    }

    /// What feeds her mouth now (DEBUG probes and the stall watch).
    var source: VoiceSource { feed.source }

    var speaking: Bool { feed.speaking(played: feed.source == .pcm ? position?() : nil) }

    /// The mouth now; nil when nothing she plays can say (the face then flaps gently while she talks).
    func shape(at date: Date) -> MouthShape? {
        let shape = feed.shape(at: date.timeIntervalSinceReferenceDate, played: feed.source == .pcm ? position?() : nil,
                               latency: outputLatency)
        MouthTrace.shape(shape, source: feed.source, now: date.timeIntervalSinceReferenceDate)
        return shape
    }

    private func cueNods() {
        let now = feed.source != .none
        if on != now {
            on = now
            // Her audio starts or ends: always in the trace, even where the face does not read her mouth then.
            MouthTrace.note("shape source=\(feed.source) mouth=-")
        }
        if let last = feed.takeNods().last { AliveCue.nod(at: Date(timeIntervalSinceReferenceDate: last)) }
    }
}

/// Cues other code gives her face, one line each. `AliveCue.nod()`: she has heard you (call it on the main actor when
/// your words are in); every face on screen nods once. A face that is a calm still (Reduce Motion, Always On, Low
/// Power, asleep) does not, and a cue older than a second is not acted on later.
@MainActor
enum AliveCue {
    private(set) static var nodSerial = 0
    private(set) static var nodDate = Date.distantPast

    static func nod(at date: Date = Date()) {
        nodSerial += 1
        nodDate = date
    }

    /// `AliveCue.gesture(.greeting)`: something a whole-figure gesture can answer (AmikaCore BodyCue). Faces whose pack
    /// draws a clip for it play one (at most one every 20–40 s; never in care or as a calm still); a cue older than
    /// three seconds is not acted on later.
    private(set) static var gestureSerial = 0
    private(set) static var gestureCue: BodyCue?
    private(set) static var gestureDate = Date.distantPast

    static func gesture(_ cue: BodyCue, at date: Date = Date()) {
        gestureSerial += 1
        gestureCue = cue
        gestureDate = date
    }

    /// The person's loudness while she listens (VoiceActivity's level, 0...1, one reading a mic buffer): every face
    /// on screen hears it, nods after their pauses and readies to answer when they stop (AmikaCore ListenCues). Only
    /// the last second is kept; a face reads each reading once.
    private(set) static var heard: [(serial: Int, level: Double, at: Date)] = []
    private(set) static var heardSerial = 0

    static func hear(level: Double, at date: Date = Date()) {
        heardSerial += 1
        heard.append((heardSerial, level, date))
        if let keep = heard.firstIndex(where: { date.timeIntervalSince($0.at) <= 1 }), keep > 0 { heard.removeFirst(keep) }
        if heard.count > 64 { heard.removeFirst(heard.count - 64) }
    }

    /// A new line in a chat: her reply (with what the person said before it) cues a gesture when its words call for
    /// one (BodyCue.of). Not for a care turn, and not for old lines loaded from history.
    static func chatLine(heard: String?, reply: String, care: Bool, at date: Date) {
        guard !care, Date().timeIntervalSince(date) < 10, let cue = BodyCue.of(heard: heard, reply: reply) else { return }
        gesture(cue)
    }
}

/// Holds one face's director across frames (a TimelineView body is re-evaluated, the director must persist).
@MainActor
final class AliveDirectorBox {
    var director = AliveDirector(start: Date().timeIntervalSinceReferenceDate)
    /// Set by the Lab while it measures; every drawn frame is recorded.
    var onFrame: (@MainActor (TimeInterval) -> Void)?
    /// The last AliveCue.nod this face has acted on (a new face does not nod for an old cue).
    private var nodSeen = AliveCue.nodSerial
    private var gestureSeen = AliveCue.gestureSerial
    private var heardSeen = AliveCue.heardSerial

    /// `turnLimit`: how far the art lets her head turn (AliveManifest.headTurnLimit); nil keeps the director's own.
    /// `clips`: the whole-figure clips the art draws (AliveManifest.clipLengths); nil or empty: none.
    func frame(at date: Date, state: PetState, conditions: AliveConditions, turnLimit: Double? = nil,
               clips: [BodyClipName: TimeInterval]? = nil) -> AliveFrame {
        if let turnLimit, director.headTurnLimit != turnLimit { director.headTurnLimit = turnLimit }
        if director.clipLengths != (clips ?? [:]) { director.clipLengths = clips ?? [:] }
        if gestureSeen != AliveCue.gestureSerial {
            gestureSeen = AliveCue.gestureSerial
            if let cue = AliveCue.gestureCue, date.timeIntervalSince(AliveCue.gestureDate) < BodyLife.cueWait {
                director.cue(cue, at: date.timeIntervalSinceReferenceDate)
            }
        }
        if heardSeen != AliveCue.heardSerial {
            for reading in AliveCue.heard where reading.serial > heardSeen {
                director.hear(level: reading.level, at: reading.at.timeIntervalSinceReferenceDate)
            }
            heardSeen = AliveCue.heardSerial
        }
        if nodSeen != AliveCue.nodSerial {
            nodSeen = AliveCue.nodSerial
            if date.timeIntervalSince(AliveCue.nodDate) < 1 {
                director.nod(at: AliveCue.nodDate.timeIntervalSinceReferenceDate)
            }
        }
        // Her voice moves her mouth whenever any of it plays, on every path (VoiceMouth): she is talking while it does,
        // whatever state the screen was in (the hourly, a Look description, Always Listening's answer). Asleep in
        // quiet hours she does not speak, and a sleeping face stays still.
        let voice = VoiceMouth.shared
        let shown = voice.speaking && state != .sleeping ? PetState.talking : state
        let speech = shown == .talking ? voice.shape(at: date) : nil
        var frame = director.frame(at: date.timeIntervalSinceReferenceDate, state: shown, speech: speech, conditions: conditions)
        #if DEBUG
        if AliveDebug.blinkTest { frame = AliveDebug.blinkOnly(frame, at: date) }
        if AliveDebug.headTest { frame = AliveDebug.headOnly(frame, at: date) }
        #endif
        onFrame?(date.timeIntervalSinceReferenceDate)
        return frame
    }
}

/// Reduce Motion, Always On (luminance reduced), Low Power: from the environment and the system.
/// And care (a crisis episode: AliveCareSource), so every face and body keeps the calm idle through it.
struct AliveEnvironment {
    @MainActor
    static func conditions(reduceMotion: Bool, luminanceReduced: Bool) -> AliveConditions {
        #if os(watchOS)
        // The Watch: her time of day too, so late at night she is sleepy (watch-alive step 1, WatchAlive).
        var c = WatchAlive.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced,
                                      lowPower: AlivePower.shared.lowPower, hour: AliveHour.now())
        c.care = AliveCareSource.now
        return c
        #else
        return AliveConditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced,
                               lowPower: AlivePower.shared.lowPower, care: AliveCareSource.now)
        #endif
    }

    /// How often a face redraws. The Watch's budget (WatchAlive): idle at 15 fps, and nothing while the app is not
    /// the active scene (the wrist is down). Elsewhere the plan as it was (AliveDirector.frameInterval).
    @MainActor
    static func frameInterval(state: PetState, speaking: Bool, conditions: AliveConditions,
                              scenePhase: ScenePhase) -> TimeInterval? {
        #if os(watchOS)
        return WatchAlive.frameInterval(state: state, speaking: speaking, conditions: conditions,
                                        wristDown: scenePhase != .active)
        #else
        return AliveDirector.frameInterval(state: state, speaking: speaking, conditions: conditions)
        #endif
    }
}

extension AliveEnvironment {
    /// The conditions, in care too when the view says so (EnvironmentValues.aliveCare). A function, not a statement in
    /// a view's body: a ViewBuilder takes no assignment (Compile 50895849753).
    static func inCare(_ conditions: AliveConditions, _ shown: Bool) -> AliveConditions {
        var c = conditions
        if shown { c.care = true }
        return c
    }

    /// Her full body's rate (AliveDirector.bodyFrameInterval), and on the Watch nothing with the wrist down.
    @MainActor
    static func bodyFrameInterval(state: PetState, speaking: Bool, conditions: AliveConditions,
                                  scenePhase: ScenePhase) -> TimeInterval? {
        #if os(watchOS)
        if scenePhase != .active { return nil }
        #endif
        return AliveDirector.bodyFrameInterval(state: state, speaking: speaking, conditions: conditions)
    }

    /// A player with its own fixed rate (the private PNG set): WatchAlive.fixedRateInterval, the wrist read on the
    /// Watch only (elsewhere a scene that is not active is still seen, in Split View or Stage Manager).
    @MainActor
    static func fixedRateInterval(_ interval: TimeInterval, conditions: AliveConditions,
                                  scenePhase: ScenePhase) -> TimeInterval? {
        #if os(watchOS)
        let wristDown = scenePhase != .active
        #else
        let wristDown = false
        #endif
        return WatchAlive.fixedRateInterval(interval, speaking: VoiceMouth.shared.on, conditions: conditions,
                                            wristDown: wristDown)
    }
}

extension EnvironmentValues {
    /// A view that must show her in care, still and soft, whatever the app's care reading (the Watch's check-in card,
    /// WristTapView): AliveConditions.care for every face under it.
    @Entry var aliveCare = false
}

/// Low Power Mode, observed: a face redraws when it turns on or off, where a plain read of ProcessInfo in a view's
/// body would keep her moving (or still) until something else changed.
@MainActor
@Observable
final class AlivePower {
    static let shared = AlivePower()

    private(set) var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    private init() {
        // @Sendable: the system posts this from any thread (F-crash-27800); the read hops to the main actor.
        observer = NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil,
                                                          queue: nil) { @Sendable _ in
            Task { @MainActor in AlivePower.shared.read() }
        }
    }

    func read() {
        let now = ProcessInfo.processInfo.isLowPowerModeEnabled
        if now != lowPower { lowPower = now }
    }
}

/// Whether a crisis episode holds now, for her face and body (AliveConditions.care: no clips, no cues, only the calm
/// idle). Each app gives its reading: the iPhone its speaks-first ledger's care hold (set as a turn is screened, at
/// its start), the Mac its Chat's last reply. Read at most once a second (a frame must not decode the ledger);
/// `refresh()` reads it again at the next frame (a turn was just screened). No reading (the Watch): never care.
@MainActor
enum AliveCareSource {
    static var reading: (@MainActor () -> Bool)?
    private static var cached = false
    private static var readAt = Date.distantPast

    static var now: Bool {
        if Date().timeIntervalSince(readAt) >= 1 || Date() < readAt {
            cached = reading?() ?? false
            readAt = Date()
        }
        return cached
    }

    static func refresh() { readAt = .distantPast }
}

/// The drawn Amika, alive.
struct AliveFace: View {
    let state: PetState
    var size: CGFloat = 120
    var box: AliveDirectorBox?

    @State private var ownBox = AliveDirectorBox()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.aliveCare) private var shownInCare

    var body: some View {
        let conditions = AliveEnvironment.inCare(
            AliveEnvironment.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced), shownInCare)
        let interval = AliveDebug.interval(AliveEnvironment.frameInterval(
            state: state, speaking: VoiceMouth.shared.on, conditions: conditions, scenePhase: scenePhase))
        TimelineView(.animation(minimumInterval: interval ?? 1, paused: interval == nil)) { context in
            let alive = (box ?? ownBox).frame(at: context.date, state: state, conditions: conditions)
            ZStack {
                // Emotion change: the old look stays whole under the new one while it fades in (AliveFrame.outgoing,
                // 0.25 s). Fading both would leave her a quarter see-through half way (re-review r2).
                if let old = alive.outgoing {
                    AmikaDrawing(state: old.state, frame: Self.petFrame(old, state: old.state, date: context.date),
                                 dimmed: luminanceReduced, alive: old)
                }
                // alive.state: talking while her voice plays (VoiceMouth), whatever `state` the screen gave.
                AmikaDrawing(state: alive.state, frame: Self.petFrame(alive, state: alive.state, date: context.date),
                             dimmed: luminanceReduced, alive: alive)
                    .opacity(alive.incomingOpacity)
            }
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
        var frame = PetFrame.at(date.timeIntervalSinceReferenceDate, state: state, reduceMotion: alive.still || AliveDebug.testing)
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
    let art: AliveArtSet

    @State private var box = AliveDirectorBox()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.aliveCare) private var shownInCare

    var body: some View {
        let fullBody = art.manifest.isFullBody
        let conditions = AliveEnvironment.inCare(
            Self.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced, fullBody: fullBody), shownInCare)
        // Her whole body sways and breathes at 60 frames a second, pausing as the face does (bodyFrameInterval).
        let interval = fullBody
            ? AliveEnvironment.bodyFrameInterval(state: state, speaking: VoiceMouth.shared.on, conditions: conditions,
                                                 scenePhase: scenePhase)
            : AliveEnvironment.frameInterval(state: state, speaking: VoiceMouth.shared.on, conditions: conditions,
                                             scenePhase: scenePhase)
        TimelineView(.animation(minimumInterval: interval ?? 1, paused: interval == nil)) { context in
            let alive = box.frame(at: context.date, state: state, conditions: conditions,
                                  turnLimit: art.manifest.headTurnLimit)
            // Base, then the patches (eyes, brows, mouth, blush); breath and sway around the manifest's pivot.
            ZStack(alignment: .topLeading) {
                if let old = alive.outgoing {
                    AliveComposite(art: art, frame: old, size: size)
                }
                AliveComposite(art: art, frame: alive, size: size).opacity(alive.incomingOpacity)
            }
            .opacity(luminanceReduced ? 0.7 : 1)
        }
        // A bust is square; her whole body is as tall as its canvas is at this width.
        .frame(width: size, height: size * CGFloat(art.manifest.canvas.height / max(art.manifest.canvas.width, 1)))
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }

    /// Her whole body also follows the hour (sleepy late at night, a morning stretch); the bust is as before.
    private static func conditions(reduceMotion: Bool, luminanceReduced: Bool, fullBody: Bool) -> AliveConditions {
        var c = AliveEnvironment.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced)
        if fullBody { c.hour = AliveHour.now() }
        return c
    }
}

/// Device facts for the alive art: which targets suit this screen, and the lip-sync profile. The art itself is
/// AliveArtLibrary's (ArtPackDisplay.swift): the downloaded pack, then the bundled catalog, then the drawn face.
@MainActor
enum AliveArt {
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

    /// Her whole body (art/MANIFEST.md "Full body"): iPhone and Mac only.
    static let fullBodyTargets = [AliveManifest.phoneFullTarget]
}

/// UI tests: `-AmikaAliveBlinkTest` keeps everything still except the eyes, which close for 0.6 s every 1.2 s, so
/// screenshots taken over time differ only in the eye region (the CI judge for blinking on the drawn fallback).
/// `-AmikaAliveHeadTest` keeps everything still except the head, turned 6 degrees about the neck for 0.6 s of every
/// 1.2 s (the CI judge for her head moving on her shoulders).
enum AliveDebug {
    #if DEBUG
    static let blinkTest = ProcessInfo.processInfo.arguments.contains("-AmikaAliveBlinkTest")
    static let headTest = ProcessInfo.processInfo.arguments.contains("-AmikaAliveHeadTest")
    #else
    static let blinkTest = false
    static let headTest = false
    #endif

    /// Everything but the part under test is still.
    static var testing: Bool { blinkTest || headTest }

    static func interval(_ interval: TimeInterval?) -> TimeInterval? { testing ? 0.1 : interval }

    static func headOnly(_ frame: AliveFrame, at date: Date) -> AliveFrame {
        var f = AliveDirector.still(frame.state)
        f.still = false
        f.headRoll = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) < 0.6 ? 6 : 0
        return f
    }

    static func blinkOnly(_ frame: AliveFrame, at date: Date) -> AliveFrame {
        var f = AliveDirector.still(frame.state)
        f.still = false
        let closed = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) < 0.6
        f.eyeOpenness = closed ? 0 : 1
        f.eyes = closed ? .closed : f.eyes
        return f
    }
}

/// DEBUG: with `-AmikaUITestMouthTrace <path under /tmp>` her mouth's events and clip-clock readings are appended
/// to that file, so an art-proof run shows why a mouth test failed (the UI test prints the file). Release: nothing.
@MainActor
enum MouthTrace {
    #if DEBUG
    private static let path: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let k = args.firstIndex(of: "-AmikaUITestMouthTrace"), k + 1 < args.count,
              args[k + 1].hasPrefix("/tmp/") else { return nil }
        return args[k + 1]
    }()
    private static var lastClip: TimeInterval = 0

    static func note(_ line: String) {
        guard let path else { return }
        // Wall-clock seconds since 1970: the UI test lines its looks up with these (simulator and runner share a clock).
        let text = String(format: "%.3f ", Date().timeIntervalSince1970) + line + "\n"
        guard let data = text.data(using: .utf8) else { return }
        // Appends only: the UI test makes the empty file; the app never creates one (no store of its own, DeleteAll).
        guard let handle = FileHandle(forWritingAtPath: path) else { return }
        handle.seekToEndOfFile()
        handle.write(data)
        try? handle.close()
    }

    private static var lastShape: TimeInterval = 0

    /// A clip-clock reading, at most four a second.
    static func clip(isPlaying: Bool, currentTime: TimeInterval, position: TimeInterval?, now: TimeInterval) {
        guard path != nil, now - lastClip >= 0.25 else { return }
        lastClip = now
        note(String(format: "clip playing=%@ currentTime=%.3f position=%@", isPlaying ? "yes" : "no", currentTime,
                    position.map { String(format: "%.3f", $0) } ?? "nil"))
    }

    /// The mouth the face draws, at most four a second.
    static func shape(_ shape: MouthShape?, source: VoiceSource, now: TimeInterval) {
        guard path != nil, now - lastShape >= 0.25 else { return }
        lastShape = now
        note("shape source=\(source) mouth=\(shape.map { "\($0.mouth)" } ?? "nil")")
    }
    #else
    static func shape(_ shape: MouthShape?, source: VoiceSource, now: TimeInterval) {}
    static func note(_ line: String) {}
    static func clip(isPlaying: Bool, currentTime: TimeInterval, position: TimeInterval?, now: TimeInterval) {}
    #endif
}
