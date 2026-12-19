// Her live 3D look (D-605, docs/briefs/live-3d.md): a VRM model loaded and drawn by VRMKit 0.12 (MIT, a pinned Swift
// package, project.yml) in a RealityKit RealityView, framed full body in Home's square as the drawn body is. Behind
// the person's switch (Settings, "Her look: Drawn / 3D (beta)", Look3DSwitch), off by default: the drawn look stays
// the default until the person has seen and approved this one.
//
// The model is a placeholder (tools/live3d/TestHumanoid.vrm, tools/live3d/make_test_humanoid.py; in Debug builds
// also pixiv's VRoid sample, art/MODEL_SOURCES.md). Her own model is private (D-009): it will be read at run time from
// the art pack the person imports, never bundled.
//
// MotionDirector (AmikaCore) moves her: each frame it gives a pose (angles for 22 humanoid bones and the hips' offset)
// and expression weights (blink, the five mouth shapes, four emotions). They land on VRMKit's pose through
// MotionRetarget (a model's bones need not rest at identity: VRoid models do not) before VRMKit's node constraints,
// gaze and spring bones run (hair and skirt, with colliders on the legs and body: tools/live3d/springcheck measures
// them). Her mouth follows her voice (Live3DSpeech: Kokoro's phoneme timings, or the spelling's estimate).
import SwiftUI
import RealityKit
import VRMKit
import VRMRealityKit
import AmikaCore

/// The person's switch for her 3D look (Settings > Appearance, "Her look: Drawn / 3D (beta)"). Drawn by default: the
/// person must approve the 3D look before it becomes the default.
enum Look3DSwitch {
    static let key = "amika.look3D.enabled"
    static let defaultOn = false
    static let title = "Her look"
    static let drawn = "Drawn"
    static let threeD = "3D (beta)"
    static let footer = "The 3D look is in beta and shows a stand-in model until you import hers."
    static let footerHers = "The 3D look is in beta and shows the model you imported."
}

enum Live3DModel {
    static let placeholderName = "TestHumanoid"
    /// pixiv's VRM 1.0 sample (VRoid) with its springs tuned (tools/live3d/springcheck --tune), Debug builds only:
    /// `-AmikaLive3DModel twist`.
    static let vroidSampleName = "VRM1_Constraint_Twist_Sample_tuned"

