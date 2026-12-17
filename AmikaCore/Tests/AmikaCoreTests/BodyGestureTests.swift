import Foundation
import Testing
@testable import AmikaCore

/// Her gestures as drawn key poses and her contrapposto weight shifts (alive-body step 5; docs/research/POSE_RULES.md).
/// Made-up clips only (BodyRigFramesTests.manifest); no art.
@Suite("Body gestures and contrapposto")
struct BodyGestureTests {
    static func run(_ state: PetState, seconds: Double, seed: UInt64 = 5, care: Bool = false) -> [AliveFrame] {
        var director = AliveDirector(seed: seed, start: 0)
        return AliveBodyTests.run(&director, seconds: seconds, state: state,
                                  conditions: AliveConditions(hour: 15, care: care))
    }

    // MARK: contrapposto

    @Test func herHipRisesOnTheWeightLegAndHerShouldersTiltTheOtherWay() {
        let frames = Self.run(.idle, seconds: 40)
        var checked = 0
        for f in frames where abs(f.body.weight) > 0.4 {
            let j = BodyJoints.posed(f)
            let side = f.body.weight > 0 ? 1.0 : -1   // 1: weight on her screen-right leg
            // y down: the weight side's hip is higher (smaller y), its shoulder lower (larger y).
            #expect((j.hipRight.y - j.hipLeft.y) * side < 0)
            #expect((j.shoulderRight.y - j.shoulderLeft.y) * side > 0)
            // The relaxed knee bends: it sits further off the hip-to-ankle line than the weight knee.
            func bend(_ hip: VPoint, _ knee: VPoint, _ ankle: VPoint) -> Double { abs((knee - hip.mix(ankle, 0.5)).x) }
            let left = bend(j.hipLeft, j.kneeLeft, j.ankleLeft), right = bend(j.hipRight, j.kneeRight, j.ankleRight)
            #expect((side > 0 ? left : right) > (side > 0 ? right : left))
            checked += 1
        }
        #expect(checked > 300)
    }

    @Test func herWeightMovesEveryFewSecondsNeverSymmetric() {
        let frames = Self.run(.working, seconds: 60)   // no fidget or gesture holds the weight here
        let w = frames.map(\.body.weight)
        // Leg to leg many times a minute (every 2 to 4 s, mostly to the other leg).
        var crossings = 0
        for i in 1..<w.count where (w[i - 1] < 0) != (w[i] < 0) { crossings += 1 }
        #expect(crossings >= 8 && crossings <= 30)
        // Never back to both feet: after the first shift, hardly a frame near the middle (only passing through).
        let afterStart = w.dropFirst(4 * 30)
        #expect(Double(afterStart.filter { abs($0) < 0.1 }.count) / Double(afterStart.count) < 0.15)
        // Not a metronome: the deepest share on each leg differs from one shift to the next.
        var peaks: [Double] = []
        var current = 0.0
        for x in w { if (x < 0) != (current < 0), current != 0 { peaks.append(abs(current)); current = 0 }; if abs(x) > abs(current) { current = x } }
        #expect(Set(peaks.map { ($0 * 100).rounded() }).count >= peaks.count / 2)
    }

    // MARK: gestures

    @Test func sheGesturesFromHerMoodAndTalk() {
        for (state, expected) in [(PetState.idle, BodyGesture.pool(for: .idle)), (.talking, BodyGesture.pool(for: .talking)),
                                  (.happy, BodyGesture.pool(for: .happy))] {
            let seen = Set(Self.run(state, seconds: 120).compactMap(\.body.gesture?.gesture))
            #expect(!seen.isEmpty && seen.isSubset(of: Set(expected)), "\(state)")
        }
        for state in [PetState.waitingForYou, .working, .sleeping] {
            #expect(Self.run(state, seconds: 60).allSatisfy { $0.body.gesture == nil }, "\(state)")
        }
        for state in [PetState.idle, .talking, .happy] {
            #expect(Self.run(state, seconds: 60, care: true).allSatisfy { $0.body.gesture == nil }, "care \(state)")
        }
    }

