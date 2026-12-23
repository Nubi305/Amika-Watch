import Foundation

// Her whole drawn body, bent live (docs/briefs/live-bend.md, step 1). A pack that is a body in ONE picture has no hips
// to move and no shoulders to tilt, so the app could only lean the whole of it (AliveManifest.figureLean). The person
// approved a film in which one drawing of her is bent: weight from leg to leg, shoulders answering the hips, breath in
// the chest, the head turning, hair arriving late. This is that film's arithmetic as one field over her canvas:
//
//     BodyBend.Field.source(q): which point of the finished picture is shown at canvas point q.
//
// It answers in three steps, the outermost move undone first, each a sum of smooth terms read at the point it is
// given (so the app's shader needs one pass and no search; AmikaPhone/Pet/BodyBend.metal follows `shaderSource`):
//   1. her body: hips, sink, pelvis, lean, shoulders, breath, a shrug, leaning in;
//   2. what hangs from it: the head's own turn and shift (fading out through her neck), hair at the sides, the hem;
//   3. her face: a dome inside an ellipse a little larger than the face, which is what makes one drawing turn.
// Every length is canvas pixels and comes from her own measures (`Measures`: the manifest's full_body, head.pivot,
// the body rig's joints and the groups' boxes when a pack has them); the sizes that worked in the film (a figure 1546
// px from neck to feet) are scaled by `Measures.scale`, never used as they are. A pose of zeros is exactly the
// picture. Below her ankles nothing moves, ever.
//
// `BodyBend.Driver` turns the director's frame into the pose: hips lead, her chest follows late and settles, her
// shoulders answer the other way, her head trails her chest, hair and hem come from the springs BodyLife already runs.
//
// Ideas taken, no code (R-017): Live2D Cubism's warp deformers (a bent picture, not a rig), the animator's order of
// arrival (hips, chest, head, tips) and moving holds.

