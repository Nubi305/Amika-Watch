import Foundation
import Testing
import VRMKit
import VRMKitRuntime
import AmikaCore
import SIMDCompat

// The live 3D look's spring bones against MOTION_SPEC (docs/briefs/live-3d.md, step 3), on VRMKit 0.12.0's own springs:
// bounded over 10 simulated minutes of MotionDirector drive with sharp head turns, settled within 2 s of the drive
// stopping, and on the script-made placeholder the hair and skirt tips lag what moves them by 100-250 ms.
// The script-made test rig (TestRig.vrm: the same body made the way VRoid exports, every bone resting at its own turn,
// all 18 expression presets) must stay bounded and settle; its lag comes from its own stiffness and is printed, not
// held to the bar. Both models are made-up test data from make_test_humanoid.py: neither is her model (D-009).

let dt = 1.0 / 60
let live3d = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
let testHumanoid = live3d.appendingPathComponent("TestHumanoid.vrm").path
let testRig = live3d.appendingPathComponent("TestRig.vrm").path

func load(_ path: String) async throws -> (VRMInstance, VRM1) {
    let vrm = try VRM(withURL: URL(fileURLWithPath: path))
    guard case .v1(let v1) = vrm else { throw CocoaError(.fileReadCorruptFile) }
    let asset = try await GLTFAsset.load(vrm: vrm)
    return (try VRMInstance(asset: asset), v1)
}

func quat(_ q: simd_quatf) -> MotionQuaternion {
    MotionQuaternion(x: Double(q.imag.x), y: Double(q.imag.y), z: Double(q.imag.z), w: Double(q.real))
}

/// MotionDirector's pose on a model, through MotionRetarget as the app applies it; the spring tips to watch.
struct Rig {
    struct Tip { let name: String; let node: Int; let root: Int; let length: Float; let hair: Bool }
    let instance: VRMInstance
    var bones: [(MotionBone, Int, MotionQuaternion, MotionQuaternion)] = []
    var hipsParent = MotionQuaternion.identity
    var hips: (Int, SIMD3<Float>)?
    var tips: [Tip] = []

    init(_ instance: VRMInstance, _ v1: VRM1) {
        self.instance = instance
        let pose = instance.pose
        for bone in MotionBone.allCases {
            guard let hb = HumanoidBone(rawValue: bone.vrmName), let n = instance.node(for: hb) else { continue }
            bones.append((bone, n, quat(pose.localTransform(ofNode: n).rotation), quat(pose.modelRotation(ofNode: n))))
        }
        if let n = instance.node(for: .hips) {
            hips = (n, pose.localTransform(ofNode: n).translation)
            if let p = pose.parent(ofNode: n) { hipsParent = quat(pose.modelRotation(ofNode: p)) }
        }
        let head = instance.node(for: .head)
        for (i, spring) in (v1.springBone?.springs ?? []).enumerated() {
            let nodes = spring.joints.map(\.node)
            guard nodes.count >= 2 else { continue }
            var length: Float = 0
            for (a, b) in zip(nodes, nodes.dropFirst()) {
                length += simd_distance(pose.worldPosition(ofNode: a), pose.worldPosition(ofNode: b))
            }
            // Under the head: hair. Anything else: skirt, ribbons, a top.
            var p: Int? = nodes[0], hair = false
            while let q = p { if q == head { hair = true; break }; p = pose.parent(ofNode: q) }
            tips.append(Tip(name: spring.name ?? "spring\(i)", node: nodes.last!, root: nodes[0], length: length, hair: hair))
        }
    }

    func apply(_ frame: MotionPose) {
        let pose = instance.pose
        for (bone, n, rest, model) in bones {
            let q = MotionRetarget.local(rest: rest, restInModel: model, turn: frame[bone], facing: 1)
            pose.setLocalRotation(simd_quatf(ix: Float(q.x), iy: Float(q.y), iz: Float(q.z), r: Float(q.w)), ofNode: n)
        }
        if let (n, rest) = hips {
            let o = MotionRetarget.offset(frame.hipsOffset, parentInModel: hipsParent, facing: 1)
            pose.setLocalTranslation(rest + SIMD3<Float>(Float(o.x), Float(o.y), Float(o.z)), ofNode: n)
        }
    }

