// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// A second look (docs/briefs/buddies.md): the buddy the person chose, drawn wherever her face is (Home and Chat, the
// Watch, the widgets and the Live Activity, the complication, the Mac desk). The rules are AmikaCore's Buddies.swift
// (tested on Linux); this file only loads the pictures and draws a BuddyFrame.
// - HerLookStore: the person's choice, kept in the App Group's defaults so the widgets and the complication read it.
// - BuddyPicture: the bundled pictures (each bundle's Buddies folder, art/buddies.py), decoded once.
// - BuddyCare: the crisis card is up or she is in care (her own care hold, AliveCareSource, plus the app's card).
// - BuddyFace: the alive buddy; BuddyStill: the widgets' and complication's still.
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

    private init() {
        look = HerLook(stored: Self.defaults.string(forKey: HerLook.defaultsKey))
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

    static func clear() {
        images.removeAll()
        missing.removeAll()
    }
}

/// Care for a buddy: her care hold (AliveCareSource: a flagged turn) or the crisis card on screen (the iPhone sets
/// `cardShown`). Read at most once a second through AliveCareSource; the card's reading is cheap.
@MainActor
enum BuddyCare {
    static var cardShown: (@MainActor @Sendable () -> Bool)?

    static var now: Bool { AliveCareSource.now || (cardShown?() ?? false) }
}

/// The alive buddy: breathing squash-and-stretch, a gentle bob, a blink, its mouth with her voice, and its mood from
/// her state. Still under Reduce Motion and Low Power; still, neutral and dimmed in Always On (R-016); caring or
/// neutral and still beside the crisis card.
struct BuddyFace: View {
    let buddy: Buddy
    let state: PetState
    var size: CGFloat = 120

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    /// When `state` last changed (good news is excited first, then happy).
    @State private var stateSince = Date()
    /// Each face blinks on its own schedule.
    @State private var seed = UInt64.random(in: 0...UInt64.max)

    var body: some View {
        let conditions = BuddyConditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced,
                                         lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled, care: BuddyCare.now)
        // Paused when nothing moves; her voice wakes it (VoiceMouth is observed).
        let paused = conditions.still && !VoiceMouth.shared.on
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: paused)) { context in
            BuddyDrawing(buddy: buddy, frame: frame(at: context.date, conditions: conditions), size: size)
        }
        .frame(width: size, height: size)
        .onChange(of: state) { stateSince = Date() }
        .accessibilityElement()
        .accessibilityLabel(HerLook.buddy(buddy).spokenLabel(state))
        .accessibilityValue(Self.testProbe ? "mood \(currentMood(at: Date(), care: conditions.care).rawValue)" : "")
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }

    /// UI tests only (-AmikaUITest): the face's value names its mood, so a test can see the crisis rule hold on screen.
    private static let testProbe = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    private func currentMood(at date: Date, care: Bool) -> BuddyMood {
        // AliveHour: the device's hour, or a UI test's fixed one (-AmikaHour, R-024).
        BuddyMoods.mood(for: state, care: care, hour: AliveHour.now(date), inState: date.timeIntervalSince(stateSince))
    }

    private func frame(at date: Date, conditions: BuddyConditions) -> BuddyFrame {
        let mood = currentMood(at: date, care: conditions.care)
        return BuddyMotion.frame(at: date.timeIntervalSinceReferenceDate, mood: mood, voice: voice(at: date),
                                 conditions: conditions, seed: seed)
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
                    .offset(y: CGFloat(frame.bobY) * size)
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
