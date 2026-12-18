import Foundation

// Her full body as one vector scene (docs/briefs/alive-body.md, step 1). The head is the drawn face of
// Shared/AmikaFace.swift (AmikaDrawing), shape for shape in the same 100-unit space and PetPalette colours, placed on
// a body: neck, shoulders, a kimono-style top with her red-and-white collar, a light-blue sash, a red pleated skirt,
// wide sleeves, hands, legs, socks and shoes. Every number that moves comes from AliveFrame (the face) and its
// BodyPose (the body). The apps draw this scene (Shared/AliveBodyView.swift); the snapshot tests write it as SVG.

/// The body's colours: PetPalette's, and the outfit's own.
public enum BodyPalette {
    public static let outfit = "#FFF5F8"        // the kimono top: a white with a breath of pink
    public static let outfitShade = "#F1CFDC"   // its folds and outline
    public static let skirt = PetPalette.collarRed
    public static let skirtShade = "#A9243B"
    public static let sash = PetPalette.ribbon
    public static let sashShade = "#7FC1E3"
    public static let skinShade = "#F2C9B8"
    public static let sock = "#FFFFFF"
    public static let shoe = "#8E2F45"
    public static let mouth = "#B23A6E"         // AmikaColor.mouth
}

/// How much of her a screen shows (the brief: the Watch head and shoulders, the iPhone three-quarter, the Mac all
/// of her). Her head is inside every one, whatever she does (AliveBodyTests).
public enum BodyFraming: String, Sendable, CaseIterable, Codable {
    case headAndShoulders, threeQuarter, full

    /// The part of the body's design space shown.
    public var view: VRect {
        switch self {
        case .headAndShoulders: VRect(x: 36, y: 20, width: 168, height: 168)
        case .threeQuarter: VRect(x: 6, y: 6, width: 228, height: 342)
        case .full: VRect(x: 0, y: 6, width: 240, height: 462)
        }
    }

    /// Width over height.
    public var aspect: Double { view.width / view.height }

    /// Whether her hands must be inside it (the bust does not show them).
    public var showsHands: Bool { self != .headAndShoulders }
}

public enum BodyFigure {
    /// The scene for one frame. `extraStep` and `gearAngle` animate the state's extras (PetFrame.step, gearAngle);
    /// `dimmed` is Always On.
    public static func scene(_ frame: AliveFrame, extraStep: Int = 0, gearAngle: Double = 0, dimmed: Bool = false) -> VScene {
        let pose = frame.body
        let look = PetLook.of(frame.state)
        let sk = BodySkeleton.self

        // The upper body leans about the waist, follows the hips part way, rises with each breath and leans in.
        let upper = VTransform.rotation(pose.torsoRoll, about: sk.waist)
            .then(.translation(pose.hipX * 0.85, -1.4 * pose.breath + 1.5 * pose.leanIn))
        let lower = VTransform.translation(pose.hipX, 0)

        var scene = VScene()
        let arms = armGeometry(pose, upper: upper)
        let handsHigh = arms.left.wrist.y < 150 || arms.right.wrist.y < 150

        scene.add(legs(pose, lower: lower))
        scene.add(torso(pose), upper)
        scene.add(skirt(pose), lower)
        scene.add(sash(), upper)
        scene.add(armShapes(arms, pose: pose, layer: .sleeves))
        if !handsHigh { scene.add(armShapes(arms, pose: pose, layer: .skin)) }

        // The head: AmikaDrawing's, turned about its neck pivot and shifted (AliveFrame.headRoll, headX, headY),
        // lifted with her breath and bounce, then carried by the upper body.
        let pivot = VPoint(50, 86)
        let headPlace = VTransform.rotation(look.headTilt + frame.headRoll, about: pivot)
            .then(.translation(frame.headX + sk.headOrigin.x, frame.headY + frame.bobY + 1.2 * pose.leanIn + sk.headOrigin.y))
            .then(upper)
        scene.add(head(frame, look: look, hairSwing: pose.hairSwing, dimmed: dimmed), headPlace)
        scene.add(extras(look.extra, frame: frame, step: extraStep, gearAngle: gearAngle), headPlace)

        // Hands over her head (a stretch, a raised hand) are in front of it; her sleeves stay behind.
        if handsHigh { scene.add(armShapes(arms, pose: pose, layer: .skin)) }
        return scene
    }

    // MARK: limbs

