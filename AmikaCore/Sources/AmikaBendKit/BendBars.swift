import AmikaCore
import Foundation

// The bars of docs/briefs/live-bend.md, measured: no fold, continuity, still feet, and how alive her shoulders and head
// are beside today's app. One place for the arithmetic, used by the tests (AmikaBendTests) and by the `amika-bend`
// command, which runs the long versions in a release build and writes the field for the art's owner to try on the real
// drawing. Not shipped in the apps. Every time here is made up, counted from 0 (R-024).

/// A made-up figure (no art, D-009): a body in one picture with her head as a group above it, on a canvas that is not
/// the film's, so nothing can lean on the film's numbers.
public enum BendFigure {
    public static let manifestJSON = """
    {"schema": "amika-alive/1", "target": "phone-full", "method": "layers",
     "canvas": {"width": 900, "height": 1800}, "base": "base.png", "pivot": {"x": 0.5, "y": 0.95},
     "full_body": {"head_top_y": 96, "waist_y": 880, "feet_y": 1700},
     "groups": [
       {"name": "body", "file": "body.png", "x": 0, "y": 0, "width": 900, "height": 1800, "follow": 0},
       {"name": "head", "file": "head.png", "x": 290, "y": 96, "width": 344, "height": 330, "follow": 1}],
     "head": {"pivot": {"x": 462, "y": 402}, "max_turn_deg": 1.8},
     "layers": {"eyes": {"default": "open", "states": {"open": {"file": null},
                                                      "closed": {"file": "e.png", "x": 380, "y": 250, "width": 164, "height": 44}}},
                "mouth": {"default": "closed", "states": {"closed": {"file": null},
                                                         "a": {"file": "m.png", "x": 436, "y": 330, "width": 52, "height": 28}}}}}
    """

    public static func manifest() -> AliveManifest? { try? AliveManifest.decode(Data(manifestJSON.utf8)) }
}

/// What happens to her, at made-up times.
public enum BendScript: String, Sendable, CaseIterable {
    /// Nobody asks anything of her.
    case idle
    /// A conversation every 75 s: she idles, listens to the person (voice with pauses), thinks, answers aloud, is glad.
    case conversation

    public func state(at t: TimeInterval) -> PetState {
        guard self == .conversation else { return .idle }
        switch t.truncatingRemainder(dividingBy: 75) {
        case ..<38: return .idle
        case ..<47: return .listening
        case ..<50: return .thinking
        case ..<62: return .talking
        case ..<66: return .happy
        default: return .idle
        }
    }

    /// The person's loudness while she listens (0...1): bursts of voice with pauses between them.
    public func heard(at t: TimeInterval) -> Double {
        let u = t.truncatingRemainder(dividingBy: 2.3)
        return u < 1.6 ? 0.5 + 0.3 * sin(t * 9) : 0
    }

    /// Her mouth while she answers: syllables about five a second, a gap between sentences.
    public func speech(at t: TimeInterval) -> MouthShape? {
        guard state(at: t) == .talking else { return nil }
        let u = t.truncatingRemainder(dividingBy: 3.1)
        guard u < 2.5 else { return .closed }
        let open = 0.15 + 0.75 * abs(sin(t * 15.7)) * (0.6 + 0.4 * sin(t * 2.1))
        return MouthShape(mouth: open > 0.5 ? .a : (open > 0.3 ? .e : .u), open: open)
    }
}

/// The director and the bend's driver, stepped together.
public struct BendRun {
    public let manifest: AliveManifest
    public let measures: BodyBend.Measures
    public let script: BendScript
    public let fps: Double
    public var conditions = AliveConditions()
    public private(set) var director: AliveDirector
    private var driver: BodyBend.Driver
    private var index = 0
    private var touched = -1

