import Foundation
import VRMKit
import VRMKitRuntime
import AmikaCore
import SIMDCompat

// The spring tuner (docs/briefs/live-3d.md, round 3, item 2). VRoid exports hair and clothes whose springs, run by
// VRMKit, lag what moves them by far more than MOTION_SPEC's 100-250 ms. For each spring whose chain is 12 cm or longer,
// this finds the humanoid bone that drives it (its nearest humanoid ancestor: the head for hair, the hips for a skirt),
// turns that bone 25 degrees in 0.4 s about each axis in turn, and grid-searches a stiffness scale and a drag force for
// the spring against the spec's bars. The chosen values are written back per joint into VRMC_springBone; the input is
// never changed. The same code runs on Linux (springcheck's tests, `springcheck --tune`) and in the app on import.
//
// VRMKit's springs cannot be retuned on a live model, so each grid point is a fresh model built from rewritten JSON.

public enum SpringTuner {
    /// VRMKit steps springs at a fixed 1/60 s; tune at that rate.
    public static let step = 1.0 / 60
    /// Springs shorter than this are left as they are.
    public static let minimumChain: Float = 0.12
    public static let turnDegrees: Float = 25
    public static let turnSeconds = 0.4
    /// Under gravity, before each turn.
    public static let settleFirst = 3.0
    /// After the turn ends.
    public static let watch = 3.0
    public static let stiffnessScales: [Float] = [0.4, 0.6, 0.8, 1, 1.3, 1.7, 2.2, 3]
    public static let dragForces: [Float] = [0.04, 0.08, 0.12, 0.18, 0.24, 0.3]
    /// Cloth (a spring not driven by the head or neck: a skirt, sleeves) also tries softer springs and heavier drag
    /// (live-3d round 4, item 4): a VRoid skirt answers the hips in 33-50 ms, and the hair's grid cannot slow it to
    /// 100 ms. These points run on cloth alone, so the hair's search costs no more.
    public static let clothStiffnessScales: [Float] = [0.15, 0.2, 0.3]
    public static let clothDragForces: [Float] = [0.4, 0.5]

    /// The grid: every stiffness scale with every drag, soft to stiff, then cloth's own points.
    static var grid: [(k: Float, d: Float, clothOnly: Bool)] {
        let all = stiffnessScales.flatMap { k in dragForces.map { (k, $0, false) } }
        let soft = clothStiffnessScales.flatMap { k in (dragForces + clothDragForces).map { (k, $0, true) } }
        let heavy = stiffnessScales.flatMap { k in clothDragForces.map { (k, $0, true) } }
        return soft + all + heavy
    }

    /// A spring driven by anything but the head or neck.
    static func isCloth(driver: String) -> Bool { driver != HumanoidBone.head.rawValue && driver != HumanoidBone.neck.rawValue }

    /// MOTION_SPEC's bars for a spring answering a turn of what drives it.
    public enum Bars {
        public static let lag = 0.100...0.250
        public static let overshoots = 1...3
        public static let settle = 2.0
        public static let peakOfChain = 0.45
        /// A tip within this of where it ends up has settled; a swing past it by less is no overshoot.
        public static let near: Float = 0.003
    }

    public enum Axis: String, CaseIterable, Sendable { case yaw, pitch, roll }

    /// One spring's answer to one turn.
    public struct Check: Sendable, Equatable {
        public let spring: Int
        public let name: String
        public let driver: String
        public let axis: Axis
        /// Seconds; nil when the tip did not swing.
        public let lag: Double?
        public let overshoots: Int
        /// Seconds after the turn ended until the tip stayed within 3 mm of its final rest.
        public let settle: Double
        /// The furthest the tip got from where it would be if it were rigid, over the chain's length.
        public let peak: Double

        public var passes: Bool {
            guard let lag else { return false }
            return Bars.lag.contains(lag) && Bars.overshoots.contains(overshoots) && settle <= Bars.settle
                && peak <= Bars.peakOfChain
        }

