import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/alive-body.md step 1: her full body (BodyFigure), its skeleton and springs (AliveBody.swift) and the
// life layer AliveDirector now drives (BodyLife). Every hour here is made up and passed in (R-024).
@Suite("Alive body")
struct AliveBodyTests {
    static func run(_ director: inout AliveDirector, from: Double = 0, seconds: Double, fps: Double = 30,
                    state: PetState, conditions: AliveConditions = AliveConditions()) -> [AliveFrame] {
        (0..<Int(seconds * fps)).map { director.frame(at: from + Double($0) / fps, state: state, conditions: conditions) }
    }

    // MARK: skeleton

    @Test func twoBoneReachesATargetInReachWithBothBonesTheirLength() {
        let root = VPoint(0, 0)
        for target in [VPoint(30, 60), VPoint(-40, 20), VPoint(10, -70), VPoint(0, 95)] {
            for sign in [1.0, -1] {
                let r = TwoBone.solve(root: root, target: target, a: 54, b: 50, bendSign: sign)
                #expect(abs((r.end - target).length) < 1e-6)
                #expect(abs((r.joint - root).length - 54) < 1e-6)
                #expect(abs((r.end - r.joint).length - 50) < 1e-6)
            }
        }
    }

    @Test func twoBoneMeetsATargetOutOfReachAtFullStretch() {
        let r = TwoBone.solve(root: VPoint(0, 0), target: VPoint(0, 500), a: 54, b: 50, bendSign: 1)
        #expect(abs(r.end.y - 104) < 1e-3 && abs(r.end.x) < 1e-3)
        #expect(abs(r.joint.x) < 0.05)   // straight
    }

    @Test func twoBoneBendSignPicksTheSide() {
        // Root -> target straight down: +1 bends to the screen left of the line (clockwise from "down" in y-down).
        let plus = TwoBone.solve(root: VPoint(0, 0), target: VPoint(0, 80), a: 54, b: 50, bendSign: 1)
        let minus = TwoBone.solve(root: VPoint(0, 0), target: VPoint(0, 80), a: 54, b: 50, bendSign: -1)
        #expect(plus.joint.x < 0 && minus.joint.x > 0)
    }

    @Test func clothSpringTrailsOvershootsAndSettles() {
        var spring = BodySpring(omega: 6, zeta: 0.3)
        var peak = 0.0
        for _ in 0..<60 { spring.step(toward: 10, dt: 1.0 / 60); peak = max(peak, spring.value) }
        #expect(peak > 10.5)   // it overshoots (underdamped), like a skirt
        for _ in 0..<600 { spring.step(toward: 10, dt: 1.0 / 60) }
        #expect(abs(spring.value - 10) < 0.05)   // and settles
    }

    @Test func springIsTheSameAtAnyFrameRate() {
        var a = BodySpring(omega: 6, zeta: 0.3), b = BodySpring(omega: 6, zeta: 0.3)
        for _ in 0..<60 { a.step(toward: 5, dt: 1.0 / 60) }
        for _ in 0..<15 { b.step(toward: 5, dt: 1.0 / 15) }
        #expect(abs(a.value - b.value) < 0.01)
    }

    // MARK: the life layer

    @Test func sheShiftsHerWeightWithinFifteenSecondsAndTheSkirtFollowsThenSettles() {
        var director = AliveDirector(seed: 7, start: 0)
        let frames = Self.run(&director, seconds: 30, state: .idle)
        let weights = frames.map(\.body.weight)
        #expect(weights.contains { abs($0) > 0.5 })
        #expect(frames.prefix(15 * 30).contains { abs($0.body.weight) > 0.5 })
        #expect(frames.contains { abs($0.body.skirtSwing) > 0.05 })   // the hips moved: the skirt swung
        #expect(frames.allSatisfy { abs($0.body.skirtSwing) <= 10 && abs($0.body.hairSwing) <= 14 })
    }

    @Test func theSameSeedGivesTheSameBody() {
        var a = AliveDirector(seed: 42, start: 0), b = AliveDirector(seed: 42, start: 0)
        #expect(Self.run(&a, seconds: 20, state: .idle).map(\.body) == Self.run(&b, seconds: 20, state: .idle).map(\.body))
    }

