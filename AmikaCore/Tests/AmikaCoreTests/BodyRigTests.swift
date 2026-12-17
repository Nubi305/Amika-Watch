import Foundation
import Testing
@testable import AmikaCore

// Her full body from the private art pack (BodyRig.swift, decision D-2701). Every rig here is made up: its joints are
// the skeleton's own, scaled and shifted onto a canvas. No art, no picture (D-009).
@Suite("Body rig")
struct BodyRigTests {
    static let k = 2.0, dx = 10.0, dy = 20.0

    static func canvas(_ p: VPoint) -> AliveManifest.Point { AliveManifest.Point(x: p.x * k + dx, y: p.y * k + dy) }

    /// A rig whose canvas is the body's design space doubled and shifted, one part per bone.
    static func rig() -> AliveManifest.BodyRig {
        let rest = BodyJoints.rest
        var joints: [String: AliveManifest.Point] = [:]
        for name in AliveManifest.BodyRig.requiredJoints { joints[name] = canvas(rest.point(name)!) }
        let parts = AliveManifest.BodyRig.bones.filter { !$0.hasPrefix("arm_") }.map {
            AliveManifest.BodyRig.Part(name: $0, file: "\($0).png", x: 0, y: 0, width: 10, height: 10, bone: $0)
        }
        return AliveManifest.BodyRig(joints: joints, parts: parts)
    }

    static func frames(_ state: PetState, seconds: Double = 20) -> [AliveFrame] {
        var director = AliveDirector(seed: 11, start: 0)
        return (0..<Int(seconds * 10)).map {
            director.frame(at: Double($0) / 10, state: state, conditions: AliveConditions(hour: 7.5))
        }
    }

    static func near(_ a: VPoint, _ b: VPoint, _ tolerance: Double = 1e-6) -> Bool { (a - b).length < tolerance }

    @Test func theScaleAndPlacementFollowTheJoints() throws {
        let rig = Self.rig()
        try rig.validate()
        #expect(abs(rig.scale - Self.k) < 1e-9)
        let neck = rig.bodyToCanvas.apply(BodyJoints.rest.neck)
        #expect(Self.near(neck, VPoint(Self.canvas(BodyJoints.rest.neck).x, Self.canvas(BodyJoints.rest.neck).y)))
    }

    @Test func atRestNothingMoves() {
        let rig = Self.rig()
        for part in rig.parts {
            let t = rig.transform(for: part, joints: .rest)
            for p in [VPoint(0, 0), VPoint(300, 500), VPoint(123, 45)] {
                #expect(Self.near(t.apply(p), p, 1e-6), "\(part.bone)")
            }
        }
    }

    /// Each bone's part goes where its bone goes: its rest root and end land on the posed root and end.
    @Test func everyBoneFollowsThePose() {
        let rig = Self.rig()
        let toCanvas = rig.bodyToCanvas
        for state in [PetState.idle, .waitingForYou, .listening, .happy] {
            for frame in Self.frames(state) {
                let posed = BodyJoints.posed(frame)
                for part in rig.parts {
                    guard let span = AliveManifest.BodyRig.span(part.bone) else { continue }
                    let t = rig.transform(for: part, joints: posed)
                    // The root always lands where the pose puts it; the end too, unless the turn was limited.
                    let ends = Self.withinLimits(part.bone, posed) ? [span.root, span.end] : [span.root]
                    for name in ends {
                        let rest = toCanvas.apply(BodyJoints.rest.point(name)!)
                        let now = toCanvas.apply(posed.point(name)!)
                        #expect(Self.near(t.apply(rest), now, 1e-6), "\(part.bone) \(name)")
                    }
                }
            }
        }
    }

    /// A bone's turn from rest, degrees, clockwise, in (-180, 180].
    static func turn(_ root: String, _ end: String, _ posed: BodyJoints) -> Double {
        let rest = BodyJoints.rest
        let (r0, e0, r1, e1) = (rest.point(root)!, rest.point(end)!, posed.point(root)!, posed.point(end)!)
        return AliveManifest.BodyRig.wrapped((atan2(e1.y - r1.y, e1.x - r1.x) - atan2(e0.y - r0.y, e0.x - r0.x)) * 180 / .pi)
    }

