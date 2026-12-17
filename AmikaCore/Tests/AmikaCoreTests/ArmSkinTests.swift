import Foundation
import Testing
@testable import AmikaCore

/// Her skinned arms (ArmSkin.swift, alive-body step 4) on a made-up arm: a capsule along shoulder → elbow → wrist with
/// a round hand. No art. art/test_bodyrig.py reads Fixtures/arm-skin.json, written from the same arm, for parity.
@Suite("Skinned arms")
struct ArmSkinTests {
    static let arm = ArmSkin(side: .left, shoulder: VPoint(172, 284), elbow: VPoint(156, 390), wrist: VPoint(152, 490))
    /// The torso this frame: a small lean and a shift, as the drawn upper body moves.
    static let torso = VTransform.rotation(3, about: VPoint(170, 430)).then(.translation(2, -3))

    static func opaque(_ p: VPoint) -> Bool { edge(p) <= 16 }

    /// How far outside the arm's outline a point is (negative inside).
    static func edge(_ p: VPoint) -> Double {
        func segment(_ a: VPoint, _ b: VPoint) -> Double {
            let d = b - a
            let t = min(1, max(0, ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / (d.x * d.x + d.y * d.y)))
            return (p - (a + d * t)).length
        }
        let a = arm
        return min(segment(a.shoulder, a.elbow), segment(a.elbow, a.wrist), (p - a.wrist).length - 6)
    }

    static let painted: [VPoint] = stride(from: 130.0, to: 200, by: 4).flatMap { x in
        stride(from: 270.0, to: 500, by: 4).map { VPoint(x, $0) }
    }.filter { edge($0) <= 15.5 }   // inside the outline: a pixel on it may round either way

    static let shoulderGrid = Array(stride(from: -45.0, through: 20, by: 5))
    static let elbowGrid = Array(stride(from: 0.0, through: 100, by: 10))

    @Test func weightsSumToOneAndFollowTheArm() {
        let a = Self.arm
        #expect(a.weights(a.shoulder).torso == 1)
        let mid = a.weights(a.shoulder.mix(a.elbow, 0.45))
        #expect(mid.upper == 1)
        #expect(a.weights(a.wrist).forearm == 1)
        for p in Self.painted {
            let w = a.weights(p)
            #expect(abs(w.torso + w.upper + w.forearm - 1) < 1e-12 && min(w.torso, w.upper, w.forearm) >= 0)
        }
    }

    @Test func zeroIsExactlyThePainting() {
        let bones = Self.arm.bones(torso: .identity, shoulderDeg: 0, elbowDeg: 0)
        for p in Self.painted {
            #expect((Self.arm.forward(p, bones) - p).length < 1e-9)
            #expect((Self.arm.inverse(p, bones, opaque: Self.opaque)! - p).length < 1e-9)
        }
    }

    @Test func everyPaintedPixelIsFoundAcrossTheAngleRange() {
        var worst = 0.0, missed = 0, total = 0
        for s in Self.shoulderGrid {
            for e in Self.elbowGrid {
                let bones = Self.arm.bones(torso: Self.torso, shoulderDeg: s, elbowDeg: e)
                for p in Self.painted {
                    let q = Self.arm.forward(p, bones)
                    total += 1
                    guard let found = Self.arm.inverse(q, bones, opaque: Self.opaque) else { missed += 1; continue }
                    worst = max(worst, (Self.arm.forward(found, bones) - q).length)
                }
            }
        }
        #expect(missed == 0, "\(missed) of \(total) not found")
        #expect(worst < ArmSkin.tolerance)
    }

    @Test func handOnHipBendsTheRightWay() {
        // Her screen-left arm: a negative shoulder lifts the elbow out to her side (screen left), a positive elbow
        // brings the hand back in.
        let a = Self.arm
        let bones = a.bones(torso: .identity, shoulderDeg: -38, elbowDeg: 80)
        let elbow = bones.upper.apply(a.elbow), hand = bones.forearm.apply(a.wrist)
        #expect(elbow.x < a.elbow.x - 40)
        #expect(hand.x > elbow.x + 40)
        let mirrored = ArmSkin(side: .right, shoulder: VPoint(340 - 172, 284), elbow: VPoint(340 - 156, 390),
                               wrist: VPoint(340 - 152, 490))
        let m = mirrored.bones(torso: .identity, shoulderDeg: -38, elbowDeg: 80)
        let me = m.upper.apply(mirrored.elbow)
        #expect(abs(me.x - (340 - elbow.x)) < 1e-9 && abs(me.y - elbow.y) < 1e-9)
    }