    @Test func sheFidgetsWhenIdleButNotWhileTheyAreTalkingToHer() {
        var idle = AliveDirector(seed: 3, start: 0)
        let idleFrames = Self.run(&idle, seconds: 300, state: .idle)
        #expect(idleFrames.contains { $0.body.fidget != nil })
        var listening = AliveDirector(seed: 3, start: 0)
        let heard = Self.run(&listening, seconds: 60, state: .listening)
        #expect(heard.allSatisfy { $0.body.fidget == nil })
        #expect(heard.last.map { $0.body.leanIn > 0.9 } == true)   // she leans in while they speak
    }

    @Test func aMorningBringsOneStretchSoonAfterSheAppears() {
        var director = AliveDirector(seed: 11, start: 0)
        let frames = Self.run(&director, seconds: 6, state: .idle, conditions: AliveConditions(hour: 7.5))
        let stretching = frames.filter { $0.body.fidget == .stretch }
        #expect(!stretching.isEmpty)
        // Both hands go up over her head (above her shoulders) during it.
        #expect(stretching.contains { $0.body.handLeft.y < 100 && $0.body.handRight.y < 100 })
        var afternoon = AliveDirector(seed: 11, start: 0)
        #expect(Self.run(&afternoon, seconds: 6, state: .idle, conditions: AliveConditions(hour: 15)).allSatisfy {
            $0.body.fidget != .stretch
        })
    }

    @Test func lateAtNightSheIsSleepyHeavyLidsAndASlowerBreath() {
        #expect(AliveDirector.breathLength(hour: 2) > AliveDirector.breathLength(hour: 14))
        var night = AliveDirector(seed: 5, start: 0)
        let frames = Self.run(&night, seconds: 10, state: .idle, conditions: AliveConditions(hour: 1.5))
        #expect(frames.allSatisfy { $0.eyeOpenness <= 0.72 + 1e-9 })
        var day = AliveDirector(seed: 5, start: 0)
        #expect(Self.run(&day, seconds: 10, state: .idle, conditions: AliveConditions(hour: 13)).contains { $0.eyeOpenness == 1 })
        // Not while she talks: then she is awake for them.
        var talkingAtNight = AliveDirector(seed: 5, start: 0)
        #expect(Self.run(&talkingAtNight, seconds: 4, state: .talking, conditions: AliveConditions(hour: 1.5))
            .contains { $0.eyeOpenness == 1 })
    }

    @Test func aTouchDrawsHerEyesThenLetsGo() {
        var director = AliveDirector(seed: 9, start: 0)
        _ = Self.run(&director, seconds: 1, state: .idle)
        director.attend(x: 0.9, y: -0.4, at: 1)
        let during = director.frame(at: 1.5, state: .idle)
        #expect(during.gazeX == 0.9 && during.gazeY == -0.4)
        let after = director.frame(at: 1 + BodyLife.attentionTime + 0.5, state: .idle)
        #expect(after.gazeX != 0.9)
    }

    @Test func calmConditionsAndSleepGiveTheBodyAtRest() {
        for conditions in [AliveConditions(reduceMotion: true), AliveConditions(lowPower: true),
                           AliveConditions(luminanceReduced: true)] {
            var director = AliveDirector(seed: 1, start: 0)
            let frames = Self.run(&director, seconds: 20, state: .idle, conditions: conditions)
            // Reduce Motion keeps her breath (MOTION_SPEC), nothing else.
            #expect(frames.allSatisfy { var b = $0.body; if conditions.reduceMotion { b.breath = 0 }; return b == .rest }, "\(conditions)")
        }
        var asleep = AliveDirector(seed: 1, start: 0)
        #expect(Self.run(&asleep, seconds: 20, state: .sleeping, conditions: AliveConditions(hour: 2)).allSatisfy { $0.body == .rest })
    }

    @Test func theRaisedHandStateRaisesHerOwnHand() {
        let raised = PetState.allCases.filter { PetLook.of($0).extra == .raisedHand }
        for state in raised {
            #expect(AliveDirector.still(state).body.handRight.y < 120, "\(state)")
        }
    }

    @Test func theBodyRedrawsAtSixtyAndPausesLikeTheFace() {
        #expect(AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: AliveConditions()) == 1.0 / 60)
        #expect(AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: AliveConditions(reduceMotion: true)) == 1.0 / 15)
        #expect(AliveDirector.bodyFrameInterval(state: .talking, speaking: true, conditions: AliveConditions(lowPower: true)) == 1.0 / 15)
        #expect(AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: AliveConditions(luminanceReduced: true)) == nil)
    }

    // MARK: the drawing

    /// Frames worth checking: every state over 40 s (fidgets, a stretch, weight shifts), at a morning hour.
    static func sampleFrames() -> [AliveFrame] {
        var out: [AliveFrame] = []
        for state in PetState.allCases {
            for seed in [1, 2] as [UInt64] {
                var director = AliveDirector(seed: seed, start: 0)
                out += Self.run(&director, seconds: 40, fps: 10, state: state, conditions: AliveConditions(hour: 7))
            }
            out.append(AliveDirector.still(state))
        }
        return out
    }

    @Test func herHeadIsNeverCutOffAndHerHandsStayInFrame() {
        let frames = Self.sampleFrames()
        for framing in BodyFraming.allCases {
            for f in frames {
                let scene = BodyFigure.scene(f)
                guard let head = scene.bounds(of: "head") else { Issue.record("no head"); return }
                #expect(framing.view.contains(head), "\(framing) \(f.state) head \(head)")
                if framing.showsHands, let hands = scene.bounds(of: "hand") {
                    #expect(framing.view.contains(hands), "\(framing) \(f.state) hands \(hands)")
                }
            }
        }
    }

    @Test func herWholeBodyFitsTheFullFrame() {
        for f in Self.sampleFrames().prefix(400) {
            let scene = BodyFigure.scene(f)
            let all = scene.shapes.compactMap(\.bounds).reduce(nil as VRect?) { $0?.union($1) ?? $1 }
            #expect(all.map { BodyFraming.full.view.contains($0) } == true, "\(f.state) \(String(describing: all))")
        }
    }

    @Test func everyHandShapeIsDrawn() {
        for shape in HandShape.allCases {
            for mirror in [false, true] {
                let hand = BodyFigure.hand(shape, mirror: mirror)
                #expect(!hand.shapes.isEmpty)
                let box = hand.bounds(of: "hand")
                #expect(box.map { $0.width > 8 && $0.width < 30 && $0.height > 10 && $0.height < 30 } == true, "\(shape)")
            }
        }
    }

    @Test func everyPartIsThere() {
        let scene = BodyFigure.scene(AliveDirector.still(.idle))
        for part in ["head", "neck", "torso", "sash", "skirt", "leg.left", "leg.right", "foot.left", "foot.right",
                     "arm.left", "arm.right", "sleeve.left", "sleeve.right", "hand"] {
            #expect(scene.bounds(of: part) != nil, "\(part)")
        }
    }

    @Test func herFaceIsTheBustFacePlacedOnTheNeck() {
        // The head's face ellipse (19, 28, 62, 60 in the bust's space) lands at headOrigin with no motion.
        let scene = BodyFigure.scene(AliveDirector.still(.idle))
        let face = scene.shapes.first { $0.part == "head" && $0.fill == PetPalette.skin }?.bounds
        let o = BodySkeleton.headOrigin
        #expect(face.map { abs($0.x - (19 + o.x)) < 1e-6 && abs($0.y - (28 + o.y)) < 1e-6 && abs($0.width - 62) < 1e-6 } == true)
    }

    @Test func everyStateDrawsOnEveryFramingAsWellFormedSVG() {
        for state in PetState.allCases {
            let scene = BodyFigure.scene(AliveDirector.still(state))
            for framing in BodyFraming.allCases {
                let svg = scene.svg(view: framing.view, width: 200, height: Int(200 / framing.aspect))
                #expect(svg.hasPrefix("<svg ") && svg.hasSuffix("</svg>\n"))
                #expect(!svg.contains("nan") && !svg.contains("inf"))
                #expect(svg.components(separatedBy: "<path ").count - 1 == scene.shapes.count)
            }
        }
    }

    /// The snapshot: her standing at rest (idle, the calm still) against the committed SVG, number by number within a
    /// small tolerance (sin and cos may differ in the last digits between Linux and macOS).
    @Test func restSnapshotMatchesTheCommittedOne() throws {
        let svg = Self.previewSVG()
        if let out = ProcessInfo.processInfo.environment["AMIKA_BODY_PREVIEW"], out.hasPrefix("/") {
            try svg.write(toFile: out, atomically: true, encoding: .utf8)
        }
        let url = try #require(Bundle.module.url(forResource: "alive-body-rest", withExtension: "svg", subdirectory: "Fixtures"))
        let committed = try String(contentsOf: url, encoding: .utf8)
        #expect(Self.sameWithin(svg, committed, tolerance: 0.05))
    }

    /// With AMIKA_BODY_SHEET=<absolute folder>, writes one SVG per arm pose and framing, for a person to look at.
    /// Off in CI; nothing is checked.
    @Test func writesPoseSheetWhenAsked() throws {
        guard let dir = ProcessInfo.processInfo.environment["AMIKA_BODY_SHEET"], dir.hasPrefix("/") else { return }
        for arms in ArmPose.allCases {
            var f = AliveDirector.still(.idle)
            f.body = BodyPose(weight: 1, arms: arms)
            f.body.hipX = BodyLife.hipShift
            f.body.hipDrop = BodyLife.hipDropMax
            f.body.torsoRoll = -BodyLife.torsoLean
            for framing in BodyFraming.allCases {
                let svg = BodyFigure.scene(f).svg(view: framing.view, width: 300, height: Int(300 / framing.aspect),
                                                  background: "#FFF0F5")
                try svg.write(toFile: "\(dir)/\(arms.rawValue)-\(framing.rawValue).svg", atomically: true, encoding: .utf8)
            }
        }
        for shape in HandShape.allCases {
            let svg = BodyFigure.hand(shape, mirror: false).svg(view: VRect(x: -15, y: -5, width: 30, height: 30), width: 120,
                                                                height: 120, background: "#FFF0F5")
            try svg.write(toFile: "\(dir)/hand-\(shape.rawValue).svg", atomically: true, encoding: .utf8)
        }
    }

    static func previewSVG() -> String {
        BodyFigure.scene(AliveDirector.still(.idle)).svg(view: BodyFraming.full.view, width: 480, height: 924,
                                                          background: "#FFF0F5")
    }

    /// Same text, except numbers may differ by `tolerance`.
    static func sameWithin(_ a: String, _ b: String, tolerance: Double) -> Bool {
        func tokens(_ s: String) -> [String] {
            s.split(whereSeparator: { " \n\"=<>/".contains($0) }).map(String.init)
        }
        let ta = tokens(a), tb = tokens(b)
        guard ta.count == tb.count else { return false }
        for (x, y) in zip(ta, tb) where x != y {
            let strip: (String) -> String = { $0.trimmingCharacters(in: CharacterSet(charactersIn: "MLCZ")) }
            guard x.first == y.first, let dx = Double(strip(x)), let dy = Double(strip(y)), abs(dx - dy) <= tolerance else {
                return false
            }
        }
        return true
    }
}