    /// A limb through `points` with a width at each, rounded at the end and, unless `flatStart`, at the start too.
    static func limb(_ points: [VPoint], widths: [Double], flatStart: Bool = false) -> VPath {
        guard points.count >= 2, widths.count == points.count else { return VPath() }
        func normal(_ i: Int) -> VPoint {
            let a = points[max(0, i - 1)], b = points[min(points.count - 1, i + 1)]
            let d = b - a
            let len = max(1e-9, d.length)
            return VPoint(-d.y / len, d.x / len)
        }
        let left = points.indices.map { points[$0] + normal($0) * (widths[$0] / 2) }
        let right = points.indices.map { points[$0] - normal($0) * (widths[$0] / 2) }
        let dirEnd = (points[points.count - 1] - points[points.count - 2])
        let dirStart = (points[0] - points[1])
        func unit(_ v: VPoint) -> VPoint { v * (1 / max(1e-9, v.length)) }
        return VPath { p in
            p.move(left[0])
            for q in left.dropFirst() { p.line(q) }
            let endCap = points[points.count - 1] + unit(dirEnd) * (widths[widths.count - 1] * 0.7)
            p.quad(right[right.count - 1], control: endCap + (left[left.count - 1] - right[right.count - 1]) * 0)
            for q in right.reversed().dropFirst() { p.line(q) }
            if flatStart {
                p.line(left[0])
            } else {
                let startCap = points[0] + unit(dirStart) * (widths[0] * 0.7)
                p.quad(left[0], control: startCap)
            }
            p.close()
        }
    }

    /// A closed, rounded blob through the corners of a polygon (each corner becomes a curve's control point).
    static func blob(_ corners: [VPoint]) -> VPath {
        guard corners.count >= 3 else { return VPath() }
        let n = corners.count
        let mids = (0..<n).map { corners[$0].mix(corners[($0 + 1) % n], 0.5) }
        return VPath { p in
            p.move(mids[n - 1])
            for i in 0..<n { p.quad(mids[i], control: corners[i]) }
            p.close()
        }
    }

    /// The convex hull of the points (Andrew's monotone chain), counter-clockwise on screen.
    static func hull(_ points: [VPoint]) -> [VPoint] {
        let s = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard s.count > 2 else { return s }
        func cross(_ o: VPoint, _ a: VPoint, _ b: VPoint) -> Double { (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x) }
        var lower: [VPoint] = [], upper: [VPoint] = []
        for p in s {
            while lower.count >= 2, cross(lower[lower.count - 2], lower[lower.count - 1], p) <= 0 { lower.removeLast() }
            lower.append(p)
        }
        for p in s.reversed() {
            while upper.count >= 2, cross(upper[upper.count - 2], upper[upper.count - 1], p) <= 0 { upper.removeLast() }
            upper.append(p)
        }
        return Array(lower.dropLast() + upper.dropLast())
    }

    struct Arm {
        var shoulder: VPoint
        var elbow: VPoint
        var wrist: VPoint
        var shape: HandShape
        var swing: Double
        var side: Double   // -1 screen left, 1 screen right
    }

    /// Both arms solved: the shoulders ride the upper body; the elbow bends away from her body.
    static func armGeometry(_ pose: BodyPose, upper: VTransform) -> (left: Arm, right: Arm) {
        let sk = BodySkeleton.self
        func solve(_ shoulder: VPoint, _ target: VPoint, side: Double, shape: HandShape, swing: Double) -> Arm {
            let s = upper.apply(shoulder + VPoint(0, -1.2 * pose.breath))
            let a = TwoBone.solve(root: s, target: target, a: sk.upperArm, b: sk.forearm, bendSign: 1)
            let b = TwoBone.solve(root: s, target: target, a: sk.upperArm, b: sk.forearm, bendSign: -1)
            // Elbows out: the solution whose elbow is farther from her middle on this side.
            let pick = (a.joint.x - sk.waist.x) * side >= (b.joint.x - sk.waist.x) * side ? a : b
            return Arm(shoulder: s, elbow: pick.joint, wrist: pick.end, shape: shape, swing: swing, side: side)
        }
        return (solve(sk.shoulderLeft, pose.handLeft, side: -1, shape: pose.handShapeLeft, swing: pose.sleeveSwingLeft),
                solve(sk.shoulderRight, pose.handRight, side: 1, shape: pose.handShapeRight, swing: pose.sleeveSwingRight))
    }

    /// Her hands are drawn in a 13-unit space and shown at this size (about a third of her face's height).
    static let handScale = 1.15

    enum ArmLayer { case sleeves, skin }