    @Test func anglesAreKeptInRange() {
        let a = Self.arm
        #expect(a.bones(torso: .identity, shoulderDeg: -90, elbowDeg: 170)
                == a.bones(torso: .identity, shoulderDeg: -45, elbowDeg: 100))
        #expect(a.bones(torso: .identity, shoulderDeg: 60, elbowDeg: -30)
                == a.bones(torso: .identity, shoulderDeg: 20, elbowDeg: 0))
        let rest = BodyJoints.rest
        let still = a.angles(rest: rest, posed: rest)
        #expect(abs(still.shoulder) < 1e-9 && abs(still.elbow) < 1e-9)
        for frame in BodyRigFramesTests.frames() {
            let got = a.angles(rest: rest, posed: .posed(frame))
            #expect(ArmSkin.shoulderRange.contains(got.shoulder) && ArmSkin.elbowRange.contains(got.elbow))
        }
    }

    @Test func theShaderStepsMatch() throws {
        // The view: canvas pixels at 0.4 points each, shifted, as Home fits her.
        let view = VTransform.scale(0.4).then(.translation(12, -30))
        for (s, e) in [(0.0, 0.0), (-38.0, 80.0), (-45.0, 100.0), (20.0, 35.0)] {
            let bones = Self.arm.bones(torso: Self.torso, shoulderDeg: s, elbowDeg: e)
            let u = try #require(Self.arm.shaderUniforms(bones, view: view))
            #expect(u.count == 40)
            let back = try #require(view.inverted)
            for p in Self.painted where Int(p.x + p.y) % 12 == 0 {
                let q = view.apply(Self.arm.forward(p, bones))
                let expected = try #require(Self.arm.inverse(back.apply(q), bones, opaque: Self.opaque))
                let got = try #require(ArmSkin.shaderInverse((Float(q.x), Float(q.y)), u) {
                    Self.opaque(back.apply(VPoint(Double($0.0), Double($0.1))))
                })
                let found = back.apply(VPoint(Double(got.0), Double(got.1)))
                #expect((found - expected).length < 0.05, "\(s), \(e), \(p)")
            }
        }
    }

    @Test func aRigCarriesOneKindOfArmPerSide() throws {
        var rig = BodyRigTests.rig()
        rig.parts.append(.init(name: "arm_left", file: "arm_left.png", x: 0, y: 0, width: 10, height: 10, bone: "arm_left"))
        #expect(throws: AliveManifest.BodyRig.Problem.self) { try rig.validate() }
        rig.parts.removeAll { ["upper_arm_left", "forearm_left", "hand_left"].contains($0.bone) }
        try rig.validate()
        let part = try #require(rig.parts.last)
        let skin = try #require(rig.armSkin(for: part))
        #expect(skin.side == .left && skin.shoulder == BodyRigTests.canvas(BodyJoints.rest.shoulderLeft).vpoint)
    }

    @Test func theDrawListBendsASkinnedArm() throws {
        let m = try BodyRigFramesTests.manifest()
        let rig = try #require(m.body)
        for frame in BodyRigFramesTests.frames() {
            let list = try #require(m.bodyDrawList(for: frame))
            let arm = try #require(list.first { $0.file == "arm_right.png" })
            let skin = try #require(arm.skin)
            let torso = try #require(list.first { $0.file == "torso.png" })
            #expect(arm.transform == torso.transform && skin.bones.torso == torso.transform)
            let part = try #require(rig.parts.first { $0.bone == "arm_right" })
            #expect(rig.armBones(for: part, joints: .posed(frame)) == skin.bones)
            #expect(list.first { $0.file == "upper_arm_left.png" }?.skin == nil)
        }
    }

    // MARK: the fixture art/test_bodyrig.py checks

    struct Case: Codable {
        var shoulder: Double
        var elbow: Double
        var bones: [[Double]]
        var points: [[Double]]
        var forward: [[Double]]
        var inverse: [[Double]?]
    }

    struct Fixture: Codable {
        var shoulder: [Double], elbow: [Double], wrist: [Double]
        var side: String
        var torso: [Double]
        var cases: [Case]
    }

    static func fixture() -> Fixture {
        let a = arm
        let n = BodyRigFrameRecord.numbers
        let points = painted.enumerated().filter { $0.offset % 5 == 0 }.map(\.element)
        var cases: [Case] = []
        for s in [-45.0, -38, -20, 0, 20] {
            for e in [0.0, 40, 80, 100] {
                let bones = a.bones(torso: torso, shoulderDeg: s, elbowDeg: e)
                let fwd = points.map { a.forward($0, bones) }
                // The inverse of each moved pixel, and of a point beside it (sometimes nothing there).
                let probes = fwd.flatMap { [$0, $0 + VPoint(7, 3)] }
                cases.append(Case(shoulder: s, elbow: e, bones: bones.all.map(n), points: points.map { [$0.x, $0.y] },
                                  forward: fwd.map { [$0.x, $0.y] },
                                  inverse: probes.map { q in a.inverse(q, bones, opaque: opaque).map { [$0.x, $0.y] } }))
            }
        }
        return Fixture(shoulder: [a.shoulder.x, a.shoulder.y], elbow: [a.elbow.x, a.elbow.y],
                       wrist: [a.wrist.x, a.wrist.y], side: a.side.rawValue, torso: n(torso), cases: cases)
    }

    @Test func theCommittedArmFixtureIsWhatTheSkinDoesNow() throws {
        let now = Self.fixture()
        if let out = ProcessInfo.processInfo.environment["AMIKA_ARM_SKIN"], out.hasPrefix("/") {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(now).write(to: URL(fileURLWithPath: out))
        }
        let url = try #require(Bundle.module.url(forResource: "arm-skin", withExtension: "json", subdirectory: "Fixtures"))
        let committed = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        #expect(committed.cases.count == now.cases.count)
        for (a, b) in zip(committed.cases, now.cases) {
            #expect(a.forward.count == b.forward.count && a.inverse.count == b.inverse.count)
            for (x, y) in zip(a.forward, b.forward) { #expect(BodyRigFramesTests.near(x, y)) }
            for (x, y) in zip(a.inverse, b.inverse) {
                #expect((x == nil) == (y == nil))
                if let x, let y { #expect(BodyRigFramesTests.near(x, y)) }
            }
        }
    }
}

extension AliveManifest.Point {
    var vpoint: VPoint { VPoint(x, y) }
}
