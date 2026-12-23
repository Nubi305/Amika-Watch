import Foundation

// Her full body from the private art pack (decision D-2701; docs/briefs/alive-body.md). Her likeness comes only from art made privately from the reference (D-009,
// never in git); this file is how that art moves. The pack cuts her into parts (torso, arms, hands, legs, skirt,
// twin tails, head) and names her joints on its own canvas (art/MANIFEST.md "Body"); each frame, every part is moved
// by how far its bone has turned and shifted from rest, computed from BodyJoints. All of it is tested on Linux with made-up numbers.

/// Her joints this instant, in the body's design space (BodySkeleton), from one AliveFrame: what the art
/// rig follows.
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
            .then(.translation(pose.hipX * sk.waistFollows, -1.4 * pose.breath + 1.5 * pose.leanIn))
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

        /// The most a painted part turns from rest, degrees (docs/ALIVE.md): the upper arm, the forearm (and hand)
        /// from the upper arm, the head. Legs are not limited (the skeleton barely bends them).
        public static let upperArmLimit = 35.0
        public static let forearmLimit = 70.0
        public static let headLimit = 12.0

        static func clamp(_ v: Double, _ limit: Double) -> Double { max(-limit, min(limit, v)) }

        /// The head's move before its limit (tests).
        static func bodyMoveForTests(_ rig: BodyRig, _ posed: BodyJoints) -> VTransform {
            guard let inverse = BodyJoints.rest.head.inverted, let back = rig.bodyToCanvas.inverted else { return .identity }
            return back.then(inverse).then(posed.head).then(rig.bodyToCanvas)
        }

        /// An angle in (-180, 180].
        static func wrapped(_ degrees: Double) -> Double {
            var d = degrees.truncatingRemainder(dividingBy: 360)
            if d > 180 { d -= 360 }
            if d <= -180 { d += 360 }
            return d
        }

        public static let requiredJoints = ["neck", "waist", "shoulder_left", "elbow_left", "wrist_left",
                                            "shoulder_right", "elbow_right", "wrist_right", "hip_left", "knee_left",
                                            "ankle_left", "hip_right", "knee_right", "ankle_right"]

        /// The bones a part may follow. `head` parts carry the face patches (eyes, mouth, brows, blush).
        public static let bones = ["fixed", "torso", "head", "tail_left", "tail_right", "skirt",
                                   "upper_arm_left", "forearm_left", "hand_left", "upper_arm_right", "forearm_right",
                                   "hand_right", "thigh_left", "shin_left", "thigh_right", "shin_right",
                                   // A skinned arm, one image shoulder to fingertips (ArmSkin.swift), in place of that
                                   // side's upper arm, forearm and hand.
                                   "arm_left", "arm_right"]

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
            for side in ["left", "right"] where parts.contains(where: { $0.bone == "arm_\(side)" }) {
                let rigid = ["upper_arm_\(side)", "forearm_\(side)", "hand_\(side)"]
                if let both = parts.first(where: { rigid.contains($0.bone) }) { throw Problem.badPart(both.name) }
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
            // How far a bone has turned from rest, degrees, clockwise on screen, in (-180, 180].
            func turn(_ root: String, _ end: String) -> Double {
                guard let r0 = rest.point(root), let e0 = rest.point(end), let r1 = posed.point(root),
                      let e1 = posed.point(end) else { return 0 }
                return Self.wrapped((atan2(e1.y - r1.y, e1.x - r1.x) - atan2(e0.y - r0.y, e0.x - r0.x)) * 180 / .pi)
            }
            // A rigid painted limb turned too far flips or shows its cut ends: each turn is kept to Self.turnLimits.
            func limited(_ bone: String) -> Double? {
                let side = bone.hasSuffix("_left") ? "left" : "right"
                let upper = Self.clamp(turn("shoulder_\(side)", "elbow_\(side)"), Self.upperArmLimit)
                if bone.hasPrefix("upper_arm") { return upper }
                if bone.hasPrefix("forearm") || bone.hasPrefix("hand") {
                    return upper + Self.clamp(Self.wrapped(turn("elbow_\(side)", "wrist_\(side)") - upper), Self.forearmLimit)
                }
                return nil
            }
            func bone(_ root: String, _ end: String, limit: Double?) -> VTransform {
                guard let r0 = rest.point(root), let e0 = rest.point(end), let r1 = posed.point(root),
                      let e1 = posed.point(end), let canvasRoot = joint(root) else { return .identity }
                let before = atan2(e0.y - r0.y, e0.x - r0.x) * 180 / .pi
                let after = before + (limit ?? turn(root, end))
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
            func headMove() -> VTransform {
                let move = carried(rest.head, posed.head)
                let angle = atan2(move.b, move.a) * 180 / .pi
                let kept = Self.clamp(angle, Self.headLimit)
                guard kept != angle, let neck = joint("neck") else { return move }
                return move.then(.rotation(kept - angle, about: move.apply(neck)))
            }
            switch part.bone {
            case "head":
                return headMove()
            case "torso", "arm_left", "arm_right":
                // A skinned arm's own transform is its torso bone: how it is drawn where no shader bends it.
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
                return bone(span.root, span.end, limit: limited(part.bone))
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
        /// A skinned arm: drawn bent by these bones where the shader runs, else rigid by `transform`.
        public var skin: Skin? = nil
        /// How far up from the rect's bottom edge the image fades to clear (canvas pixels; 0: no fade). Her live
        /// head on a clip, so it melts into the clip's hair and neck.
        public var feather: Double = 0
        /// Only this part of the image, top to bottom, canvas pixels: a clip frame is drawn in bands that lean with her
        /// (clipShifts). nil: all of it.
        public var band: ClosedRange<Double>? = nil

        public struct Skin: Sendable, Equatable {
            public var arm: ArmSkin
            public var bones: ArmSkin.Bones
        }
    }

    /// Everything to draw for her full body this frame, bottom first: the parts, with the face patches (eyes, brows,
    /// mouth, blush) right after the last head part and moved with it. nil when the pack has no body.
    ///
    /// While a clip plays (BodyClip.swift): the idle body stays whole underneath while the clip fades in over it
    /// (fading both would leave her see-through half way), then is gone; the clip frame covers the canvas; her head
    /// parts and face come last, on the clip at that frame's neck point (eased there from the idle head as the clip
    /// fades in, and back as it fades out), their lower edge feathered. A clip with `ownHead` gets no live head: her
    /// head and face stay with the idle body and go with it.
    public func bodyDrawList(for frame: AliveFrame) -> [BodyDraw]? {
        guard let rig = body else { return nil }
        let joints = BodyJoints.posed(frame)
        let lastHead = rig.parts.lastIndex { $0.bone == "head" }
        let playing = frame.body.clip.flatMap { now in
            clip(now.name).flatMap { c in c.play(elapsed: now.elapsed).map { (clip: c, shown: $0) } }
        }
        var out: [BodyDraw] = []
        var head: [BodyDraw] = []
        // Her live head rides the clip unless the clip carries its own (`own_head`): then her head and face are part
        // of the idle body, whole under the clip while it fades in and gone with it.
        let liveHead = playing.map { !$0.clip.ownHead } ?? false
        let idle = playing.map { $0.shown.opacity < 1 ? 1.0 : 0 } ?? 1
        let shifts = playing == nil ? [] : clipShifts(frame.body)
        for (i, part) in rig.parts.enumerated() {
            var t = rig.transform(for: part, joints: joints)
            let skin = rig.armSkin(for: part).flatMap { arm in
                rig.armBones(for: part, joints: joints).map { BodyDraw.Skin(arm: arm, bones: $0) }
            }
            let isHead = part.bone == "head"
            if let playing, isHead, liveHead {
                t = Self.headOnClip(t, rig: rig, playing.clip, shown: playing.shown, canvas: canvas)
            }
            let onClip = isHead && liveHead
            let draw = BodyDraw(file: part.file, rect: VRect(x: part.x, y: part.y, width: part.width, height: part.height),
                                transform: t, opacity: onClip ? 1 : idle, skin: skin,
                                feather: onClip ? (playing?.clip.feather ?? BodyClip.defaultFeather) : 0)
            if onClip { head.append(draw) } else { out.append(draw) }
            guard i == lastHead else { continue }
            var face: [BodyDraw] = []
            for drawn in drawnPatches(for: frame) {
                guard let file = drawn.patch.file else { continue }
                let p = drawn.patch
                face.append(BodyDraw(file: file, rect: VRect(x: p.x, y: p.y, width: p.width, height: p.height),
                                     transform: t, opacity: drawn.opacity * (liveHead ? 1 : idle)))
            }
            if liveHead { head += face } else if playing == nil { out += face } else { out += face.filter { $0.opacity > 0 } }
        }
        if let playing {
            let f = playing.clip.frames[playing.shown.frame]
            let whole = VRect(x: 0, y: 0, width: canvas.width, height: canvas.height)
            out += Self.inBands(BodyDraw(file: f.file, rect: whole, transform: .identity, opacity: playing.shown.opacity), shifts)
            out += head
            // What lies over her head in this frame (a hand, fingers): last, where the frame is, as solid as it.
            if let front = f.front {
                out += Self.inBands(BodyDraw(file: front, rect: whole, transform: .identity, opacity: playing.shown.opacity), shifts)
            }
        }
        return out
    }

    /// How far a clip's picture is moved at a height (canvas pixels).
    struct ClipShift: Sendable, Equatable {
        var y: Double
        var by: VPoint
    }

    /// Bands overlap by this many canvas pixels, so no line shows between two.
    static let bandOverlap = 1.0
    /// How far down her thigh the skirt's hem hangs, for its swing in a clip (0 her hip, 1 her knee).
    static let hemShare = 0.6

    /// How far a clip's picture is moved, from her head's top to her feet: as far as her living pose would have moved her
    /// there. Nothing at her ankles and below: her feet stay planted. Empty: the picture as it is drawn.
    func clipShifts(_ pose: BodyPose) -> [ClipShift] {
        guard let rig = body else { return [] }
        var frame = AliveDirector.still(.idle)
        let rest = BodyJoints.rest
        frame.body = pose
        let now = BodyJoints.posed(frame), k = rig.scale
        func middle(_ joint: String) -> (y: Double, by: VPoint)? {
            guard let l = rig.joint(joint + "_left"), let r = rig.joint(joint + "_right"),
                  let l0 = rest.point(joint + "_left"), let r0 = rest.point(joint + "_right"),
                  let l1 = now.point(joint + "_left"), let r1 = now.point(joint + "_right") else { return nil }
            return ((l.y + r.y) / 2, (l1.mix(r1, 0.5) - l0.mix(r0, 0.5)))
        }
        guard let neck = rig.joint("neck"), let waist = rig.joint("waist"), let shoulder = middle("shoulder"), let hip = middle("hip"),
              let knee = middle("knee"), let ankle = middle("ankle") else { return [] }
        let sk = BodySkeleton.self
        let top = VPoint(sk.neck.x, sk.neck.y - 100), hem = sk.hipLeft.mix(sk.hipRight, 0.5) + VPoint(0, Self.hemShare * sk.thigh)
        let swung = VTransform.rotation(pose.skirtSwing, about: sk.waist).then(now.lower)
        // The hem's swing past the line of her legs, and her knees' part of it: her legs are in the same picture, so from
        // the hem to her feet they lean evenly (moved at the hem alone, they broke below it).
        let hemY = hip.y + Self.hemShare * (knee.y - hip.y)
        let legs = hip.by.mix(knee.by, Self.hemShare)
        let swing = rig.parts.contains { $0.bone == "skirt" } ? swung.apply(hem) - hem - legs : VPoint(0, 0)
        let kneeShare = ankle.y > hemY ? max(0, (ankle.y - knee.y) / (ankle.y - hemY)) : 0
        let points: [(y: Double, by: VPoint)] = [
            (neck.y - 100 * k, now.upper.apply(top) - top),
            (neck.y, now.neck - rest.neck),
            shoulder,
            (waist.y, now.waist - rest.waist),
            hip,
            (hemY, legs + swing),
            (knee.y, knee.by + swing * kneeShare),
            (ankle.y, VPoint(0, 0)),
        ]
        guard points.contains(where: { $0.by.length > 1e-6 }) else { return [] }
        // Heights in order, each apart from the last: a rig may draw two of them level.
        var out: [ClipShift] = []
        for p in points where out.last.map({ p.y > $0.y + 2 * Self.bandOverlap }) ?? true {
            out.append(ClipShift(y: p.y, by: VPoint(p.by.x * k, p.by.y * k)))
        }
        return out
    }

    /// The shift at height `y`: between two heights a mix, past the ends the nearest.
    static func shift(_ shifts: [ClipShift], at y: Double) -> VPoint {
        guard let first = shifts.first, let last = shifts.last else { return VPoint(0, 0) }
        if y <= first.y { return first.by }
        for (a, b) in zip(shifts, shifts.dropFirst()) where y <= b.y { return a.by.mix(b.by, (y - a.y) / (b.y - a.y)) }
        return last.by
    }

    /// A clip's picture in bands, each moved so that it meets the next: a lean from the feet up, with no picture bent.
    static func inBands(_ draw: BodyDraw, _ shifts: [ClipShift]) -> [BodyDraw] {
        guard let first = shifts.first, let last = shifts.last else { return [draw] }
        let whole = draw.rect.y...draw.rect.y + draw.rect.height
        var out: [BodyDraw] = []
        func add(_ from: Double, _ to: Double, _ t: VTransform) {
            let a = max(whole.lowerBound, from), b = min(whole.upperBound, to + bandOverlap)
            guard b > a else { return }
            var d = draw
            (d.band, d.transform) = (a...b, t)
            out.append(d)
        }
        add(-.infinity, first.y, .translation(first.by.x, first.by.y))
        for (a, b) in zip(shifts, shifts.dropFirst()) {
            let h = b.y - a.y, sx = (b.by.x - a.by.x) / h, sy = (b.by.y - a.by.y) / h
            add(a.y, b.y, VTransform(a: 1, b: 0, c: sx, d: 1 + sy, tx: a.by.x - sx * a.y, ty: a.by.y - sy * a.y))
        }
        add(last.y, .infinity, .translation(last.by.x, last.by.y))
        return out
    }

    /// The gesture she is playing over her painted whole body (`groups`: a body in one picture, with no parts to move).
    public struct PaintedClip: Sendable, Equatable {
        /// The clip's frame, her live head and face on it, and what lies over her head: bottom first.
        public var draws: [BodyDraw]
        /// The clip is fully in: the painted body under it is not drawn (it would show round her moving arms).
        public var covers: Bool
    }

    /// What to draw over the painted body while a clip plays, nil when none does. The painted body stays whole
    /// underneath as the clip fades in and out, as in bodyDrawList; her live head starts where the painted head is
    /// drawn (`headPlacement`), so nothing jumps where the two meet.
    public func paintedClip(for frame: AliveFrame) -> PaintedClip? {
        guard let rig = body, let now = frame.body.clip, let c = clip(now.name), let shown = c.play(elapsed: now.elapsed),
              c.frames.indices.contains(shown.frame) else { return nil }
        let place = headPlacement(frame)
        let resting = VTransform.rotation(place.roll, about: VPoint(place.about.x, place.about.y))
            .then(.translation(place.dx, place.dy))
        let whole = VRect(x: 0, y: 0, width: canvas.width, height: canvas.height)
        let f = c.frames[shown.frame]
        var draws = [BodyDraw(file: f.file, rect: whole, transform: .identity, opacity: shown.opacity)]
        if !c.ownHead {
            let t = Self.headOnClip(resting, rig: rig, c, shown: shown, canvas: canvas)
            for part in rig.parts where part.bone == "head" {
                draws.append(BodyDraw(file: part.file, rect: VRect(x: part.x, y: part.y, width: part.width, height: part.height),
                                      transform: t, opacity: 1, feather: c.feather ?? BodyClip.defaultFeather))
            }
            for drawn in drawnPatches(for: frame) {
                guard let file = drawn.patch.file else { continue }
                let p = drawn.patch
                draws.append(BodyDraw(file: file, rect: VRect(x: p.x, y: p.y, width: p.width, height: p.height),
                                      transform: t, opacity: drawn.opacity))
            }
        }
        if let front = f.front {
            draws.append(BodyDraw(file: front, rect: whole, transform: .identity, opacity: shown.opacity))
        }
        return PaintedClip(draws: draws, covers: shown.opacity >= 1)
    }

    /// How far a gesture's frame has her neck from where she stands, canvas pixels (by how solid the gesture is).
    public func clipHeadShift(for frame: AliveFrame) -> VPoint {
        guard let rig = body, let now = frame.body.clip, let c = clip(now.name), let shown = c.play(elapsed: now.elapsed),
              let neck = rig.joint("neck"), c.neckTrack.indices.contains(shown.frame) else { return VPoint(0, 0) }
        let n = c.neckTrack[shown.frame]
        return VPoint(n.x * canvas.width / c.canvas.width - neck.x, n.y * canvas.height / c.canvas.height - neck.y) * shown.opacity
    }

    /// Her head's transform on a clip frame: her live head as it is (turn, tilt, nod, about her neck, its size kept),
    /// its neck moved by as much as the frame's neck point is off her standing neck (so her nods go on in a clip, and
    /// nothing jumps where it starts) and turned toward its angle, both by how solid the clip is (an
    /// angle and a point mixed, never the matrix's entries, so she never shrinks part way).
    static func headOnClip(_ idle: VTransform, rig: BodyRig, _ clip: BodyClip, shown: (frame: Int, opacity: Double),
                           canvas: Canvas) -> VTransform {
        guard let neck = rig.joint("neck"), shown.frame < clip.neckTrack.count else { return idle }
        let n = clip.neckTrack[shown.frame]
        let at = VPoint(n.x * canvas.width / clip.canvas.width, n.y * canvas.height / clip.canvas.height)
        let liveNeck = idle.apply(neck)
        let k = shown.opacity
        let to = liveNeck + VPoint((at.x - neck.x) * k, (at.y - neck.y) * k)
        return idle.then(.translation(-liveNeck.x, -liveNeck.y)).then(.rotation(n.angle * k)).then(.translation(to.x, to.y))
    }
}

// MARK: frames for the art tool's renderer

/// What one frame of the body rig is, written out for art/bodyrig.py (`render`, and its parity test): the posed
/// joints and transforms the rig reads, the face patches the frame asks for, and the draw list the apps draw.
public struct BodyRigFrameRecord: Codable, Sendable, Equatable {
    public struct Face: Codable, Sendable, Equatable {
        public var file: String
        public var x: Double, y: Double, width: Double, height: Double
        public var opacity: Double
    }

    public struct Draw: Codable, Sendable, Equatable {
        public var file: String
        public var x: Double, y: Double, width: Double, height: Double
        /// a, b, c, d, tx, ty (VTransform's layout).
        public var transform: [Double]
        public var opacity: Double
        /// A skinned arm's torso, upper arm and forearm bones (same layout); nil for a rigid part.
        public var skin: [[Double]]?
        /// Her head on a clip: the feathered band at the rect's bottom, canvas pixels; nil for none.
        public var feather: Double?
        /// The part of the image drawn, top and bottom, canvas pixels; nil for all of it.
        public var band: [Double]? = nil
    }

    /// The face this frame asks for (AliveFrame's eyes, brows, mouth and its cross-fade, blush; raw values).
    public struct Look: Codable, Sendable, Equatable {
        public var eyes: String
        public var brows: String
        public var mouth: String
        public var mouthFrom: String?
        public var mouthMix: Double
        public var blush: Bool
        /// How solid the brows are (AliveFrame.browMix); nil: solid.
        public var browMix: Double? = nil

        enum CodingKeys: String, CodingKey {
            case eyes, brows, mouth, blush
            case browMix = "brow_mix"
            case mouthFrom = "mouth_from"
            case mouthMix = "mouth_mix"
        }
    }

    /// The clip this frame (BodyClip.swift): its name and seconds in.
    public struct Clip: Codable, Sendable, Equatable {
        public var name: String
        public var elapsed: Double
        /// How her living pose moves its picture: at each height (canvas pixels) how far ([y, x, y]). Empty: as drawn.
        public var shifts: [[Double]]? = nil
    }

    public var joints: [String: AliveManifest.Point]
    public var look: Look?
    public var clip: Clip?
    public var head: [Double]
    public var upper: [Double]
    public var lower: [Double]
    public var hairSwing: Double
    public var skirtSwing: Double
    public var face: [Face]
    public var draws: [Draw]

    enum CodingKeys: String, CodingKey {
        case joints, look, clip, head, upper, lower, face, draws
        case hairSwing = "hair_swing"
        case skirtSwing = "skirt_swing"
    }

    static func numbers(_ t: VTransform) -> [Double] { [t.a, t.b, t.c, t.d, t.tx, t.ty] }

    public init(joints posed: BodyJoints, frame: AliveFrame? = nil, face: [AliveManifest.DrawnPatch],
                draws: [AliveManifest.BodyDraw]) {
        clip = frame?.body.clip.map { Clip(name: $0.name.rawValue, elapsed: $0.elapsed) }
        look = frame.map { Look(eyes: $0.eyes.rawValue, brows: $0.brows.rawValue, mouth: $0.mouth.rawValue,
                                mouthFrom: $0.mouthFrom?.rawValue, mouthMix: $0.mouthMix, blush: $0.blush,
                                browMix: $0.browMix < 1 ? $0.browMix : nil) }
        var points: [String: AliveManifest.Point] = [:]
        for name in AliveManifest.BodyRig.requiredJoints {
            if let p = posed.point(name) { points[name] = AliveManifest.Point(x: p.x, y: p.y) }
        }
        joints = points
        head = Self.numbers(posed.head)
        upper = Self.numbers(posed.upper)
        lower = Self.numbers(posed.lower)
        hairSwing = posed.hairSwing
        skirtSwing = posed.skirtSwing
        self.face = face.compactMap { d in
            d.patch.file.map { Face(file: $0, x: d.patch.x, y: d.patch.y, width: d.patch.width, height: d.patch.height,
                                    opacity: d.opacity) }
        }
        self.draws = draws.map {
            Draw(file: $0.file, x: $0.rect.x, y: $0.rect.y, width: $0.rect.width, height: $0.rect.height,
                 transform: Self.numbers($0.transform), opacity: $0.opacity,
                 skin: $0.skin.map { $0.bones.all.map(Self.numbers) }, feather: $0.feather > 0 ? $0.feather : nil,
                 band: $0.band.map { [$0.lowerBound, $0.upperBound] })
        }
    }
}

/// A run of frames for one pack's rig: the rest pose they are measured from, then each frame.
public struct BodyRigFrames: Codable, Sendable, Equatable {
    public var rig: AliveManifest.BodyRig
    public var rest: BodyRigFrameRecord
    public var frames: [BodyRigFrameRecord]
    /// BodySkeleton's waist (body space): the skirt follows how the lower body moves it.
    public var skeletonWaist: AliveManifest.Point
    /// The pack's face layers the frames' face patches come from.
    public var layers: [String: AliveManifest.Layer]
    /// The pack's canvas and its whole-figure clips.
    public var canvas: AliveManifest.Canvas?
    public var clips: [AliveManifest.BodyClip]?

    enum CodingKeys: String, CodingKey {
        case rig, rest, frames, layers, canvas, clips
        case skeletonWaist = "skeleton_waist"
    }

    /// The frames of `manifest`'s body for these director frames; nil when it has no body.
    public init?(manifest: AliveManifest, frames: [AliveFrame]) {
        guard let rig = manifest.body else { return nil }
        self.rig = rig
        rest = BodyRigFrameRecord(joints: .rest, face: [], draws: [])
        skeletonWaist = AliveManifest.Point(x: BodySkeleton.waist.x, y: BodySkeleton.waist.y)
        layers = manifest.layers
        canvas = manifest.canvas
        clips = manifest.clips
        self.frames = frames.map { frame in
            var r = BodyRigFrameRecord(joints: BodyJoints.posed(frame), frame: frame, face: manifest.drawnPatches(for: frame),
                                       draws: manifest.bodyDrawList(for: frame) ?? [])
            if r.clip != nil { r.clip?.shifts = manifest.clipShifts(frame.body).map { [$0.y, $0.by.x, $0.by.y] } }
            return r
        }
    }
}