    static func armShapes(_ arms: (left: Arm, right: Arm), pose: BodyPose, layer: ArmLayer) -> VScene {
        var scene = VScene()
        for arm in [arms.left, arms.right] {
            let name = arm.side < 0 ? "left" : "right"
            let foreDir = arm.wrist - arm.elbow
            let cuff = arm.elbow.mix(arm.wrist, 0.7)
            func perp(_ a: VPoint, _ b: VPoint) -> VPoint {
                let d = b - a
                let len = max(1e-9, d.length)
                return VPoint(-d.y / len, d.x / len)
            }
            // The wide sleeve, first: around the upper arm and forearm to the cuff, with its hanging bag pulled by
            // gravity (and swung by the sleeve's spring) and kept to the outside, so her hand shows in front of it.
            let g = VPoint(sin(-arm.swing * .pi / 180), cos(arm.swing * .pi / 180))
            let out = VPoint(arm.side, 0)
            let pu = perp(arm.shoulder, arm.elbow), pf = perp(arm.elbow, arm.wrist)
            let drape = 20.0
            let points = [arm.shoulder + pu * 11, arm.shoulder - pu * 11, arm.shoulder + VPoint(0, -3),
                          arm.elbow + pu * 13, arm.elbow - pu * 13, cuff + pf * 12, cuff - pf * 12,
                          cuff + g * drape + out * 7, arm.elbow.mix(cuff, 0.5) + g * (drape * 1.15) + out * 9,
                          arm.elbow + g * (drape * 0.8) + out * 6]
            if layer == .sleeves {
                scene.add(VShape(blob(hull(points)), fill: BodyPalette.outfit, stroke: BodyPalette.outfitShade,
                                 lineWidth: 1.2, part: "sleeve.\(name)"))
                // The cuff's red trim across the sleeve opening.
                scene.add(VShape(VPath { p in p.move(cuff + pf * 11); p.line(cuff - pf * 11) }, stroke: PetPalette.collarRed,
                                 lineWidth: 2.6, part: "sleeve.\(name)"))
                continue
            }
            // Her forearm from the cuff to the wrist, then the hand, in front of the sleeve.
            scene.add(VShape(limb([cuff, arm.wrist], widths: [10, 8.5]), fill: PetPalette.skin,
                             stroke: BodyPalette.skinShade, lineWidth: 0.7, part: "arm.\(name)"))
            let angle = atan2(-foreDir.x, foreDir.y) * 180 / .pi   // from +y (down) to the forearm, clockwise
            let place = VTransform.scale(handScale).then(.rotation(angle)).then(.translation(arm.wrist.x, arm.wrist.y))
            scene.add(hand(arm.shape, mirror: arm.side > 0), place)
        }
        return scene
    }

    /// A hand in its own space: the wrist at (0, 0), fingers toward +y, about 13 wide and 18 long, the thumb toward
    /// +x. `mirror` for the screen-right hand, so each thumb is on the side toward her middle.
    static func hand(_ shape: HandShape, mirror: Bool) -> VScene {
        let skin = PetPalette.skin, line = BodyPalette.skinShade
        var scene = VScene()
        func add(_ path: VPath) { scene.add(VShape(path, fill: skin, stroke: line, lineWidth: 0.7, part: "hand")) }
        func finger(_ from: VPoint, _ to: VPoint, _ w: Double = 3.2) { add(limb([from, to], widths: [w, w * 0.9])) }
        switch shape {
        case .relaxed:
            // A soft mitten, fingers together and a little curled, the thumb along its front edge.
            add(blob([VPoint(-5, -2), VPoint(5, -2), VPoint(6, 9), VPoint(4, 18.5), VPoint(-3, 19), VPoint(-6, 10)]))
            scene.add(VShape(VPath { p in p.move(VPoint(-1.5, 12)); p.quad(VPoint(-0.5, 17.5), control: VPoint(-1.8, 15.5)) },
                             stroke: line, lineWidth: 0.7, part: "hand"))
            add(VPath { $0.ellipse(2.6, 2.5, 4, 8.5) })
        case .open, .wave:
            let spread = shape == .open ? 1.0 : 0.35
            add(VPath { $0.ellipse(-6, -1, 12, 13) })
            for (i, x) in [-4.2, -1.4, 1.4, 4.2].enumerated() {
                let len = [8.5, 10, 9.6, 8][i]
                finger(VPoint(x, 9), VPoint(x * (1 + spread * 0.5), 9 + len))
            }
            finger(VPoint(5, 4), VPoint(10 + 2 * spread, 9), 3.6)
        case .point:
            add(VPath { $0.ellipse(-6, -1, 12, 13) })
            add(VPath { $0.ellipse(-5.5, 7, 11, 8) })
            finger(VPoint(-3.5, 9), VPoint(-3.8, 21))
            add(VPath { $0.ellipse(3.5, 2, 5, 8) })
        case .fist:
            add(blob([VPoint(-7, -1), VPoint(7, -1), VPoint(7.5, 12), VPoint(-7.5, 12)]))
            scene.add(VShape(VPath { p in
                for x in [-3.0, 0.5, 4.0] { p.move(VPoint(x, 8)); p.line(VPoint(x, 11.5)) }
            }, stroke: line, lineWidth: 0.7, part: "hand"))
            add(VPath { $0.ellipse(2, 3, 6, 7) })
        case .heart:
            // One half of a heart: fingers curled round, thumb along the top (two hands make the heart).
            add(VPath { $0.ellipse(-6, -1, 12, 12) })
            add(VPath { p in
                p.move(VPoint(-6, 8))
                p.curve(VPoint(2, 20), VPoint(-8, 16), VPoint(-3, 21))
                p.curve(VPoint(5, 9), VPoint(6, 19), VPoint(7, 13))
                p.close()
            })
            finger(VPoint(5, 3), VPoint(3, 13), 3.6)
        }
        return mirror ? VScene(scene.shapes.map { $0.applying(VTransform(a: -1, b: 0, c: 0, d: 1, tx: 0, ty: 0)) }) : scene
    }