        /// How far from the bars, 0 when inside all of them. Failing a bar costs 1; the rest says by how much.
        var cost: Double {
            var c = 0.0
            if let lag {
                let miss = lag < Bars.lag.lowerBound ? Bars.lag.lowerBound - lag : max(0, lag - Bars.lag.upperBound)
                if miss > 0 { c += 1 + miss / 0.1 }
            } else {
                c += 3
            }
            if overshoots < Bars.overshoots.lowerBound { c += 1 }
            if overshoots > Bars.overshoots.upperBound { c += 1 + Double(overshoots - Bars.overshoots.upperBound) * 0.2 }
            if settle > Bars.settle { c += 1 + (settle - Bars.settle) }
            if peak > Bars.peakOfChain { c += 1 + (peak - Bars.peakOfChain) * 4 }
            return c
        }
    }

    /// What one spring was given.
    public struct Choice: Sendable, Equatable, Codable {
        public let spring: Int
        public let name: String
        /// Nil: left as it was, because nothing on the grid did better.
        public let stiffnessScale: Float?
        public let dragForce: Float?
    }

    public struct Result: Sendable {
        public let tuned: Data
        public let before: [Check]
        public let after: [Check]
        public let choices: [Choice]
        /// False when the time budget ran out before the whole grid was tried.
        public var complete = true
        public var passingBefore: Int { before.filter(\.passes).count }
        public var passingAfter: Int { after.filter(\.passes).count }
    }

    public enum Problem: Error, Equatable, Sendable {
        case notVRM1
        case noSprings
    }

    /// A tune written down: the choices, and the SHA-256 (hex) of the file they make from the source on Linux.
    /// tools/live3d/VRM1_Constraint_Twist_Sample_tuning.json holds the VRoid sample's, so the repository keeps 1 KB
    /// in place of a second 10.8 MB copy (review-52).
    public struct Tuning: Sendable, Equatable, Codable {
        public let choices: [Choice]
        public let sha256: String
        public init(choices: [Choice], sha256: String) { self.choices = choices; self.sha256 = sha256 }
    }

    /// The file a tune made, rebuilt from its source and its choices without running the grid again: the same bytes
    /// the tuner wrote, on the same platform.
    public static func apply(_ choices: [Choice], to glb: Data) throws -> Data {
        var json = try SpringJSON(glb)
        for c in choices { if let k = c.stiffnessScale, let d = c.dragForce { json.set(spring: c.spring, stiffnessScale: k, dragForce: d) } }
        return try json.data()
    }

    // MARK: - Measuring

    /// Every long spring's answers to its driver's three turns.
    public static func measure(_ glb: Data) async throws -> [Check] {
        let model = try await Model(glb)
        return model.run()
    }

    /// Tunes every long spring and returns the rewritten file with the before and after checks. `progress` is told the
    /// share done, 0 to 1.
    ///
    /// `budget`: seconds the grid may take (the import gives about 20). Past it, the grid stops and the best found so
    /// far is kept (`Result.complete` false); the springs are measured as made first either way. Cancelling the task
    /// throws CancellationError between grid points.
    public static func tune(_ glb: Data, budget: TimeInterval? = nil,
                            progress: (@Sendable (Double) -> Void)? = nil) async throws -> Result {
        let clock = ContinuousClock(), began = clock.now
        let original = try SpringJSON(glb)
        let base = try await Model(glb)
        let before = base.run()
        let springs = Set(before.map(\.spring))
        if springs.isEmpty { throw Problem.noSprings }
        // best[spring] = (cost, scale, drag); nil scale = as it was.
        var best: [Int: (Double, Float?, Float?)] = [:]
        for s in springs { best[s] = (before.filter { $0.spring == s }.reduce(0) { $0 + $1.cost }, nil, nil) }
        let cloth = Set(before.filter { isCloth(driver: $0.driver) }.map(\.spring))
        let grid = Self.grid
        var complete = true
        for (i, (k, d, clothOnly)) in grid.enumerated() {
            try Task.checkCancellation()
            if let budget, began.duration(to: clock.now) > .milliseconds(Int64(budget * 1000)) {
                complete = false
                break
            }
            let tried = clothOnly ? cloth : springs
            if tried.isEmpty { continue }
            var json = original
            for s in tried { json.set(spring: s, stiffnessScale: k, dragForce: d) }
            let checks = try await Model(json.data()).run(only: tried)
            for s in tried {
                let cost = checks.filter { $0.spring == s }.reduce(0) { $0 + $1.cost }
                // Ties go to the earlier point: the grid runs from soft to stiff, low drag to high.
                if cost < best[s]!.0 - 1e-9 { best[s] = (cost, k, d) }
            }
            progress?(Double(i + 1) / Double(grid.count + 1))
        }
        var json = original
        var choices: [Choice] = []
        for s in springs.sorted() {
            let (_, k, d) = best[s]!
            if let k, let d { json.set(spring: s, stiffnessScale: k, dragForce: d) }
            choices.append(Choice(spring: s, name: before.first { $0.spring == s }?.name ?? "spring\(s)",
                                  stiffnessScale: k, dragForce: d))
        }
        try Task.checkCancellation()
        let tuned = try json.data()
        let after = try await Model(tuned).run()
        progress?(1)
        return Result(tuned: tuned, before: before, after: after, choices: choices, complete: complete)
    }