    static func withinLimits(_ bone: String, _ posed: BodyJoints) -> Bool {
        guard bone.contains("arm") || bone.hasPrefix("hand") else { return true }
        let side = bone.hasSuffix("_left") ? "left" : "right"
        let upper = turn("shoulder_\(side)", "elbow_\(side)", posed)
        let fore = AliveManifest.BodyRig.wrapped(turn("elbow_\(side)", "wrist_\(side)", posed) - upper)
        return abs(upper) <= AliveManifest.BodyRig.upperArmLimit
            && (bone.hasPrefix("upper_arm") || abs(fore) <= AliveManifest.BodyRig.forearmLimit)
    }

    /// The turn a part's transform gives its bone, degrees.
    static func drawnTurn(_ t: VTransform) -> Double { atan2(t.b, t.a) * 180 / .pi }

    @Test func aPaintedArmNeverTurnsPastItsLimits() {
        let rig = Self.rig()
        var limited = 0
        for state in [PetState.idle, .waitingForYou, .happy] {
            for frame in Self.frames(state, seconds: 40) {    // hour 7.5: a morning stretch, arms overhead
                let posed = BodyJoints.posed(frame)
                for side in ["left", "right"] {
                    let upper = rig.parts.first { $0.bone == "upper_arm_\(side)" }!
                    let fore = rig.parts.first { $0.bone == "forearm_\(side)" }!
                    let hand = rig.parts.first { $0.bone == "hand_\(side)" }!
                    let u = Self.drawnTurn(rig.transform(for: upper, joints: posed))
                    let f = Self.drawnTurn(rig.transform(for: fore, joints: posed))
                    #expect(abs(u) <= AliveManifest.BodyRig.upperArmLimit + 1e-6)
                    #expect(abs(AliveManifest.BodyRig.wrapped(f - u)) <= AliveManifest.BodyRig.forearmLimit + 1e-6)
                    #expect(Self.near(rig.transform(for: hand, joints: posed).apply(VPoint(3, 4)),
                                      rig.transform(for: fore, joints: posed).apply(VPoint(3, 4))))
                    if !Self.withinLimits("forearm_\(side)", posed) { limited += 1 }
                }
            }
        }
        #expect(limited > 0)       // the stretch and the raised hand reach past the limits, and are held at them
    }

    @Test func herHeadNeverTurnsPastTwelveDegrees() {
        let rig = Self.rig()
        let head = rig.parts.first { $0.bone == "head" }!
        let tail = rig.parts.first { $0.bone == "tail_left" }!
        var frame = AliveDirector.still(.idle)
        for roll in [-40.0, -13, -5, 0, 5, 13, 40] {
            frame.headRoll = roll
            let posed = BodyJoints.posed(frame)
            let t = rig.transform(for: head, joints: posed)
            let unclamped = Self.drawnTurn(AliveManifest.BodyRig.bodyMoveForTests(rig, posed))
            #expect(abs(Self.drawnTurn(t)) <= AliveManifest.BodyRig.headLimit + 1e-9)
            if abs(unclamped) <= AliveManifest.BodyRig.headLimit {
                #expect(abs(Self.drawnTurn(t) - unclamped) < 1e-9)
            }
            // Her neck stays where the pose puts it, however far the turn was limited.
            let neck = VPoint(rig.joints["neck"]!.x, rig.joints["neck"]!.y)
            #expect(Self.near(t.apply(neck), AliveManifest.BodyRig.bodyMoveForTests(rig, posed).apply(neck)))
            #expect(abs(Self.drawnTurn(rig.transform(for: tail, joints: posed))) <= AliveManifest.BodyRig.headLimit + 1e-9)
        }
    }

    @Test func theHeadMovesLikeTheDrawnHead() {
        let rig = Self.rig()
        let toCanvas = rig.bodyToCanvas
        let head = rig.parts.first { $0.bone == "head" }!
        for frame in Self.frames(.happy, seconds: 8) {
            let posed = BodyJoints.posed(frame)
            let t = rig.transform(for: head, joints: posed)
            for p in [VPoint(50, 50), VPoint(20, 30), VPoint(80, 86)] {
                let rest = toCanvas.apply(BodyJoints.rest.head.apply(p))
                let now = toCanvas.apply(posed.head.apply(p))
                #expect(Self.near(t.apply(rest), now, 1e-6))
            }
        }
    }

    @Test func theTorsoMovesLikeTheDrawnUpperBody() {
        let rig = Self.rig()
        let toCanvas = rig.bodyToCanvas
        let torso = rig.parts.first { $0.bone == "torso" }!
        for frame in Self.frames(.idle, seconds: 20) {
            let posed = BodyJoints.posed(frame)
            let t = rig.transform(for: torso, joints: posed)
            for p in [BodySkeleton.waist, BodySkeleton.shoulderLeft, VPoint(120, 140)] {
                let rest = toCanvas.apply(BodyJoints.rest.upper.apply(p))
                #expect(Self.near(t.apply(rest), toCanvas.apply(posed.upper.apply(p))))
            }
        }
    }

    @Test func tailsAndSkirtSwing() {
        let rig = Self.rig()
        var frame = AliveDirector.still(.idle)
        frame.body.hairSwing = 8
        frame.body.skirtSwing = 3
        let posed = BodyJoints.posed(frame)
        let tail = rig.parts.first { $0.bone == "tail_left" }!
        let skirt = rig.parts.first { $0.bone == "skirt" }!
        let waist = VPoint(rig.joints["waist"]!.x, rig.joints["waist"]!.y)
        #expect(Self.near(rig.transform(for: skirt, joints: posed).apply(waist), waist))
        let hem = waist + VPoint(0, 80)
        #expect(rig.transform(for: skirt, joints: posed).apply(hem).x < hem.x - 1)   // clockwise: the hem swings left
        #expect(!Self.near(rig.transform(for: tail, joints: posed).apply(hem), hem))
    }

    /// The rig and the drawn body solve her arms the same way.
    @Test func jointsMatchTheDrawnBody() {
        for frame in Self.frames(.waitingForYou, seconds: 6) + Self.frames(.idle, seconds: 30) {
            let posed = BodyJoints.posed(frame)
            let arms = BodyFigure.armGeometry(frame.body, upper: posed.upper)
            #expect(Self.near(arms.left.elbow, posed.elbowLeft) && Self.near(arms.left.wrist, posed.wristLeft))
            #expect(Self.near(arms.right.elbow, posed.elbowRight) && Self.near(arms.right.wrist, posed.wristRight))
        }
    }

    @Test func aBrokenRigIsRefused() {
        var rig = Self.rig()
        rig.joints["knee_left"] = nil
        #expect(throws: AliveManifest.BodyRig.Problem.missingJoint("knee_left")) { try rig.validate() }
        rig = Self.rig()
        rig.parts[0].bone = "tail"
        #expect(throws: AliveManifest.BodyRig.Problem.unknownBone("tail")) { try rig.validate() }
        rig = Self.rig()
        rig.parts.removeAll { $0.bone == "head" }
        #expect(throws: AliveManifest.BodyRig.Problem.noHead) { try rig.validate() }
        rig = Self.rig()
        rig.parts[1].width = 0
        #expect(throws: AliveManifest.BodyRig.Problem.badPart(rig.parts[1].name)) { try rig.validate() }
    }

    @Test func aManifestCarriesItsBody() throws {
        let rig = Self.rig()
        func manifest(_ body: AliveManifest.BodyRig?, canvas: Double = 1200) throws -> Data {
            var json: [String: Any] = [
                "schema": "amika-alive/1", "canvas": ["width": canvas, "height": canvas], "base": "base.png",
                "layers": ["eyes": ["states": ["closed": ["file": "e.png", "x": 1, "y": 1, "width": 4, "height": 4]]],
                           "mouth": ["states": ["a": ["file": "m.png", "x": 1, "y": 1, "width": 4, "height": 4]]]],
            ]
            if let body { json["body"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(body)) }
            return try JSONSerialization.data(withJSONObject: json)
        }
        let decoded = try AliveManifest.decode(try manifest(rig))
        #expect(decoded.body == rig)
        #expect(try AliveManifest.decode(try manifest(nil)).body == nil)
        // A part off the canvas makes the whole manifest unusable (the apps then draw the vector body).
        var off = rig
        off.parts[0].x = 2000
        #expect(throws: AliveManifest.Problem.badPatch("body.\(off.parts[0].name)")) { try AliveManifest.decode(try manifest(off)) }
    }

    @Test func theDrawListPutsHerFaceOnHerHead() throws {
        var manifest = try AliveManifest.decode(Data("""
        {"schema": "amika-alive/1", "canvas": {"width": 1200, "height": 1200}, "base": "base.png",
         "layers": {"eyes": {"default": "open", "states": {"open": {"file": "eo.png", "x": 1, "y": 1, "width": 4, "height": 4},
                                                          "closed": {"file": "ec.png", "x": 1, "y": 1, "width": 4, "height": 4}}},
                    "mouth": {"default": "closed", "states": {"closed": {"file": null},
                                                             "a": {"file": "m.png", "x": 1, "y": 1, "width": 4, "height": 4}}}}}
        """.utf8))
        #expect(manifest.bodyDrawList(for: AliveDirector.still(.idle)) == nil)
        manifest.body = Self.rig()
        var frame = AliveDirector.still(.happy)
        frame.headX = 3
        let list = try #require(manifest.bodyDrawList(for: frame))
        let headIndex = try #require(list.firstIndex { $0.file == "head.png" })
        #expect(list.count >= manifest.body!.parts.count + 1)
        let partFiles = Set(manifest.body!.parts.map(\.file))
        let face = list[(headIndex + 1)...].prefix { !partFiles.contains($0.file) }
        #expect(!face.isEmpty)
        for draw in face { #expect(draw.transform == list[headIndex].transform) }
    }

    @Test func framingsMapOntoTheCanvas() {
        let rig = Self.rig()
        let r = rig.canvasRect(.full)
        let v = BodyFraming.full.view
        #expect(abs(r.x - (v.x * Self.k + Self.dx)) < 1e-9 && abs(r.width - v.width * Self.k) < 1e-9)
    }
}