    // MARK: body

    static func legs(_ pose: BodyPose, lower: VTransform) -> VScene {
        let sk = BodySkeleton.self
        var scene = VScene()
        for (hip, ankle, side) in [(sk.hipLeft, sk.ankleLeft, -1.0), (sk.hipRight, sk.ankleRight, 1.0)] {
            // The relaxed leg (away from her weight) drops its hip, so its knee bends.
            let relaxed = pose.weight * side < 0 ? abs(pose.weight) : 0
            let h = lower.apply(hip + VPoint(0, pose.hipDrop * relaxed))
            let a = TwoBone.solve(root: h, target: ankle, a: sk.thigh, b: sk.shin, bendSign: 1)
            let b = TwoBone.solve(root: h, target: ankle, a: sk.thigh, b: sk.shin, bendSign: -1)
            // Knees in, a little (closer to her middle). Seen from the front a bent knee moves mostly toward you, so
            // only a quarter of its sideways offset shows.
            let bent = abs(a.joint.x - sk.waist.x) <= abs(b.joint.x - sk.waist.x) ? a.joint : b.joint
            let straight = h.mix(a.end, sk.thigh / (sk.thigh + sk.shin))
            let knee = straight.mix(bent, 0.25)
            let name = side < 0 ? "left" : "right"
            scene.add(VShape(limb([h, knee, a.end], widths: [24, 16, 11]), fill: PetPalette.skin,
                             stroke: BodyPalette.skinShade, lineWidth: 0.8, part: "leg.\(name)"))
            // Knee socks from below the knee to the ankle.
            let top = knee.mix(a.end, 0.22)
            scene.add(VShape(limb([top, a.end], widths: [15.5, 11.5], flatStart: true), fill: BodyPalette.sock,
                             stroke: BodyPalette.outfitShade, lineWidth: 0.9, part: "leg.\(name)"))
            // Shoes: rounded, toes turned a little out.
            let toe = a.end + VPoint(side * 3, 14)
            scene.add(VShape(blob([a.end + VPoint(-7, -2), a.end + VPoint(7, -2), toe + VPoint(side * 4 + 5, 2),
                                   toe + VPoint(side * 4 - 5, 2)]),
                             fill: BodyPalette.shoe, part: "foot.\(name)"))
        }
        return scene
    }

