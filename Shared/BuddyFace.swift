// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// A second look (docs/briefs/buddies.md): the buddy the person chose, drawn wherever her face is (Home and Chat, the
// Watch, the widgets and the Live Activity, the complication, the Mac desk). The rules are AmikaCore's Buddies.swift
// (tested on Linux); this file only loads the pictures and draws a BuddyFrame.
// - HerLookStore: the person's choice, kept in the App Group's defaults so the widgets and the complication read it.
// - BuddyPicture: the bundled pictures (each bundle's Buddies folder, art/buddies.py), decoded once.
// - BuddyCare: the crisis card is up or she is in care (her own care hold, AliveCareSource, plus the app's card).
// - BuddyFace: the alive buddy (its idle beats: BuddyLife and AmikaCore's BuddyBeats.swift; a mood's clip, when one is
//   drawn: BuddyClips.swift); BuddyStill: the widgets' and complication's still.
// - BuddyCPUProbe: UI tests only, the app's CPU with the buddy on screen, per idle animation (simulator, not a device).
import Darwin
import Foundation
import Observation
import SwiftUI
import WidgetKit
import AmikaCore

/// The person's choice of look. Observed: a choice in Settings (or one the Watch receives) changes every face at once.
@MainActor
@Observable
final class HerLookStore {
    static let shared = HerLookStore()

    private(set) var look: HerLook
    /// Idle animation on this device (Full, Gentle, Still): the iPhone's and the Watch's from the synced setting
    /// (AmikaSettings.idle(watch:)), the Mac's its own.
    private(set) var idle: BuddyIdle

    static let idleKey = "amika.look.idle"
    #if os(watchOS)
    static let isWatch = true
    #else
    static let isWatch = false
    #endif

    private init() {
        look = HerLook(stored: Self.defaults.string(forKey: HerLook.defaultsKey))
        idle = BuddyIdle(stored: Self.defaults.string(forKey: Self.idleKey) ?? "", watch: Self.isWatch)
    }

    /// Settings > Her look > Idle animation, or the iPhone's setting arriving on the Watch.
    func chooseIdle(_ idle: BuddyIdle) {
        guard idle != self.idle else { return }
        self.idle = idle
        Self.defaults.set(idle.stored, forKey: Self.idleKey)
    }

    /// The App Group's defaults where there is a group (the iPhone and its widgets, the Watch and its complication),
    /// else the app's own (the Mac).
    static var defaults: UserDefaults { PetStore.shared ?? .standard }

    /// Read without the store (a widget's timeline, which runs off the main actor).
    nonisolated static func storedLook() -> HerLook {
        HerLook(stored: (PetStore.shared ?? .standard).string(forKey: HerLook.defaultsKey))
    }