/// The frames art/bodyrig.py's renderer is checked against (art/test_bodyrig.py reads the same fixture): a made-up rig
/// and face, through raised hands, a morning stretch, a happy bounce, and frames pushed past every limit.
@Suite("Body rig frames for the art tool")
struct BodyRigFramesTests {
    static func manifest() throws -> AliveManifest {
        var m = try AliveManifest.decode(Data("""
        {"schema": "amika-alive/1", "canvas": {"width": 600, "height": 1000}, "base": "base.png",
         "layers": {"eyes": {"default": "open", "states": {"open": {"file": null},
                                                          "closed": {"file": "eyes_closed.png", "x": 230, "y": 150, "width": 80, "height": 20},
                                                          "half": {"file": "eyes_half.png", "x": 230, "y": 150, "width": 80, "height": 20}}},
                    "mouth": {"default": "closed", "states": {"closed": {"file": null},
                                                             "a": {"file": "mouth_a.png", "x": 255, "y": 205, "width": 30, "height": 14},
                                                             "o": {"file": "mouth_o.png", "x": 255, "y": 205, "width": 30, "height": 14}}},
                    "blush": {"default": null, "states": {"on": {"file": "blush.png", "x": 225, "y": 185, "width": 90, "height": 20}}}},
         "gestures": [
           {"name": "hip_right", "side": "right", "fade_in": 4, "fade_out": 4,
            "frames": [{"file": "g_hip_1.png", "x": 300, "y": 280, "width": 90, "height": 200, "hold": 2},
                       {"file": "g_hip_2.png", "x": 300, "y": 280, "width": 90, "height": 200, "hold": 3},
                       {"file": "g_hip_3.png", "x": 300, "y": 280, "width": 90, "height": 200, "hold": 2},
                       {"file": "g_hip_4.png", "x": 300, "y": 280, "hold": 3}]},
           {"name": "hips", "side": "both", "fade_in": 3, "fade_out": 5,
            "frames": [{"file": "g_hips_1.png", "x": 150, "y": 280, "width": 300, "height": 200, "hold": 2},
                       {"file": "g_hips_2.png", "x": 150, "y": 280, "width": 300, "height": 200, "hold": 2},
                       {"file": "g_hips_3.png", "x": 150, "y": 280, "width": 300, "height": 200, "hold": 3},
                       {"file": "g_hips_4.png", "x": 150, "y": 280, "width": 300, "height": 200, "hold": 3}]},
           {"name": "wave", "side": "right", "fade_in": 4, "fade_out": 4, "loop_from": 2,
            "frames": [{"file": "g_wave_1.png", "x": 300, "y": 120, "width": 120, "height": 260, "hold": 2},
                       {"file": "g_wave_2.png", "x": 300, "y": 120, "width": 120, "height": 260, "hold": 2},
                       {"file": "g_wave_3.png", "x": 300, "y": 120, "width": 120, "height": 260, "hold": 3},
                       {"file": "g_wave_4.png", "x": 300, "y": 120, "width": 120, "height": 260, "hold": 3},
                       {"file": "g_wave_5.png", "x": 300, "y": 120, "width": 120, "height": 260, "hold": 2}]}]}
        """.utf8))
        // Her screen-left arm rigid, her screen-right arm skinned: the fixture covers both kinds.
        var rig = BodyRigTests.rig()
        rig.parts = rig.parts.compactMap { part in
            guard part.bone.hasSuffix("_right"), ["upper_arm", "forearm", "hand"].contains(where: { part.bone.hasPrefix($0) })
            else { return part }
            return part.bone == "upper_arm_right"
                ? AliveManifest.BodyRig.Part(name: "arm_right", file: "arm_right.png", x: 0, y: 0, width: 10, height: 10,
                                             bone: "arm_right")
                : nil
        }
        m.body = rig
        return m
    }