    static func torso(_ pose: BodyPose) -> VScene {
        var scene = VScene()
        // The neck, behind the collar; the head covers its top.
        scene.add(VShape(VPath { $0.polygon([VPoint(113, 108), VPoint(127, 108), VPoint(128, 146), VPoint(112, 146)]) },
                         fill: PetPalette.skin, part: "neck"))
        scene.add(VShape(VPath { p in p.move(VPoint(113, 121)); p.quad(VPoint(127, 121), control: VPoint(120, 127)) },
                         stroke: BodyPalette.skinShade, lineWidth: 1.6, opacity: 0.8, part: "neck"))
        // The kimono top: sloped shoulders, in at the waist.
        let top = VPath { p in
            p.move(VPoint(110, 133))
            p.quad(VPoint(84, 140), control: VPoint(96, 134))
            p.quad(VPoint(78, 158), control: VPoint(76, 142))
            p.quad(VPoint(98, 218), control: VPoint(86, 196))
            p.line(VPoint(142, 218))
            p.quad(VPoint(162, 158), control: VPoint(154, 196))
            p.quad(VPoint(156, 140), control: VPoint(164, 142))
            p.quad(VPoint(130, 133), control: VPoint(144, 134))
            p.close()
        }
        scene.add(VShape(top, fill: BodyPalette.outfit, stroke: BodyPalette.outfitShade, lineWidth: 1.2, part: "torso"))
        // Her collar, as on the bust: red outer, white inner edge, the left side over the right, crossing to a V.
        let red = VPath { p in
            p.polygon([VPoint(108, 131), VPoint(116, 131), VPoint(124, 166), VPoint(119, 178)])
            p.polygon([VPoint(132, 131), VPoint(124, 131), VPoint(117, 160), VPoint(121, 176)])
        }
        scene.add(VShape(red, fill: PetPalette.collarRed, part: "torso"))
        scene.add(VShape(VPath { p in
            p.move(VPoint(115, 132)); p.line(VPoint(121, 162))
            p.move(VPoint(125, 132)); p.line(VPoint(120, 160))
        }, stroke: PetPalette.collarWhite, lineWidth: 2.2, part: "torso"))
        // A soft fold under each arm.
        scene.add(VShape(VPath { p in
            p.move(VPoint(90, 176)); p.quad(VPoint(100, 206), control: VPoint(92, 194))
            p.move(VPoint(150, 176)); p.quad(VPoint(140, 206), control: VPoint(148, 194))
        }, stroke: BodyPalette.outfitShade, lineWidth: 1.1, part: "torso"))
        return scene
    }

    static func sash() -> VScene {
        var scene = VScene()
        scene.add(VShape(VPath { p in
            p.move(VPoint(96, 199)); p.quad(VPoint(144, 199), control: VPoint(120, 203))
            p.line(VPoint(145, 223)); p.quad(VPoint(95, 223), control: VPoint(120, 227)); p.close()
        }, fill: BodyPalette.sash, stroke: BodyPalette.sashShade, lineWidth: 1, part: "sash"))
        scene.add(VShape(VPath { p in p.move(VPoint(96, 211)); p.quad(VPoint(144, 211), control: VPoint(120, 215)) },
                         stroke: PetPalette.collarRed, lineWidth: 1.6, part: "sash"))
        // A blossom on the sash, like the ones in her hair.
        scene.add(VShape(blossom(center: VPoint(131, 210), size: 11), fill: PetPalette.blossom,
                         stroke: PetPalette.blossomCenter, lineWidth: 0.5, part: "sash"))
        scene.add(VShape(VPath { $0.ellipse(129.8, 208.8, 2.4, 2.4) }, fill: PetPalette.blossomCenter, part: "sash"))
        return scene
    }

    static func skirt(_ pose: BodyPose) -> VScene {
        // The hem swings about the waist with the skirt's spring; the waist stays.
        let swing = VTransform.rotation(pose.skirtSwing, about: VPoint(120, 214))
        let hem = [VPoint(70, 326), VPoint(95, 333), VPoint(120, 335), VPoint(145, 333), VPoint(170, 326)].map(swing.apply)
        var scene = VScene()
        scene.add(VShape(VPath { p in
            p.move(VPoint(99, 214))
            p.line(VPoint(141, 214))
            p.quad(hem[4], control: VPoint(160, 262))
            p.quad(hem[3], control: hem[4].mix(hem[3], 0.5) + VPoint(0, 4))
            p.quad(hem[2], control: hem[3].mix(hem[2], 0.5) + VPoint(0, 3))
            p.quad(hem[1], control: hem[2].mix(hem[1], 0.5) + VPoint(0, 3))
            p.quad(hem[0], control: hem[1].mix(hem[0], 0.5) + VPoint(0, 4))
            p.quad(VPoint(99, 214), control: VPoint(80, 262))
            p.close()
        }, fill: BodyPalette.skirt, part: "skirt"))
        // Pleats, fanning from the waist.
        scene.add(VShape(VPath { p in
            for (i, x) in [106.0, 113, 120, 127, 134].enumerated() {
                p.move(VPoint(x, 218))
                p.line(hem[0].mix(hem[4], 0.12 + 0.19 * Double(i)) + VPoint(0, -2))
            }
        }, stroke: BodyPalette.skirtShade, lineWidth: 1.4, part: "skirt"))
        return scene
    }

