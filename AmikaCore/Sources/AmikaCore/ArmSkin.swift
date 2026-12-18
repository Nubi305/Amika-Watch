import Foundation

// Her painted arms, skinned (alive-body step 4). The person on the rigid-part preview: "Better but the arms are cut
// off": a rigid upper arm, forearm and hand tear apart at the shoulder and elbow once they turn. So a pack may carry
// each arm as ONE image, shoulder to fingertips, and every pixel of it moves by a blend of three bones (linear blend
// skinning): the torso, the upper arm (a turn about the shoulder, then the torso) and the forearm (a turn about the
// elbow, then the upper arm); the hand rides the forearm. The weights come from where a pixel sits along
// shoulder → elbow → wrist: the torso's fades out over the first `torsoFade` pixels below the shoulder, and the
// forearm's ramps in across the elbow, ±`elbowBlend` pixels.
//
// Drawing needs the inverse (for each pixel on screen, where on the painting it comes from). It has no closed form,
// so it is found the way the lead's private preview does: three starts (each bone's own inverse), each refined by a
// damped fixed-point step, kept where the residual is under `tolerance` and the painting is opaque there; where the
// arm folds over itself, the start with more forearm weight wins. The step is taken in the start bone's frame,
// p ← p + 0.85·M⁻¹(q − T(p)): on a made-up arm, every 3 px over the whole angle range, the plain
// p ← p + 0.85·(q − T(p)) found no source for 3,974 of 125,356 painted pixels (3.2%), the bone-frame step for none
// (art/test_bodyrig.py measures both). The apps run the same steps per pixel in a Metal shader
// (AmikaPhone/Pet/ArmSkin.metal) from `shaderUniforms`.

public struct ArmSkin: Sendable, Equatable {
    public enum Side: String, Sendable, Codable { case left, right }

    /// How far each joint turns from the painted pose, degrees: negative shoulder lifts the arm away from her body,
    /// positive elbow bends it (hand on hip ≈ shoulder −38°, elbow +80°). Zero is exactly the painting.
    public static let shoulderRange = -45.0...20.0
    public static let elbowRange = 0.0...100.0
    /// How far her painted arm moves as drawn: small sways only (degrees, as above). Bigger moves are clips.
    public static let swayShoulder = -6.0...4.0
    public static let swayElbow = 0.0...10.0
    /// Canvas pixels.
    public static let torsoFade = 16.0
    public static let elbowBlend = 34.0
    public static let tolerance = 0.75
    public static let iterations = 12
    public static let step = 0.85

    public var side: Side
    /// The painted pose's joints, canvas pixels.
    public var shoulder: VPoint
    public var elbow: VPoint
    public var wrist: VPoint

    public init(side: Side, shoulder: VPoint, elbow: VPoint, wrist: VPoint) {
        (self.side, self.shoulder, self.elbow, self.wrist) = (side, shoulder, elbow, wrist)
    }

    /// Screen rotation per degree of joint angle: her screen-left arm turns the other way from her screen-right one.
    public var sign: Double { side == .left ? -1 : 1 }

    /// The three bones this frame, canvas pixels.
    public struct Bones: Sendable, Equatable {
        public var torso: VTransform
        public var upper: VTransform
        public var forearm: VTransform

        public var all: [VTransform] { [torso, upper, forearm] }
    }

    public func bones(torso: VTransform, shoulderDeg: Double, elbowDeg: Double) -> Bones {
        let upper = VTransform.rotation(sign * Self.clamp(shoulderDeg, Self.shoulderRange), about: shoulder).then(torso)
        let forearm = VTransform.rotation(sign * Self.clamp(elbowDeg, Self.elbowRange), about: elbow).then(upper)
        return Bones(torso: torso, upper: upper, forearm: forearm)
    }

    static func clamp(_ v: Double, _ r: ClosedRange<Double>) -> Double { min(r.upperBound, max(r.lowerBound, v)) }

