import Foundation

// Her full body from the private art pack (decision D-2701; docs/briefs/alive-body.md). The person's verdict on the
// vector body: it must look like her. Her likeness comes only from art made privately from the reference (D-009,
// never in git); this file is how that art moves. The pack cuts her into parts (torso, arms, hands, legs, skirt,
// twin tails, head) and names her joints on its own canvas (art/MANIFEST.md "Body"); each frame, every part is moved
// by how far its bone has turned and shifted from rest, computed from the same BodyJoints the vector body is drawn
// with. So the drawn fallback and her real art move alike, and all of it is tested on Linux with made-up numbers.

/// Her joints this instant, in the body's design space (BodySkeleton), from one AliveFrame: where the vector body is
/// drawn, and what the art rig follows.
public struct BodyJoints: Sendable, Equatable {
    /// The upper body (lean about the waist, breath, hips, leaning in) and the lower body (the hips' shift).
    public var upper: VTransform
    public var lower: VTransform
    /// Her head's 100-unit space to body space: tilt and turn about the neck, shift, bounce, then the upper body.
    public var head: VTransform
    public var neck: VPoint
    public var waist: VPoint
    public var shoulderLeft: VPoint, elbowLeft: VPoint, wristLeft: VPoint
    public var shoulderRight: VPoint, elbowRight: VPoint, wristRight: VPoint
    public var hipLeft: VPoint, kneeLeft: VPoint, ankleLeft: VPoint
    public var hipRight: VPoint, kneeRight: VPoint, ankleRight: VPoint
    /// The swings the rig moves beside the joints: her twin tails and her skirt, degrees.
    public var hairSwing: Double
    public var skirtSwing: Double

    /// The head's neck pivot in its own 100-unit space.
    public static let headPivot = VPoint(50, 86)

    public static func posed(_ frame: AliveFrame) -> BodyJoints {
        let pose = frame.body
        let sk = BodySkeleton.self
        let upper = VTransform.rotation(pose.torsoRoll, about: sk.waist)
            .then(.translation(pose.hipX * 0.85, -1.4 * pose.breath + 1.5 * pose.leanIn))
        let lower = VTransform.translation(pose.hipX, 0)
        let head = VTransform.rotation(PetLook.of(frame.state).headTilt + frame.headRoll, about: headPivot)
            .then(.translation(frame.headX + sk.headOrigin.x, frame.headY + frame.bobY + 1.2 * pose.leanIn + sk.headOrigin.y))
            .then(upper)

        // Arms: the shoulders ride the upper body; the elbow bends away from her middle.
        func arm(_ shoulder: VPoint, _ target: VPoint, side: Double) -> (VPoint, VPoint, VPoint) {
            let s = upper.apply(shoulder + VPoint(0, -1.2 * pose.breath))
            let a = TwoBone.solve(root: s, target: target, a: sk.upperArm, b: sk.forearm, bendSign: 1)
            let b = TwoBone.solve(root: s, target: target, a: sk.upperArm, b: sk.forearm, bendSign: -1)
            let pick = (a.joint.x - sk.waist.x) * side >= (b.joint.x - sk.waist.x) * side ? a : b
            return (s, pick.joint, pick.end)
        }
        // Legs: the feet stay planted; the relaxed leg (away from her weight) drops its hip, so its knee bends. Seen
        // from the front a bent knee moves mostly toward you, so only a quarter of its sideways offset shows.
        func leg(_ hip: VPoint, _ ankle: VPoint, side: Double) -> (VPoint, VPoint, VPoint) {
            let relaxed = pose.weight * side < 0 ? abs(pose.weight) : 0
            let h = lower.apply(hip + VPoint(0, pose.hipDrop * relaxed))
            let a = TwoBone.solve(root: h, target: ankle, a: sk.thigh, b: sk.shin, bendSign: 1)
            let b = TwoBone.solve(root: h, target: ankle, a: sk.thigh, b: sk.shin, bendSign: -1)
            let bent = abs(a.joint.x - sk.waist.x) <= abs(b.joint.x - sk.waist.x) ? a.joint : b.joint
            let straight = h.mix(a.end, sk.thigh / (sk.thigh + sk.shin))
            return (h, straight.mix(bent, 0.25), a.end)
        }
        let (sl, el, wl) = arm(sk.shoulderLeft, pose.handLeft, side: -1)
        let (sr, er, wr) = arm(sk.shoulderRight, pose.handRight, side: 1)
        let (hl, kl, al) = leg(sk.hipLeft, sk.ankleLeft, side: -1)
        let (hr, kr, ar) = leg(sk.hipRight, sk.ankleRight, side: 1)
        return BodyJoints(upper: upper, lower: lower, head: head, neck: head.apply(headPivot), waist: upper.apply(sk.waist),
                          shoulderLeft: sl, elbowLeft: el, wristLeft: wl, shoulderRight: sr, elbowRight: er, wristRight: wr,
                          hipLeft: hl, kneeLeft: kl, ankleLeft: al, hipRight: hr, kneeRight: kr, ankleRight: ar,
                          hairSwing: pose.hairSwing, skirtSwing: pose.skirtSwing)
    }