    // MARK: head (AmikaDrawing's shapes, Shared/AmikaFace.swift)

    static func blossom(center c: VPoint, size: Double) -> VPath {
        let r = size / 2
        return VPath { p in
            for i in 0..<5 {
                let a = (Double(i) * 72 - 90) * .pi / 180
                let petal = VPoint(c.x + cos(a) * r * 0.55, c.y + sin(a) * r * 0.55)
                p.ellipse(petal.x - r * 0.45, petal.y - r * 0.45, r * 0.9, r * 0.9)
            }
        }
    }

    static func head(_ frame: AliveFrame, look: PetLook, hairSwing: Double, dimmed: Bool) -> VScene {
        let hair = PetPalette.hair
        var s = VScene()
        // Back hair; the twin tails swing about their ties (the hair's spring) and the ribbons go with them.
        s.add(VShape(VPath { $0.ellipse(8, 12, 84, 78) }, fill: hair, part: "head"))
        for side in [-1.0, 1] {
            let tie = VPoint(50 + side * 39, 47)
            let turn = VTransform.rotation(hairSwing, about: tie)
            var tail = VScene()
            tail.add(VShape(VPath { $0.ellipse(side < 0 ? 1 : 79, 46, 20, 40) }, fill: hair, part: "head"))
            tail.add(VShape(VPath { p in
                let x = tie.x
                p.move(VPoint(x, 47)); p.quad(VPoint(x + side * 7, 74), control: VPoint(x + side * 10, 58))
                p.move(VPoint(x + side * 2, 47)); p.quad(VPoint(x + side * 2, 80), control: VPoint(x - side * 2, 64))
            }, stroke: PetPalette.ribbon, lineWidth: 2.4, part: "head"))
            s.add(tail, turn)
        }
        s.add(VShape(VPath { p in p.ellipse(7, 44, 8, 6); p.ellipse(85, 44, 8, 6) }, fill: PetPalette.ribbon, part: "head"))
        // Face.
        s.add(VShape(VPath { $0.ellipse(19, 28, 62, 60) }, fill: PetPalette.skin, opacity: dimmed ? 0.8 : 1, part: "head"))
        // Bangs.
        s.add(VShape(VPath { p in
            p.move(VPoint(16, 54))
            p.curve(VPoint(50, 14), VPoint(14, 30), VPoint(30, 14))
            p.curve(VPoint(84, 54), VPoint(70, 14), VPoint(86, 30))
            for (x, y) in [(76.0, 40.0), (69, 48), (60, 35), (50, 45), (41, 35), (32, 48), (25, 40), (16, 54)] {
                p.line(VPoint(x, y))
            }
            p.close()
        }, fill: hair, part: "head"))
        s.add(VShape(VPath { p in p.move(VPoint(30, 26)); p.quad(VPoint(46, 19), control: VPoint(36, 20)) },
                     stroke: "#FFFFFF", lineWidth: 2.2, opacity: 0.55, part: "head"))
        s.add(VShape(VPath { p in p.move(VPoint(50, 16)); p.quad(VPoint(60, 4), control: VPoint(48, 6)) },
                     stroke: hair, lineWidth: 3, part: "head"))
        // Blossoms.
        s.add(VShape(VPath { p in
            for (x, y, size) in [(18.0, 30.0, 14.0), (12, 41, 10), (83, 30, 11)] {
                let b = blossom(center: VPoint(x, y), size: size)
                for c in b.commands {
                    switch c {
                    case .move(let q): p.move(q)
                    case .line(let q): p.line(q)
                    case .curve(let c1, let c2, let q): p.curve(q, c1, c2)
                    case .close: p.close()
                    }
                }
            }
        }, fill: PetPalette.blossom, part: "head"))
        s.add(VShape(VPath { p in p.ellipse(16.5, 28.5, 3, 3); p.ellipse(11, 40, 2.2, 2.2); p.ellipse(81.8, 28.8, 2.4, 2.4) },
                     fill: PetPalette.blossomCenter, part: "head"))
        if look.blush || frame.blush {
            s.add(VShape(VPath { p in p.ellipse(25, 68, 10, 5); p.ellipse(65, 68, 10, 5) }, fill: PetPalette.blush,
                         opacity: 0.75, part: "head"))
        }
        s.add(eyes(frame, look: look))
        s.add(mouth(frame, look: look))
        return s
    }