    static func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)
    }

    /// How far along shoulder → elbow → wrist a painted pixel sits, canvas pixels (the nearer segment's projection).
    public func arc(_ p: VPoint) -> Double {
        func project(_ a: VPoint, _ b: VPoint) -> (t: Double, distance: Double) {
            let d = b - a
            let t = min(1, max(0, ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / max(1e-9, d.x * d.x + d.y * d.y)))
            return (t, (p - (a + d * t)).length)
        }
        let upper = (elbow - shoulder).length
        let (t1, d1) = project(shoulder, elbow)
        let (t2, d2) = project(elbow, wrist)
        return d1 <= d2 ? t1 * upper : upper + t2 * (wrist - elbow).length
    }

    /// The torso's, the upper arm's and the forearm's weight of a painted pixel; they sum to 1.
    public func weights(_ p: VPoint) -> (torso: Double, upper: Double, forearm: Double) {
        let s = arc(p)
        let upper = (elbow - shoulder).length
        let t = 1 - Self.smoothstep(0, Self.torsoFade, s)
        let f = Self.smoothstep(upper - Self.elbowBlend, upper + Self.elbowBlend, s)
        return (t, (1 - t) * (1 - f), (1 - t) * f)
    }

    /// Where a painted pixel is drawn this frame.
    public func forward(_ p: VPoint, _ bones: Bones) -> VPoint {
        let w = weights(p)
        let a = bones.torso.apply(p), b = bones.upper.apply(p), c = bones.forearm.apply(p)
        return VPoint(w.torso * a.x + w.upper * b.x + w.forearm * c.x, w.torso * a.y + w.upper * b.y + w.forearm * c.y)
    }

    /// Which painted pixel shows at `q` this frame, or nil (nothing of the arm there). `opaque` says whether the
    /// painting has the arm at a point.
    public func inverse(_ q: VPoint, _ bones: Bones, opaque: (VPoint) -> Bool) -> VPoint? {
        var best: (p: VPoint, forearm: Double)?
        for bone in bones.all {
            guard let back = bone.inverted else { continue }
            var p = back.apply(q)
            for _ in 0..<Self.iterations {
                let r = q - forward(p, bones)
                p = p + VPoint(back.a * r.x + back.c * r.y, back.b * r.x + back.d * r.y) * Self.step
            }
            guard (q - forward(p, bones)).length < Self.tolerance, opaque(p) else { continue }
            let f = weights(p).forearm
            if best == nil || f > best!.forearm { best = (p, f) }
        }
        return best?.p
    }

    /// The joint angles that put her arm where the pose's joints are (the director's IK gives the targets), kept in
    /// range: the shoulder's turn from rest and the elbow's turn beyond the shoulder's.
    public func angles(rest: BodyJoints, posed: BodyJoints) -> (shoulder: Double, elbow: Double) {
        let names = side == .left ? ("shoulder_left", "elbow_left", "wrist_left")
                                  : ("shoulder_right", "elbow_right", "wrist_right")
        func direction(_ j: BodyJoints, _ a: String, _ b: String) -> Double {
            guard let p = j.point(a), let q = j.point(b) else { return 0 }
            return atan2(q.y - p.y, q.x - p.x) * 180 / .pi
        }
        let upper = AliveManifest.BodyRig.wrapped(direction(posed, names.0, names.1) - direction(rest, names.0, names.1))
        let fore = AliveManifest.BodyRig.wrapped(direction(posed, names.1, names.2) - direction(rest, names.1, names.2))
        let shoulderDeg = Self.clamp(sign * upper, Self.shoulderRange)
        let elbowDeg = Self.clamp(sign * AliveManifest.BodyRig.wrapped(fore - upper), Self.elbowRange)
        return (shoulderDeg, elbowDeg)
    }

    // MARK: the shader's inputs

    /// The floats ArmSkin.metal reads, in view space (`view` maps canvas pixels to the view's points):
    /// [0..<18] the torso's, upper arm's and forearm's forward transforms (a, b, c, d, tx, ty each),
    /// [18..<30] the linear part of each one's inverse (a, b, c, d), [30..<36] shoulder, elbow, wrist,
    /// [36] torso fade, [37] elbow blend, [38] tolerance (view points), [39] the upper arm's length.
    public func shaderUniforms(_ bones: Bones, view: VTransform) -> [Float]? {
        guard let back = view.inverted else { return nil }
        let k = view.lengthScale
        var out: [Float] = []
        let moved = bones.all.map { back.then($0).then(view) }
        for m in moved { out += [m.a, m.b, m.c, m.d, m.tx, m.ty].map { Float($0) } }
        for m in moved {
            guard let i = m.inverted else { return nil }
            out += [i.a, i.b, i.c, i.d].map { Float($0) }
        }
        for p in [shoulder, elbow, wrist].map(view.apply) { out += [Float(p.x), Float(p.y)] }
        out += [Float(Self.torsoFade * k), Float(Self.elbowBlend * k), Float(Self.tolerance * k),
                Float((elbow - shoulder).length * k)]
        return out
    }

    /// ArmSkin.metal's steps, in Float, on `shaderUniforms` (tests check it against `inverse`).
    public static func shaderInverse(_ q: (Float, Float), _ u: [Float], opaque: ((Float, Float)) -> Bool) -> (Float, Float)? {
        guard u.count == 40 else { return nil }
        func smooth(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
            let t = min(1, max(0, (x - e0) / (e1 - e0)))
            return t * t * (3 - 2 * t)
        }
        let s = (u[30], u[31]), e = (u[32], u[33]), w = (u[34], u[35])
        func project(_ p: (Float, Float), _ a: (Float, Float), _ b: (Float, Float)) -> (Float, Float) {
            let d = (b.0 - a.0, b.1 - a.1)
            let t = min(1, max(0, ((p.0 - a.0) * d.0 + (p.1 - a.1) * d.1) / max(1e-9, d.0 * d.0 + d.1 * d.1)))
            let x = p.0 - (a.0 + d.0 * t), y = p.1 - (a.1 + d.1 * t)
            return (t, (x * x + y * y).squareRoot())
        }
        func weights(_ p: (Float, Float)) -> (Float, Float, Float) {
            let (t1, d1) = project(p, s, e)
            let (t2, d2) = project(p, e, w)
            let lower = ((w.0 - e.0) * (w.0 - e.0) + (w.1 - e.1) * (w.1 - e.1)).squareRoot()
            let arc = d1 <= d2 ? t1 * u[39] : u[39] + t2 * lower
            let t = 1 - smooth(0, u[36], arc)
            let f = smooth(u[39] - u[37], u[39] + u[37], arc)
            return (t, (1 - t) * (1 - f), (1 - t) * f)
        }
        func forward(_ p: (Float, Float)) -> (Float, Float) {
            let wt = weights(p)
            var x: Float = 0, y: Float = 0
            for (i, k) in [wt.0, wt.1, wt.2].enumerated() {
                let m = Array(u[(i * 6)..<(i * 6 + 6)])
                x += k * (m[0] * p.0 + m[2] * p.1 + m[4])
                y += k * (m[1] * p.0 + m[3] * p.1 + m[5])
            }
            return (x, y)
        }
        var best: ((Float, Float), Float)?
        for i in 0..<3 {
            let m = Array(u[(i * 6)..<(i * 6 + 6)])
            let b = Array(u[(18 + i * 4)..<(18 + i * 4 + 4)])
            var p = (b[0] * (q.0 - m[4]) + b[2] * (q.1 - m[5]), b[1] * (q.0 - m[4]) + b[3] * (q.1 - m[5]))
            for _ in 0..<iterations {
                let f = forward(p)
                let r = (q.0 - f.0, q.1 - f.1)
                p = (p.0 + Float(step) * (b[0] * r.0 + b[2] * r.1), p.1 + Float(step) * (b[1] * r.0 + b[3] * r.1))
            }
            let f = forward(p)
            let residual = ((q.0 - f.0) * (q.0 - f.0) + (q.1 - f.1) * (q.1 - f.1)).squareRoot()
            guard residual < u[38], opaque(p) else { continue }
            let fw = weights(p).2
            if best == nil || fw > best!.1 { best = (p, fw) }
        }
        return best?.0
    }
}