    /// One loaded model and the long springs to watch on it.
    struct Model {
        struct Spring { let index: Int; let name: String; let tip: Int; let length: Float; let driver: Int; let driverName: String }
        let instance: VRMInstance
        let springs: [Spring]

        init(_ glb: Data) async throws {
            let vrm = try VRM(data: glb)
            guard case .v1(let v1) = vrm else { throw Problem.notVRM1 }
            instance = try VRMInstance(asset: try await GLTFAsset.load(vrm: vrm))
            let pose = instance.pose
            var humanoid: [Int: String] = [:]
            for bone in HumanoidBone.allCases { if let n = instance.node(for: bone) { humanoid[n] = bone.rawValue } }
            var springs: [Spring] = []
            for (i, spring) in (v1.springBone?.springs ?? []).enumerated() {
                let nodes = spring.joints.map(\.node)
                guard nodes.count >= 2 else { continue }
                var length: Float = 0
                for (a, b) in zip(nodes, nodes.dropFirst()) {
                    length += simd_distance(pose.worldPosition(ofNode: a), pose.worldPosition(ofNode: b))
                }
                guard length >= SpringTuner.minimumChain else { continue }
                var p = pose.parent(ofNode: nodes[0])
                while let q = p, humanoid[q] == nil { p = pose.parent(ofNode: q) }
                guard let driver = p, let name = humanoid[driver] else { continue }
                springs.append(Spring(index: i, name: spring.name ?? "spring\(i)", tip: nodes.last!, length: length,
                                      driver: driver, driverName: name))
            }
            self.springs = springs
        }

        /// Each driver turned about each axis in turn, every spring it drives watched (only the springs in `only`, and
        /// only their drivers, when given).
        func run(only: Set<Int>? = nil) -> [Check] {
            let pose = instance.pose
            var checks: [Check] = []
            let chosen = springs.filter { only?.contains($0.index) ?? true }
            let drivers = Array(Set(chosen.map(\.driver))).sorted()
            for driver in drivers {
                let watched = chosen.filter { $0.driver == driver }
                let rest = pose.localTransform(ofNode: driver).rotation
                let parent = pose.parent(ofNode: driver).map { pose.modelRotation(ofNode: $0) } ?? simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
                for axis in Axis.allCases {
                    let worldAxis: SIMD3<Float> = axis == .yaw ? [0, 1, 0] : (axis == .pitch ? [1, 0, 0] : [0, 0, 1])
                    pose.setLocalRotation(rest, ofNode: driver)
                    instance.resetSpringBones()
                    for _ in 0..<Int(SpringTuner.settleFirst / SpringTuner.step) { instance.update(deltaTime: SpringTuner.step) }
                    let driverAtRest = pose.worldMatrix(ofNode: driver).inverse
                    let tipInDriver = watched.map { s -> SIMD4<Float> in
                        let p = pose.worldPosition(ofNode: s.tip)
                        return driverAtRest * SIMD4<Float>(p.x, p.y, p.z, 1)
                    }
                    var tips = Array(repeating: [SIMD3<Float>](), count: watched.count)
                    var rigid = Array(repeating: [SIMD3<Float>](), count: watched.count)
                    let steps = Int((SpringTuner.turnSeconds + SpringTuner.watch) / SpringTuner.step)
                    for i in 0...steps {
                        if i > 0 {
                            let u = Float(min(1, Double(i) * SpringTuner.step / SpringTuner.turnSeconds))
                            let angle = SpringTuner.turnDegrees * .pi / 180 * u * u * (3 - 2 * u)
                            let turn = simd_quatf(angle: angle, axis: worldAxis)
                            // The driver's model rotation turns about the model's own axis: parent⁻¹ · turn · parent · rest.
                            pose.setLocalRotation(parent.inverse * turn * parent * rest, ofNode: driver)
                            instance.update(deltaTime: SpringTuner.step)
                        }
                        let m = pose.worldMatrix(ofNode: driver)
                        for (j, s) in watched.enumerated() {
                            tips[j].append(pose.worldPosition(ofNode: s.tip))
                            let r = m * tipInDriver[j]
                            rigid[j].append(SIMD3(r.x, r.y, r.z))
                        }
                    }
                    for (j, s) in watched.enumerated() {
                        checks.append(Self.check(s, axis: axis, tip: tips[j], rigid: rigid[j]))
                    }
                    pose.setLocalRotation(rest, ofNode: driver)
                }
            }
            return checks.sorted { ($0.spring, $0.axis.rawValue) < ($1.spring, $1.axis.rawValue) }
        }

