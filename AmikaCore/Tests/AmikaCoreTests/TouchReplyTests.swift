import Foundation
import Testing
@testable import AmikaCore

/// She answers touch (docs/briefs/alive-phone.md, step 4): a tap smiles or waves, a long press brings her close, a tap
/// in care is calm, a calm still drops the moves, and her voice keeps her mouth. Made-up times only (R-024).
@Suite struct TouchReplyTests {
    /// A frame from her director, at rest (idle), `still` as Reduce Motion makes it.
    static func base(state: PetState = .idle, still: Bool = false, at t: TimeInterval = 100) -> AliveFrame {
        var director = AliveDirector(start: 0)
        return director.frame(at: t, state: state, conditions: AliveConditions(reduceMotion: still))
    }

    @Test func tapsTakeTurnsSmileThenWave() {
        #expect(TouchReply(kind: .tap, at: 0, care: false, still: false, taps: 0).answer == .smile)
        #expect(TouchReply(kind: .tap, at: 0, care: false, still: false, taps: 1).answer == .wave)
        #expect(TouchReply(kind: .tap, at: 0, care: false, still: false, taps: 2).answer == .smile)
        #expect(TouchReply(kind: .hold, at: 0, care: false, still: false).answer == .comeClose)
    }

    @Test func careMakesEveryTouchCalm() {
        for kind in [TouchKind.tap, .hold] {
            for taps in 0..<3 {
                #expect(TouchReply(kind: kind, at: 0, care: true, still: false, taps: taps).answer == .calm)
            }
        }
    }

    @Test func aCalmTouchOnlyBringsHerEyesToThem() {
        let frame = Self.base()
        let reply = TouchReply(kind: .tap, at: 100, care: true, still: false)
        let out = reply.apply(to: frame, at: 100.8)
        #expect(out.mouth == frame.mouth)
        #expect(out.scale == frame.scale)
        #expect(out.body == frame.body)
        #expect(abs(out.gazeX) < 1e-9 && abs(out.gazeY) < 1e-9)
    }

    @Test func aTapSmilesAndLooksUpThenFadesWithinItsLength() {
        let frame = Self.base()
        let reply = TouchReply(kind: .tap, at: 100, care: false, still: false, taps: 0)
        let mid = reply.apply(to: frame, at: 100.9)
        #expect(mid.mouth == .smile)
        #expect(abs(mid.gazeY - TouchReply.lookUp) < 1e-9)
        #expect(mid.body == frame.body, "a smile moves no hand")
        #expect(reply.strength(at: 99.9) == 0)
        #expect(reply.strength(at: 100 + TouchReply.tapLength) == 0)
        #expect(reply.done(at: 100 + TouchReply.tapLength))
        #expect(reply.apply(to: frame, at: 102) == frame)
    }

    @Test func aWaveRaisesHerRightHandAndSwingsIt() {
        let frame = Self.base()
        let reply = TouchReply(kind: .tap, at: 100, care: false, still: false, taps: 1)
        let raise = ArmPose.raise.targets.right
        var xs: [Double] = []
        for i in 0..<20 {
            let out = reply.apply(to: frame, at: 100.4 + Double(i) * 0.05)
            #expect(abs(out.body.handRight.y - raise.y) < 1, "hand at \(out.body.handRight)")
            #expect(out.body.handShapeRight == .wave)
            xs.append(out.body.handRight.x)
        }
        #expect((xs.max() ?? 0) - (xs.min() ?? 0) > TouchReply.waveSwing, "the hand swings: \(xs)")
    }

    @Test func aCalmStillTurnsTheWaveIntoASmileAndHalvesComingClose() {
        #expect(TouchReply(kind: .tap, at: 0, care: false, still: true, taps: 1).answer == .smile)
        let still = Self.base(still: true)
        #expect(still.still)
        let hold = TouchReply(kind: .hold, at: 100, care: false, still: true)
        let out = hold.apply(to: still, at: 101)
        #expect(abs(out.scale / still.scale - (1 + TouchReply.closeScale / 2)) < 1e-9)
    }

