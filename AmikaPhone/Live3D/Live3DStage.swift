// Her live 3D look (D-605, docs/briefs/live-3d.md step 1, the spike): a VRM model loaded and drawn by VRMKit (MIT,
// a pinned Swift package, project.yml) in a RealityKit RealityView, framed full body in Home's square as the drawn
// body is. Behind the person's switch (Look3DSwitch), off by default: the drawn look stays the default until the
// person has seen and approved this one.
//
// The model is the placeholder (tools/live3d/TestHumanoid.vrm, tools/live3d/make_test_humanoid.py). Her own
// model is private (D-009): it will be read at run time from the art pack the person imports, never bundled.
//
// MotionDirector (AmikaCore, step 2) moves her: each frame it gives a pose (angles for 22 humanoid bones and the hips'
// offset) and expression weights (blink, the five mouth shapes, four emotions), which land here on VRMKit's humanoid
// nodes and expression presets. Its idles, breath, sway, gaze and blinks follow MOTION_SPEC; its unit tests run on
// Linux. Speech, cues and spring bones are wired in later steps.
import SwiftUI
import RealityKit
import VRMKit
import VRMRealityKit
import AmikaCore

/// The person's switch for her 3D look ("Her look: Drawn / 3D (beta)", step 6). Off by default.
enum Look3DSwitch {
    static let key = "amika.look3D.enabled"
    static let defaultOn = false
}

enum Live3DModel {
    static let placeholderName = "TestHumanoid"

    /// The model to load: the bundled placeholder for now.
    static func url(_ bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: placeholderName, withExtension: "vrm")
    }
}

/// Where the stage is: read by VoiceOver as her state, and by the UI test as the element's value.
enum Live3DStatus: Equatable {
    case loading, ready
    case failed(String)

    var value: String {
        switch self {
        case .loading: "loading"
        case .ready: "ready"
        case .failed(let why): "failed: \(why)"
        }
    }
}

/// The loaded model and what drives it each frame. MainActor: RealityKit's entities are, and the scene's update
/// events arrive on the main thread.
@MainActor @Observable
final class Live3DRuntime {
    var status: Live3DStatus = .loading
    @ObservationIgnored private var entity: VRMEntity?
    @ObservationIgnored private var subscription: EventSubscription?
    @ObservationIgnored private var clock: TimeInterval = 0
    @ObservationIgnored private var director = MotionDirector(seed: UInt64.random(in: 1...UInt64.max), start: 0)
    @ObservationIgnored private var bones: [(MotionBone, Entity, simd_quatf)] = []
    @ObservationIgnored private var hips: (Entity, SIMD3<Float>)?
    @ObservationIgnored private var side: Float = 1
    /// What she is doing and whether the person asked for less motion; the stage keeps these current.
    @ObservationIgnored var input = MotionInput(state: .idle)

    /// Loads the model into `content`, frames her and starts the per-frame drive. A failure is kept, word for word,
    /// in `status` (the spike's question is exactly what fails, if anything does).
    func load(into content: inout RealityViewCameraContent) {
        guard entity == nil else { return }
        guard let url = Live3DModel.url() else {
            status = .failed("no model in the app bundle (\(Live3DModel.placeholderName).vrm)")
            return
        }
        let vrm: VRMEntity
        do {
            vrm = try VRMEntityLoader(withURL: url).loadEntity()
        } catch {
            status = .failed("VRMEntityLoader: \(error)")
            return
        }
        entity = vrm
        content.camera = .virtual
        content.add(vrm)
        let side = Self.facing(vrm)
        self.side = side
        // Her rest pose as loaded (VRM 1.0: the T-pose, identity rotations); the director's angles turn from it.
        for bone in MotionBone.allCases {
            guard let name = Humanoid.Bones(rawValue: bone.vrmName),
                  let node = vrm.humanoid.node(for: name) else { continue }
            bones.append((bone, node, node.transform.rotation))
        }
        if let node = vrm.humanoid.node(for: .hips) { hips = (node, node.transform.translation) }
        // MToon has its own light: from in front of her, a little above and to her right.
        vrm.setMToonLightDirection(simd_normalize(SIMD3<Float>(0.25, -0.45, -side)))
        vrm.setMToonLightColor(SIMD3<Float>(1, 1, 1))
        vrm.setMToonAmbientColor(SIMD3<Float>(0.35, 0.35, 0.38))
        let light = DirectionalLight()
        light.light.intensity = 2_000
        light.look(at: .zero, from: SIMD3<Float>(0.5, 2.5, 2 * side), relativeTo: nil)
        content.add(light)
        // Framed with her arms down: the T-pose's arm span would widen the bounds.
        apply(director.frame(at: 0, input: input))
        content.add(Self.camera(framing: vrm.visualBounds(relativeTo: nil), facing: side))
        subscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            let dt = event.deltaTime
            MainActor.assumeIsolated { self?.tick(dt) }
        }
        status = .ready
    }

    private func tick(_ dt: TimeInterval) {
        Live3DFrameProbe.record(dt)
        guard entity != nil else { return }
        clock += dt
        let started = Live3DFrameProbe.enabled ? CFAbsoluteTimeGetCurrent() : 0
        apply(director.frame(at: clock, input: input))
        if Live3DFrameProbe.enabled { Live3DFrameProbe.recordWork(CFAbsoluteTimeGetCurrent() - started) }
    }

    /// One MotionDirector frame onto the model: each bone turned from its rest, the hips moved, the expressions set.
    private func apply(_ frame: MotionFrame) {
        guard let entity else { return }
        for (bone, node, rest) in bones {
            node.transform.rotation = rest * Self.rotation(frame.pose[bone], facing: side)
        }
        if let hips {
            let (node, rest) = hips
            let o = frame.pose.hipsOffset
            node.transform.translation = rest + SIMD3<Float>(Float(o.x) * side, Float(o.y), Float(o.z) * side)
        }
        var weights: [ExpressionKey: CGFloat] = [:]
        for e in MotionExpression.allCases {
            guard let preset = ExpressionPreset(rawValue: e.vrmPreset) else { continue }
            weights[.preset(preset)] = CGFloat(frame[e])
        }
        entity.setExpressions(weights)
    }

    /// MotionDirector's angles (VRM 1.0 axes: she faces +Z, her left is +X) as a rotation; for a model facing -Z
    /// (VRM 0.x) the X and Z axes flip, which turns the same motion the same way on her.
    static func rotation(_ angles: BoneAngles, facing side: Float) -> simd_quatf {
        let q = angles.quaternion
        return simd_quatf(ix: Float(q.x) * side, iy: Float(q.y), iz: Float(q.z) * side, r: Float(q.w))
    }

    /// +1 when she faces +Z (VRM 1.0), -1 when she faces -Z (VRM 0.x): her left arm is on +X when she faces +Z.
    static func facing(_ vrm: VRMEntity) -> Float {
        guard let left = vrm.humanoid.node(for: .leftUpperArm)?.position(relativeTo: nil).x,
              let right = vrm.humanoid.node(for: .rightUpperArm)?.position(relativeTo: nil).x else { return 1 }
        return left >= right ? 1 : -1
    }

    /// A camera in front of her that fits her whole height, with a little room above and below.
    static func camera(framing bounds: BoundingBox, facing: Float) -> PerspectiveCamera {
        let camera = PerspectiveCamera()
        let fov: Float = 30
        camera.camera.fieldOfViewInDegrees = fov
        let height = max(bounds.extents.y, 0.5) * 1.12
        let distance = (height / 2) / tan(fov / 2 * .pi / 180)
        let target = bounds.center
        camera.look(at: target, from: target + SIMD3<Float>(0, 0, distance * facing), relativeTo: nil)
        return camera
    }
}