    static func frames() -> [AliveFrame] {
        var out: [AliveFrame] = []
        for (state, seconds) in [(PetState.waitingForYou, 4.0), (.idle, 30.0), (.happy, 4.0), (.talking, 3.0)] {
            var director = AliveDirector(seed: 23, start: 0)
            for i in stride(from: 0, to: Int(seconds * 10), by: max(7, Int(seconds * 10) / 6)) {
                out.append(director.frame(at: Double(i) / 10, state: state, conditions: AliveConditions(hour: 7.5)))
            }
        }
        var pushed = AliveDirector.still(.idle)
        pushed.headRoll = 25
        pushed.body.hairSwing = 9
        pushed.body.skirtSwing = -4
        pushed.body.handLeft = VPoint(60, 40)       // the arm straight up: past the upper arm's limit
        pushed.body.handRight = VPoint(200, 120)
        pushed.mouthFrom = .a
        pushed.mouth = .o
        pushed.mouthMix = 0.4
        pushed.blush = true
        out.append(pushed)
        // Each clip at its ends, held, looping and turning around (hand-made gesture frames).
        for (gesture, times) in [(BodyGesture.hipRight, [0.0, 0.1, 0.4, 1.7, 3.3]), (.hips, [0.05, 1.9, 3.75]),
                                 (.wave, [0.2, 1.0, 1.4, 2.15]), (.chin, [1.0])] {
            for e in times {
                var f = AliveDirector.still(.idle)
                f.body.gesture = GestureNow(gesture: gesture, elapsed: e, duration: gesture.duration)
                out.append(f)
            }
        }
        return out
    }