    /// The model to load: hers when the person imported one (Live3DImport.swift), else the bundled placeholder, or in
    /// Debug builds the VRoid sample when asked.
    static func url(_ bundle: Bundle = .main) -> URL? {
        if let hers = Her3DModelFiles.kept { return hers }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let k = args.firstIndex(of: "-AmikaLive3DModel"), k + 1 < args.count, args[k + 1] == "twist" {
            return bundle.url(forResource: vroidSampleName, withExtension: "vrm")
        }
        #endif
        return bundle.url(forResource: placeholderName, withExtension: "vrm")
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

/// The loaded model and what drives it each frame. MainActor: RealityKit's entities are, and VRMKit runs the update
/// handler on the main actor.
@MainActor @Observable
final class Live3DRuntime {
    var status: Live3DStatus = .loading
    /// Talking now (her line is playing): the stage's state reads "talking" for VoiceOver and the UI test.
    private(set) var talking = false
    @ObservationIgnored private var entity: VRMEntity?
    @ObservationIgnored private var loading = false
    @ObservationIgnored private var clock: TimeInterval = 0
    @ObservationIgnored private var director = MotionDirector(seed: UInt64.random(in: 1...UInt64.max), start: 0)
    /// Each driven bone: its node, its rest rotation in its parent, and its rest rotation in the model.
    @ObservationIgnored private var bones: [(MotionBone, Int, MotionQuaternion, MotionQuaternion)] = []
    @ObservationIgnored private var hips: (node: Int, rest: SIMD3<Float>, parent: MotionQuaternion)?
    @ObservationIgnored private var side: Double = 1
    @ObservationIgnored private var speechSerial = 0
    @ObservationIgnored private var planEnd: TimeInterval = -1
    @ObservationIgnored private var presets: [(MotionExpression, ExpressionKey)] = []
    /// What she is doing and whether the person asked for less motion; the stage keeps these current.
    @ObservationIgnored var input = MotionInput(state: .idle)
    /// The largest of the five mouth weights set in the last frame: the clip recorder reports it.
    @ObservationIgnored private(set) var mouthOpen = 0.0

    /// Loads the model into `content`, frames her and starts the per-frame drive. A failure is kept, word for word,
    /// in `status`.
    func load(into content: inout RealityViewCameraContent) async {
        guard let scene = await prepare() else { return }
        content.camera = .virtual
        for item in scene { content.add(item) }
    }

    /// Loads the model, poses it, and returns what the scene holds: her, her light, the camera that frames her. The
    /// stage adds them to its RealityView; the clip recorder (Live3DClip.swift) renders them offscreen. Nil on a
    /// failure, kept in `status`.
    func prepare() async -> [Entity]? {
        guard entity == nil, !loading else { return nil }
        loading = true
        defer { loading = false }
        guard let url = Live3DModel.url() else {
            status = .failed("no model in the app bundle (\(Live3DModel.placeholderName).vrm)")
            return nil
        }
        let vrm: VRMEntity
        do {
            vrm = try await VRMEntityLoader(withURL: url).loadEntity()
        } catch {
            status = .failed("VRMEntityLoader: \(error)")
            return nil
        }
        guard let instance = vrm.instance, let pose = vrm.pose else {
            status = .failed("VRMEntity has no instance or pose")
            return nil
        }
        entity = vrm
        // VRM 1.0 faces +Z, VRM 0.x -Z; MotionRetarget mirrors the turns for -Z.
        side = vrm.frontDirection.z >= 0 ? 1 : -1
        for bone in MotionBone.allCases {
            guard let name = HumanoidBone(rawValue: bone.vrmName), let node = instance.node(for: name) else { continue }
            bones.append((bone, node, Self.quat(pose.localTransform(ofNode: node).rotation),
                          Self.quat(pose.modelRotation(ofNode: node))))
        }
        if let node = instance.node(for: .hips) {
            let parent = pose.parent(ofNode: node).map { Self.quat(pose.modelRotation(ofNode: $0)) } ?? .identity
            hips = (node, pose.localTransform(ofNode: node).translation, parent)
        }
        let available = Set(instance.availableExpressions.map(\.key))
        for e in MotionExpression.allCases {
            guard let preset = ExpressionPreset(rawValue: e.vrmPreset), available.contains(.preset(preset)) else { continue }
            presets.append((e, .preset(preset)))
        }
        // MToon has its own light: from in front of her, a little above and to her right.
        let s = Float(side)
        vrm.setMToonLighting(direction: simd_normalize(SIMD3<Float>(0.25 * s, -0.45, -s)), color: SIMD3<Float>(1, 1, 1),
                             ambient: SIMD3<Float>(0.35, 0.35, 0.38))
        let light = DirectionalLight()
        light.light.intensity = 2_000
        light.look(at: .zero, from: SIMD3<Float>(0.5, 2.5, 2 * s), relativeTo: nil)
        let camera = Self.camera(framing: vrm.visualBounds(relativeTo: nil), facing: s)
        apply(director.frame(at: 0, input: input))
        // Every frame, after animations and before VRMKit's constraints, gaze and spring bones read the pose.
        vrm.setUpdateHandler({ [weak self] dt in self?.tick(dt) }, at: .afterAnimation)
        status = .ready
        return [vrm, light, camera]
    }

    /// The loaded model, for the clip recorder.
    var model: VRMEntity? { entity }

    /// A fixed seed for MotionDirector, so a recorded clip is the same each run.
    func reseed(_ seed: UInt64) { director = MotionDirector(seed: seed, start: clock) }

    private func tick(_ dt: TimeInterval) {
        Live3DFrameProbe.record(dt)
        guard entity != nil else { return }
        clock += dt
        let started = Live3DFrameProbe.enabled ? CFAbsoluteTimeGetCurrent() : 0
        Live3DSayProbe.tick(clock)
        let speech = Live3DSpeech.shared
        if speech.serial != speechSerial {
            speechSerial = speech.serial
            if let line = speech.line {
                let plan = Live3DSpeech.plan(line, start: clock)
                director.speak(plan, now: clock)
                planEnd = plan.end
            } else {
                director.stopSpeaking()
                planEnd = -1
            }
        }
        // Her line, or audio VoiceMouth follows without one (a streamed sentence): she is talking.
        let voiceOnly = planEnd < clock && VoiceMouth.shared.speaking
        let nowTalking = planEnd >= clock || voiceOnly
        if nowTalking != talking { talking = nowTalking }
        var input = self.input
        if nowTalking { input.state = .talking }
        let frame = director.frame(at: clock, input: input)
        apply(frame, mouth: voiceOnly ? Live3DSpeech.weights(VoiceMouth.shared.shape(at: Date())) : nil)
        if Live3DFrameProbe.enabled { Live3DFrameProbe.recordWork(CFAbsoluteTimeGetCurrent() - started) }
    }

    /// One MotionDirector frame onto the model's pose: each bone turned from its rest, the hips moved, the expressions
    /// set (the five mouth weights from `mouth` when given: audio without a line).
    private func apply(_ frame: MotionFrame, mouth: [Double]? = nil) {
        guard let entity, let pose = entity.pose, let instance = entity.instance else { return }
        for (bone, node, rest, model) in bones {
            let q = MotionRetarget.local(rest: rest, restInModel: model, turn: frame.pose[bone], facing: side)
            pose.setLocalRotation(simd_quatf(ix: Float(q.x), iy: Float(q.y), iz: Float(q.z), r: Float(q.w)), ofNode: node)
        }
        if let hips {
            let o = MotionRetarget.offset(frame.pose.hipsOffset, parentInModel: hips.parent, facing: side)
            pose.setLocalTranslation(hips.rest + SIMD3<Float>(Float(o.x), Float(o.y), Float(o.z)), ofNode: hips.node)
        }
        var weights: [ExpressionKey: Float] = [:]
        var open: Float = 0
        for (e, key) in presets {
            if let mouth, let k = MotionExpression.mouth.firstIndex(of: e) {
                weights[key] = Float(mouth[k])
            } else {
                weights[key] = Float(frame[e])
            }
            if MotionExpression.mouth.contains(e) { open = max(open, weights[key] ?? 0) }
        }
        instance.setExpressions(weights)
        mouthOpen = Double(open)
    }

    static func quat(_ q: simd_quatf) -> MotionQuaternion {
        MotionQuaternion(x: Double(q.imag.x), y: Double(q.imag.y), z: Double(q.imag.z), w: Double(q.real))
    }

    /// A camera in front of her that fits her whole height in the top of her square, above where Home's words start
    /// (PhoneHomeLayout.body3DCamera): the bubbles never cover her feet.
    static func camera(framing bounds: BoundingBox, facing: Float) -> PerspectiveCamera {
        let camera = PerspectiveCamera()
        let fov: Float = 30
        camera.camera.fieldOfViewInDegrees = fov
        let (visible, aim) = PhoneHomeLayout.body3DCamera(bodyHeight: Double(bounds.extents.y))
        let distance = Float(visible / 2) / tan(fov / 2 * .pi / 180)
        let target = bounds.center - SIMD3<Float>(0, Float(aim), 0)
        camera.look(at: target, from: target + SIMD3<Float>(0, 0, distance * facing), relativeTo: nil)
        return camera
    }
}

/// UI tests only (DEBUG, `-AmikaLive3DSay <line> -AmikaLive3DSayAt <seconds>`): she says the line, silently, through
/// the system voice's plan, that many seconds after her model is up. The frame-recording test uses it.
@MainActor
enum Live3DSayProbe {
    #if DEBUG
    static let line: (text: String, at: Double)? = {
        let args = ProcessInfo.processInfo.arguments
        guard let k = args.firstIndex(of: "-AmikaLive3DSay"), k + 1 < args.count else { return nil }
        var at = 3.0
        if let j = args.firstIndex(of: "-AmikaLive3DSayAt"), j + 1 < args.count, let v = Double(args[j + 1]) { at = v }
        return (args[k + 1], at)
    }()
    #else
    static let line: (text: String, at: Double)? = nil
    #endif
    private static var said = false

    static func tick(_ clock: TimeInterval) {
        guard let line, !said, clock >= line.at else { return }
        said = true
        Live3DSpeech.shared.systemVoiceStarted(text: line.text, rate: 0.5)
    }
}

/// Her 3D look on Home, in her square. Same accessibility as the other looks: one image, read as her state.
struct Live3DStage: View {
    let state: PetState
    let size: CGFloat
    @State private var runtime = Live3DRuntime()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            RealityView { content in
                await runtime.load(into: &content)
            }
            .frame(width: size, height: size)
            .accessibilityElement()
            .accessibilityLabel(runtime.talking ? PetState.talking.spokenLabel : state.spokenLabel)
            .accessibilityValue(runtime.status.value)
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("amikaLive3D")
            .onAppear { runtime.input = Self.input(state, reduceMotion: reduceMotion) }
            .onChange(of: state) { runtime.input = Self.input(state, reduceMotion: reduceMotion) }
            .onChange(of: reduceMotion) { runtime.input = Self.input(state, reduceMotion: reduceMotion) }
            #if DEBUG
            if Live3DClip.requested { Live3DClipStatus() }
            #endif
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