    func step() { instance.update(deltaTime: dt) }
    func pos(_ n: Int) -> SIMD3<Float> { instance.pose.worldPosition(ofNode: n) }
}

struct Bounded { var finite = true; var stretch: Float = 0; var minuteSpeed: [Float] = [] }

/// 10 simulated minutes: MotionDirector through idle, listening, thinking and talking, plus a 30 degree head turn every
/// 7 s (in 0.15 s, back after 1.5 s).
func drive(_ rig: Rig, minutes: Int = 10) -> Bounded {
    var out = Bounded(minuteSpeed: Array(repeating: 0, count: minutes))
    var director = MotionDirector(seed: 11, start: 0)
    var last = rig.tips.map { rig.pos($0.node) }
    let states: [PetState] = [.idle, .listening, .thinking, .talking]
    for i in 0..<Int(Double(minutes) * 60 / dt) {
        let t = Double(i) * dt
        let state = states[(i / Int(20 / dt)) % states.count]
        let voice = state == .talking ? MotionVoice(loudness: 0.7, pitch: sin(t * 3)) : nil
        var frame = director.frame(at: t, input: MotionInput(state: state, voice: voice)).pose
        let k = t.truncatingRemainder(dividingBy: 7)
        let jerk = k < 0.15 ? k / 0.15 : (k < 1.65 ? 1 : max(0, 1 - (k - 1.65) / 0.15))
        frame[.head] = frame[.head] + BoneAngles(yaw: 30 * jerk)
        rig.apply(frame)
        rig.step()
        for (j, tip) in rig.tips.enumerated() {
            let p = rig.pos(tip.node), r = rig.pos(tip.root)
            if !(p.x.isFinite && p.y.isFinite && p.z.isFinite) { out.finite = false }
            out.stretch = max(out.stretch, simd_distance(p, r) / max(tip.length, 1e-4))
            let m = i / Int(60 / dt)
            out.minuteSpeed[m] = max(out.minuteSpeed[m], simd_distance(p, last[j]) / Float(dt))
            last[j] = p
        }
    }
    return out
}

/// When `x` has covered half of its change, or nil for a change under `least`.
func half(_ x: [Double], least: Double) -> Double? {
    guard let a = x.first, let b = x.last, abs(b - a) > least else { return nil }
    let mid = (a + b) / 2
    for (i, v) in x.enumerated() where (b > a ? v >= mid : v <= mid) { return Double(i) * dt }
    return nil
}

/// The last moment a tip was more than 3 mm from where it ends up, after `stop`.
func settle(_ track: [SIMD3<Float>], stop: Double) -> Double {
    guard let end = track.last else { return 0 }
    var last = 0.0
    for (i, p) in track.enumerated() where simd_distance(p, end) > 0.003 { last = Double(i) * dt }
    return max(0, last - stop)
}

struct Response { let name: String; let lag: Double?; let settle: Double }

/// The head turns 25 degrees in 0.2 s (from 0.5 s) and holds. Lag: when each hair tip has covered half its swing about
/// the neck, minus when the head has. Swings under 5 degrees are left out.
func hairStep(_ path: String) async throws -> [Response] {
    let (inst, v1) = try await load(path)
    let rig = Rig(inst, v1)
    let head = try #require(inst.node(for: .head))
    let neck = inst.node(for: .neck) ?? head
    let still = MotionClip.rest.pose(at: 0)
    rig.apply(still)
    for _ in 0..<Int(4 / dt) { rig.step() }
    func yaw(_ p: SIMD3<Float>) -> Double { let c = rig.pos(neck); return atan2(Double(p.x - c.x), Double(p.z - c.z)) * 180 / .pi }
    var headYaw: [Double] = []
    var tipYaw = Array(repeating: [Double](), count: rig.tips.count)
    var tipPos = Array(repeating: [SIMD3<Float>](), count: rig.tips.count)
    for i in 0..<Int(4 / dt) {
        let u = min(1, max(0, (Double(i) * dt - 0.5) / 0.2))
        var f = still
        f[.head] = BoneAngles(yaw: 25 * u * u * (3 - 2 * u))
        rig.apply(f)
        rig.step()
        let fwd = inst.pose.worldMatrix(ofNode: head) * SIMD4<Float>(0, 0, 0.1, 1)
        headYaw.append(yaw(SIMD3(fwd.x, fwd.y, fwd.z)))
        for (j, tip) in rig.tips.enumerated() where tip.hair { tipYaw[j].append(yaw(rig.pos(tip.node))); tipPos[j].append(rig.pos(tip.node)) }
    }
    func unwrap(_ x: [Double]) -> [Double] {
        guard var prev = x.first else { return x }
        var out = [prev]
        for v in x.dropFirst() { var d = v - prev; while d > 180 { d -= 360 }; while d < -180 { d += 360 }; prev += d; out.append(prev) }
        return out
    }
    let h = try #require(half(unwrap(headYaw), least: 5))
    return rig.tips.enumerated().filter(\.element.hair).map { j, tip in
        Response(name: tip.name, lag: half(unwrap(tipYaw[j]), least: 5).map { ($0 - h) * 1000 }, settle: settle(tipPos[j], stop: 0.7))
    }
}