    public init?(manifest: AliveManifest, measures: BodyBend.Measures? = nil, seed: UInt64, script: BendScript, fps: Double = 60) {
        guard let measures = measures ?? BodyBend.Measures(manifest: manifest) else { return nil }
        self.manifest = manifest
        self.measures = measures
        self.script = script
        self.fps = fps
        director = AliveDirector(seed: seed, start: 0)
        director.headTurnLimit = manifest.headTurnLimit
        director.turnsHead = true
        driver = BodyBend.Driver(measures: measures, headTurnLimit: manifest.headTurnLimit, seed: seed)
    }

    /// The next frame: its time, the director's frame and her pose.
    public mutating func next() -> (t: TimeInterval, frame: AliveFrame, pose: BodyBend.Pose) {
        let t = Double(index) / fps
        index += 1
        let state = script.state(at: t)
        if state == .listening { director.hear(level: script.heard(at: t), at: t) }
        // In a conversation the person touches her once in each idle stretch.
        if script == .conversation, Int(t / 75) > touched, t.truncatingRemainder(dividingBy: 75) >= 20 {
            touched = Int(t / 75)
            director.attend(x: touched % 2 == 0 ? 0.7 : -0.6, y: -0.2, at: t)
        }
        let frame = director.frame(at: t, state: state, speech: script.speech(at: t), conditions: conditions)
        return (t, frame, driver.pose(for: frame, at: t, breathOnly: BodyBend.Driver.breathOnly(conditions)))
    }
}

public enum BendBars {
    /// A grid over her: from above her hair to her feet, as wide as she may reach.
    public static func points(_ m: BodyBend.Measures, cols: Int, rows: Int) -> [VPoint] {
        let tall = m.feetY - m.headTopY
        let (x0, x1) = (m.spineX - 0.3 * tall, m.spineX + 0.3 * tall)
        let (y0, y1) = (m.headTopY - 0.02 * tall, m.feetY)
        var out: [VPoint] = []
        for j in 0..<rows {
            let y = y0 + (y1 - y0) * (Double(j) + 0.5) / Double(rows)
            for i in 0..<cols { out.append(VPoint(x0 + (x1 - x0) * (Double(i) + 0.5) / Double(cols), y)) }
        }
        return out
    }

    /// The places a fold would show first: a fine grid over her face's ellipse and her neck.
    public static func facePoints(_ m: BodyBend.Measures, side: Int) -> [VPoint] {
        let top = m.faceY - 1.2 * m.faceRy
        let width = 1.3 * m.faceRx
        var out: [VPoint] = []
        for j in 0..<side {
            let y = top + (m.shoulderY - top) * (Double(j) + 0.5) / Double(side)
            for i in 0..<side {
                let u = 2 * (Double(i) + 0.5) / Double(side) - 1
                out.append(VPoint(m.faceX + width * u, y))
            }
        }
        return out
    }

    /// Named points of her: what the motion bars follow.
    public static func landmarks(_ m: BodyBend.Measures) -> [(name: String, point: VPoint)] {
        let hair = (m.hairInner + m.hairOuter) / 2
        let (sh, hem) = (m.shoulderHalf, 0.9 * m.skirtHalf)
        let knee = (m.hipY + m.ankleY) / 2
        var out: [(name: String, point: VPoint)] = []
        func add(_ name: String, _ x: Double, _ y: Double) { out.append((name, VPoint(x, y))) }
        add("crown", m.faceX, m.headTopY + 4)
        add("face", m.faceX, m.faceY)
        add("cheek_left", m.faceX - 0.6 * m.faceRx, m.faceY)
        add("cheek_right", m.faceX + 0.6 * m.faceRx, m.faceY)
        add("brow", m.faceX, m.faceY - 0.5 * m.faceRy)
        add("mouth", m.faceX, m.faceY + 0.6 * m.faceRy)
        add("chin", m.faceX, m.chinY)
        add("neck", m.neckX, m.neckY)
        add("hair_left", m.faceX - hair, m.hairEndY)
        add("hair_right", m.faceX + hair, m.hairEndY)
        add("hair_left_mid", m.faceX - hair, (m.hairTopY + m.hairEndY) / 2)
        add("shoulder_left", m.spineX - sh, m.shoulderY)
        add("shoulder_right", m.spineX + sh, m.shoulderY)
        add("chest", m.spineX, m.chestY)
        add("ribs_left", m.spineX - 0.8 * sh, m.ribsY)
        add("hand_left", m.spineX - 1.3 * sh, m.hipY)
        add("hand_right", m.spineX + 1.3 * sh, m.hipY)
        add("waist", m.spineX, m.waistY)
        add("hip_left", m.hipX - 0.7 * sh, m.hipY)
        add("hip_right", m.hipX + 0.7 * sh, m.hipY)
        add("hem_left", m.hipX - hem, m.skirtHemY)
        add("hem_right", m.hipX + hem, m.skirtHemY)
        add("knee_left", m.hipX - 0.4 * sh, knee)
        add("knee_right", m.hipX + 0.4 * sh, knee)
        add("ankle_left", m.hipX - 0.4 * sh, m.ankleY)
        add("ankle_right", m.hipX + 0.4 * sh, m.ankleY)
        add("foot_left", m.hipX - 0.5 * sh, m.feetY - 2)
        add("foot_right", m.hipX + 0.5 * sh, m.feetY - 2)
        return out
    }

