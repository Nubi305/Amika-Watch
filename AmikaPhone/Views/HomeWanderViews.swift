// She wanders Home (docs/briefs/alive-phone.md, step 1; D-27810). Home is her space: every so often she walks to one
// side of her band, stops and looks around, and walks back. Where she is and whether she steps is HomeWander's
// (AmikaCore, tested on Linux); this file reads the conditions, moves her and hands the walk to her body
// (EnvironmentValues.homeWalk: the pack's walk clip loops, mirrored to the left, or the pack's body steps).
import SwiftUI
import AmikaCore

/// Whether she wanders. UI tests hold her at home unless they pass `-AmikaWander`: the layout tests measure her at
/// rest. DEBUG seams for the tests: `-AmikaUITestReduceMotion` and `-AmikaUITestLowPower` stand in for the system
/// switches (a launch argument cannot turn those on in a simulator), `-AmikaUITestHot` for a hot phone.
@MainActor
enum HomeWanderSwitch {
    static let enabled: Bool = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-AmikaWander") { return true }
        return !args.contains("-AmikaUITest")
    }()

    static func conditions(reduceMotion: Bool, state: PetState) -> WanderConditions {
        var c = WanderConditions(reduceMotion: reduceMotion || HerLookSource.stillOnly,  // Safe Mode's still never walks
                                 lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                 hot: [.serious, .critical].contains(ProcessInfo.processInfo.thermalState),
                                 care: AliveCareSource.now,
                                 busy: [.listening, .thinking, .talking].contains(state) || VoiceMouth.shared.speaking,
                                 hour: AliveHour.now())
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-AmikaUITestReduceMotion") { c.reduceMotion = true }
        if args.contains("-AmikaUITestLowPower") { c.lowPower = true }
        if args.contains("-AmikaUITestHot") { c.hot = true }
        #endif
        return c
    }
}

/// Holds her wander across frames (a class, so a frame's step does not invalidate the view).
@MainActor
final class HomeWanderBox {
    var wander = HomeWander(seed: UInt64.random(in: 0...UInt64.max), start: Date().timeIntervalSinceReferenceDate)
    private var touchSeen = AliveCue.touchSerial

    /// Where she is now. A long press on her, or her call for attention, calls her home first (TouchReply: she comes close).
    func frame(at date: Date, conditions: WanderConditions) -> WanderFrame {
        let t = date.timeIntervalSinceReferenceDate
        if touchSeen != AliveCue.touchSerial {
            touchSeen = AliveCue.touchSerial
            // A long press, or her call for attention (PhoneAttention): she walks home, to the front.
            if AliveCue.touchKind != .tap, date.timeIntervalSince(AliveCue.touchDate) < 1 { wander.callHome(at: t) }
        }
        return wander.frame(at: t, conditions: conditions)
    }
}

/// Moves her figure along her band: `lane` points either side of home. A lane under 8 points (her figure fills the
/// width, or her words sit beside her) keeps her home, and so does a look that cannot walk (HerLookSource.walks).
struct HomeWanderModifier: ViewModifier {
    let lane: CGFloat
    let state: PetState
    @State private var box = HomeWanderBox()
    /// She is home (HomeWander.frameInterval): the band is asked once a second, not 30 times.
    @State private var settled = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if HomeWanderSwitch.enabled, lane >= 8, HerLookSource.walks {
            TimelineView(.animation(minimumInterval: settled ? HomeWander.frameInterval(.home) : 1.0 / 30)) { context in
                let conditions = HomeWanderSwitch.conditions(reduceMotion: reduceMotion, state: state)
                let walk = box.frame(at: context.date, conditions: conditions)
                // UI tests read where she is in her walk (HomeWanderUITests), from the band's corner: outside her
                // figure, so a picture of her never holds it. VoiceOver hears her state as before.
                ZStack(alignment: .topLeading) {
                    content
                        .environment(\.homeWalk, walk)
                        .offset(x: CGFloat(walk.x) * lane)
                    HomeWanderProbe(walk: walk, touch: HomeWanderProbe.touchLine, voice: HomeWanderProbe.voiceLine)
                }
                .onChange(of: walk.phase == .idle, initial: true) { _, idle in settled = idle }
            }
        } else {
            content
        }
    }
}

/// DEBUG, UI tests only: her wander phase as an element's value. Nothing in Release.
private struct HomeWanderProbe: View {
    let walk: WanderFrame
    /// Her last answer to a touch, read each tick and passed in: a static read inside `body` is skipped while `walk`
    /// stays the same (in care she is held home, so it always does: Compile 50782303153 read "none 0" there).
    let touch: String
    /// Whether her body follows her voice (AliveVoiceProbe), read the same way.
    let voice: String

    static var voiceLine: String {
        #if DEBUG
        AliveVoiceProbe.line
        #else
        ""
        #endif
    }

    static var touchLine: String {
        #if DEBUG
        "\(AliveTouchProbe.last) \(AliveTouchProbe.count)"
        #else
        ""
        #endif
    }

    var body: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-AmikaWander") {
            VStack(alignment: .leading) {
                Text("\(walk.phase.rawValue) \(String(format: "%.2f", walk.x))")
                    .accessibilityIdentifier("homeWanderProbe")
                // Her last answer to a touch, and how many she has made (TouchReply, HomeTouchUITests).
                Text(touch)
                    .accessibilityIdentifier("homeTouchProbe")
                // Her body on her words (VoiceBodyUITests).
                Text(voice)
                    .accessibilityIdentifier("homeVoiceProbe")
            }
            .font(.caption2)
        }
        #endif
    }
}

extension View {
    func homeWander(lane: CGFloat, state: PetState) -> some View {
        modifier(HomeWanderModifier(lane: lane, state: state))
    }
}