/// Her 3D look on Home, in her square. Same accessibility as the other looks: one image, read as her state.
struct Live3DStage: View {
    let state: PetState
    let size: CGFloat
    @State private var runtime = Live3DRuntime()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            RealityView { content in
                runtime.load(into: &content)
            }
            .frame(width: size, height: size)
            .accessibilityElement()
            .accessibilityLabel(state.spokenLabel)
            .accessibilityValue(runtime.status.value)
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("amikaLive3D")
            .onAppear { runtime.input = Self.input(state, reduceMotion: reduceMotion) }
            .onChange(of: state) { runtime.input = Self.input(state, reduceMotion: reduceMotion) }
            .onChange(of: reduceMotion) { runtime.input = Self.input(state, reduceMotion: reduceMotion) }
            if Live3DFrameProbe.enabled {
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    Text(Live3DFrameProbe.summary).font(.caption2).accessibilityIdentifier("live3DFrameProbe")
                }
            }
        }
    }
}

extension Live3DStage {
    /// Reduce Motion: breath and blinks only (MotionDirector's calm mode).
    static func input(_ state: PetState, reduceMotion: Bool) -> MotionInput {
        MotionInput(state: state, conditions: MotionConditions(reduceMotion: reduceMotion))
    }
}

/// UI tests only (DEBUG, `-AmikaLive3DProbe`): the scene's frame intervals on the simulator, the time between two
/// RealityKit updates, and the director's own work in each. Device frame rate and heat: not measured.
enum Live3DFrameProbe {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-AmikaLive3DProbe")
    #else
    static let enabled = false
    #endif
    private static let lock = NSLock()
    nonisolated(unsafe) private static var times: [Double] = []
    nonisolated(unsafe) private static var work: [Double] = []

    static func record(_ seconds: TimeInterval) {
        guard enabled, seconds > 0 else { return }
        lock.lock()
        defer { lock.unlock() }
        times.append(seconds * 1000)
        if times.count > 600 { times.removeFirst(times.count - 600) }
    }

    /// The director's frame and its application to the model, in seconds.
    static func recordWork(_ seconds: TimeInterval) {
        guard enabled else { return }
        lock.lock()
        defer { lock.unlock() }
        work.append(seconds * 1000)
        if work.count > 600 { work.removeFirst(work.count - 600) }
    }

    static var summary: String {
        lock.lock()
        let sorted = times.sorted(), drive = work.sorted()
        lock.unlock()
        guard !sorted.isEmpty else { return "frames 0" }
        func at(_ x: [Double], _ q: Double) -> Double { x.isEmpty ? 0 : x[min(x.count - 1, Int(Double(x.count) * q))] }
        return String(format: "frames %d p50 %.2f ms p95 %.2f ms; motion p50 %.3f ms p95 %.3f ms", sorted.count,
                      at(sorted, 0.5), at(sorted, 0.95), at(drive, 0.5), at(drive, 0.95))
    }
}