/// The hips move 4 cm sideways in 0.3 s (from 0.5 s) and hold. Lag of each spring off the head behind the hips.
func skirtStep(_ path: String) async throws -> [Response] {
    let (inst, v1) = try await load(path)
    let rig = Rig(inst, v1)
    let hips = try #require(rig.hips).0
    var still = MotionClip.rest.pose(at: 0)
    rig.apply(still)
    for _ in 0..<Int(4 / dt) { rig.step() }
    var hx: [Double] = []
    var tx = Array(repeating: [Double](), count: rig.tips.count)
    var tp = Array(repeating: [SIMD3<Float>](), count: rig.tips.count)
    for i in 0..<Int(4 / dt) {
        let u = min(1, max(0, (Double(i) * dt - 0.5) / 0.3))
        still.hipsOffset = MotionOffset(x: 0.04 * u * u * (3 - 2 * u))
        rig.apply(still)
        rig.step()
        hx.append(Double(rig.pos(hips).x))
        for (j, tip) in rig.tips.enumerated() where !tip.hair { tx[j].append(Double(rig.pos(tip.node).x)); tp[j].append(rig.pos(tip.node)) }
    }
    let h = try #require(half(hx, least: 0.001))
    return rig.tips.enumerated().filter { !$0.element.hair }.map { j, tip in
        Response(name: tip.name, lag: half(tx[j], least: 0.001).map { ($0 - h) * 1000 }, settle: settle(tp[j], stop: 0.8))
    }
}

func report(_ label: String, _ rs: [Response]) {
    for r in rs {
        print(String(format: "%@ %@: lag %@ ms, settled %.2f s after the drive stopped", label, r.name,
                     r.lag.map { String(format: "%.0f", $0) } ?? "-", r.settle))
    }
}

@Suite("Spring bones: the script-made placeholder") struct TestHumanoidSprings {
    @Test func boundedOverTenSimulatedMinutes() async throws {
        let (inst, v1) = try await load(testHumanoid)
        let rig = Rig(inst, v1)
        #expect(rig.tips.contains(where: \.hair) && rig.tips.contains(where: { !$0.hair }))
        let b = drive(rig)
        print("TestHumanoid 10 min: stretch \(b.stretch), fastest tip per minute \(b.minuteSpeed)")
        #expect(b.finite)
        #expect(b.stretch < 1.05)
        // No growth: the last five minutes are no faster than the first half after the first minute.
        let early = b.minuteSpeed[1..<5].max()!, late = b.minuteSpeed[5...].max()!
        #expect(late <= early * 1.5)
        #expect(late < 5)
    }

    @Test func hairLagsTheHead100To250MsAndSettlesWithin2s() async throws {
        let rs = try await hairStep(testHumanoid)
        report("TestHumanoid hair", rs)
        #expect(rs.count >= 3)
        for r in rs {
            let lag = try #require(r.lag, "\(r.name) did not swing")
            #expect((100...250).contains(lag), "\(r.name): \(lag) ms")
            #expect(r.settle < 2, "\(r.name): \(r.settle) s")
        }
    }

