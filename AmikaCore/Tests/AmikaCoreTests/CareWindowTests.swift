import Foundation
import Testing
@testable import AmikaCore

// Review-64: what she starts on her own reads the care EPISODE, not the hold (MUST 1), and a touch answer begun
// before care ends when care begins (MUST 2). Each test also shows the old reading would have let her through, so
// the guard bites. Made-up times only (R-024): a fixed reference, never the clock.
@Suite("Care window: the episode holds her greeting, wander, wave and call; a late flag clears a touch")
struct CareWindowTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// A flagged turn, then one turn read clear a minute later.
    private var flaggedThenClear: SpeaksFirstLedger {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: t0)
        ledger.turnEnded(.clear, at: t0.addingTimeInterval(60))
        return ledger
    }

    @Test func oneClearTurnLiftsTheHoldButNotTheEpisode() {
        var ledger = flaggedThenClear
        let inside = t0.addingTimeInterval(600)
        #expect(!ledger.careHold, "the hold lifts on the clear turn: the old reading")
        #expect(AliveConditions.care(ledger: ledger, at: inside), "the episode holds inside the check-in window")
        let after = t0.addingTimeInterval(SpeaksFirstCheckIn.episodeMinimum + 60)
        #expect(AliveConditions.care(ledger: ledger, at: after), "and past it: hours alone never end it (R-27805)")
        // The check-in is due 8 to 32 hours after the flag (their time zone); they answer it, or a day passes.
        #expect(AliveConditions.care(ledger: ledger, at: t0.addingTimeInterval(31 * 3600)), "nothing answered it yet")
        #expect(!AliveConditions.care(ledger: ledger, at: t0.addingTimeInterval(57 * 3600)), "a day unanswered ends it")
        let answered = t0.addingTimeInterval(32 * 3600)
        ledger.turnEnded(.clear, at: answered.addingTimeInterval(-60), source: .typed, saidAt: answered.addingTimeInterval(-60))
        ledger.askedThem(at: answered.addingTimeInterval(-50))
        #expect(AliveConditions.care(ledger: ledger, at: answered), "she asked how they are; no answer yet")
        ledger.turnEnded(.clear, at: answered, source: .typed, saidAt: answered)
        #expect(!AliveConditions.care(ledger: ledger, at: answered.addingTimeInterval(60)), "their words end it")
    }

    @Test func noGreetingInsideTheWindow() {
        let ledger = flaggedThenClear
        let now = t0.addingTimeInterval(600)
        let m = OpenGreetingMoment(now: now, lastTalk: t0.addingTimeInterval(-20 * 3600))
        // The bite: the hold alone would greet her now.
        #expect(OpenGreeting.due(m, careHold: ledger.careHold, busy: false, quiet: false))
        #expect(!OpenGreeting.due(m, careHold: AliveConditions.care(ledger: ledger, at: now), busy: false, quiet: false))
    }

    @Test func noDriveInsideTheWindow() {
        let ledger = flaggedThenClear
        let now = t0.addingTimeInterval(600)
        func inputs(_ care: Bool) -> DriveInputs {
            DriveInputs(now: now, lastTalk: now.addingTimeInterval(-20 * 3600), endedEvent: "made-up film night",
                        hour: 15, careHold: care)
        }
        let drives = Drives()
        #expect(drives.strongest(inputs(ledger.careHold)) != nil, "the hold alone would give her a reason to speak")
        #expect(drives.strongest(inputs(AliveConditions.care(ledger: ledger, at: now))) == nil)
    }

    @Test func noWanderInsideTheWindow() {
        let ledger = flaggedThenClear
        let now = t0.addingTimeInterval(600)
        func walks(care: Bool) -> Bool {
            var wander = HomeWander(seed: 3, start: 0)
            let c = WanderConditions(reduceMotion: false, lowPower: false, hot: false, care: care, busy: false, hour: 14)
            return stride(from: 0.0, through: 1800, by: 0.2).contains { wander.frame(at: $0, conditions: c).x != 0 }
        }
        #expect(walks(care: ledger.careHold), "the hold alone would let her walk")
        #expect(!walks(care: AliveConditions.care(ledger: ledger, at: now)))
    }

    @Test func noWaveOrCallInsideTheWindow() {
        let ledger = flaggedThenClear
        let care = AliveConditions.care(ledger: ledger, at: t0.addingTimeInterval(600))
        #expect(TouchReply(kind: .call, at: 0, care: ledger.careHold, still: false).answer == .callOut, "the hold: she calls")
        #expect(TouchReply(kind: .call, at: 0, care: care, still: false).answer == .calm)
        #expect(TouchReply(kind: .tap, at: 0, care: care, still: false, taps: 1).answer == .calm, "no wave")
        // Her own greeting wave is a cue, and the director acts on no cue in care.
        var director = AliveDirector(seed: 5, start: 0)
        director.clipLengths = [.wave: 2]
        director.cue(.greeting, at: 0)
        let held = AliveConditions(hour: 15, care: care)
        #expect(stride(from: 0.1, through: 3, by: 0.1).allSatisfy { director.frame(at: $0, state: .idle, conditions: held).body.clip == nil })
    }

    @Test func aLateFlagClearsATouchAnswerAlreadyShowing() {
        let frame = TouchReplyTests.base()
        for (kind, taps) in [(TouchKind.tap, 0), (.tap, 1), (.call, 0), (.hold, 0)] {
            let reply = TouchReply(kind: kind, at: 100, care: false, still: false, taps: taps)
            let mid = 100 + TouchReply.rise + 0.1
            // The bite: laid over a care frame, the answer begun before care still changes her.
            #expect(reply.apply(to: frame, at: mid) != frame, "\(reply.answer) shows")
            #expect(reply.kept(care: false))
            #expect(!reply.kept(care: true), "\(reply.answer) ends when care begins")
        }
        // Calm is the one answer care keeps.
        let calm = TouchReply(kind: .tap, at: 100, care: true, still: false)
        #expect(calm.answer == .calm && calm.kept(care: true))
    }

    @Test func noWaveUnderReduceMotionWhileSheTalks() {
        // Review-64 nit: talking under Reduce Motion her frame is not `still` (her mouth follows her voice).
        var director = AliveDirector(start: 0)
        let rm = AliveConditions(reduceMotion: true)
        let talking = director.frame(at: 100, state: .talking, speech: MouthShape(mouth: .i, open: 0.6), conditions: rm)
        #expect(!talking.still && rm.calm)
        let wave = TouchReply(kind: .tap, at: 100, care: false, still: talking.still, taps: 1)
        #expect(wave.answer == .wave)
        let mid = 100 + TouchReply.rise + 0.3
        // The bite: without `calm` her hand would come up and wave.
        #expect(wave.apply(to: talking, at: mid).body.handShapeRight == .wave)
        let held = wave.apply(to: talking, at: mid, calm: true)
        #expect(held.body.handShapeRight != .wave && held.body.handRight == talking.body.handRight)
        let call = TouchReply(kind: .call, at: 100, care: false, still: false)
        #expect(call.apply(to: talking, at: mid, calm: true).body.handShapeRight != .wave)
    }
}