    @Test func aNewMoodBringsAGestureSoon() {
        var director = AliveDirector(seed: 9, start: 0)
        _ = AliveBodyTests.run(&director, seconds: 2, state: .working)
        let happy = AliveBodyTests.run(&director, from: 2, seconds: 3, state: .happy)
        let first = happy.firstIndex { $0.body.gesture != nil }
        #expect(first != nil && first! <= 45)   // within 1.5 s at 30 fps
    }

    @Test func everyGestureRidesAWeightShiftAndHerHandsGetThere() {
        var seen = 0
        for seed in [1, 2, 3, 4] as [UInt64] {
            let frames = Self.run(.idle, seconds: 90, seed: seed)
            for (i, f) in frames.enumerated() {
                guard let g = f.body.gesture, abs(g.elapsed - g.duration / 2) < 1.0 / 60 else { continue }
                seen += 1
                let start = i - Int((g.elapsed * 30).rounded())
                let late = frames[start + Int(g.duration * 30 * 0.9)]
                // It starts a shift: by the end her weight is well on one leg, the gesture's own when it has one,
                // and no other shift comes while she holds it (the same leg from half way to the end).
                #expect(abs(late.body.weight) > 0.3)
                if let side = g.gesture.weightSide { #expect(late.body.weight * side > 0) }
                #expect((late.body.weight < 0) == (f.body.weight < 0) || abs(f.body.weight) < 0.3)
                // Her hands are (nearly) at the gesture's targets half way (the wave swings about its own).
                let t = g.gesture.targets
                let slack = g.gesture == .wave ? 8.0 : 3
                #expect((f.body.handLeft - t.left).length < slack && (f.body.handRight - t.right).length < slack)
            }
        }
        #expect(seen >= 4)
    }

    // MARK: clips

    static func clip(_ name: String) throws -> AliveManifest.GestureClip {
        try #require(try BodyRigFramesTests.manifest().gestures?.first { $0.name == name })
    }

    @Test func aClipPlaysForwardHoldsAndPlaysBackOut() throws {
        let c = try Self.clip("hip_right")   // holds 2, 3, 2, 3; fades 4 and 4
        let d = 3.4, fps = 24.0
        func at(_ frame: Int) -> (frame: Int, opacity: Double)? { c.play(elapsed: (Double(frame) + 0.5) / fps, duration: d) }
        #expect(at(0)?.frame == 0 && at(0)?.opacity == 0.25)
        #expect(at(1)?.frame == 0 && at(2)?.frame == 1 && at(4)?.frame == 1 && at(5)?.frame == 2 && at(7)?.frame == 3)
        #expect(at(3)?.opacity == 1)
        #expect(at(40)?.frame == 3 && at(40)?.opacity == 1)                // held
        let total = Int(d * fps)
        #expect(at(total - 1)?.frame == 0 && at(total - 1)?.opacity == 0.25)   // back out, fading
        #expect(at(total - 6)?.frame == 2)
        #expect(at(total) == nil && c.play(elapsed: -0.1, duration: d) == nil)
        // A gesture shorter than the clip turns around in the middle.
        #expect(c.play(elapsed: 4.5 / fps, duration: 10 / fps)?.frame == 1)
    }

    @Test func aWaveLoopsWhileHeld() throws {
        let c = try Self.clip("wave")   // holds 2, 2, 3, 3, 2; loop from drawing 2
        var shown: [Int] = []
        for f in 12..<40 { shown.append(c.play(elapsed: (Double(f) + 0.5) / 24, duration: 2.2)!.frame) }
        #expect(Set(shown) == [2, 3, 4])
        #expect(shown.lastIndex(of: 2)! > shown.firstIndex(of: 4)!)   // after the last drawing, the loop again
    }

    @Test func aPlayingClipTakesThePlaceOfThatArmAndRidesTheTorso() throws {
        let m = try BodyRigFramesTests.manifest()
        var f = AliveDirector.still(.idle)
        f.body.torsoRoll = 1.6
        f.body.hipX = 4
        f.body.gesture = GestureNow(gesture: .hipRight, elapsed: 1.0, duration: 3.4)
        let list = try #require(m.bodyDrawList(for: f))
        let files = list.map(\.file)
        let clipAt = try #require(files.firstIndex(of: "g_hip_4.png"))
        #expect(files[clipAt - 1] == "arm_right.png")                       // right after the arm it replaces
        #expect(list[clipAt].transform == list[files.firstIndex(of: "torso.png")!].transform)
        #expect(list[clipAt].opacity == 1 && list[clipAt - 1].opacity == 0)
        #expect(list[clipAt].rect.width == 0)                               // no size given: the image's own
        #expect(list.first { $0.file == "upper_arm_left.png" }?.opacity == 1)
        // Fading in: the arm and the drawing cross.
        f.body.gesture?.elapsed = 1.5 / 24
        let early = try #require(m.bodyDrawList(for: f))
        let arm = try #require(early.first { $0.file == "arm_right.png" })
        let drawing = try #require(early.first { $0.file == "g_hip_1.png" })
        #expect(abs(arm.opacity + drawing.opacity - 1) < 1e-12 && drawing.opacity == 0.5)
        // Both hands: both arms give way; the drawing goes after the last of them.
        f.body.gesture = GestureNow(gesture: .hips, elapsed: 1.9, duration: 3.8)
        let both = try #require(m.bodyDrawList(for: f))
        for file in ["upper_arm_left.png", "forearm_left.png", "hand_left.png", "arm_right.png"] {
            #expect(both.first { $0.file == file }?.opacity == 0)
        }
        // No clip for a gesture: the arms stay, nothing is added.
        f.body.gesture = GestureNow(gesture: .chin, elapsed: 1, duration: 3.6)
        let none = try #require(m.bodyDrawList(for: f))
        #expect(none.allSatisfy { $0.opacity == 1 && !$0.file.hasPrefix("g_") })
    }

    @Test func badClipsAreRefused() throws {
        func manifest(_ gestures: String) -> String {
            """
            {"schema": "amika-alive/1", "canvas": {"width": 600, "height": 1000}, "base": "base.png",
             "layers": {"eyes": {"default": "open", "states": {"open": {"file": null}, "closed": {"file": "c.png", "x": 1, "y": 1, "width": 2, "height": 2}}},
                        "mouth": {"default": "closed", "states": {"closed": {"file": null}, "a": {"file": "a.png", "x": 1, "y": 1, "width": 2, "height": 2}}}},
             "gestures": \(gestures)}
            """
        }
        let good = #"[{"name": "wave", "side": "right", "frames": [{"file": "w.png", "x": 10, "y": 10, "hold": 2}]}]"#
        #expect(throws: Never.self) { try AliveManifest.decode(Data(manifest(good).utf8)) }
        for bad in [
            #"[{"name": "dance", "side": "right", "frames": [{"file": "w.png", "x": 10, "y": 10, "hold": 2}]}]"#,
            #"[{"name": "wave", "side": "middle", "frames": [{"file": "w.png", "x": 10, "y": 10, "hold": 2}]}]"#,
            #"[{"name": "wave", "side": "right", "frames": []}]"#,
            #"[{"name": "wave", "side": "right", "frames": [{"file": "w.png", "x": 10, "y": 10, "hold": 9}]}]"#,
            #"[{"name": "wave", "side": "right", "frames": [{"file": "w.png", "x": 900, "y": 10, "hold": 2}]}]"#,
            #"[{"name": "wave", "side": "right", "loop_from": 3, "frames": [{"file": "w.png", "x": 10, "y": 10, "hold": 2}]}]"#,
            "[\(good.dropFirst().dropLast()), \(good.dropFirst().dropLast())]",
        ] {
            #expect(throws: AliveManifest.Problem.self, "\(bad)") { try AliveManifest.decode(Data(manifest(bad).utf8)) }
        }
    }
}