    static func eyeHeight(_ eyes: PetEyes) -> Double {
        switch eyes {
        case .wide: 17
        case .focused: 9
        case .droopy: 12
        default: 15
        }
    }

    static func eyes(_ frame: AliveFrame, look: PetLook) -> VScene {
        var s = VScene()
        let centers = [VPoint(38, 60), VPoint(62, 60)]
        let blinking = frame.eyeOpenness <= 0.05 && !AliveDirector.eyesClosedFor(frame.state)
        func line(_ build: (inout VPath) -> Void) {
            s.add(VShape(VPath(build), stroke: PetPalette.eye, lineWidth: 2.6, part: "head"))
        }
        if blinking {
            line { p in for c in centers { p.move(VPoint(c.x - 5, c.y)); p.line(VPoint(c.x + 5, c.y)) } }
            return s
        }
        switch look.eyes {
        case .closed:
            line { p in for c in centers { p.move(VPoint(c.x - 5, c.y)); p.quad(VPoint(c.x + 5, c.y), control: VPoint(c.x, c.y + 5)) } }
        case .happyArcs:
            line { p in for c in centers { p.move(VPoint(c.x - 5, c.y + 2)); p.quad(VPoint(c.x + 5, c.y + 2), control: VPoint(c.x, c.y - 6)) } }
        default:
            let h = eyeHeight(look.eyes) * max(0.25, min(1, frame.eyeOpenness))
            let up = frame.gazeY * 3.5, gx = frame.gazeX * 2.2
            s.add(VShape(VPath { p in for c in centers { p.ellipse(c.x - 6, c.y - h / 2, 12, h) } }, fill: PetPalette.iris, part: "head"))
            s.add(VShape(VPath { p in for c in centers { p.ellipse(c.x - 3.2 + gx, c.y - h / 2 + 1 + up, 6.4, h * 0.6) } },
                         fill: PetPalette.eye, part: "head"))
            s.add(VShape(VPath { p in
                for c in centers {
                    p.move(VPoint(c.x - 6.5, c.y - h / 2 + 4))
                    p.quad(VPoint(c.x + 6.5, c.y - h / 2 + 4), control: VPoint(c.x, c.y - h / 2 - 3))
                }
            }, stroke: PetPalette.eye, lineWidth: 2.2, part: "head"))
            s.add(VShape(VPath { p in
                for c in centers {
                    p.ellipse(c.x - 4 + gx, c.y - h / 2 + 2.5 + up, 5, 5)
                    p.ellipse(c.x + 1 + gx, c.y + h / 2 - 4.5 + up, 2, 2)
                }
            }, fill: PetPalette.eyeShine, part: "head"))
            if look.eyes == .focused || look.eyes == .droopy {
                let inner = look.eyes == .focused ? 4.0 : -2
                s.add(VShape(VPath { p in
                    p.move(VPoint(32, 50 - inner / 2)); p.line(VPoint(44, 50 + inner / 2))
                    p.move(VPoint(68, 50 - inner / 2)); p.line(VPoint(56, 50 + inner / 2))
                }, stroke: PetPalette.hairShade, lineWidth: 2, part: "head"))
            }
        }
        return s
    }

    static func mouth(_ frame: AliveFrame, look: PetLook) -> VScene {
        let m = BodyPalette.mouth
        func stroke(_ build: (inout VPath) -> Void) -> VScene {
            VScene([VShape(VPath(build), stroke: m, lineWidth: 2.2, part: "head")])
        }
        switch look.mouth {
        case .smile:
            return stroke { p in p.move(VPoint(45, 74)); p.quad(VPoint(55, 74), control: VPoint(50, 79)) }
        case .bigSmile:
            return VScene([VShape(VPath { p in
                p.move(VPoint(43, 73)); p.quad(VPoint(57, 73), control: VPoint(50, 84)); p.close()
            }, fill: m, part: "head")])
        case .open:
            let r = DrawnMouth.openRect(vowel: frame.mouth, openness: frame.mouthOpen)
            return VScene([VShape(VPath { $0.ellipse(Double(r.minX), Double(r.minY), Double(r.width), Double(r.height)) },
                                  fill: m, part: "head")])
        case .flat:
            return stroke { p in p.move(VPoint(46, 75)); p.line(VPoint(54, 75)) }
        case .frown:
            return stroke { p in p.move(VPoint(45, 77)); p.quad(VPoint(55, 77), control: VPoint(50, 72)) }
        case .small:
            return VScene([VShape(VPath { $0.ellipse(48, 73.5, 4, 3.5) }, fill: m, part: "head")])
        }
    }