    /// Settings > Her look, or the iPhone's choice arriving on the Watch. The widgets and the complication redraw.
    func choose(_ look: HerLook) {
        guard look != self.look else { return }
        self.look = look
        Self.defaults.set(look.stored, forKey: HerLook.defaultsKey)
        #if !os(macOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    /// A UI test's start: `-AmikaUITest -AmikaUITestBuddy <id>` asks for that buddy ("amika": her own look). nil when
    /// no test asks.
    nonisolated static func testArgument(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> HerLook? {
        guard arguments.contains("-AmikaUITest"), let k = arguments.firstIndex(of: "-AmikaUITestBuddy"),
              k + 1 < arguments.count else { return nil }
        return HerLook(stored: arguments[k + 1])
    }

    /// A UI test's idle animation: `-AmikaUITest -AmikaUITestBuddyIdle full|gentle|still`.
    nonisolated static func testIdleArgument(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> BuddyIdle? {
        guard arguments.contains("-AmikaUITest"), let k = arguments.firstIndex(of: "-AmikaUITestBuddyIdle"),
              k + 1 < arguments.count else { return nil }
        return BuddyIdle(rawValue: arguments[k + 1])
    }
}

/// The bundled pictures, decoded once each (a face redraws up to 30 times a second).
@MainActor
enum BuddyPicture {
    private static var images: [String: AmikaPlatformImage] = [:]
    private static var missing: Set<String> = []

    static func url(_ buddy: Buddy, _ mood: BuddyMood, bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: buddy.file(mood), withExtension: BuddyCatalog.fileExtension, subdirectory: BuddyCatalog.folder)
    }

    static func image(_ buddy: Buddy, _ mood: BuddyMood) -> AmikaPlatformImage? {
        let key = buddy.file(mood)
        if let image = images[key] { return image }
        if missing.contains(key) { return nil }
        guard let url = url(buddy, mood), let image = AmikaPlatformImage(contentsOfFile: url.path) else {
            missing.insert(key)
            return nil
        }
        images[key] = image
        return image
    }

    static func has(_ buddy: Buddy, _ mood: BuddyMood) -> Bool { image(buddy, mood) != nil }

    /// The picture to draw for a frame: its picture, else the fallback the lead has drawn (BuddyPictures).
    static func shown(_ buddy: Buddy, _ frame: BuddyFrame) -> AmikaPlatformImage? {
        BuddyPictures.resolve(frame.picture, base: frame.mood, has: { has(buddy, $0) }).flatMap { image(buddy, $0) }
    }

    /// A clip's frame, by its file name in the Buddies folder (BuddyClip.Frame.file).
    static func file(_ name: String, bundle: Bundle = .main) -> AmikaPlatformImage? {
        let key = "file:" + name
        if let image = images[key] { return image }
        if missing.contains(key) { return nil }
        let stem = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
        guard let url = bundle.url(forResource: stem, withExtension: ext, subdirectory: BuddyCatalog.folder),
              let image = AmikaPlatformImage(contentsOfFile: url.path) else {
            missing.insert(key)
            return nil
        }
        images[key] = image
        return image
    }

    private static var clipSets: [String: BuddyClips] = [:]

    /// The buddy's clips (`Buddies/<buddy>.json`); none yet: the moods' stills come first.
    static func clips(_ buddy: Buddy, bundle: Bundle = .main) -> BuddyClips? {
        if let clips = clipSets[buddy.id] { return clips }
        if missing.contains("clips:" + buddy.id) { return nil }
        guard let url = bundle.url(forResource: BuddyClips.manifest(buddy), withExtension: "json",
                                   subdirectory: BuddyCatalog.folder),
              let data = try? Data(contentsOf: url), let clips = BuddyClips.decode(data) else {
            missing.insert("clips:" + buddy.id)
            return nil
        }
        clipSets[buddy.id] = clips
        return clips
    }

    static func clear() {
        images.removeAll()
        missing.removeAll()
        clipSets.removeAll()
    }
}

/// Care for a buddy: her care hold (AliveCareSource: a flagged turn) or the crisis card on screen (the iPhone sets
/// `cardShown`). Read at most once a second through AliveCareSource; the card's reading is cheap.
@MainActor
enum BuddyCare {
    static var cardShown: (@MainActor @Sendable () -> Bool)?

    static var now: Bool { AliveCareSource.now || (cardShown?() ?? false) }
}

/// A face's idle life between frames: its beat planner and the mood clip playing. Not observed: the timeline asks it
/// at each frame.
@MainActor
final class BuddyLife {
    let seed = UInt64.random(in: 0...UInt64.max)
    var planner: BuddyBeatPlanner
    private var mood: BuddyMood?
    private var clip: (clip: BuddyClip, start: TimeInterval)?
    /// The beat on the last frame (UI tests read it).
    private(set) var beat: BuddyBeat?

    init() {
        planner = BuddyBeatPlanner(seed: seed)
    }

    /// The mood's clip frame at `t` and its opacity, if one plays: it starts when the mood changes (not on the
    /// face's first frame) and plays once. `calm` (care, a still condition, Still, her voice) plays none.
    func clipFrame(_ buddy: Buddy, mood: BuddyMood, at t: TimeInterval, calm: Bool) -> (image: AmikaPlatformImage, opacity: Double)? {
        defer { self.mood = mood }
        if calm {
            clip = nil
            return nil
        }
        if let before = self.mood, before != mood {
            clip = BuddyPicture.clips(buddy)?.clip(for: mood).map { ($0, t) }
        }
        guard let playing = clip else { return nil }
        guard let at = playing.clip.play(elapsed: t - playing.start) else {
            clip = nil
            return nil
        }
        guard let image = BuddyPicture.file(playing.clip.frames[at.frame].file) else { return nil }
        return (image, at.opacity)
    }

    func beat(at t: TimeInterval, mood: BuddyMood, hour: Double?, idle: BuddyIdle, calm: Bool) -> BuddyBeatNow? {
        let now = planner.beat(at: t, mood: mood, hour: hour, idle: idle, calm: calm)
        beat = now?.beat
        return now
    }
}

/// The alive buddy: breathing squash-and-stretch, a gentle bob, a blink, idle beats now and then (a look around, a
/// hop, a yawn at night...), its mouth with her voice, and its mood from her state. Idle animation sets how lively
/// (Full, Gentle, Still). Still under Reduce Motion and Low Power; still, neutral and dimmed in Always On (R-016);
/// caring or neutral and still beside the crisis card.
struct BuddyFace: View {
    let buddy: Buddy
    let state: PetState
    var size: CGFloat = 120

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    /// When `state` last changed (good news is excited first, then happy).
    @State private var stateSince = Date()
    /// Each face blinks and plays its beats on its own schedule.
    @State private var life = BuddyLife()

    var body: some View {
        let idle = HerLookStore.shared.idle
        let conditions = BuddyConditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced,
                                         lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled, care: BuddyCare.now,
                                         idleStill: idle == .still)
        // Paused when nothing moves; her voice wakes it (VoiceMouth is observed), at 30 a second for her mouth.
        let speaking = VoiceMouth.shared.on
        let paused = (conditions.still || conditions.idleStill) && !speaking
        let rate = speaking ? 30 : max(1, idle.framesPerSecond)
        TimelineView(.animation(minimumInterval: 1.0 / rate, paused: paused)) { context in
            let drawn = drawn(at: context.date, conditions: conditions, idle: idle)
            BuddyDrawing(buddy: buddy, frame: drawn.frame, size: size, clip: drawn.clip)
        }
        .frame(width: size, height: size)
        .onChange(of: state) { stateSince = Date() }
        .accessibilityElement()
        .accessibilityLabel(HerLook.buddy(buddy).spokenLabel(state))
        .accessibilityValue(Self.testProbe ? "mood \(currentMood(at: Date(), care: conditions.care).rawValue)" : "")
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
        .overlay { if BuddyCPUProbe.asked { BuddyCPUProbe(idle: idle) } }  // after the face's element: its own
    }

    /// UI tests only (-AmikaUITest): the face's value names its mood, so a test can see the crisis rule hold on screen.
    private static let testProbe = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    private func currentMood(at date: Date, care: Bool) -> BuddyMood {
        // AliveHour: the device's hour, or a UI test's fixed one (-AmikaHour, R-024).
        BuddyMoods.mood(for: state, care: care, hour: AliveHour.now(date), inState: date.timeIntervalSince(stateSince))
    }

    private func drawn(at date: Date, conditions: BuddyConditions,
                       idle: BuddyIdle) -> (frame: BuddyFrame, clip: (image: AmikaPlatformImage, opacity: Double)?) {
        let t = date.timeIntervalSinceReferenceDate
        let mood = currentMood(at: date, care: conditions.care)
        let voice = voice(at: date)
        // No beat and no clip in care, as a still, on Still, or while she speaks.
        let calm = conditions.care || conditions.still || conditions.idleStill || voice != .silent
        let clip = life.clipFrame(buddy, mood: mood, at: t, calm: calm)
        let beat = life.beat(at: t, mood: mood, hour: AliveHour.now(date), idle: idle, calm: calm || clip != nil)
        let frame = BuddyMotion.frame(at: t, mood: mood, voice: voice, conditions: conditions, seed: life.seed, beat: beat)
        return (frame, clip)
    }

    /// Her voice, from the mouth timing the app already has (VoiceMouth: Kokoro's timings or the PCM's level). Asleep
    /// she does not speak.
    private func voice(at date: Date) -> BuddyVoice {
        let mouth = VoiceMouth.shared
        guard mouth.speaking || state == .talking, state != .sleeping else { return .silent }
        if let shape = mouth.shape(at: date) { return .open(shape.open) }
        return .untimed
    }
}

/// One frame: the picture on a soft card the colour of the art's own backdrop. The picture moves inside the card,
/// drawn a little larger than it so the breath and the bob never show an edge.
struct BuddyDrawing: View {
    let buddy: Buddy
    let frame: BuddyFrame
    let size: CGFloat
    /// A mood clip's frame over the still, at its opacity (its crossfade in and out).
    var clip: (image: AmikaPlatformImage, opacity: Double)? = nil