public enum BodyBend {
    /// Smoothstep from `a` (0) to `b` (1); `a` may be the larger (a ramp going up her body, where y falls).
    @inline(__always) static func ramp(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    /// `x` as it is out to `a` from the middle, then running out so it never passes `limit`: a turn about her spine
    /// is a true turn on her, and cannot shear what is far to her side (hair held out, a raised hand).
    @inline(__always) static func tame(_ x: Double, _ a: Double, _ limit: Double) -> Double {
        let over = abs(x) - a
        guard over > 0 else { return x }
        let far = a + over / (1 + over / (limit - a))
        return x < 0 ? -far : far
    }

    /// The face's dome: `(1 - ρ²)^0.75` out to ρ = `domeKnee` (the film's shape), then a parabola that lands on zero
    /// with no slope at ρ = `domeEnd`. The film's shape alone has an endless slope on its outline (a fold one pixel
    /// wide); the parabola keeps the slope it had at the knee and lets it run out. `r` is 0 at the face's middle and
    /// 1 on the outer ellipse (`Measures.faceRx`, `faceRy`), so ρ = r · domeEnd.
    public static let domeKnee = 0.9
    public static let domePower = 0.75
    static let domeKneeValue = pow(1 - domeKnee * domeKnee, domePower)
    static let domeKneeSlope = 2 * domePower * domeKnee * pow(1 - domeKnee * domeKnee, domePower - 1)
    static let domeTail = 2 * domeKneeValue / domeKneeSlope
    public static let domeEnd = domeKnee + domeTail

    @inline(__always) static func dome(r2: Double) -> Double {
        guard r2 < 1 else { return 0 }
        let rho = r2.squareRoot() * domeEnd
        if rho <= domeKnee {
            let one = 1 - rho * rho
            let root = one.squareRoot()
            return root * root.squareRoot()   // one^0.75
        }
        let t = 1 - (rho - domeKnee) / domeTail
        return domeKneeValue * t * t
    }

    // MARK: her measures

    /// Where her parts are, canvas pixels (y down). Made from a manifest (`init(manifest:)`); the art's owner may
    /// correct any of them by name (`set(_:to:)`, the `amika-bend` command's `--measures`).
    public struct Measures: Sendable, Equatable {
        /// The film's figure: 1546 px from her neck (head.pivot) to her feet. `scale` is hers over that.
        public static let filmNeckToFeet = 1546.0

        public var canvasWidth: Double
        public var canvasHeight: Double
        /// Her size beside the film's figure: every px size below is the film's times this.
        public var scale: Double
        public var headTopY: Double
        public var feetY: Double
        /// Nothing moves below this.
        public var ankleY: Double
        /// The pelvis's tip fades out here, down her thighs.
        public var thighY: Double
        public var hipY: Double
        public var waistY: Double
        /// The pelvis's tip fades out here, above her waist.
        public var loinY: Double
        public var ribsY: Double
        /// The middle of her chest: her shoulders tilt about it.
        public var chestY: Double
        public var shoulderY: Double
        /// Her neck (head.pivot): her head rolls about it.
        public var neckX: Double
        public var neckY: Double
        public var chinY: Double
        /// Her spine's x above the waist, and the middle of her hips.
        public var spineX: Double
        public var hipX: Double
        /// From her spine to a shoulder.
        public var shoulderHalf: Double
        /// The face's middle (about the nose) and the outer ellipse, a little larger than the face: nothing of the
        /// turn's dome moves on or outside it.
        public var faceX: Double
        public var faceY: Double
        public var faceRx: Double
        public var faceRy: Double
        /// How far the middle of her face travels at a turn (a nod) of 90 degrees: the dome's size.
        public var turnReach: Double
        public var nodReach: Double
        /// Hair at her sides: it swings from `hairTopY` (not at all) to `hairEndY` (most), between `hairInner` and
        /// `hairOuter` from the face's middle, and is still again at `hairTailY`.
        public var hairTopY: Double
        public var hairEndY: Double
        public var hairTailY: Double
        public var hairInner: Double
        public var hairOuter: Double
        /// Her skirt: from its band (not at all) to the hem (most), `skirtHalf` wide each side of her hips; still
        /// again at `skirtTailY`. `skirtHalf` 0: no skirt.
        public var skirtTopY: Double
        public var skirtHemY: Double
        public var skirtTailY: Double
        public var skirtHalf: Double

        /// Every measure by the name the command reads and writes.
        public static let names: [(name: String, path: WritableKeyPath<Measures, Double> & Sendable)] = [
            ("canvas_width", \.canvasWidth), ("canvas_height", \.canvasHeight), ("scale", \.scale),
            ("head_top_y", \.headTopY), ("feet_y", \.feetY), ("ankle_y", \.ankleY), ("thigh_y", \.thighY),
            ("hip_y", \.hipY), ("waist_y", \.waistY), ("loin_y", \.loinY), ("ribs_y", \.ribsY), ("chest_y", \.chestY),
            ("shoulder_y", \.shoulderY), ("neck_x", \.neckX), ("neck_y", \.neckY),
            ("chin_y", \.chinY), ("spine_x", \.spineX), ("hip_x", \.hipX), ("shoulder_half", \.shoulderHalf),
            ("face_x", \.faceX), ("face_y", \.faceY), ("face_rx", \.faceRx), ("face_ry", \.faceRy),
            ("turn_reach", \.turnReach), ("nod_reach", \.nodReach), ("hair_top_y", \.hairTopY),
            ("hair_end_y", \.hairEndY), ("hair_tail_y", \.hairTailY), ("hair_inner", \.hairInner),
            ("hair_outer", \.hairOuter), ("skirt_top_y", \.skirtTopY), ("skirt_hem_y", \.skirtHemY),
            ("skirt_tail_y", \.skirtTailY), ("skirt_half", \.skirtHalf),
        ]

        public var named: [String: Double] {
            Dictionary(uniqueKeysWithValues: Self.names.map { ($0.name, self[keyPath: $0.path]) })
        }

        /// Corrects one measure by name; false for a name that is none of them or a value that is no number.
        @discardableResult public mutating func set(_ name: String, to value: Double) -> Bool {
            guard value.isFinite, let entry = Self.names.first(where: { $0.name == name }) else { return false }
            self[keyPath: entry.path] = value
            return true
        }

        /// Why these measures cannot be bent, nil when they can: her parts in order down the canvas, sizes above zero.
        public var problem: String? {
            let down = [headTopY, chinY, shoulderY, ribsY, loinY, waistY, hipY, thighY, ankleY, feetY]
            guard down.allSatisfy(\.isFinite), zip(down, down.dropFirst()).allSatisfy({ $0 < $1 }) else {
                return "her parts are not in order from head to feet"
            }
            guard chinY <= neckY, neckY < ribsY, shoulderY < chestY, chestY < ribsY else { return "neck or chest" }
            guard scale > 0, faceRx > 0, faceRy > 0, shoulderHalf > 0, hairInner > 0, hairOuter > hairInner,
                  skirtHalf >= 0 else { return "a size is not above zero" }
            guard faceY > headTopY, faceY < neckY, hairTopY < hairEndY, hairEndY < hairTailY, skirtTopY < skirtHemY,
                  skirtHemY < skirtTailY else { return "face, hair or skirt" }
            return nil
        }

        /// From what a pack says of her: `full_body` and `head.pivot` are needed (nil without them); the body rig's
        /// joints and the groups' boxes are used when the pack has them, else the proportions of a standing figure.
        public init?(manifest: AliveManifest) {
            guard let full = manifest.fullBody, let head = manifest.head else { return nil }
            let neck = head.pivot
            let rig = manifest.body
            let waist = rig?.joints["waist"]?.y ?? full.waistY
            let torso = waist - neck.y
            let leg = full.feetY - waist
            let headHeight = neck.y - full.headTopY
            guard torso > 0, leg > 0, headHeight > 0 else { return nil }
            func joints(_ a: String, _ b: String) -> (Point, Point)? {
                guard let p = rig?.joints[a], let q = rig?.joints[b] else { return nil }
                return (p, q)
            }
            typealias Point = AliveManifest.Point
            canvasWidth = manifest.canvas.width
            canvasHeight = manifest.canvas.height
            scale = (full.feetY - neck.y) / Self.filmNeckToFeet
            headTopY = full.headTopY
            feetY = full.feetY
            waistY = waist
            neckX = neck.x
            neckY = neck.y
            spineX = neck.x
            ankleY = full.feetY - 0.06 * leg
            if let (l, r) = joints("hip_left", "hip_right") {
                hipY = (l.y + r.y) / 2
                hipX = (l.x + r.x) / 2
            } else {
                hipY = waist + 0.17 * leg
                hipX = neck.x
            }
            thighY = hipY + 0.45 * (ankleY - hipY)
            loinY = waist - 0.25 * torso
            if let (l, r) = joints("shoulder_left", "shoulder_right") {
                shoulderY = (l.y + r.y) / 2
                shoulderHalf = abs(r.x - l.x) / 2
            } else {
                shoulderY = neck.y + 0.18 * torso
                shoulderHalf = 0.33 * torso
            }
            ribsY = neck.y + 0.62 * torso
            chestY = (shoulderY + ribsY) / 2
            chinY = neck.y - 0.08 * headHeight
            // The outer ellipse: its lower edge a little under her chin, a little wider than her face.
            faceRx = 0.36 * headHeight
            faceRy = 0.36 * headHeight
            faceX = neck.x
            faceY = chinY + 0.02 * headHeight - faceRy
            // Hair's own sizes stay with her face.
            let face = faceRx
            // Her head's own picture says how large her head is: the dome's film shape ends at 0.46 of its width and 0.49
            // of its height from its middle (the sizes that worked on a person's own art), never as low as her shoulders.
            if let box = manifest.groups?.first(where: { $0.name == "head" }) {
                let (cx, cy) = (box.x + box.width / 2, box.y + box.height / 2)
                let reach = min(0.49 * box.height * BodyBend.domeEnd, shoulderY - cy - 1)
                if abs(cx - neck.x) < 0.25 * box.width, cy > headTopY, cy < chinY, reach > 0.5 * faceRy {
                    (faceX, faceY) = (cx, cy)
                    faceRx = 0.46 * box.width * BodyBend.domeEnd
                    faceRy = reach
                }
            }
            turnReach = 0.913 * faceRx / BodyBend.domeEnd      // 0.42 of the head picture's width
            nodReach = 0.8 * min(turnReach, 0.913 * faceRy / BodyBend.domeEnd)
            // Hair: long-hair bands and back hair say how far down it hangs and how wide; else to her ribs.
            let hair = (manifest.groups ?? []).filter { $0.name.hasPrefix("hair_band_") || $0.name == "back_hair" }
            hairTopY = faceY
            hairInner = 0.75 * face
            if let low = hair.map({ $0.y + $0.height }).max(), low > shoulderY {
                hairEndY = min(low, hipY)
                hairOuter = max(2 * face, hair.map { max(abs($0.x - neck.x), abs($0.x + $0.width - neck.x)) }.max() ?? 0)
            } else {
                hairEndY = ribsY
                hairOuter = 2.2 * face
            }
            hairTailY = hairEndY + 0.08 * torso
            if let skirt = manifest.groups?.first(where: { $0.name == "skirt" }), skirt.width > 0, skirt.height > 0 {
                skirtTopY = skirt.y
                skirtHemY = skirt.y + skirt.height
                skirtHalf = skirt.width / 2
            } else {
                skirtTopY = waist
                skirtHemY = hipY + 0.42 * (ankleY - hipY)
                skirtHalf = 0.5 * torso
            }
            skirtTailY = min(ankleY, skirtHemY + 0.12 * leg)
            if problem != nil { return nil }
        }

        /// Her head and neck moved by `d` (a gesture's frame has them there), held to where her parts stay in order.
        public func headMoved(by d: VPoint) -> Measures {
            guard d != VPoint(0, 0) else { return self }
            let (wide, tall) = (0.6 * shoulderHalf, 0.5 * (shoulderY - chinY))
            let (dx, dy) = (BodyBend.tame(d.x, wide / 2, wide), BodyBend.tame(d.y, tall / 2, tall))
            var out = self
            for x in [\Measures.faceX, \.neckX] { out[keyPath: x] += dx }
            for y in [\Measures.faceY, \.neckY, \.chinY, \.headTopY] { out[keyPath: y] += dy }
            return out.problem == nil ? out : self
        }

        /// These measures on a canvas `k` times the size (tests: the field scales with her).
        public func scaled(by k: Double) -> Measures {
            var out = self
            for entry in Self.names { out[keyPath: entry.path] *= k }
            return out
        }
    }

    // MARK: a pose

    /// How she is bent this instant. Lengths are canvas pixels (the film's size times `Measures.scale`), turns are
    /// degrees, clockwise on screen. All zero: exactly the picture.
    public struct Pose: Sendable, Equatable {
        /// Her hips to screen right: nothing at her feet, all of it at her hips, fading out above her waist.
        public var hipShift = 0.0
        /// Her body from the hips up, lower (her knees give): nothing at her feet.
        public var sink = 0.0
        /// Her upper body to screen right, growing from her hips to her neck; her neck and head go with it.
        public var lean = 0.0
        /// Toward the person, 0...1: she grows a little above the waist and dips.
        public var leanIn = 0.0
        /// The in-breath, 0...1: her chest lifts and widens.
        public var breath = 0.0
        /// Both shoulders up (a laugh, the breath before she speaks).
        public var shrug = 0.0
        /// Her pelvis's tip and her shoulder line's tilt.
        public var pelvis = 0.0
        public var shoulders = 0.0
        /// Her head: turned to screen right, nodded down, rolled; and a shift of its own on top of the turn's.
        public var turn = 0.0
        public var nod = 0.0
        public var roll = 0.0
        public var headX = 0.0
        public var headY = 0.0
        /// Hair at her sides and her skirt's hem, to screen right at their free ends.
        public var hair = 0.0
        public var skirt = 0.0

        public init() {}

        public static let rest = Pose()

        public static let names: [(name: String, path: WritableKeyPath<Pose, Double> & Sendable)] = [
            ("hip_shift", \.hipShift), ("sink", \.sink), ("lean", \.lean), ("lean_in", \.leanIn), ("breath", \.breath),
            ("shrug", \.shrug), ("pelvis", \.pelvis), ("shoulders", \.shoulders), ("turn", \.turn), ("nod", \.nod),
            ("roll", \.roll), ("head_x", \.headX), ("head_y", \.headY), ("hair", \.hair), ("skirt", \.skirt),
        ]

        public var named: [String: Double] {
            Dictionary(uniqueKeysWithValues: Self.names.map { ($0.name, self[keyPath: $0.path]) })
        }

        /// A pose from names and numbers; nil for a name that is none of a pose's.
        public init?(named values: [String: Double]) {
            for (name, value) in values {
                guard value.isFinite, let entry = Self.names.first(where: { $0.name == name }) else { return nil }
                self[keyPath: entry.path] = value
            }
        }

        public var isRest: Bool { self == .rest }

        /// The pose `k` of the way from the picture to this one (a gesture's frames ease the bend out and in).
        public func eased(_ k: Double) -> Pose {
            var out = self
            for entry in Self.names { out[keyPath: entry.path] *= k }
            return out
        }

        /// The most each number may be, at the film's size: (least, most). Lengths are scaled by `Measures.scale`.
        /// The field holds every pose inside them (`Field.init`), so no caller can fold her.
        public static let limits: [(path: WritableKeyPath<Pose, Double> & Sendable, range: ClosedRange<Double>, length: Bool)] = [
            (\.hipShift, -26...26, true), (\.sink, sinkLimit, true), (\.lean, leanLimit, true), (\.leanIn, 0...1, false),
            (\.breath, 0...1, false), (\.shrug, -3...9, true), (\.pelvis, -3...3, false), (\.shoulders, -3...3, false),
            (\.turn, -12...12, false), (\.nod, -9...9, false), (\.roll, -5...5, false), (\.headX, -8...8, true),
            (\.headY, -5...5, true), (\.hair, -16...16, true), (\.skirt, -12...12, true),
        ]
        static let sinkLimit = -9.0...12.0
        static let leanLimit = -24.0...24.0

        /// This pose held inside `limits` for a figure of `scale`. Written out: it runs several times a frame, and going
        /// through the table's key paths was a third of all her idle work (BodyBendTests hold the two equal).
        public func limited(scale: Double) -> Pose {
            @inline(__always) func hold(_ v: Double, _ least: Double, _ most: Double, _ k: Double = 1) -> Double {
                v.isFinite ? min(most * k, max(least * k, v)) : 0
            }
            var out = self
            out.hipShift = hold(hipShift, -26, 26, scale)
            out.sink = hold(sink, -9, 12, scale)
            out.lean = hold(lean, -24, 24, scale)
            out.leanIn = hold(leanIn, 0, 1)
            out.breath = hold(breath, 0, 1)
            out.shrug = hold(shrug, -3, 9, scale)
            out.pelvis = hold(pelvis, -3, 3)
            out.shoulders = hold(shoulders, -3, 3)
            out.turn = hold(turn, -12, 12)
            out.nod = hold(nod, -9, 9)
            out.roll = hold(roll, -5, 5)
            out.headX = hold(headX, -8, 8, scale)
            out.headY = hold(headY, -5, 5, scale)
            out.hair = hold(hair, -16, 16, scale)
            out.skirt = hold(skirt, -12, 12, scale)
            return out
        }
    }

    /// The film's sizes (px at the film's size, or shares).
    public static let breathLift = 3.4
    public static let breathWiden = 0.006
    /// Her pelvis tips this many degrees per px of hip shift (at the film's size): the hip over her weight rises.
    public static let pelvisPerShift = 0.1
    /// The head's own shift: px (at the film's size) per degree of its turn.
    public static let headPerDegree = 0.62
    /// The same for a nod, as a share of how far the middle of her face travels.
    public static let nodShare = 0.4
    /// Her chin travels this much less than her nose in a turn.
    public static let chinLess = 0.35
    /// Beside her head its own moves run out between these shares of `faceRx` from the face's middle.
    public static let headNear = 1.15
    public static let headFar = 2.1
    /// Leaning in: she is this much larger at her neck, and her neck dips by `leanInDip` of that growth's rise.
    public static let leanInGrow = 0.012
    public static let leanInDip = 1.6

    // MARK: the field

    /// One pose's field over her canvas.
    public struct Field: Sendable, Equatable {
        public let measures: Measures
        /// The pose inside its limits.
        public private(set) var pose: Pose
        let pelvisSin: Double, pelvisCos1: Double
        let shouldersSin: Double, shouldersCos1: Double
        let rollSin: Double, rollCos1: Double
        let lift: Double, widen: Double, grow: Double
        private(set) var headDX: Double, headDY: Double
        let faceDX: Double, faceDY: Double

        public init(measures: Measures, pose: Pose) {
            self.measures = measures
            let p = pose.limited(scale: measures.scale)
            self.pose = p
            func turn(_ degrees: Double) -> (Double, Double) {
                let r = degrees * .pi / 180
                return (sin(r), cos(r) - 1)
            }
            (pelvisSin, pelvisCos1) = turn(p.pelvis)
            (shouldersSin, shouldersCos1) = turn(p.shoulders)
            (rollSin, rollCos1) = turn(p.roll)
            lift = BodyBend.breathLift * measures.scale * p.breath
            widen = BodyBend.breathWiden * p.breath
            grow = BodyBend.leanInGrow * p.leanIn
            faceDX = measures.turnReach * sin(p.turn * .pi / 180)
            faceDY = measures.nodReach * sin(p.nod * .pi / 180)
            headDX = BodyBend.headPerDegree * measures.scale * p.turn + p.headX
            headDY = BodyBend.nodShare * faceDY + p.headY
        }

        /// The same field with her body and her head put somewhere else: nothing turns, so no sine is worked out again.
        func moved(lean: Double, sink: Double, headX: Double, headY: Double) -> Field {
            var pose = self.pose
            (pose.lean, pose.sink, pose.headX, pose.headY) = (lean, sink, headX, headY)
            var out = self
            out.pose = pose.limited(scale: measures.scale)
            out.headDX = BodyBend.headPerDegree * measures.scale * out.pose.turn + out.pose.headX
            out.headDY = BodyBend.nodShare * faceDY + out.pose.headY
            return out
        }

        public var isIdentity: Bool { pose.isRest }

        /// Step 1, her body: how far the picture at `q` is moved.
        @inline(__always) func body(_ q: VPoint) -> VPoint {
            let m = measures
            let up = BodyBend.ramp(m.ankleY, m.hipY, q.y)
            guard up > 0 else { return VPoint(0, 0) }
            let aboveWaist = BodyBend.ramp(m.waistY, m.shoulderY, q.y)
            let torso = BodyBend.ramp(m.hipY, m.neckY, q.y)
            let chest = BodyBend.ramp(m.waistY, m.ribsY, q.y)
            let belowChin = 1 - BodyBend.ramp(m.shoulderY, m.chinY, q.y)
            let sx = q.x - m.spineX
            let half = m.shoulderHalf
            var dx = pose.hipShift * up * (1 - aboveWaist) + pose.lean * torso
            var dy = pose.sink * up - lift * chest
            dx += sx * widen * chest * belowChin
            // Her pelvis tips about the middle of her hips (the picture comes from the turn undone: q less its own
            // turning back, so what is drawn is turned, not turned and shrunk).
            let pelvis = BodyBend.ramp(m.thighY, m.hipY, q.y) * (1 - BodyBend.ramp(m.hipY, m.loinY, q.y))
            let (px, py) = (BodyBend.tame(q.x - m.hipX, half, 2 * half), q.y - m.hipY)
            dx += pelvis * (-pelvisCos1 * px - pelvisSin * py)
            dy += pelvis * (pelvisSin * px - pelvisCos1 * py)
            // Her shoulder line tilts about the middle of her chest; her arms hang from it.
            let girdle = BodyBend.ramp(m.hipY, m.ribsY, q.y) * belowChin
            let cy = q.y - m.chestY
            let gx = BodyBend.tame(sx, 1.2 * half, 2.2 * half)
            dx += girdle * (-shouldersCos1 * gx - shouldersSin * cy)
            dy += girdle * (shouldersSin * gx - shouldersCos1 * cy)
            // A shrug lifts her shoulders, not her neck.
            let shrug = BodyBend.ramp(m.ribsY, m.shoulderY, q.y) * belowChin
                * BodyBend.ramp(0.25 * half, 0.9 * half, abs(sx))
            dy -= pose.shrug * shrug
            // Leaning in: she grows about her waist and dips.
            let near = grow * BodyBend.ramp(m.waistY, m.neckY, q.y)
            dx += sx * near
            dy += (q.y - m.waistY + BodyBend.leanInDip * (m.waistY - m.neckY)) * near
            return VPoint(dx, dy)
        }

        /// Step 2, what hangs from her body: her head's roll and shift, hair at her sides, her hem.
        @inline(__always) func hanging(_ q: VPoint) -> VPoint {
            let m = measures
            let fx = abs(q.x - m.faceX)
            var dx = 0.0, dy = 0.0
            let head = (1 - BodyBend.ramp(m.chinY, m.shoulderY, q.y)) * (1 - BodyBend.ramp(BodyBend.headNear * m.faceRx, BodyBend.headFar * m.faceRx, fx))
            if head > 0 {
                let (nx, ny) = (q.x - m.neckX, q.y - m.neckY)
                dx += head * (-rollCos1 * nx - rollSin * ny + headDX)
                dy += head * (rollSin * nx - rollCos1 * ny + headDY)
            }
            if fx > m.hairInner, q.y > m.hairTopY, q.y < m.hairTailY {
                let hair = BodyBend.ramp(m.hairTopY, m.hairEndY, q.y) * (1 - BodyBend.ramp(m.hairEndY, m.hairTailY, q.y))
                    * BodyBend.ramp(m.hairInner, (m.hairInner + m.hairOuter) / 2, fx)
                    * (1 - BodyBend.ramp(m.hairOuter, 1.3 * m.hairOuter, fx))
                dx += pose.hair * hair
            }
            if m.skirtHalf > 0, q.y > m.skirtTopY, q.y < m.skirtTailY {
                let hx = abs(q.x - m.hipX)
                let hem = BodyBend.ramp(m.skirtTopY, m.skirtHemY, q.y) * (1 - BodyBend.ramp(m.skirtHemY, m.skirtTailY, q.y))
                    * (0.35 + 0.65 * BodyBend.ramp(0.3 * m.skirtHalf, 0.8 * m.skirtHalf, hx))
                    * (1 - BodyBend.ramp(1.15 * m.skirtHalf, 1.6 * m.skirtHalf, hx))
                dx += pose.skirt * hem
            }
            return VPoint(dx, dy)
        }

        /// Step 3, her face: the dome of a turn and a nod.
        @inline(__always) func face(_ q: VPoint) -> VPoint {
            let m = measures
            let (ex, ey) = ((q.x - m.faceX) / m.faceRx, (q.y - m.faceY) / m.faceRy)
            let r2 = ex * ex + ey * ey
            guard r2 < 1 else { return VPoint(0, 0) }
            let d = BodyBend.dome(r2: r2)
            let chin = 1 - BodyBend.chinLess * BodyBend.ramp(m.faceY, m.chinY, q.y)
            return VPoint(faceDX * d * chin, faceDY * d)
        }

        /// Which point of the finished picture is shown at canvas point `q`.
        public func source(_ q: VPoint) -> VPoint {
            let q1 = q - body(q)
            let q2 = q1 - hanging(q1)
            return q2 - face(q2)
        }

        /// Where the picture's point `p` is drawn: `source` turned round, each step by fixed-point steps (each is a
        /// contraction while the field does not fold). For measuring her motion; the players only need `source`.
        /// `within`: canvas px a step may still move it when it stops.
        public func drawn(_ p: VPoint, within: Double = 1e-7) -> VPoint {
            @inline(__always) func undo(_ target: VPoint, _ step: (VPoint) -> VPoint) -> VPoint {
                var q = target
                for _ in 0..<24 {
                    let next = target + step(q)
                    let moved = abs(next.x - q.x) + abs(next.y - q.y)
                    q = next
                    if moved < within { break }
                }
                return q
            }
            return undo(undo(undo(p, face), hanging), body)
        }

        /// The determinant of `source`'s Jacobian at `q` (central differences `h` px apart): 1 where nothing is
        /// stretched, under 1 where the picture is drawn larger, 0 or less where it would fold.
        public func determinant(at q: VPoint, h: Double = 0.5) -> Double {
            let (l, r) = (source(VPoint(q.x - h, q.y)), source(VPoint(q.x + h, q.y)))
            let (u, d) = (source(VPoint(q.x, q.y - h)), source(VPoint(q.x, q.y + h)))
            let k = 1 / (2 * h)
            return ((r.x - l.x) * (d.y - u.y) - (d.x - u.x) * (r.y - l.y)) * k * k
        }

        /// No point is shown from further away than this, canvas px (the shader's sample reach).
        public var reach: Double {
            let m = measures
            let tall = m.feetY - m.headTopY
            let turns = (abs(pelvisSin) + abs(shouldersSin) + abs(rollSin)) * tall
            return abs(pose.hipShift) + abs(pose.lean) + abs(pose.sink) + lift + abs(pose.shrug) + turns
                + (widen + 2 * grow) * tall + abs(headDX) + abs(headDY) + abs(faceDX) + abs(faceDY)
                + abs(pose.hair) + abs(pose.skirt) + 1
        }

        // MARK: the shader's inputs

        public static let uniformCount = 49

        /// The floats BodyBend.metal reads. `view` maps canvas pixels to the layer's points (a scale and a shift):
        /// [0] its scale, [1, 2] its shift; then, canvas pixels: [3...12] ankle, hip, waist, shoulder, neck, ribs,
        /// chin, thigh, loin and chest y; [13] spine x, [14] hip x, [15] shoulder half; [16] neck x,
        /// [17...20] face x, y, rx, ry; [21...25] hair top, end, tail y, inner, outer; [26...29] skirt top, hem, tail
        /// y, half; and the pose: [30] hip shift, [31] sink, [32] lean, [33] breath lift, [34] breath widen,
        /// [35] shrug, [36] lean-in growth, [37, 38] pelvis sin and cos - 1, [39, 40] shoulders, [41, 42] roll,
        /// [43, 44] the head's shift, [45] hair, [46] skirt, [47, 48] the face's travel.
        public func uniforms(view: VTransform) -> [Float]? {
            guard view.b == 0, view.c == 0, view.a == view.d, view.a > 0 else { return nil }
            let m = measures
            let all = [view.a, view.tx, view.ty,
                       m.ankleY, m.hipY, m.waistY, m.shoulderY, m.neckY, m.ribsY, m.chinY, m.thighY, m.loinY,
                       m.chestY, m.spineX, m.hipX, m.shoulderHalf, m.neckX, m.faceX, m.faceY, m.faceRx, m.faceRy,
                       m.hairTopY, m.hairEndY, m.hairTailY, m.hairInner, m.hairOuter,
                       m.skirtTopY, m.skirtHemY, m.skirtTailY, m.skirtHalf,
                       pose.hipShift, pose.sink, pose.lean, lift, widen, pose.shrug, grow,
                       pelvisSin, pelvisCos1, shouldersSin, shouldersCos1, rollSin, rollCos1,
                       headDX, headDY, pose.hair, pose.skirt, faceDX, faceDY]
            return all.map { Float($0) }
        }

        /// `source` at each node of a grid `step` canvas px apart: node (i, j) is canvas point (i·step, j·step), for
        /// i in 0...cols-1 and j in 0...rows-1, the last column and row on or past the canvas's edge. Row after row,
        /// two floats a node: the source's x, then its y, canvas px.
        public func grid(step: Double) -> (cols: Int, rows: Int, values: [Float]) {
            let s = max(0.25, step)
            let cols = Int((measures.canvasWidth / s).rounded(.up)) + 1
            let rows = Int((measures.canvasHeight / s).rounded(.up)) + 1
            var values = [Float](repeating: 0, count: cols * rows * 2)
            for j in 0..<rows {
                for i in 0..<cols {
                    let p = source(VPoint(Double(i) * s, Double(j) * s))
                    values[(j * cols + i) * 2] = Float(p.x)
                    values[(j * cols + i) * 2 + 1] = Float(p.y)
                }
            }
            return (cols, rows, values)
        }
    }

    /// BodyBend.metal's steps, in Float, on `Field.uniforms`: for the layer's point `position`, the layer's point to
    /// sample. Tests hold it to `Field.source`.
    public static func shaderSource(_ position: (Float, Float), _ u: [Float]) -> (Float, Float) {
        guard u.count >= Field.uniformCount, u[0] > 0 else { return position }
        func ramp(_ a: Float, _ b: Float, _ x: Float) -> Float {
            let t = min(1, max(0, (x - a) / (b - a)))
            return t * t * (3 - 2 * t)
        }
        func tame(_ x: Float, _ a: Float, _ limit: Float) -> Float {
            let over = abs(x) - a
            if over <= 0 { return x }
            let far = a + over / (1 + over / (limit - a))
            return x < 0 ? -far : far
        }
        var x = (position.0 - u[1]) / u[0], y = (position.1 - u[2]) / u[0]
        // 1. her body
        let up = ramp(u[3], u[4], y)
        if up > 0 {
            let aboveWaist = ramp(u[5], u[6], y)
            let torso = ramp(u[4], u[7], y)
            let chest = ramp(u[5], u[8], y)
            let belowChin = 1 - ramp(u[6], u[9], y)
            let sx = x - u[13]
            var dx = u[30] * up * (1 - aboveWaist) + u[32] * torso
            var dy = u[31] * up - u[33] * chest
            dx += sx * u[34] * chest * belowChin
            let pelvis = ramp(u[10], u[4], y) * (1 - ramp(u[4], u[11], y))
            let px = tame(x - u[14], u[15], 2 * u[15]), py = y - u[4]
            dx += pelvis * (-u[38] * px - u[37] * py)
            dy += pelvis * (u[37] * px - u[38] * py)
            let girdle = ramp(u[4], u[8], y) * belowChin
            let cy = y - u[12]
            let gx = tame(sx, 1.2 * u[15], 2.2 * u[15])
            dx += girdle * (-u[40] * gx - u[39] * cy)
            dy += girdle * (u[39] * gx - u[40] * cy)
            let shrug = ramp(u[8], u[6], y) * belowChin * ramp(0.25 * u[15], 0.9 * u[15], abs(sx))
            dy -= u[35] * shrug
            let near = u[36] * ramp(u[5], u[7], y)
            dx += sx * near
            dy += (y - u[5] + Float(leanInDip) * (u[5] - u[7])) * near
            x -= dx
            y -= dy
        }
        // 2. what hangs from it
        do {
            let fx = abs(x - u[17])
            var dx: Float = 0, dy: Float = 0
            let head = (1 - ramp(u[9], u[6], y)) * (1 - ramp(Float(headNear) * u[19], Float(headFar) * u[19], fx))
            if head > 0 {
                let nx = x - u[16], ny = y - u[7]
                dx += head * (-u[42] * nx - u[41] * ny + u[43])
                dy += head * (u[41] * nx - u[42] * ny + u[44])
            }
            let hair = ramp(u[21], u[22], y) * (1 - ramp(u[22], u[23], y)) * ramp(u[24], (u[24] + u[25]) / 2, fx)
                * (1 - ramp(u[25], 1.3 * u[25], fx))
            dx += u[45] * hair
            if u[29] > 0 {
                let hx = abs(x - u[14])
                let hem = ramp(u[26], u[27], y) * (1 - ramp(u[27], u[28], y))
                    * (0.35 + 0.65 * ramp(0.3 * u[29], 0.8 * u[29], hx)) * (1 - ramp(1.15 * u[29], 1.6 * u[29], hx))
                dx += u[46] * hem
            }
            x -= dx
            y -= dy
        }
        // 3. her face
        let ex = (x - u[17]) / u[19], ey = (y - u[18]) / u[20]
        let r2 = ex * ex + ey * ey
        if r2 < 1 {
            let rho = r2.squareRoot() * Float(domeEnd)
            var d: Float
            if rho <= Float(domeKnee) {
                let root = (1 - rho * rho).squareRoot()
                d = root * root.squareRoot()
            } else {
                let t = 1 - (rho - Float(domeKnee)) / Float(domeTail)
                d = Float(domeKneeValue) * t * t
            }
            let chin = 1 - Float(chinLess) * ramp(u[18], u[9], y)
            x -= u[47] * d * chin
            y -= u[48] * d
        }
        return (x * u[0] + u[1], y * u[0] + u[2])
    }

    // MARK: the director's numbers, as a pose

    /// Turns the director's frame into her pose, with the order of arrival a body has: her hips lead (the director's
    /// weight shift and sway), her chest follows late and settles with a small overshoot, her shoulders answer the
    /// other way, her head trails her chest, and her hair and hem come from BodyLife's springs. Between moves she is
    /// never held (an animator's moving hold): her upper body wanders slowly, its pace and size themselves drifting
    /// (`wander`), and where her other moves would cancel that wander and leave her shoulders or her head standing,
    /// the wander is carried on just far enough that each is `holdReach` from where it was `holdWindow` ago (`keepMoving`). One per face.
    public struct Driver: Sendable, Equatable {
        /// Canvas px per unit of the director's body space (BodySkeleton: 312 units from her neck to her ankles).
        public static let bodyUnits = 312.0
        /// Her chest leans back over her feet by this share of her hips' shift.
        public static let counterLean = 0.4
        /// Px of lean (at the film's size) per degree of the director's sway.
        public static let leanPerSway = 3.0
        /// Her body sinks this share of the relaxed hip's drop.
        public static let sinkShare = 0.45
        /// The film's hips go 19 px to a side; BodyLife's a whole `BodyLife.hipShift`.
        public static let hipPixels = 19.0
        /// What her living head (HeadMotion: drift, breath, her voice) may turn, nod and roll her, degrees, at the shift
        /// and nod below (hundredths of the face's width). Anything larger is a look of hers, with its reason
        /// (AliveFrame.look, HeadLook).
        public static let lifeTurn = 2.5
        public static let lifeNod = 3.0
        public static let lifeRoll = 1.5
        public static let fullTurn = 2.4
        public static let fullNod = 2.5
        /// Her chest follows her head's turn, px (at the film's size) per degree.
        public static let chestPerDegree = 0.62
        /// How much further than her chest her hair swings when it comes after it.
        public static let hairAfterChest = 1.6
        /// A bend she is in when a care turn begins eases away in this long, and one she wakes into comes as slowly.
        public static let easeTime: TimeInterval = 0.6
        /// Px of hair and hem (at the film's size) per degree of BodyLife's springs.
        public static let hairPerDegree = 0.8
        public static let skirtPerDegree = 1.1
        /// Her head trails her chest by this share of the gap between them.
        public static let headTrail = 0.6
        /// What her hips, her sway and a turned head lean her by together: as it is up to `leanFree` (px at the film's
        /// size), then running out softly toward `leanRoom`, so the wander on top always has room inside the pose's
        /// limit and she is never held at it.
        public static let leanFree = 9.3
        public static let leanRoom = 12.3
        static func leanHeld(_ v: Double) -> Double {
            let over = abs(v) - leanFree, room = leanRoom - leanFree
            return over <= 0 ? v : (v < 0 ? -1 : 1) * (leanFree + room * tanh(over / room))
        }
        /// The wander: px at the film's size, and turns a second.
        public static let wanderRadius = 9.0
        public static let wanderRise = 0.8
        public static let wanderPace = 0.2
        /// While she is not a still, each shoulder and the middle of her face is drawn at least `holdReach` canvas px
        /// from where it was `holdWindow` seconds before: no eye finds her held for a fifth of a second.
        public static let holdReach = 1.25
        public static let holdWindow = 0.15
        /// It carries her on by no more than about this in one frame, canvas px: the rest comes with the next ones.
        public static let pushMost = 1.1
        /// The carried-on wander returns to its own path at this rate (a second), and her head's part of it fades so.
        public static let wanderReturn = 0.5
        public static let nudgeFade = 1.5

        public var measures: Measures
        /// The most the director turns her head (AliveManifest.headTurnLimit): its roll is read as a share of this.
        public var headTurnLimit: Double
        private let seed: UInt64
        private var chest = BodySpring(omega: 4.2, zeta: 0.55)
        private var shoulders = BodySpring(omega: 4.8, zeta: 0.5)
        private var head = BodySpring(omega: 5.5, zeta: 0.45)
        /// The director may start a breath in at once (she readies to answer): her chest lets the old one go first.
        private var breath = BodySpring(omega: 12, zeta: 1)
        /// Her chest after her head's turn, and her long hair after her chest: it swings past and back.
        private var follow = BodySpring(omega: 5.5, zeta: 0.68)
        private var strands = BodySpring(omega: 7.4, zeta: 0.26)
        private var last: TimeInterval?
        /// The pose a care turn found her in, and when; when she last woke from a calm still or a care turn.
        private var leaving: Held?
        private var shown: Held?
        private struct Held: Sendable, Equatable { var pose: Pose; var at: TimeInterval }
        private var wokeAt: TimeInterval?
        private var resting = false
        /// Where the wander is (canvas px), her head's part of the moving hold, and where her shoulders and the
        /// middle of her face were drawn last frame.
        public private(set) var wandered = VPoint(0, 0)
        public private(set) var nudge = VPoint(0, 0)
        private var drawnBefore: [Marks] = []
        /// Where the wander's own path was last frame.
        private var pathBefore = VPoint(0, 0)
        /// How exactly the hold needs to know where a point is drawn, canvas px.
        static let nearEnough = 1e-3
        private struct Marks: Equatable, Sendable { var at: TimeInterval; var left, right, face: VPoint }

        public init(measures: Measures, headTurnLimit: Double, seed: UInt64) {
            self.measures = measures
            self.headTurnLimit = headTurnLimit
            self.seed = seed ^ 0xBE4D
        }

        /// Where her upper body wanders at `t`, px at the film's size (x right, y down): a turn about a point whose
        /// pace (never under 0.12 turns a second) and radius (never under 0.7 of `wanderRadius`) drift on noise, so
        /// it is no loop and she is never held.
        public static func wander(at t: TimeInterval, seed: UInt64) -> (x: Double, y: Double) {
            let phase = 2 * Double.pi * (wanderPace * t + 0.25 * AliveDirector.gradientNoise(t * 0.06, seed: seed ^ 0x0A))
            let radius = wanderRadius * (1 + 0.3 * AliveDirector.gradientNoise(t * 0.11, seed: seed ^ 0x0B))
            return (radius * cos(phase), wanderRise * radius * sin(phase))
        }

        /// Where this face's wander is at `t`, canvas px.
        public func drift(at t: TimeInterval) -> (x: Double, y: Double) {
            let w = Self.wander(at: t, seed: seed)
            return (w.x * measures.scale, w.y * measures.scale)
        }

        /// Back to rest at once (a calm still, care); the next pose eases from there.
        public mutating func rest() {
            chest.snap(0)
            shoulders.snap(0)
            head.snap(0)
            follow.snap(0)
            strands.snap(0)
            last = nil
            leaving = nil
            shown = nil
            wokeAt = nil
            wandered = VPoint(0, 0)
            nudge = VPoint(0, 0)
            drawnBefore = []
        }

        /// Her pose for the director's `frame` at `t`. A calm still (Always On, asleep, Reduce Motion, Low Power) and
        /// a care turn keep only the breath the frame has: with none, the pose is the picture itself.
        /// A care turn, Reduce Motion and Low Power: her breath and nothing else (docs/ALIVE.md "Calm").
        public static func breathOnly(_ conditions: AliveConditions) -> Bool {
            conditions.care || conditions.reduceMotion || conditions.lowPower
        }

        public mutating func pose(for frame: AliveFrame, at t: TimeInterval, breathOnly: Bool = false) -> Pose {
            var pose = Pose()
            if frame.still || breathOnly {
                // Care may begin in the middle of anything: what she was doing eases away, it is not cut.
                let was = frame.still ? nil : leaving ?? shown.flatMap { t >= $0.at && t - $0.at < 1 ? $0 : nil }
                rest()
                resting = true
                breath.snap(frame.body.breath)
                if let was, t - was.at < Self.easeTime {
                    leaving = was
                    pose = was.pose.eased(1 - BodyBend.ramp(0, Self.easeTime, t - was.at))
                }
                pose.breath = frame.body.breath
                return pose.limited(scale: measures.scale)
            }
            let s = measures.scale
            let unit = (measures.ankleY - measures.neckY) / Self.bodyUnits
            let dt = last.map { t - $0 } ?? -1
            last = t
            leaving = nil
            if resting { (resting, wokeAt) = (false, t) }

            let hip = frame.body.hipX * Self.hipPixels * s / BodyLife.hipShift
            let turnPull = Self.chestPerDegree * s * frame.look.turn
            let leanGoal = -Self.counterLean * hip + Self.leanPerSway * s * frame.swayDegrees
            if dt > 0, dt < 1 {
                chest.step(toward: leanGoal, dt: dt)
                shoulders.step(toward: frame.body.torsoRoll, dt: dt)
                head.step(toward: chest.value, dt: dt)
                follow.step(toward: turnPull, dt: dt)
                strands.step(toward: follow.value, dt: dt)
                breath.step(toward: frame.body.breath, dt: dt)
            } else {
                breath.snap(frame.body.breath)
                chest.snap(leanGoal)
                shoulders.snap(frame.body.torsoRoll)
                head.snap(leanGoal)
                follow.snap(turnPull)
                strands.snap(turnPull)
            }
            pose.breath = breath.value
            pose.hipShift = hip
            pose.pelvis = -BodyBend.pelvisPerShift * hip / s
            pose.shoulders = shoulders.value
            pose.leanIn = frame.body.leanIn
            func share(_ v: Double, of full: Double) -> Double { full > 0 ? min(1, max(-1, v / full)) : 0 }
            pose.turn = frame.look.turn + Self.lifeTurn * share(frame.headX, of: Self.fullTurn)
            pose.nod = frame.look.nod + Self.lifeNod * share(frame.headY, of: Self.fullNod)
            pose.roll = frame.look.roll + Self.lifeRoll * share(frame.headRoll, of: headTurnLimit)
            pose.hair = Self.hairPerDegree * s * frame.body.hairSwing + Self.hairAfterChest * (strands.value - follow.value)
            pose.skirt = Self.skirtPerDegree * s * frame.body.skirtSwing
            let sink = Self.sinkShare * frame.body.hipDrop * unit
            let trail = Self.headTrail * (head.value - chest.value)
            keepMoving(&pose, lean: s * Self.leanHeld((chest.value + follow.value) / s), sink: sink, trail: trail, at: t, dt: dt)
            pose = pose.limited(scale: s)
            if let woke = wokeAt {
                let k = BodyBend.ramp(0, Self.easeTime, t - woke)
                if k >= 1 || t < woke { wokeAt = nil } else {
                    let full = pose.breath
                    pose = pose.eased(k)
                    pose.breath = full
                }
            }
            shown = Held(pose: pose, at: t)
            return pose
        }

        /// The moving hold: puts the wander into `pose` (her lean and sink) and her head's small part of it (its own
        /// shift), each carried on just far enough that her shoulders and the middle of her face are drawn at least
        /// `holdReach` from where they were `holdWindow` before.
        private mutating func keepMoving(_ pose: inout Pose, lean: Double, sink: Double, trail: Double, at t: TimeInterval,
                                         dt: TimeInterval) {
            let m = measures
            let path = drift(at: t)
            let marks = (left: VPoint(m.spineX - m.shoulderHalf, m.shoulderY), right: VPoint(m.spineX + m.shoulderHalf, m.shoulderY),
                         face: VPoint(m.faceX, m.faceY))
            var field = Field(measures: m, pose: pose), held = VPoint(.nan, .nan), nudged = held
            /// The field with her there. Asked again for the same place, it is the one there is.
            func place(_ w: VPoint, _ n: VPoint) -> Bool {
                guard w != held || n != nudged else { return false }
                (held, nudged) = (w, n)
                field = field.moved(lean: lean + w.x, sink: sink + w.y, headX: trail + n.x, headY: n.y)
                return true
            }
            func drawn(_ p: VPoint) -> VPoint { field.drawn(p, within: Self.nearEnough) }
            /// The wander held where her lean and sink are inside the pose's limits.
            func inside(_ w: VPoint) -> VPoint {
                func hold(_ v: Double, _ base: Double, _ r: ClosedRange<Double>) -> Double {
                    min(r.upperBound * m.scale - base, max(r.lowerBound * m.scale - base, v))
                }
                return VPoint(hold(w.x, lean, Pose.leanLimit), hold(w.y, sink, Pose.sinkLimit))
            }
            func remember(_ now: Marks, _ w: VPoint, _ n: VPoint) {
                (pose.lean, pose.sink, pose.headX, pose.headY) = (lean + w.x, sink + w.y, trail + n.x, n.y)
                drawnBefore.append(now)
                // Keep one frame at least `holdWindow` old, and all newer.
                while drawnBefore.count > 1, t - drawnBefore[1].at >= Self.holdWindow { drawnBefore.removeFirst() }
            }
            func marked() -> Marks { Marks(at: t, left: drawn(marks.left), right: drawn(marks.right), face: drawn(marks.face)) }
            defer { pathBefore = VPoint(path.x, path.y) }
            guard dt > 0, dt < 1, !drawnBefore.isEmpty else {
                (wandered, nudge) = (VPoint(path.x, path.y), VPoint(0, 0))
                drawnBefore = []
                _ = place(wandered, nudge)
                remember(marked(), wandered, nudge)
                return
            }
            // Her body: along its own path, pulled back to it.
            let past = pathBefore
            var w = wandered + VPoint(path.x - past.x, path.y - past.y)
            w = inside(w + (VPoint(path.x, path.y) - w) * min(1, Self.wanderReturn * dt))
            var n = nudge * max(0, 1 - Self.nudgeFade * dt)
            /// Where the marks are drawn with her at `w` and `n`, once known.
            var known: Marks?
            if let before = drawnBefore.first, t - before.at >= Self.holdWindow - 1e-6 {
                let need = Self.holdReach
                func unit(_ v: VPoint, else other: VPoint) -> VPoint {
                    v.length > 1e-6 ? v * (1 / v.length) : (other.length > 1e-6 ? other * (1 / other.length) : VPoint(1, 0))
                }
                // Then on, the way she was going, until neither shoulder is where it was. At the edge of the pose's limit
                // that way is shut (pushing on would hold her there): she goes along the edge, back toward her path.
                var aside: VPoint?
                let start = w
                for _ in 0..<12 {
                    _ = place(w, n)
                    let (left, right) = (drawn(marks.left), drawn(marks.right))
                    known = Marks(at: t, left: left, right: right, face: VPoint(.nan, .nan))
                    let (l, r) = (left - before.left, right - before.right)
                    let near = l.length <= r.length ? l : r
                    guard near.length < need, (w - start).length < Self.pushMost else { break }
                    let way = unit(near, else: w - wandered), size = 1.05 * (need - near.length) + 0.01
                    known = nil
                    let on = inside(w + (aside ?? way) * size)
                    if aside == nil, (on - w).length < 0.6 * size {
                        let along = VPoint(-way.y, way.x), home = VPoint(path.x, path.y) - w
                        let side = along.x * home.x + along.y * home.y < 0 ? along * -1 : along
                        aside = side
                        w = inside(w + side * size)
                    } else {
                        w = on
                    }
                }
                // Her head: its own shift, until the middle of her face is not either.
                for _ in 0..<6 {
                    if place(w, n) { known = nil }
                    let face = drawn(marks.face), moved = face - before.face
                    known?.face = face
                    guard moved.length < need else { break }
                    known = nil
                    n = n + unit(moved, else: w - wandered) * (1.05 * (need - moved.length) + 0.01)
                }
            }
            (wandered, nudge) = (w, n)
            if place(w, n) { known = nil }
            remember(known.flatMap { $0.face.x.isNaN ? nil : $0 } ?? marked(), w, n)
        }
    }
}