    static func near(_ a: [Double], _ b: [Double]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) < 1e-6 }
    }

    @Test func theCommittedFramesAreWhatTheRigDrawsNow() throws {
        let now = try #require(BodyRigFrames(manifest: try Self.manifest(), frames: Self.frames()))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        if let out = ProcessInfo.processInfo.environment["AMIKA_BODY_RIG_FRAMES"], out.hasPrefix("/") {
            try encoder.encode(now).write(to: URL(fileURLWithPath: out))
        }
        let url = try #require(Bundle.module.url(forResource: "body-rig-frames", withExtension: "json", subdirectory: "Fixtures"))
        let committed = try JSONDecoder().decode(BodyRigFrames.self, from: Data(contentsOf: url))
        #expect(committed.rig == now.rig && committed.frames.count == now.frames.count)
        for (a, b) in zip(committed.frames, now.frames) {
            #expect(a.draws.map(\.file) == b.draws.map(\.file))
            for (x, y) in zip(a.draws, b.draws) {
                #expect(Self.near(x.transform, y.transform) && abs(x.opacity - y.opacity) < 1e-9)
            }
            #expect(Self.near(a.head, b.head) && abs(a.hairSwing - b.hairSwing) < 1e-9)
        }
    }

    @Test func theFramesCoverTheLimitsAndTheFace() throws {
        let rec = try #require(BodyRigFrames(manifest: try Self.manifest(), frames: Self.frames()))
        let last = try #require(rec.frames.first { $0.look?.mouth == "o" })   // the frame pushed past every limit
        #expect(last.face.map(\.file) == ["mouth_a.png", "mouth_o.png", "blush.png"])
        let head = try #require(last.draws.first { $0.file == "head.png" })
        for file in ["mouth_a.png", "mouth_o.png", "blush.png"] {
            #expect(last.draws.first { $0.file == file }?.transform == head.transform)
        }
        #expect(abs(atan2(head.transform[1], head.transform[0]) * 180 / .pi) <= 12 + 1e-9)
    }
}