    @Test func aHoldComesCloseWhileHeldAndEasesBackAfterLetGo() {
        let frame = Self.base()
        var hold = TouchReply(kind: .hold, at: 100, care: false, still: false)
        for t in stride(from: 100.5, through: 130, by: 2.5) {
            let out = hold.apply(to: frame, at: t)
            #expect(abs(out.scale / frame.scale - (1 + TouchReply.closeScale)) < 1e-9, "held at \(t)")
            #expect(out.body.leanIn == 1)
            #expect(out.mouth == .smile)
            #expect(!hold.done(at: t))
        }
        hold.letGo(at: 131)
        #expect(hold.strength(at: 131 + TouchReply.release / 2) > 0)
        #expect(hold.done(at: 131 + TouchReply.release))
        #expect(hold.apply(to: frame, at: 131 + TouchReply.release) == frame)
    }

    @Test func herVoiceKeepsHerMouthWhileSheTalks() {
        let frame = Self.base(state: .talking)
        let out = TouchReply(kind: .tap, at: 100, care: false, still: false).apply(to: frame, at: 100.9)
        #expect(out.mouth == frame.mouth)
        #expect(out.mouthOpen == frame.mouthOpen)
    }

    @Test func aPlayedClipKeepsItsHands() {
        var frame = Self.base()
        frame.body.clip = ClipNow(name: .wave, elapsed: 0.5)
        let out = TouchReply(kind: .tap, at: 100, care: false, still: false, taps: 1).apply(to: frame, at: 100.9)
        #expect(out.body.handRight == frame.body.handRight)
    }

    @Test func aLongPressCallsHerHomeAndHoldsTheNextWalk() {
        for seed in UInt64(0)..<30 {
            var w = HomeWander(seed: seed, start: 0)
            var t = 0.0
            var frame = WanderFrame.home
            while t < 30, frame.phase != .out || abs(frame.x) < 0.3 {
                frame = w.frame(at: t, conditions: WanderConditions())
                t += 1.0 / 30
            }
            #expect(frame.phase == .out, "seed \(seed): never walked out")
            let pressed = t
            w.callHome(at: pressed)
            frame = w.frame(at: t, conditions: WanderConditions())
            #expect(frame.phase == .back, "seed \(seed): \(frame.phase)")
            while t < pressed + 8, frame.phase != .idle {
                t += 1.0 / 30
                frame = w.frame(at: t, conditions: WanderConditions())
            }
            #expect(frame.phase == .idle && frame.x == 0, "seed \(seed): not home by \(t)")
            let home = t
            while t < pressed + 8 {
                t += 1.0 / 30
                #expect(!w.frame(at: t, conditions: WanderConditions()).walking, "seed \(seed): walked at \(t), home at \(home)")
            }
        }
    }

    @Test func aCalledWalkHomeFinishesWhileSheIsBusy() {
        for seed in UInt64(0)..<30 {
            var w = HomeWander(seed: seed, start: 0)
            var t = 0.0
            var frame = WanderFrame.home
            while t < 30, frame.phase != .out || abs(frame.x) < 0.3 {
                frame = w.frame(at: t, conditions: WanderConditions())
                t += 1.0 / 30
            }
            w.callHome(at: t)
            let pressed = t
            let busy = WanderConditions(busy: true)
            while t < pressed + 8, frame.phase != .idle {
                t += 1.0 / 30
                frame = w.frame(at: t, conditions: busy)
            }
            #expect(frame.phase == .idle && frame.x == 0, "seed \(seed): not home while busy by \(t)")
            // Home, and still busy: an uncalled walk does not start.
            for _ in 0..<300 {
                t += 1.0 / 30
                #expect(!w.frame(at: t, conditions: busy).walking, "seed \(seed)")
            }
        }
    }

    @Test func aCallComesCloseWavesAndSmilesForItsLength() {
        let frame = Self.base()
        let call = TouchReply(kind: .call, at: 100, care: false, still: false)
        #expect(call.answer == .callOut)
        let raise = ArmPose.raise.targets.right
        for t in stride(from: 100.6, to: 100 + TouchReply.callLength - TouchReply.release, by: 0.4) {
            let out = call.apply(to: frame, at: t)
            #expect(abs(out.scale / frame.scale - (1 + TouchReply.closeScale)) < 1e-9, "close at \(t)")
            #expect(out.body.handShapeRight == .wave && abs(out.body.handRight.y - raise.y) < 1, "waves at \(t)")
            #expect(out.mouth == .smile)
            #expect(abs(out.gazeX) < 1e-9 && abs(out.gazeY) < 1e-9, "eyes on them at \(t)")
        }
        #expect(call.done(at: 100 + TouchReply.callLength))
        #expect(call.apply(to: frame, at: 100 + TouchReply.callLength) == frame)
    }