extension AliveManifest.BodyRig {
    /// The skinned arm of a part whose bone is `arm_left` or `arm_right`, from the rig's painted joints.
    public func armSkin(for part: Part) -> ArmSkin? {
        let side: ArmSkin.Side
        switch part.bone {
        case "arm_left": side = .left
        case "arm_right": side = .right
        default: return nil
        }
        let n = side.rawValue
        guard let s = joint("shoulder_\(n)"), let e = joint("elbow_\(n)"), let w = joint("wrist_\(n)") else { return nil }
        return ArmSkin(side: side, shoulder: s, elbow: e, wrist: w)
    }

    /// Where a skinned arm can be drawn this frame, canvas pixels: every pixel is a blend of its three bones' moves, so
    /// it lies within the box around the painting moved by each bone (the shader's work is limited to it).
    public func armReach(for part: Part, bones: ArmSkin.Bones) -> VRect {
        ArmSkin.reach(of: VRect(x: part.x, y: part.y, width: part.width, height: part.height), bones: bones)
    }

    /// A skinned arm's bones this frame: the torso as the drawn upper body, the joints at the pose's angles.
    public func armBones(for part: Part, joints posed: BodyJoints) -> ArmSkin.Bones? {
        guard let skin = armSkin(for: part) else { return nil }
        var torsoPart = part
        torsoPart.bone = "torso"
        let torso = transform(for: torsoPart, joints: posed)
        let a = skin.angles(rest: .rest, posed: posed)
        // Drawn, the painted arm keeps to small sways (the lead, step 5: big moves are whole-figure clips).
        return skin.bones(torso: torso, shoulderDeg: ArmSkin.clamp(a.shoulder, ArmSkin.swayShoulder),
                          elbowDeg: ArmSkin.clamp(a.elbow, ArmSkin.swayElbow))
    }
}

extension ArmSkin {
    /// The box a painting in `rect` can reach bent by `bones`, canvas pixels (BodyRig.armReach).
    public static func reach(of rect: VRect, bones: Bones) -> VRect {
        let corners = [VPoint(rect.x, rect.y), VPoint(rect.x + rect.width, rect.y), VPoint(rect.x, rect.y + rect.height),
                       VPoint(rect.x + rect.width, rect.y + rect.height)]
        let moved = bones.all.flatMap { b in corners.map { b.apply($0) } }
        let xs = moved.map(\.x), ys = moved.map(\.y)
        let (x0, y0) = ((xs.min() ?? 0).rounded(.down) - 1, (ys.min() ?? 0).rounded(.down) - 1)
        return VRect(x: x0, y: y0, width: (xs.max() ?? 0).rounded(.up) + 1 - x0, height: (ys.max() ?? 0).rounded(.up) + 1 - y0)
    }
}