        static func check(_ s: Spring, axis: Axis, tip: [SIMD3<Float>], rigid: [SIMD3<Float>]) -> Check {
            let dt = SpringTuner.step
            let turnEnd = SpringTuner.turnSeconds
            // Where it ends up: gravity shifts the rest after a turn, so this, not the start, is what it settles to.
            let start = tip[0], end = tip[tip.count - 1]
            let swing = end - start
            let size = simd_length(swing)
            // Lag: when the tip has covered half its swing, minus when the rigid point has covered half of its own.
            func half(_ track: [SIMD3<Float>]) -> Double? {
                let a = track[0], b = track[track.count - 1], d = b - a, len = simd_length(d)
                guard len > 0.005 else { return nil }
                let u = d / len
                for (i, p) in track.enumerated() where simd_dot(p - a, u) >= len / 2 { return Double(i) * dt }
                return nil
            }
            var lag: Double?
            if size > 0.005, let t = half(tip), let r = half(rigid) { lag = t - r }
            // Overshoots: each time the tip swings past its final rest, along the swing, by more than 3 mm, one way and
            // then the other.
            var overshoots = 0
            if size > 0.005 {
                let u = swing / size
                var side = -1
                for p in tip {
                    let e = simd_dot(p - end, u)
                    if side < 0, e > Bars.near { side = 1; overshoots += 1 } else if side > 0, e < -Bars.near { side = -1; overshoots += 1 }
                }
            }
            var last = 0.0
            for (i, p) in tip.enumerated() where simd_distance(p, end) > Bars.near { last = Double(i) * dt }
            var peak: Float = 0
            for (p, r) in zip(tip, rigid) { peak = max(peak, simd_distance(p, r)) }
            return Check(spring: s.index, name: s.name, driver: s.driverName, axis: axis, lag: lag, overshoots: overshoots,
                         settle: max(0, last - turnEnd), peak: Double(peak / max(s.length, 1e-4)))
        }
    }
}

/// A VRM's JSON with its VRMC_springBone springs open for rewriting; the binary chunk passes through untouched.
struct SpringJSON {
    var root: [String: Any]
    let bin: Data?

    init(_ glb: Data) throws {
        let file = try GLBFile.parse(glb)
        guard let root = try JSONSerialization.jsonObject(with: file.json) as? [String: Any] else {
            throw SpringTuner.Problem.notVRM1
        }
        self.root = root
        bin = file.bin
    }

    /// Every joint but the tail gets its stiffness times `stiffnessScale` (1 where it stated none) and `dragForce`.
    mutating func set(spring s: Int, stiffnessScale k: Float, dragForce d: Float) {
        guard var ext = root["extensions"] as? [String: Any], var sb = ext["VRMC_springBone"] as? [String: Any],
              var springs = sb["springs"] as? [[String: Any]], springs.indices.contains(s),
              var joints = springs[s]["joints"] as? [[String: Any]], joints.count >= 2 else { return }
        for j in 0..<(joints.count - 1) {
            let stiffness = (joints[j]["stiffness"] as? NSNumber)?.floatValue ?? VRMSpringBoneDefaults.stiffness
            joints[j]["stiffness"] = Double(Self.round(stiffness * k))
            joints[j]["dragForce"] = Double(Self.round(d))
        }
        springs[s]["joints"] = joints
        sb["springs"] = springs
        ext["VRMC_springBone"] = sb
        root["extensions"] = ext
    }

    static func round(_ v: Float) -> Float { (v * 10_000).rounded() / 10_000 }

    func data() throws -> Data {
        GLBFile(json: try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys]), bin: bin).data()
    }
}