    // MARK: poses at their limits

    /// Each number of a pose at each end of its range, alone: name and pose.
    public static func eachLimit(scale: Double) -> [(name: String, pose: BodyBend.Pose)] {
        var out: [(String, BodyBend.Pose)] = []
        for (i, limit) in BodyBend.Pose.limits.enumerated() {
            let k = limit.length ? scale : 1
            let name = BodyBend.Pose.names[i].name
            for (end, value) in [("low", limit.range.lowerBound), ("high", limit.range.upperBound)] where value != 0 {
                var pose = BodyBend.Pose()
                pose[keyPath: limit.path] = value * k
                out.append(("\(name)_\(end)", pose))
            }
        }
        return out
    }

    /// How many poses have every number at one end of its range or the other.
    public static var cornerCount: Int { 1 << BodyBend.Pose.limits.count }

    /// Corner `index` (0..<cornerCount): bit i set puts number i at the top of its range, else at the bottom.
    public static func corner(_ index: Int, scale: Double) -> BodyBend.Pose {
        var pose = BodyBend.Pose()
        for (i, limit) in BodyBend.Pose.limits.enumerated() {
            let k = limit.length ? scale : 1
            pose[keyPath: limit.path] = (index >> i & 1 == 1 ? limit.range.upperBound : limit.range.lowerBound) * k
        }
        return pose
    }

    /// The poses the pictures show: the picture itself, each part at its limit, everything at once both ways.
    public static func presets(scale: Double) -> [(name: String, pose: BodyBend.Pose)] {
        [("identity", BodyBend.Pose())] + eachLimit(scale: scale)
            + [("all_high", corner(cornerCount - 1, scale: scale)), ("all_low", corner(0, scale: scale))]
    }

    public struct Fold: Sendable {
        public var least = Double.infinity
        public var at = VPoint(0, 0)
        public var pose = BodyBend.Pose()
        public var checked = 0

        public mutating func take(_ other: Fold) {
            checked += other.checked
            if other.least < least { (least, at, pose) = (other.least, other.at, other.pose) }
        }
    }

    /// The least Jacobian determinant of `pose`'s field over `points`.
    public static func fold(_ measures: BodyBend.Measures, _ pose: BodyBend.Pose, points: [VPoint]) -> Fold {
        let field = BodyBend.Field(measures: measures, pose: pose)
        var out = Fold()
        out.pose = field.pose
        for p in points {
            let d = field.determinant(at: p)
            if d < out.least { (out.least, out.at) = (d, p) }
        }
        out.checked = points.count
        return out
    }

    /// The least determinant over corners `range` of the limits (every combination: 0..<cornerCount).
    public static func foldAtCorners(_ measures: BodyBend.Measures, _ range: Range<Int>, points: [VPoint]) -> Fold {
        var out = Fold()
        for index in range { out.take(fold(measures, corner(index, scale: measures.scale), points: points)) }
        return out
    }

    // MARK: motion