    /// The art's backdrop (sampled from the pictures' corners), under the picture in case an edge ever shows.
    static let backdrop = Color(red: 0.95, green: 0.92, blue: 0.85)
    static let overscan: CGFloat = 1.12

    var body: some View {
        ZStack {
            Self.backdrop
            if let image = BuddyPicture.shown(buddy, frame) {
                Image(platformImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .scaleEffect(Self.overscan)
                    .scaleEffect(x: frame.scaleX, y: frame.scaleY, anchor: .bottom)
                    .rotationEffect(.degrees(frame.rotation), anchor: .bottom)
                    .offset(x: CGFloat(frame.offsetX) * size, y: CGFloat(frame.bobY) * size)
            }
            if let clip {
                // The clip draws the whole buddy itself (own_head): over the still, nothing on top.
                Image(platformImage: clip.image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .scaleEffect(Self.overscan)
                    .opacity(clip.opacity)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        .opacity(frame.dimmed ? BuddyMotion.dimmedOpacity : 1)
    }
}

/// The widgets' and the complication's buddy: the mood's still (WidgetKit draws still frames). Same label as the face.
struct BuddyStill: View {
    let buddy: Buddy
    let state: PetState
    var size: CGFloat = 44

    @Environment(\.isLuminanceReduced) private var luminanceReduced

    var body: some View {
        let frame = luminanceReduced
            ? BuddyMotion.frame(at: 0, mood: .neutral, conditions: BuddyConditions(luminanceReduced: true))
            : BuddyMotion.still(BuddyMoods.mood(for: state, care: false))
        BuddyDrawing(buddy: buddy, frame: frame, size: size)
            .accessibilityElement()
            .accessibilityLabel(HerLook.buddy(buddy).spokenLabel(state))
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("amikaFace")
    }
}

/// The buddy's picture for a notification: a PNG copy (iOS attaches PNG, JPEG and GIF; the bundle's are WebP), in the
/// temporary folder, for UNNotificationAttachment to move into its store. nil with her own look.
enum BuddyNotificationPicture {
    @MainActor
    static func copy(for look: HerLook = HerLookStore.shared.look) -> URL? {
        #if canImport(UIKit) && !os(watchOS)
        guard let buddy = look.buddy, let image = BuddyPicture.image(buddy, .neutral), let png = image.pngData() else {
            return nil
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("amika-buddy-\(buddy.id)-\(UUID().uuidString)").appendingPathExtension("png")
        return (try? png.write(to: url, options: .atomic)) == nil ? nil : url
        #else
        return nil
        #endif
    }
}

/// The Live Activity's face: the chosen buddy's still, else her drawn face (as it was).
struct HerLookStill: View {
    let state: PetState
    var size: CGFloat = 44

    var body: some View {
        if let buddy = HerLookStore.storedLook().buddy {
            BuddyStill(buddy: buddy, state: state, size: size)
        } else {
            AmikaFace(state: state, size: size, animated: false)
        }
    }
}

/// UI tests only (`-AmikaUITest -AmikaBuddyCPU`): the app's CPU over 10 s with the buddy on screen, as a percentage of
/// one core (getrusage user + system over wall time). Measured on the simulator, not a device: a comparison between
/// the idle animations, not a battery figure. Its label is "buddy cpu <idle> <percent>" once measured.
struct BuddyCPUProbe: View {
    let idle: BuddyIdle
    static let seconds = 10.0
    static let asked = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
        && ProcessInfo.processInfo.arguments.contains("-AmikaBuddyCPU")

    @State private var result = "measuring"

    var body: some View {
        Color.clear
            .accessibilityElement()
            .accessibilityLabel("buddy cpu \(idle.rawValue) \(result)")
            .accessibilityIdentifier("buddyCPU")
            .task(id: idle) { await measure() }
    }

    private func measure() async {
        result = "measuring"
        let clock = ContinuousClock()
        let start = clock.now
        guard let cpuStart = Self.cpuSeconds() else { return }
        try? await Task.sleep(for: .seconds(Self.seconds))
        guard !Task.isCancelled, let cpuEnd = Self.cpuSeconds() else { return }
        let elapsed = clock.now - start
        let wall = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        result = String(format: "%.1f", (cpuEnd - cpuStart) / wall * 100)
    }

    /// User + system CPU time of this process (getrusage), seconds (as AliveLabRunner, which the Mac does not build).
    nonisolated static func cpuSeconds() -> Double? {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else { return nil }
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }
}
