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
        let parts = AliveManifest.BodyRig.bones.map {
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
                    for name in [span.root, span.end] {
                        let rest = toCanvas.apply(BodyJoints.rest.point(name)!)
                        let now = toCanvas.apply(posed.point(name)!)
                        #expect(Self.near(t.apply(rest), now, 1e-6), "\(part.bone) \(name)")
                    }
                }
            }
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
