import AmikaBendKit
import Foundation
import Testing
@testable import AmikaCore

/// Her bent body's field (BodyBend.swift, docs/briefs/live-bend.md step 1) on a made-up figure: no art (D-009).
@Suite("Her bent body: the field")
struct BodyBendFieldTests {
    static let manifest = BendFigure.manifest()
    static let measures = manifest.flatMap { BodyBend.Measures(manifest: $0) }

    static func figure() throws -> BodyBend.Measures { try #require(measures) }

    static func field(_ edit: (inout BodyBend.Pose, Double) -> Void) throws -> BodyBend.Field {
        let m = try figure()
        var pose = BodyBend.Pose()
        edit(&pose, m.scale)
        return BodyBend.Field(measures: m, pose: pose)
    }

    /// How far the picture's point `p` is moved.
    static func move(_ f: BodyBend.Field, _ p: VPoint) -> VPoint { f.drawn(p) - p }

    @Test func herMeasuresAreHerOwn() throws {
        let m = try Self.figure()
        // The made-up figure is 1298 px from neck to feet, the film's 1546: every size is 0.84 of the film's.
        #expect(abs(m.scale - 1298.0 / 1546) < 1e-12)
        #expect(m.problem == nil)
        #expect(m.neckX == 462 && m.neckY == 402 && m.waistY == 880 && m.feetY == 1700)
        // The outer ellipse ends a little under her chin and holds no part of her shoulders.
        #expect(m.faceY + m.faceRy > m.chinY && m.faceY + m.faceRy < m.shoulderY)
        // Her head's own picture says how large it is (344 x 330 at 290, 96).
        #expect(m.faceX == 462 && m.faceY == 261 && abs(m.turnReach - 0.42 * 344) < 0.1)
        // A name the command can correct, and one it cannot.
        var edited = m
        #expect(edited.set("chin_y", to: m.chinY - 6) && edited.chinY == m.chinY - 6)
        #expect(!edited.set("nose_y", to: 1) && !edited.set("chin_y", to: .nan))
        edited.chinY = m.neckY + 50
        #expect(edited.problem != nil)
    }

    @Test func aPackWithoutAWholeBodyHasNoBend() throws {
        var object = try #require(try JSONSerialization.jsonObject(with: Data(BendFigure.manifestJSON.utf8)) as? [String: Any])
        object["full_body"] = nil
        let bust = try AliveManifest.decode(try JSONSerialization.data(withJSONObject: object))
        #expect(BodyBend.Measures(manifest: bust) == nil)
    }

    @Test func groupsSayWhereHerHairAndSkirtAre() throws {
        var object = try #require(try JSONSerialization.jsonObject(with: Data(BendFigure.manifestJSON.utf8)) as? [String: Any])
        var groups = try #require(object["groups"] as? [[String: Any]])
        groups.insert(["name": "skirt", "file": "s.png", "x": 262, "y": 870, "width": 400, "height": 300, "follow": 0], at: 1)
        groups.insert(["name": "hair_band_1", "file": "h.png", "x": 150, "y": 380, "width": 620, "height": 400, "follow": 0.5], at: 2)
        object["groups"] = groups
        let m = try #require(BodyBend.Measures(manifest: try AliveManifest.decode(try JSONSerialization.data(withJSONObject: object))))
        #expect(m.skirtTopY == 870 && m.skirtHemY == 1170 && m.skirtHalf == 200)
        #expect(m.hairEndY == 780 && m.hairOuter == 312)
    }

    @Test func aPoseOfZerosIsExactlyThePicture() throws {
        let f = try Self.field { _, _ in }
        #expect(f.isIdentity)
        for p in BendBars.points(f.measures, cols: 30, rows: 60) {
            #expect(f.source(p) == p)
            #expect(f.determinant(at: p) == 1)
        }
    }

    /// `limited` is written out for speed: it holds exactly what the table says, both ways and for what is no number.
    @Test func thePoseIsHeldToTheTablesLimits() {
        for scale in [0.4, 1, 1.7] {
            for limit in BodyBend.Pose.limits {
                let k = limit.length ? scale : 1
                for (v, held) in [(-1e6, limit.range.lowerBound * k), (1e6, limit.range.upperBound * k), (0.3 * k, 0.3 * k), (.nan, 0), (.infinity, 0)] {
                    var pose = BodyBend.Pose()
                    pose[keyPath: limit.path] = v
                    var want = BodyBend.Pose()
                    want[keyPath: limit.path] = held
                    #expect(pose.limited(scale: scale) == want)
                }
            }
        }
    }

    @Test func herBodyPutElsewhereIsTheFieldOfThatPose() throws {
        let m = try Self.figure()
        var pose = BodyBend.Pose()
        (pose.turn, pose.nod, pose.roll, pose.hipShift, pose.breath, pose.lean) = (7, -3, 2, 9, 0.6, 4)
        let field = BodyBend.Field(measures: m, pose: pose)
        (pose.lean, pose.sink, pose.headX, pose.headY) = (-90, 3, 2, -1)
        #expect(field.moved(lean: -90, sink: 3, headX: 2, headY: -1) == BodyBend.Field(measures: m, pose: pose))
    }

    @Test func belowHerAnklesNothingMovesWhateverThePose() throws {
        let m = try Self.figure()
        let feet = stride(from: m.ankleY, through: m.feetY, by: 6).flatMap { y in
            stride(from: m.spineX - 300, through: m.spineX + 300, by: 20).map { VPoint($0, y) }
        }
        var poses = BendBars.presets(scale: m.scale).map(\.pose)
        poses += stride(from: 0, to: BendBars.cornerCount, by: 97).map { BendBars.corner($0, scale: m.scale) }
        for pose in poses {
            let f = BodyBend.Field(measures: m, pose: pose)
            for p in feet { #expect(f.source(p) == p) }
        }
    }

    @Test func herHipsShiftNothingAtHerFeetAllAtHerHipsAndFadeAboveHerWaist() throws {
        let f = try Self.field { p, s in p.hipShift = 20 * s }
        let m = f.measures
        let shift = 20 * m.scale
        func dx(_ y: Double) -> Double { Self.move(f, VPoint(m.hipX + 30, y)).x }
        #expect(dx(m.feetY) == 0 && dx(m.ankleY) == 0)
        #expect(abs(dx(m.hipY) - shift) < 1e-6 && abs(dx(m.waistY) - shift) < 1e-6)
        #expect(abs(dx(m.shoulderY)) < 1e-6 && dx(m.faceY) == 0)
        // It only grows up her legs and only falls above her waist; a pure sideways shift moves nothing up or down.
        let legs = stride(from: m.ankleY, through: m.hipY, by: -10).map(dx)
        #expect(zip(legs, legs.dropFirst()).allSatisfy { $0 <= $1 + 1e-9 })
        let trunk = stride(from: m.waistY, through: m.shoulderY, by: -10).map(dx)
        #expect(zip(trunk, trunk.dropFirst()).allSatisfy { $0 >= $1 - 1e-9 })
        #expect(abs(Self.move(f, VPoint(m.hipX - 80, (m.hipY + m.ankleY) / 2)).y) < 1e-9)
    }

    @Test func herPelvisTipsAndHerShouldersTiltAboutTheirMiddles() throws {
        // The hip over her weight rises: with her weight to screen right the pelvis turns against the clock.
        let pelvis = try Self.field { p, _ in p.pelvis = -2 }
        let m = pelvis.measures
        let reach = 0.7 * m.shoulderHalf
        let rise = sin(2 * Double.pi / 180) * reach
        #expect(abs(Self.move(pelvis, VPoint(m.hipX + reach, m.hipY)).y + rise) < 0.05)
        #expect(abs(Self.move(pelvis, VPoint(m.hipX - reach, m.hipY)).y - rise) < 0.05)
        #expect(Self.move(pelvis, VPoint(m.hipX + reach, m.thighY)).length < 1e-9)
        #expect(Self.move(pelvis, VPoint(m.hipX + reach, m.loinY)).length < 1e-9)
        // Her shoulders the other way: the shoulder over her weight drops; her head stays level.
        let shoulders = try Self.field { p, _ in p.shoulders = 2 }
        let drop = sin(2 * Double.pi / 180) * m.shoulderHalf
        // (Far from her middle the turn is tamed, so that it cannot shear her arms: within 0.3 px at her shoulders.)
        #expect(abs(Self.move(shoulders, VPoint(m.spineX + m.shoulderHalf, m.shoulderY)).y - drop) < 0.3)
        #expect(abs(Self.move(shoulders, VPoint(m.spineX - m.shoulderHalf, m.shoulderY)).y + drop) < 0.3)
        #expect(abs(Self.move(shoulders, VPoint(m.spineX + m.shoulderHalf / 2, m.shoulderY)).y - drop / 2) < 0.1)
        #expect(Self.move(shoulders, VPoint(m.spineX + 40, m.chinY)).length < 1e-9)
        #expect(Self.move(shoulders, VPoint(m.spineX + 40, m.hipY)).length < 1e-9)
    }

    @Test func herChestLiftsAndWidensWithTheInBreath() throws {
        let f = try Self.field { p, _ in p.breath = 1 }
        let m = f.measures
        let lift = BodyBend.breathLift * m.scale
        #expect(abs(lift - 3.4 * 1298 / 1546) < 1e-12)
        // All of the lift from her ribs up (her shoulders and head ride it), none at her waist.
        for y in [m.ribsY, m.chestY, m.shoulderY, m.faceY] { #expect(abs(Self.move(f, VPoint(m.spineX, y)).y + lift) < 1e-6) }
        #expect(Self.move(f, VPoint(m.spineX, m.waistY)).length < 1e-9)
        // 0.6 % wider between her collar and her ribs, nothing at her chin or her waist.
        let side = 100.0
        #expect(abs(Self.move(f, VPoint(m.spineX + side, m.chestY)).x - 0.006 * side) < 0.01)
        #expect(abs(Self.move(f, VPoint(m.spineX - side, m.chestY)).x + 0.006 * side) < 0.01)
        #expect(abs(Self.move(f, VPoint(m.spineX + side, m.chinY)).x) < 1e-9)
        // Half a breath is half of it.
        let half = try Self.field { p, _ in p.breath = 0.5 }
        #expect(abs(Self.move(half, VPoint(m.spineX, m.chestY)).y + lift / 2) < 1e-6)
    }

    @Test func herLeanGrowsFromHerHipsToHerNeckAndHerHeadGoesWithIt() throws {
        let f = try Self.field { p, s in p.lean = 18 * s }
        let m = f.measures
        let lean = 18 * m.scale
        func dx(_ y: Double) -> Double { Self.move(f, VPoint(m.spineX, y)).x }
        #expect(dx(m.hipY) == 0 && dx(m.feetY) == 0)
        let up = stride(from: m.hipY, through: m.neckY, by: -8).map(dx)
        #expect(zip(up, up.dropFirst()).allSatisfy { $0 <= $1 + 1e-9 })
        #expect(dx(m.waistY) > 0.05 * lean && dx(m.waistY) < 0.5 * lean)
        // Her neck and every point of her head: the whole lean, as one piece.
        for p in [VPoint(m.neckX, m.neckY), VPoint(m.faceX, m.faceY), VPoint(m.faceX - 90, m.faceY - 60), VPoint(m.faceX, m.headTopY)] {
            #expect((Self.move(f, p) - VPoint(lean, 0)).length < 1e-6)
        }
    }

    @Test func theDomeIsTheFilmsShapeAndLandsFlat() {
        // The film's shape out to the knee.
        for r in [0.0, 0.2, 0.5, 0.75] {
            let rho = r * BodyBend.domeEnd
            guard rho <= BodyBend.domeKnee else { continue }
            #expect(abs(BodyBend.dome(r2: r * r) - pow(1 - rho * rho, 0.75)) < 1e-12)
        }
        #expect(BodyBend.dome(r2: 0) == 1 && BodyBend.dome(r2: 1) == 0 && BodyBend.dome(r2: 1.4) == 0)
        // No step and no kink where the parabola takes over, no slope left on the outline, never rising outward.
        let knee = BodyBend.domeKnee / BodyBend.domeEnd
        func d(_ r: Double) -> Double { BodyBend.dome(r2: r * r) }
        let h = 1e-6
        #expect(abs(d(knee + h) - d(knee - h)) < 1e-5)
        #expect(abs((d(knee + 2 * h) - d(knee + h)) - (d(knee - h) - d(knee - 2 * h))) < 1e-9)
        #expect(abs(d(1 - h)) < 1e-10)
        let out = stride(from: 0.0, through: 1, by: 0.002).map(d)
        #expect(zip(out, out.dropFirst()).allSatisfy { $0 >= $1 })
        // Its steepest fall, which bounds how hard a turn can squeeze the picture.
        let steepest = zip(out, out.dropFirst()).map { ($0 - $1) / 0.002 }.max() ?? 0
        #expect(steepest < BodyBend.domeKneeSlope * BodyBend.domeEnd + 0.01)
    }

    @Test func herHeadTurnsFromOneDrawing() throws {
        let f = try Self.field { p, _ in p.turn = 12 }
        let m = f.measures
        let nose = m.turnReach * sin(12 * Double.pi / 180), own = BodyBend.headPerDegree * m.scale * 12
        // The middle of the dome moves most: what is drawn there, the head's own 0.62 px a degree along, comes from
        // the dome's whole travel before it.
        let middle = Self.move(f, VPoint(m.faceX, m.faceY))
        let most = f.source(VPoint(m.faceX + own, m.faceY))
        #expect(abs(most.x - (m.faceX - nose)) < 1e-9 && most.y == m.faceY)
        #expect(middle.x > nose && middle.x < nose + own && abs(middle.y) < 1e-9)
        // The dome moves nothing on the outline or outside it: there, only the head's own shift.
        for angle in stride(from: 0.0, to: 360, by: 30) {
            let r = angle * .pi / 180
            let edge = VPoint(m.faceX + m.faceRx * cos(r), m.faceY + m.faceRy * sin(r))
            #expect(f.face(edge).length < 1e-12)
            if edge.y <= m.chinY, abs(edge.x - m.faceX) <= m.faceRx { #expect(abs(Self.move(f, edge).x - own) < 0.02) }
        }
        // Everything inside moves less than the middle, and the dome's part falls outward.
        var last = Double.infinity
        for k in stride(from: 0.0, through: 1, by: 0.1) {
            let dome = f.face(VPoint(m.faceX + k * m.faceRx, m.faceY)).x
            #expect(dome <= last && dome >= 0)
            last = dome
        }
        // Her chin: at the same distance from the middle, 35 % less than beside her nose.
        let below = f.face(VPoint(m.faceX, m.chinY)).x
        let d = (m.chinY - m.faceY) / m.faceRy
        let beside = f.face(VPoint(m.faceX + d * m.faceRx, m.faceY)).x
        #expect(beside > 0 && abs(below / beside - (1 - BodyBend.chinLess)) < 1e-9)
        // The head's own shift fades out through her neck: all of it at her chin, none from her shoulders down.
        #expect(abs(f.hanging(VPoint(m.neckX + 20, m.chinY)).x - own) < 1e-9)
        #expect(f.hanging(VPoint(m.neckX + 20, m.shoulderY)).x == 0)
        let neck = stride(from: m.chinY, through: m.shoulderY, by: 4).map { f.hanging(VPoint(m.neckX + 20, $0)).x }
        #expect(zip(neck, neck.dropFirst()).allSatisfy { $0 >= $1 })
        // A turn the other way is its mirror.
        let left = try Self.field { p, _ in p.turn = -12 }
        #expect(abs(Self.move(left, VPoint(m.faceX, m.faceY)).x + middle.x) < 1e-6)
    }

    @Test func sheNodsAndRollsHerHead() throws {
        let nod = try Self.field { p, _ in p.nod = 9 }
        let m = nod.measures
        let travel = m.nodReach * sin(9 * Double.pi / 180)
        let middle = Self.move(nod, VPoint(m.faceX, m.faceY))
        let most = nod.source(VPoint(m.faceX, m.faceY + BodyBend.nodShare * travel))
        #expect(abs(most.y - (m.faceY - travel)) < 1e-9 && most.x == m.faceX)
        #expect(middle.y > 1.25 * travel && middle.y < (1 + BodyBend.nodShare) * travel && abs(middle.x) < 1e-9)
        #expect(Self.move(nod, VPoint(m.spineX, m.shoulderY + 1)).length < 1e-9)
        // A roll of 5 degrees, clockwise about her neck: the top of her hair goes to screen right.
        let roll = try Self.field { p, _ in p.roll = 5 }
        let crown = Self.move(roll, VPoint(m.neckX, m.headTopY))
        #expect(abs(crown.x - sin(5 * Double.pi / 180) * (m.neckY - m.headTopY)) < 0.05)
        #expect(Self.move(roll, VPoint(m.neckX, m.neckY)).length < 1e-6)
        #expect(Self.move(roll, VPoint(m.neckX + 60, m.shoulderY + 1)).length < 1e-9)
    }

    @Test func herHairAndHerHemSwingAtTheirFreeEnds() throws {
        let f = try Self.field { p, s in
            p.hair = 10 * s
            p.skirt = 8 * s
        }
        let m = f.measures
        let beside = (m.hairInner + m.hairOuter) / 2
        #expect(abs(f.hanging(VPoint(m.faceX - beside, m.hairEndY)).x - 10 * m.scale) < 1e-9)
        #expect(Self.move(f, VPoint(m.faceX - beside, m.hairEndY)).x > 9.5 * m.scale)
        #expect(Self.move(f, VPoint(m.faceX - beside, m.hairTopY)).length < 1e-9)
        #expect(Self.move(f, VPoint(m.faceX - beside, m.hairTailY)).length < 1e-9)
        #expect(Self.move(f, VPoint(m.faceX, (m.hairTopY + m.hairEndY) / 2)).length < 1e-9)   // not her face or neck
        #expect(abs(Self.move(f, VPoint(m.hipX + 0.9 * m.skirtHalf, m.skirtHemY)).x - 8 * m.scale) < 1e-6)
        #expect(Self.move(f, VPoint(m.hipX + 0.9 * m.skirtHalf, m.skirtTopY)).length < 1e-9)
        #expect(Self.move(f, VPoint(m.hipX, m.skirtTailY)).length < 1e-9)
        // Her legs under the hem take about a third of it.
        #expect(abs(f.hanging(VPoint(m.hipX + 0.1 * m.skirtHalf, m.skirtHemY)).x - 0.35 * 8 * m.scale) < 1e-9)
        // No skirt: no hem.
        var bare = m
        bare.skirtHalf = 0
        var pose = BodyBend.Pose()
        pose.skirt = 8
        #expect(BodyBend.Field(measures: bare, pose: pose).source(VPoint(m.hipX + 100, m.skirtHemY)) == VPoint(m.hipX + 100, m.skirtHemY))
    }

    @Test func noCallerCanPassALimit() throws {
        let m = try Self.figure()
        var wild = BodyBend.Pose()
        for entry in BodyBend.Pose.names { wild[keyPath: entry.path] = 1e6 }
        #expect(BodyBend.Field(measures: m, pose: wild).pose == BendBars.corner(BendBars.cornerCount - 1, scale: m.scale))
        for entry in BodyBend.Pose.names { wild[keyPath: entry.path] = -1e6 }
        #expect(BodyBend.Field(measures: m, pose: wild).pose == BendBars.corner(0, scale: m.scale))
        wild.turn = .nan
        #expect(BodyBend.Field(measures: m, pose: wild).pose.turn == 0)
        // The limits the brief names.
        let top = BendBars.corner(BendBars.cornerCount - 1, scale: m.scale)
        #expect(top.turn == 12 && top.nod == 9 && top.roll == 5)
        #expect(BodyBend.Pose.limits.count == BodyBend.Pose.names.count)
        for (limit, name) in zip(BodyBend.Pose.limits, BodyBend.Pose.names) { #expect(limit.path == name.path) }
    }

    @Test func theFieldScalesWithHer() throws {
        // The same figure on a canvas 2.5 times the size, its lengths 2.5 times as long: every point moves 2.5 times
        // as far. Nothing in the field is a number of the film's canvas.
        let m = try Self.figure()
        let big = m.scaled(by: 2.5)
        #expect(abs(big.scale - 2.5 * m.scale) < 1e-12)
        for index in [0, 12345, 21930, BendBars.cornerCount - 1] {
            let pose = BendBars.corner(index, scale: m.scale)
            var grown = pose
            for limit in BodyBend.Pose.limits where limit.length { grown[keyPath: limit.path] *= 2.5 }
            let (small, large) = (BodyBend.Field(measures: m, pose: pose), BodyBend.Field(measures: big, pose: grown))
            for p in BendBars.points(m, cols: 9, rows: 18) {
                #expect((large.source(p * 2.5) - small.source(p) * 2.5).length < 1e-8)
            }
        }
    }

    @Test func drawnTurnsSourceRound() throws {
        let m = try Self.figure()
        for index in stride(from: 0, to: BendBars.cornerCount, by: 1021) {
            let f = BodyBend.Field(measures: m, pose: BendBars.corner(index, scale: m.scale))
            for p in BendBars.points(m, cols: 8, rows: 16) + BendBars.facePoints(m, side: 6) {
                #expect((f.source(f.drawn(p)) - p).length < 1e-4)
            }
        }
    }

    /// The bar: the Jacobian determinant stays above 0.35 everywhere on her, at every limit together. Every
    /// combination of the limits (2^15), on a grid over her and a finer one over her face and neck.
    @Test(arguments: 0..<8) func nothingFoldsAtAnyCombinationOfLimits(part: Int) throws {
        let m = try Self.figure()
        let points = BendBars.points(m, cols: 10, rows: 20) + BendBars.facePoints(m, side: 14)
        let share = BendBars.cornerCount / 8
        let fold = BendBars.foldAtCorners(m, (part * share)..<((part + 1) * share), points: points)
        print("MEASURE bend fold corners=\(part * share)..<\((part + 1) * share) points=\(points.count) "
            + "least_determinant=\(String(format: "%.4f", fold.least)) at=(\(Int(fold.at.x)),\(Int(fold.at.y))) bar=0.35")
        #expect(fold.least > 0.35)
        #expect(fold.checked == share * points.count)
    }

    /// Each part alone at its limit, on a fine grid: what each costs.
    @Test func whatEachPartStretchesAlone() throws {
        let m = try Self.figure()
        let points = BendBars.points(m, cols: 40, rows: 80) + BendBars.facePoints(m, side: 40)
        for (name, pose) in BendBars.presets(scale: m.scale) {
            let fold = BendBars.fold(m, pose, points: points)
            print("MEASURE bend part=\(name) least_determinant=\(String(format: "%.4f", fold.least))")
            #expect(fold.least > 0.35)
        }
    }

    @Test func theShadersStepsAreTheFields() throws {
        let m = try Self.figure()
        var random = AliveRandom(seed: 20261222)
        var worst = 0.0
        for round in 0..<60 {
            var pose = BodyBend.Pose()
            for limit in BodyBend.Pose.limits {
                let k = limit.length ? m.scale : 1
                pose[keyPath: limit.path] = round < 4 ? 0 : random.uniform(limit.range) * k
            }
            if round % 7 == 0 { pose = BendBars.corner(Int(random.unit() * Double(BendBars.cornerCount)), scale: m.scale) }
            let field = BodyBend.Field(measures: m, pose: pose)
            // The layer's points: her canvas at some size, somewhere in the view.
            let k = random.uniform(0.15...1.4)
            let view = VTransform.translation(random.uniform(-40...200), random.uniform(-40...300)).then(.scale(k), first: true)
            let u = try #require(field.uniforms(view: view))
            #expect(u.count == BodyBend.Field.uniformCount)
            for p in BendBars.points(m, cols: 14, rows: 28) + BendBars.facePoints(m, side: 10) {
                let at = view.apply(p)
                let want = view.apply(field.source(p))
                let got = BodyBend.shaderSource((Float(at.x), Float(at.y)), u)
                worst = max(worst, hypot(Double(got.0) - want.x, Double(got.1) - want.y) / k)
            }
        }
        print("MEASURE bend shader_port worst_px=\(String(format: "%.5f", worst)) (canvas px, Float against Double)")
        #expect(worst < 0.01)
        // A view that turns or squashes her is not one the shader can take; too few numbers leave the layer alone.
        let f = try Self.field { p, _ in p.turn = 5 }
        #expect(f.uniforms(view: .rotation(3)) == nil)
        #expect(BodyBend.shaderSource((10, 20), []) == (10, 20))
    }

    @Test func theGridIsTheFieldAtItsNodes() throws {
        let f = try Self.field { p, s in
            p.turn = -9
            p.hipShift = 14 * s
            p.breath = 1
        }
        let grid = f.grid(step: 50)
        #expect(grid.cols == 19 && grid.rows == 37 && grid.values.count == 19 * 37 * 2)
        for j in 0..<grid.rows {
            for i in 0..<grid.cols {
                let p = f.source(VPoint(Double(i) * 50, Double(j) * 50))
                #expect(grid.values[(j * grid.cols + i) * 2] == Float(p.x) && grid.values[(j * grid.cols + i) * 2 + 1] == Float(p.y))
            }
        }
        #expect(f.reach >= (f.source(VPoint(f.measures.faceX, f.measures.faceY)) - VPoint(f.measures.faceX, f.measures.faceY)).length)
    }

    @Test func theFieldFilesAreWhatTheIndexSays() throws {
        let m = try Self.figure()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-bend-\(UInt64.random(in: 0...UInt64.max))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let presets = BendBars.presets(scale: m.scale)
        let entries = try presets.map { try BendBars.write(BodyBend.Field(measures: m, pose: $0.pose), name: $0.name, step: 60, into: folder) }
        try BendBars.index(measures: m, step: 60, entries: entries).write(to: folder.appendingPathComponent("index.json"))
        let index = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent("index.json"))) as? [String: Any])
        let (cols, rows) = (try #require(index["cols"] as? Int), try #require(index["rows"] as? Int))
        #expect(cols == 16 && rows == 31 && index["step"] as? Double == 60)
        #expect((index["poses"] as? [[String: Any]])?.count == presets.count)
        #expect(presets.first?.name == "identity" && presets.contains { $0.name == "turn_high" } && presets.contains { $0.name == "all_high" })
        // The picture itself: every node shows its own point.
        let identity = try Data(contentsOf: folder.appendingPathComponent("identity.f32"))
        #expect(identity.count == cols * rows * 2 * 4)
        let floats = identity.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        #expect(floats[(3 * cols + 5) * 2] == 300 && floats[(3 * cols + 5) * 2 + 1] == 180)
        let turned = try Data(contentsOf: folder.appendingPathComponent("turn_high.f32")).withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        #expect(turned != floats)
    }
}

/// The director's numbers as her pose (BodyBend.Driver), and the brief's bars on minutes of the director.
@Suite("Her bent body: the director")
struct BodyBendDirectorTests {
    static func parts() throws -> (AliveManifest, BodyBend.Measures) {
        let manifest = try #require(BendFigure.manifest())
        return (manifest, try #require(BodyBend.Measures(manifest: manifest)))
    }

    static func number(_ v: Double, _ digits: Int = 2) -> String { String(format: "%.\(digits)f", v) }

    @Test func aCalmStillIsThePictureAndCareOnlyBreathes() throws {
        let (manifest, m) = try Self.parts()
        // Always On and asleep: the picture itself, every frame.
        for (state, conditions) in [(PetState.idle, AliveConditions(luminanceReduced: true)), (.sleeping, AliveConditions())] {
            var run = try #require(BendRun(manifest: manifest, seed: 3, script: .idle))
            run.conditions = conditions
            var director = AliveDirector(seed: 3, start: 0)
            var driver = BodyBend.Driver(measures: m, headTurnLimit: manifest.headTurnLimit, seed: 3)
            for n in 0..<240 {
                let t = Double(n) / 60
                let pose = driver.pose(for: director.frame(at: t, state: state, conditions: conditions), at: t)
                #expect(pose.isRest)
                #expect(BodyBend.Field(measures: m, pose: pose).isIdentity)
            }
        }
        // Reduce Motion, Low Power and a care turn: her breath and nothing else.
        for conditions in [AliveConditions(reduceMotion: true), AliveConditions(lowPower: true), AliveConditions(care: true)] {
            #expect(BodyBend.Driver.breathOnly(conditions))
            var run = try #require(BendRun(manifest: manifest, seed: 5, script: .conversation))
            run.conditions = conditions
            var breathed = 0.0
            for _ in 0..<(60 * 80) {
                let (_, frame, pose) = run.next()
                var only = BodyBend.Pose()
                only.breath = frame.body.breath
                #expect(pose == only)
                breathed = max(breathed, pose.breath)
            }
            #expect(breathed > 0.9)
        }
    }

    /// Her weight goes to one leg: her hips are there at once, her pelvis tips with them, her chest follows late,
    /// passes its place and settles, her shoulders answer the other way, and her head trails her chest.
    @Test func herHipsLeadAndTheRestArrivesLateAndSettles() throws {
        let (manifest, m) = try Self.parts()
        var driver = BodyBend.Driver(measures: m, headTurnLimit: manifest.headTurnLimit, seed: 9)
        var frame = AliveDirector.still(.idle)
        frame.still = false
        let side = BodyBend.Driver.hipPixels * m.scale
        var leans: [(t: Double, lean: Double)] = []
        var trail = 0.0
        var tilt: [Double] = []
        for n in 0..<(60 * 5) {
            let t = Double(n) / 60
            if t >= 1 {
                frame.body.hipX = BodyLife.hipShift
                frame.body.torsoRoll = 1.6
            }
            let pose = driver.pose(for: frame, at: t)
            // Her moving hold is apart from this: the wander, carried on (`wandered`), and her head's part of it.
            let drift = driver.wandered
            #expect(abs(pose.hipShift - frame.body.hipX / BodyLife.hipShift * side) < 1e-9)
            #expect(abs(pose.pelvis + BodyBend.pelvisPerShift * pose.hipShift / m.scale) < 1e-9)
            if t >= 1 {
                leans.append((t - 1, pose.lean - drift.x))
                trail = max(trail, pose.headX - driver.nudge.x)
                tilt.append(pose.shoulders)
            } else {
                #expect(abs(pose.lean - drift.x) < 1e-9 && pose.shoulders == 0)
            }
        }
        let goal = -BodyBend.Driver.counterLean * side   // her chest back over her feet
        // Late: a tenth of a second on, her chest has made under a fifth of its way; it is past halfway by 0.6 s.
        #expect(abs(leans[6].lean) < 0.2 * abs(goal))
        #expect(abs(try #require(leans.first { $0.t >= 0.6 }).lean) > 0.5 * abs(goal))
        // Overlap: it passes its place by 5-20 %, then settles within 2 % by 2.5 s.
        let furthest = leans.map(\.lean).min() ?? 0
        #expect(furthest < 1.05 * goal && furthest > 1.2 * goal)
        #expect(leans.filter { $0.t >= 2.5 }.allSatisfy { abs($0.lean - goal) < 0.02 * abs(goal) })
        // Her head trails her chest (it is behind, toward where the chest came from), then is with it again.
        #expect(trail > 0.4)
        // Her shoulders: against her pelvis, with an overshoot of their own.
        #expect((tilt.max() ?? 0) > 1.6 * 1.05 && abs((tilt.last ?? 0) - 1.6) < 0.02)
    }

    @Test func theDirectorsHeadIsHerTurnNodAndRoll() throws {
        let (manifest, m) = try Self.parts()
        var driver = BodyBend.Driver(measures: m, headTurnLimit: 1.8, seed: 1)
        var frame = AliveDirector.still(.listening)
        frame.still = false
        frame.headX = BodyBend.Driver.fullTurn / 2
        frame.headY = -BodyBend.Driver.fullNod
        frame.headRoll = 1.8    // all the director may turn this art's head
        frame.body.hairSwing = 5
        frame.body.skirtSwing = -4
        frame.body.leanIn = 1
        let pose = driver.pose(for: frame, at: 0)
        // Her living head alone: small, whatever it does.
        #expect(abs(pose.turn - 1.25) < 1e-9 && abs(pose.nod + 3) < 1e-9 && abs(pose.roll - 1.5) < 1e-9)
        // A look of hers on top of it, and never past what one drawing can turn.
        frame.look = HeadTurn(turn: 7, nod: -9, roll: 2)
        let looking = driver.pose(for: frame, at: 1.0 / 60)
        #expect(abs(looking.turn - 8.25) < 1e-9 && looking.nod == -9 && abs(looking.roll - 3.5) < 1e-9)
        #expect(abs(pose.hair - 5 * BodyBend.Driver.hairPerDegree * m.scale) < 1e-9)
        #expect(abs(pose.skirt + 4 * BodyBend.Driver.skirtPerDegree * m.scale) < 1e-9)
        #expect(pose.leanIn == 1)
        _ = manifest
    }

    @Test func herWanderNeverStopsAndNeverLoops() {
        // Her wander's own path keeps moving (the moving hold carries it on where her other moves would cancel it).
        var slowest = Double.infinity, widest = 0.0
        var xs: [Double] = []
        for n in 0..<(60 * 600) {
            let t = Double(n) / 60
            let (a, b) = (BodyBend.Driver.wander(at: t, seed: 77), BodyBend.Driver.wander(at: t + 1.0 / 60, seed: 77))
            slowest = min(slowest, hypot(b.x - a.x, b.y - a.y) * 60)
            widest = max(widest, hypot(a.x, a.y))
            if n % 6 == 0 { xs.append(a.x) }
        }
        print("MEASURE bend wander slowest_px_s=\(Self.number(slowest)) widest_px=\(Self.number(widest))")
        #expect(slowest > 3 && widest < 1.35 * BodyBend.Driver.wanderRadius)
        // MOTION_SPEC "No repeats": no lag from 2 to 60 s at which it matches itself above 0.95 (over 10 minutes).
        let mean = xs.reduce(0, +) / Double(xs.count)
        let power = xs.map { ($0 - mean) * ($0 - mean) }.reduce(0, +)
        var most = 0.0
        for lag in stride(from: 20, through: 600, by: 2) {
            var sum = 0.0
            for i in 0..<(xs.count - lag) { sum += (xs[i] - mean) * (xs[i + lag] - mean) }
            most = max(most, sum / power)
        }
        print("MEASURE bend wander most_self_match=\(Self.number(most, 3)) bar=0.95")
        #expect(most < 0.95)
    }

    /// The bars on ten minutes of the director, a conversation every 75 s (she idles, is touched, listens, thinks,
    /// answers aloud, is glad): nothing folds, no point of her jumps, her feet stay.
    @Test(arguments: [UInt64(1), 2, 3]) func tenMinutesOfTheDirector(seed: UInt64) throws {
        let (manifest, _) = try Self.parts()
        let m = try #require(BendBars.motion(manifest: manifest, seed: seed, script: .conversation, seconds: 600, foldEvery: 6))
        print("MEASURE bend motion script=conversation seed=\(seed) minutes=10 least_determinant=\(Self.number(m.fold.least, 4)) "
            + "max_step_px=\(Self.number(m.maxStep, 3)) at=\(m.maxStepPoint) t=\(Self.number(m.maxStepAt)) state=\(m.maxStepState.rawValue) "
            + "max_step_in_a_head_turn_px=\(Self.number(m.maxTurnStep, 3)) at=\(m.maxTurnPoint) t=\(Self.number(m.maxTurnAt)) "
            + "feet_step_px=\(Self.number(m.feetStep, 4)) feet_offset_px=\(Self.number(m.feetOffset, 4)) bars: 0.35, 2.5 px (4 in a turn), 0.5 px")
        #expect(m.fold.least > 0.35)
        #expect(m.fold.checked > 3600 * 300)
        #expect(m.maxStep <= 2.5)
        #expect(m.maxTurnStep <= 4)
        #expect(m.feetStep < 0.5 && m.feetOffset < 0.5)
    }

    /// Alive: over 30 s with nothing asked of her, her shoulders and her head each travel at least 1.2 % of her
    /// height and are never held within 1 px for more than 200 ms. Today's app (her head turned on her neck, her
    /// torso stretched by her breath, the whole leaned about her feet) is printed beside it.
    @Test(arguments: [UInt64(1), 2, 3, 4, 5, 6]) func aliveOverThirtySecondsOfIdle(seed: UInt64) throws {
        let (manifest, measures) = try Self.parts()
        let tall = measures.feetY - measures.headTopY
        let m = try #require(BendBars.motion(manifest: manifest, seed: seed, script: .idle, seconds: 30, foldEvery: 60))
        func line(_ name: String, _ bent: BendBars.Track, _ today: BendBars.Track) -> String {
            "\(name)_travel=\(Self.number(100 * bent.travel / tall))% \(name)_hold_ms=\(Self.number(1000 * bent.longestHold, 0)) "
                + "today_\(name)_travel=\(Self.number(100 * today.travel / tall))% today_\(name)_hold_ms=\(Self.number(1000 * today.longestHold, 0))"
        }
        print("MEASURE bend alive idle_30s seed=\(seed) " + line("shoulder", m.shoulder, m.todayShoulder) + " "
            + line("head", m.head, m.todayHead) + " bars: travel>=1.2% hold<=200ms")
        #expect(m.shoulder.travel >= 0.012 * tall && m.head.travel >= 0.012 * tall)
        #expect(m.shoulder.longestHold <= 0.2 && m.head.longestHold <= 0.2)
    }
}