    /// Standing at rest, head still: what a pack's joints describe.
    public static let rest = BodyJoints.posed(AliveDirector.still(.idle))

    /// A joint by the manifest's name for it (art/MANIFEST.md "Body").
    public func point(_ name: String) -> VPoint? {
        switch name {
        case "neck": neck
        case "waist": waist
        case "shoulder_left": shoulderLeft
        case "elbow_left": elbowLeft
        case "wrist_left": wristLeft
        case "shoulder_right": shoulderRight
        case "elbow_right": elbowRight
        case "wrist_right": wristRight
        case "hip_left": hipLeft
        case "knee_left": kneeLeft
        case "ankle_left": ankleLeft
        case "hip_right": hipRight
        case "knee_right": kneeRight
        case "ankle_right": ankleRight
        default: nil
        }
    }
}

extension AliveManifest {
    /// The full-body rig of a pack (art/MANIFEST.md "Body"): her joints at rest on the pack's canvas, and her parts,
    /// bottom to top, each moved by one bone. Additive: a pack without it plays as before.
    public struct BodyRig: Codable, Sendable, Equatable {
        /// Canvas pixels. Required: every name in `requiredJoints`. Optional: `tie_left`, `tie_right` (where the
        /// twin tails hang from; their default is beside the head).
        public var joints: [String: Point]
        public var parts: [Part]

        public struct Part: Codable, Sendable, Equatable {
            public var name: String
            public var file: String
            public var x: Double
            public var y: Double
            public var width: Double
            public var height: Double
            /// Which bone moves it: one of `AliveManifest.BodyRig.bones`.
            public var bone: String
        }

        public static let requiredJoints = ["neck", "waist", "shoulder_left", "elbow_left", "wrist_left",
                                            "shoulder_right", "elbow_right", "wrist_right", "hip_left", "knee_left",
                                            "ankle_left", "hip_right", "knee_right", "ankle_right"]

        /// The bones a part may follow. `head` parts carry the face patches (eyes, mouth, brows, blush).
        public static let bones = ["fixed", "torso", "head", "tail_left", "tail_right", "skirt",
                                   "upper_arm_left", "forearm_left", "hand_left", "upper_arm_right", "forearm_right",
                                   "hand_right", "thigh_left", "shin_left", "thigh_right", "shin_right"]

        /// Each bone's root and end joint; nil for the ones moved otherwise (head, tails, skirt, fixed).
        static func span(_ bone: String) -> (root: String, end: String)? {
            switch bone {
            case "upper_arm_left": ("shoulder_left", "elbow_left")
            case "forearm_left", "hand_left": ("elbow_left", "wrist_left")
            case "upper_arm_right": ("shoulder_right", "elbow_right")
            case "forearm_right", "hand_right": ("elbow_right", "wrist_right")
            case "thigh_left": ("hip_left", "knee_left")
            case "shin_left": ("knee_left", "ankle_left")
            case "thigh_right": ("hip_right", "knee_right")
            case "shin_right": ("knee_right", "ankle_right")
            default: nil
            }
        }

        public enum Problem: Error, Equatable {
            case missingJoint(String)
            case badPart(String)
            case unknownBone(String)
            case noHead
            case degenerate
        }

        public func validate() throws {
            for name in Self.requiredJoints where joints[name] == nil { throw Problem.missingJoint(name) }
            for part in parts {
                guard !part.file.isEmpty, part.width > 0, part.height > 0 else { throw Problem.badPart(part.name) }
                guard Self.bones.contains(part.bone) else { throw Problem.unknownBone(part.bone) }
            }
            guard parts.contains(where: { $0.bone == "head" }) else { throw Problem.noHead }
            guard scale > 1e-6 else { throw Problem.degenerate }
        }

        func joint(_ name: String) -> VPoint? { joints[name].map { VPoint($0.x, $0.y) } }

        /// Canvas pixels per body unit: her height from neck to ankles on the canvas over the same in BodySkeleton.
        public var scale: Double {
            guard let neck = joint("neck"), let al = joint("ankle_left"), let ar = joint("ankle_right") else { return 0 }
            let canvasHeight = al.mix(ar, 0.5).y - neck.y
            let rest = BodyJoints.rest
            let bodyHeight = rest.ankleLeft.mix(rest.ankleRight, 0.5).y - rest.neck.y
            return bodyHeight > 0 ? canvasHeight / bodyHeight : 0
        }

        /// Body space to the canvas (a scale and a shift that put the body's rest neck on the canvas's neck).
        public var bodyToCanvas: VTransform {
            let k = scale
            let neck = joint("neck") ?? VPoint(0, 0)
            let rest = BodyJoints.rest.neck
            return VTransform.scale(k).then(.translation(neck.x - rest.x * k, neck.y - rest.y * k))
        }