// docs/briefs/alive-body.md, "care turns stay calm": on a flagged turn her body makes no playful move.
@Suite("Alive body care turn")
struct AliveBodyCareTests {
    @Test func aCareTurnShowsNoFidgetStretchWeightShiftOrTouchGlance() {
        for state in [PetState.idle, .happy, .talking, .waitingForYou] {
            var director = AliveDirector(seed: 3, start: 0)
            // A morning hour, so a stretch would come at 1.5 s without care.
            let care = AliveConditions(hour: 7.5, care: true)
            director.attend(x: 1, y: -1, at: 0.5)
            let frames = AliveBodyTests.run(&director, seconds: 60, state: state, conditions: care)
            #expect(frames.allSatisfy { $0.body.fidget == nil }, "\(state)")
            #expect(frames.allSatisfy { $0.body.weight == 0 && $0.body.hipX == 0 }, "\(state)")
            // Her hands stay where the state's still has them (the waiting state's raised hand is its look, not play).
            let still = BodyPose.still(state)
            #expect(frames.allSatisfy { $0.body.handLeft == still.handLeft && $0.body.handRight == still.handRight }, "\(state)")
            #expect(frames.allSatisfy { !($0.gazeX == 1 && $0.gazeY == -1) }, "\(state)")
            // Still alive: she breathes.
            #expect(frames.contains { $0.body.breath > 0.5 }, "\(state)")
        }
    }
}