    @Test func skirtLagsTheHips100To250MsAndSettlesWithin2s() async throws {
        let rs = try await skirtStep(testHumanoid)
        report("TestHumanoid skirt", rs)
        #expect(rs.count >= 4)
        for r in rs {
            let lag = try #require(r.lag, "\(r.name) did not swing")
            #expect((100...250).contains(lag), "\(r.name): \(lag) ms")
            #expect(r.settle < 2, "\(r.name): \(r.settle) s")
        }
    }

    @Test func theLegsHaveColliders() async throws {
        let (inst, v1) = try await load(testHumanoid)
        let colliders = Set((v1.springBone?.colliders ?? []).map(\.node))
        for bone in [HumanoidBone.leftUpperLeg, .rightUpperLeg, .hips] {
            #expect(colliders.contains(try #require(inst.node(for: bone))), "\(bone)")
        }
    }
}

@Suite("Spring bones and expressions: the script-made test rig") struct TestRigSprings {
    @Test func boundedOverTenSimulatedMinutes() async throws {
        let (inst, v1) = try await load(testRig)
        let rig = Rig(inst, v1)
        #expect(rig.tips.count == 7)  // three hair locks and four skirt panels
        let b = drive(rig)
        print("Test rig 10 min: stretch \(b.stretch), fastest tip per minute \(b.minuteSpeed)")
        #expect(b.finite)
        // Minute one holds the snap out of the T-pose; from then on no growth.
        let early = b.minuteSpeed[1..<5].max()!, late = b.minuteSpeed[5...].max()!
        #expect(late <= early * 1.5)
        #expect(late < 5)
    }

    @Test func hairAndClothesSettleWithin2s() async throws {
        let hair = try await hairStep(testRig), clothes = try await skirtStep(testRig)
        report("Test rig hair", hair)
        report("Test rig clothes", clothes)
        for r in hair + clothes { #expect(r.settle < 2, "\(r.name): \(r.settle) s") }
    }

    @Test func all18PresetExpressionsAreThereAndMoveTheFace() async throws {
        let (inst, v1) = try await load(testRig)
        let presets = Set(inst.availableExpressions.compactMap(\.preset))
        #expect(presets == Set(ExpressionPreset.allCases), "missing \(Set(ExpressionPreset.allCases).subtracting(presets))")
        let nodes = 0..<inst.asset.document.gltf.nodes.count
        func weights() -> [Int: [Float]] {
            var w: [Int: [Float]] = [:]
            for n in nodes { if let m = inst.morphWeights(ofNode: n) { w[n] = m } }
            return w
        }
        let neutral = weights()
        #expect(!neutral.isEmpty)
        // This model looks with its eye bones (lookAt type "bone"), so its four look expressions bind no morph target by
        // design (VRM 1.0 spec); the other 13 must each move the face.
        #expect(v1.lookAt?.type == .bone)
        let looks: Set<ExpressionPreset> = [.lookUp, .lookDown, .lookLeft, .lookRight]
        for preset in ExpressionPreset.allCases where preset != .neutral && !looks.contains(preset) {
            inst.setExpressions([.preset(preset): 1])
            inst.update(deltaTime: dt)
            #expect(weights() != neutral, "\(preset) moved no morph target")
            inst.setExpressions([.preset(preset): 0])
            inst.update(deltaTime: dt)
        }
    }

    @Test func theEyesFollowAGazeTarget() async throws {
        let (inst, _) = try await load(testRig)
        let eye = try #require(inst.node(for: .leftEye))
        let rest = inst.pose.localTransform(ofNode: eye).rotation
        inst.lookAtTarget = .angles(yaw: 20, pitch: 10)
        for _ in 0..<10 { inst.update(deltaTime: dt) }
        let turned = inst.pose.localTransform(ofNode: eye).rotation
        // The rig's range maps turn the eye a few degrees for this target: more than 1 is a turn.
        let degrees = 2 * acos(min(1, abs(simd_dot(rest.vector, turned.vector)))) * 180 / .pi
        print("Test rig: the left eye turned \(degrees) degrees")
        #expect(degrees > 1, "the left eye did not turn")
    }
}