        /// The canvas rect a framing shows (BodyFraming's view, mapped by `bodyToCanvas`).
        public func canvasRect(_ framing: BodyFraming) -> VRect {
            let v = framing.view
            let t = bodyToCanvas
            let a = t.apply(VPoint(v.x, v.y)), b = t.apply(VPoint(v.maxX, v.maxY))
            return VRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
        }

        /// How a part is moved this frame, in canvas pixels: from its rest place to where its bone is now.
        public func transform(for part: Part, joints posed: BodyJoints) -> VTransform {
            let rest = BodyJoints.rest
            let toCanvas = bodyToCanvas
            // A bone: turn about its root by how much more it has turned than at rest, stretch along itself by how
            // much longer it looks (a knee bent toward you shortens the leg seen from the front), then move the root
            // to where the pose puts it. The pack's own proportions are kept; only the motion comes from the skeleton.
            func bone(_ root: String, _ end: String) -> VTransform {
                guard let r0 = rest.point(root), let e0 = rest.point(end), let r1 = posed.point(root),
                      let e1 = posed.point(end), let canvasRoot = joint(root) else { return .identity }
                let before = atan2(e0.y - r0.y, e0.x - r0.x) * 180 / .pi
                let after = atan2(e1.y - r1.y, e1.x - r1.x) * 180 / .pi
                let stretch = (e1 - r1).length / max(1e-9, (e0 - r0).length)
                let moved = toCanvas.apply(r1) - toCanvas.apply(r0)
                return VTransform.translation(-canvasRoot.x, -canvasRoot.y)
                    .then(.rotation(-before))
                    .then(VTransform(a: stretch, b: 0, c: 0, d: 1, tx: 0, ty: 0))
                    .then(.rotation(after))
                    .then(.translation(canvasRoot.x + moved.x, canvasRoot.y + moved.y))
            }
            // A body-space change (rest to now), carried onto the canvas.
            func carried(_ from: VTransform, _ to: VTransform) -> VTransform {
                guard let inverse = from.inverted, let back = toCanvas.inverted else { return .identity }
                return back.then(inverse).then(to).then(toCanvas)
            }
            // The head moves exactly as the drawn head; the torso exactly as the drawn upper body.
            func headMove() -> VTransform { carried(rest.head, posed.head) }
            switch part.bone {
            case "head":
                return headMove()
            case "torso":
                return carried(rest.upper, posed.upper)
            case "tail_left", "tail_right":
                // Her twin tails swing about their ties (the hair spring) and go wherever her head goes.
                let left = part.bone == "tail_left"
                let neck = joint("neck") ?? VPoint(0, 0)
                let fallback = VPoint(neck.x + (left ? -1 : 1) * 39 * scale, neck.y - 39 * scale)
                let tie = joint(left ? "tie_left" : "tie_right") ?? fallback
                return VTransform.rotation(posed.hairSwing, about: tie).then(headMove())
            case "skirt":
                let waist = joint("waist") ?? VPoint(0, 0)
                let shift = toCanvas.apply(posed.lower.apply(BodySkeleton.waist)) - toCanvas.apply(BodySkeleton.waist)
                return VTransform.rotation(posed.skirtSwing, about: waist).then(.translation(shift.x, shift.y))
            case "fixed":
                return .identity
            default:
                guard let span = Self.span(part.bone) else { return .identity }
                return bone(span.root, span.end)
            }
        }
    }
}

extension VTransform {
    /// The inverse transform, or nil when it has none.
    public var inverted: VTransform? {
        let det = a * d - b * c
        guard abs(det) > 1e-12 else { return nil }
        return VTransform(a: d / det, b: -b / det, c: -c / det, d: a / det,
                          tx: (c * ty - d * tx) / det, ty: (b * tx - a * ty) / det)
    }
}

extension AliveManifest {
    /// One image of her body this frame: `file` drawn in `rect` (canvas pixels), moved by `transform`.
    public struct BodyDraw: Sendable, Equatable {
        public var file: String
        public var rect: VRect
        public var transform: VTransform
        public var opacity: Double
    }

    /// Everything to draw for her full body this frame, bottom first: the parts, with the face patches (eyes, brows,
    /// mouth, blush) right after the last head part and moved with it. nil when the pack has no body.
    public func bodyDrawList(for frame: AliveFrame) -> [BodyDraw]? {
        guard let rig = body else { return nil }
        let joints = BodyJoints.posed(frame)
        let lastHead = rig.parts.lastIndex { $0.bone == "head" }
        var out: [BodyDraw] = []
        for (i, part) in rig.parts.enumerated() {
            let t = rig.transform(for: part, joints: joints)
            out.append(BodyDraw(file: part.file, rect: VRect(x: part.x, y: part.y, width: part.width, height: part.height),
                                transform: t, opacity: 1))
            guard i == lastHead else { continue }
            for drawn in drawnPatches(for: frame) {
                guard let file = drawn.patch.file else { continue }
                let p = drawn.patch
                out.append(BodyDraw(file: file, rect: VRect(x: p.x, y: p.y, width: p.width, height: p.height),
                                    transform: t, opacity: drawn.opacity))
            }
        }
        return out
    }
}