    /// The state's extras, in the head's space (AmikaDrawing.extra). The raised hand is her own hand on the body.
    static func extras(_ extra: PetExtra, frame: AliveFrame, step: Int, gearAngle: Double) -> VScene {
        var s = VScene()
        switch extra {
        case .none, .raisedHand:
            break
        case .zzz:
            for i in 0..<3 {
                let h = 0.62 * Double(9 + 4 * i), w = 0.6 * h
                let cx = Double(78 + 7 * i), cy = Double(30 - 9 * i)
                s.add(VShape(VPath { p in
                    p.move(VPoint(cx - w / 2, cy - h / 2)); p.line(VPoint(cx + w / 2, cy - h / 2))
                    p.line(VPoint(cx - w / 2, cy + h / 2)); p.line(VPoint(cx + w / 2, cy + h / 2))
                }, stroke: PetPalette.sparkle, lineWidth: 1.4 + 0.5 * Double(i), opacity: i <= step ? 0.95 : 0.3, part: "extra"))
            }
        case .gear:
            let c = VPoint(86, 16)
            var cog = VPath()
            for i in 0..<16 {
                let a = (Double(i) * 22.5 + gearAngle) * .pi / 180
                let r = i % 2 == 0 ? 9.0 : 6.5
                let q = VPoint(c.x + cos(a) * r, c.y + sin(a) * r)
                if i == 0 { cog.move(q) } else { cog.line(q) }
            }
            cog.close()
            s.add(VShape(cog, fill: PetPalette.gear, part: "extra"))
            s.add(VShape(VPath { $0.ellipse(c.x - 2.5, c.y - 2.5, 5, 5) }, fill: PetPalette.eye, opacity: 0.5, part: "extra"))
        case .sparkle:
            for (i, spot) in [(12.0, 18.0, 12.0), (88.0, 14.0, 16.0), (90.0, 40.0, 9.0)].enumerated() {
                let r = spot.2 / 2
                s.add(VShape(VPath { p in
                    p.move(VPoint(spot.0, spot.1 - r))
                    p.quad(VPoint(spot.0 + r, spot.1), control: VPoint(spot.0, spot.1))
                    p.quad(VPoint(spot.0, spot.1 + r), control: VPoint(spot.0, spot.1))
                    p.quad(VPoint(spot.0 - r, spot.1), control: VPoint(spot.0, spot.1))
                    p.quad(VPoint(spot.0, spot.1 - r), control: VPoint(spot.0, spot.1))
                    p.close()
                }, fill: i % 2 == 0 ? PetPalette.sparkle : PetPalette.gear, opacity: i == step ? 1 : 0.7, part: "extra"))
            }
        case .earGlow:
            s.add(VShape(VPath { p in
                for side in [-1.0, 1] {
                    let x = 50 + side * 47
                    p.move(VPoint(x, 52)); p.quad(VPoint(x, 68), control: VPoint(x + side * 5, 60))
                    p.move(VPoint(x + side * 3, 48)); p.quad(VPoint(x + side * 3, 72), control: VPoint(x + side * 10, 60))
                }
            }, stroke: PetPalette.accentGlow, lineWidth: 2.4, opacity: step == 1 ? 1 : 0.75, part: "extra"))
        case .dots:
            for i in 0..<3 {
                s.add(VShape(VPath { $0.ellipse(Double(72 + 9 * i) - 3, Double(12 - 2 * i) - 3, 6, 6) },
                             fill: PetPalette.sparkle, opacity: i <= step ? 1 : 0.3, part: "extra"))
            }
        case .softGlow:
            s.add(VShape(VPath { p in p.ellipse(0, 50, 9, 16); p.ellipse(91, 50, 9, 16) }, fill: PetPalette.accentGlow,
                         opacity: 0.18 + 6 * (frame.scale - 1), part: "extra"))
        case .soundWaves:
            s.add(VShape(VPath { p in
                p.move(VPoint(62, 70)); p.quad(VPoint(62, 80), control: VPoint(66, 75))
                p.move(VPoint(66, 67)); p.quad(VPoint(66, 83), control: VPoint(72, 75))
            }, stroke: PetPalette.pink, lineWidth: 2, opacity: 0.4 + 0.6 * frame.mouthOpen, part: "extra"))
        }
        return s
    }
}