    /// Where today's app draws a point of her picture (docs/ALIVE.md): her head group turned and shifted on her neck,
    /// her body stretched above the waist by her breath, the whole bobbed and leaned about the manifest's anchor.
    public static func today(_ p: VPoint, head: Bool, frame: AliveFrame, manifest: AliveManifest) -> VPoint {
        var q = p
        if head {
            let place = manifest.headPlacement(frame)
            q = VTransform.rotation(place.roll, about: VPoint(place.about.x, place.about.y)).apply(p) + VPoint(place.dx, place.dy)
        } else if let full = manifest.fullBody, p.y < full.waistY {
            q.y = full.waistY + (p.y - full.waistY) * manifest.torsoStretch(frame)
        }
        q.y += frame.bobY * manifest.canvas.width / 100
        // She leans about her feet (AliveManifest.leanAnchor, as HerLook does).
        let anchor = VPoint(manifest.leanAnchor.x * manifest.canvas.width, manifest.leanAnchor.y * manifest.canvas.height)
        return VTransform.rotation(manifest.figureLean(frame), about: anchor).apply(q)
    }

    /// One followed point: how far it went and the longest it held within 1 px of where it was.
    public struct Track: Sendable {
        public var travel = 0.0
        public var longestHold: TimeInterval = 0
        var path: [VPoint] = []

        mutating func add(_ p: VPoint) {
            if let last = path.last { travel += (p - last).length }
            path.append(p)
        }

        /// The longest time from any frame until the point is first more than `within` px from where it was then
        /// (a hold still running at the end counts to the end).
        mutating func close(fps: Double, within: Double = 1) {
            var longest = 0
            for i in path.indices {
                var k = i + 1
                while k < path.count, (path[k] - path[i]).length <= within { k += 1 }
                longest = max(longest, k - i)
                if k >= path.count { break }   // from here every hold runs into the end and is shorter
            }
            longestHold = Double(longest) / fps
            path = []
        }
    }

    public struct Motion: Sendable {
        public var seconds = 0.0
        /// The least determinant met, and how many were taken.
        public var fold = Fold()
        /// The most any followed point moved between two frames, canvas px, where and when.
        public var maxStep = 0.0
        public var maxStepPoint = ""
        public var maxStepAt: TimeInterval = 0
        public var maxStepState = PetState.idle
        /// The same while her head turns, nods or tilts for a reason (HeadLook), its own bar.
        public var maxTurnStep = 0.0
        public var maxTurnPoint = ""
        public var maxTurnAt: TimeInterval = 0
        /// The most a foot moved between frames and from its place.
        public var feetStep = 0.0
        public var feetOffset = 0.0
        /// Her shoulders (the worse of the two) and her face's middle, bent; and as today's app draws them.
        public var shoulder = Track()
        public var head = Track()
        public var todayShoulder = Track()
        public var todayHead = Track()
    }