    @Test func aCallInCareIsCalmAndACalmStillDropsTheWave() {
        #expect(TouchReply(kind: .call, at: 0, care: true, still: false).answer == .calm)
        let still = Self.base(still: true)
        let out = TouchReply(kind: .call, at: 100, care: false, still: true).apply(to: still, at: 101)
        #expect(out.body.handRight == still.body.handRight, "no wave on a calm still")
        #expect(abs(out.scale / still.scale - (1 + TouchReply.closeScale / 2)) < 1e-9)
        #expect(out.mouth == .smile)
    }

    @Test func onlyHerSpokenLinesAndRemindersCallForAttention() {
        #expect(AttentionCall.calls(identifier: SpeaksFirstPlan.identifierPrefix + "x", thread: ""))
        #expect(AttentionCall.calls(identifier: ReminderPlan.prefix + "x", thread: ""))
        #expect(AttentionCall.calls(identifier: "other", thread: ReminderPlan.threadIdentifier))
        #expect(!AttentionCall.calls(identifier: AlertNotificationContent.identifierPrefix + "x", thread: ""))
        #expect(!AttentionCall.calls(identifier: EveningSummaryPlan.identifier, thread: ""))
        for id in BedtimeNotice.allIdentifiers { #expect(!AttentionCall.calls(identifier: id, thread: "")) }
    }
}

// Steal sweep #17: where she is touched, and how well she knows them. Made-up day keys (R-024).
@Suite("Touch by area, warmed by familiarity")
struct TouchAreaTests {
    @Test func theAreaComesFromWhereOnHer() {
        #expect(TouchArea.at(x: 0, y: -0.95, fullBody: false) == .head)
        #expect(TouchArea.at(x: 0, y: -0.5, fullBody: false) == .face)
        #expect(TouchArea.at(x: 0, y: 0, fullBody: false) == .body)   // her middle: the turns as before
        #expect(TouchArea.at(x: 0, y: -0.9, fullBody: true) == .head)
        #expect(TouchArea.at(x: 0.1, y: -0.75, fullBody: true) == .face)
        #expect(TouchArea.at(x: 0.6, y: 0, fullBody: true) == .hand)
        #expect(TouchArea.at(x: 0, y: 0, fullBody: true) == .body)
    }

    @Test func aHeadPatIsShyUntilSheKnowsThemThenHappy() {
        let frame = TouchReplyTests.base()
        let shy = TouchReply(kind: .tap, at: 100, care: false, still: false, area: .head, knows: false)
        #expect(shy.answer == .shy)
        var plain = frame
        plain.blush = false
        let drawn = shy.apply(to: plain, at: 100.6)
        #expect(drawn.blush && drawn.gazeX > 0.3)
        let pat = TouchReply(kind: .tap, at: 100, care: false, still: false, area: .head, knows: true)
        #expect(pat.answer == .pat)
        #expect(pat.apply(to: frame, at: 100.6).eyes == .happyClosed)
    }

    @Test func herHandWavesAndHerFaceIsShy() {
        #expect(TouchReply(kind: .tap, at: 0, care: false, still: false, area: .hand).answer == .wave)
        #expect(TouchReply(kind: .tap, at: 0, care: false, still: true, area: .hand).answer == .smile)
        #expect(TouchReply(kind: .tap, at: 0, care: false, still: false, area: .face, knows: true).answer == .shy)
    }

    @Test func careIsCalmWhereverSheIsTouched() {
        let frame = TouchReplyTests.base()
        for area in TouchArea.allCases {
            let reply = TouchReply(kind: .tap, at: 100, care: true, still: false, area: area, knows: true)
            #expect(reply.answer == .calm)
            let drawn = reply.apply(to: frame, at: 100.6)
            #expect(drawn.blush == frame.blush && drawn.eyes == frame.eyes && drawn.mouth == frame.mouth)
        }
    }

    @Test func familiarityGrowsSlowlyAndNeverCools() {
        var f = TouchFamiliarity()
        for _ in 0..<50 { f.touched(dayKey: "2001-02-03") }
        #expect(f.count == TouchFamiliarity.perDay && !f.knows)   // a burst is not familiarity
        f.touched(dayKey: "2001-02-04")
        f.touched(dayKey: "2001-02-04")
        #expect(f.count == TouchFamiliarity.perDay + 2 && f.knows)
        f.touched(dayKey: "2001-09-30")   // months away: still known
        #expect(f.knows)
    }
}