    /// Runs `seconds` of `script` at 60 fps and measures her. `foldEvery`: the determinant is taken on `foldPoints`
    /// every that many frames.
    public static func motion(manifest: AliveManifest, measures: BodyBend.Measures? = nil, seed: UInt64, script: BendScript,
                              seconds: TimeInterval, conditions: AliveConditions = AliveConditions(),
                              foldEvery: Int = 6, foldPoints: [VPoint]? = nil) -> Motion? {
        guard var run = BendRun(manifest: manifest, measures: measures, seed: seed, script: script, fps: 60) else { return nil }
        run.conditions = conditions
        let m = run.measures
        let marks = landmarks(m)
        let grid = foldPoints ?? (points(m, cols: 12, rows: 24) + facePoints(m, side: 12))
        var out = Motion()
        out.seconds = seconds
        var before: [VPoint] = []
        var lookBefore = HeadTurn.front
        var shoulders = [Track(), Track()], todayShoulders = [Track(), Track()]
        let shoulderIndex = [marks.firstIndex { $0.name == "shoulder_left" } ?? 0, marks.firstIndex { $0.name == "shoulder_right" } ?? 0]
        let faceIndex = marks.firstIndex { $0.name == "face" } ?? 0
        let frames = Int((seconds * 60).rounded())
        for n in 0..<frames {
            let (t, frame, pose) = run.next()
            let field = BodyBend.Field(measures: m, pose: pose)
            // Her head goes somewhere: over 6 degrees a second in any way.
            let (was, look) = (lookBefore, frame.look)
            let turning = max(abs(look.turn - was.turn), abs(look.nod - was.nod), abs(look.roll - was.roll)) > 0.1
            lookBefore = look
            let now = marks.map { field.drawn($0.point) }
            if !before.isEmpty {
                for (i, mark) in marks.enumerated() {
                    let step = (now[i] - before[i]).length
                    if mark.name.hasPrefix("foot") || mark.name.hasPrefix("ankle") { out.feetStep = max(out.feetStep, step) }
                    if turning {
                        if step > out.maxTurnStep { (out.maxTurnStep, out.maxTurnPoint, out.maxTurnAt) = (step, mark.name, t) }
                    } else if step > out.maxStep { (out.maxStep, out.maxStepPoint, out.maxStepAt, out.maxStepState) = (step, mark.name, t, frame.state) }
                }
            }
            for (i, mark) in marks.enumerated() where mark.name.hasPrefix("foot") || mark.name.hasPrefix("ankle") {
                out.feetOffset = max(out.feetOffset, (now[i] - mark.point).length)
            }
            before = now
            for k in 0..<2 {
                shoulders[k].add(now[shoulderIndex[k]])
                todayShoulders[k].add(today(marks[shoulderIndex[k]].point, head: false, frame: frame, manifest: manifest))
            }
            out.head.add(now[faceIndex])
            out.todayHead.add(today(marks[faceIndex].point, head: true, frame: frame, manifest: manifest))
            if n % max(1, foldEvery) == 0 {
                var least = Fold()
                least.pose = field.pose
                for p in grid {
                    let d = field.determinant(at: p)
                    if d < least.least { (least.least, least.at) = (d, p) }
                }
                least.checked = grid.count
                out.fold.take(least)
            }
        }
        func worse(_ tracks: [Track]) -> Track {
            var closed = tracks
            for i in closed.indices { closed[i].close(fps: 60) }
            // The shoulder that says least for her: the shorter travel, with the longer hold of the two.
            var out = closed[0].travel <= closed[1].travel ? closed[0] : closed[1]
            out.longestHold = max(closed[0].longestHold, closed[1].longestHold)
            return out
        }
        out.shoulder = worse(shoulders)
        out.todayShoulder = worse(todayShoulders)
        out.head.close(fps: 60)
        out.todayHead.close(fps: 60)
        return out
    }

    // MARK: the field as files

    /// Writes one pose's field into `folder` as `<name>.f32` (Field.grid: little-endian float32, row after row, two a
    /// node) and returns its entry for the index.
    public static func write(_ field: BodyBend.Field, name: String, step: Double, into folder: URL) throws -> [String: Any] {
        let grid = field.grid(step: step)
        let data = grid.values.withUnsafeBufferPointer { Data(buffer: $0) }
        try data.write(to: folder.appendingPathComponent("\(name).f32"))
        return ["name": name, "file": "\(name).f32", "pose": field.pose.named, "cols": grid.cols, "rows": grid.rows]
    }

    /// The index beside the fields: the canvas, the grid, her measures and each pose.
    public static func index(measures: BodyBend.Measures, step: Double, entries: [[String: Any]]) throws -> Data {
        let first = entries.first
        let object: [String: Any] = [
            "format": "amika-bend-field/1",
            "about": "Each .f32: little-endian float32, rows x cols x 2. Node (i, j) is canvas point (i*step, j*step); "
                + "its two floats are the canvas point of the finished picture shown there (x, then y).",
            "canvas": [measures.canvasWidth, measures.canvasHeight], "step": step,
            "cols": first?["cols"] ?? 0, "rows": first?["rows"] ?? 0,
            "measures": measures.named, "poses": entries,
        ]
        return try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    }
}
