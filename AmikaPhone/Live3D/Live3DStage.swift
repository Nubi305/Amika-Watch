// Her live 3D look (D-605, docs/briefs/live-3d.md step 1, the spike): a VRM model loaded and drawn by VRMKit (MIT,
// a pinned Swift package, project.yml) in a RealityKit RealityView, framed full body in Home's square as the drawn
// body is. Behind the person's switch (Look3DSwitch), off by default: the drawn look stays the default until the
// person has seen and approved this one.
//
// The model is the placeholder (art/placeholder3d/TestHumanoid.vrm, tools/live3d/make_test_humanoid.py). Her own
// model is private (D-009): it will be read at run time from the art pack the person imports, never bundled.
//
// What moves her here is deliberately small (arms lowered from the T-pose, a breath, a blink): enough to show that
// bones and expressions can be driven each frame. MotionDirector (AmikaCore) drives her in the next step.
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
    @ObservationIgnored private var nextBlink: TimeInterval = 2.4
    @ObservationIgnored private var restSpine: simd_quatf?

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
        Self.relaxArms(vrm)
        let side = Self.facing(vrm)
        // MToon has its own light: from in front of her, a little above and to her right.
        vrm.setMToonLightDirection(simd_normalize(SIMD3<Float>(0.25, -0.45, -side)))
        vrm.setMToonLightColor(SIMD3<Float>(1, 1, 1))
        vrm.setMToonAmbientColor(SIMD3<Float>(0.35, 0.35, 0.38))
        let light = DirectionalLight()
        light.light.intensity = 2_000
        light.look(at: .zero, from: SIMD3<Float>(0.5, 2.5, 2 * side), relativeTo: nil)
        content.add(light)
        content.add(Self.camera(framing: vrm.visualBounds(relativeTo: nil), facing: side))
        restSpine = vrm.humanoid.node(for: .spine)?.transform.rotation
        subscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            let dt = event.deltaTime
            MainActor.assumeIsolated { self?.tick(dt) }
        }
        status = .ready
    }

    private func tick(_ dt: TimeInterval) {
        Live3DFrameProbe.record(dt)
        guard let entity else { return }
        clock += dt
        // A breath, about 15 a minute: the spine rocks a degree.
        if let spine = entity.humanoid.node(for: .spine), let rest = restSpine {
            let angle = Float(sin(clock * 2 * .pi / 4) * 1.0 * .pi / 180)
            spine.transform.rotation = rest * simd_quatf(angle: angle, axis: SIMD3<Float>(1, 0, 0))
        }
        // A blink every few seconds, 150 ms long.
        let sinceBlink = clock - nextBlink
        let closed: CGFloat = sinceBlink >= 0 && sinceBlink < 0.15 ? CGFloat(sin(sinceBlink / 0.15 * .pi)) : 0
        entity.setExpression(value: closed, for: .preset(.blink))
        if sinceBlink >= 0.15 { nextBlink = clock + 3.7 }
    }

    /// +1 when she faces +Z (VRM 1.0), -1 when she faces -Z (VRM 0.x): her left arm is on +X when she faces +Z.
    static func facing(_ vrm: VRMEntity) -> Float {
        guard let left = vrm.humanoid.node(for: .leftUpperArm)?.position(relativeTo: nil).x,
              let right = vrm.humanoid.node(for: .rightUpperArm)?.position(relativeTo: nil).x else { return 1 }
        return left >= right ? 1 : -1
    }

    /// From the T-pose to arms at her sides: each upper arm turned 72° down about the axis she faces along.
    static func relaxArms(_ vrm: VRMEntity) {
        let side = Self.facing(vrm)
        let down: Float = 72 * .pi / 180
        if let arm = vrm.humanoid.node(for: .leftUpperArm) {
            arm.transform.rotation = simd_quatf(angle: -down * side, axis: SIMD3<Float>(0, 0, 1)) * arm.transform.rotation
        }
        if let arm = vrm.humanoid.node(for: .rightUpperArm) {
            arm.transform.rotation = simd_quatf(angle: down * side, axis: SIMD3<Float>(0, 0, 1)) * arm.transform.rotation
        }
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
            if Live3DFrameProbe.enabled {
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    Text(Live3DFrameProbe.summary).font(.caption2).accessibilityIdentifier("live3DFrameProbe")
                }
            }
        }
    }
}

/// UI tests only (DEBUG, `-AmikaLive3DProbe`): the scene's frame intervals on the simulator, the time between two
/// RealityKit updates. Device frame rate and heat: not measured.
enum Live3DFrameProbe {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-AmikaLive3DProbe")
    #else
    static let enabled = false
    #endif
    private static let lock = NSLock()
    nonisolated(unsafe) private static var times: [Double] = []

    static func record(_ seconds: TimeInterval) {
        guard enabled, seconds > 0 else { return }
        lock.lock()
        defer { lock.unlock() }
        times.append(seconds * 1000)
        if times.count > 600 { times.removeFirst(times.count - 600) }
    }

    static var summary: String {
        lock.lock()
        let sorted = times.sorted()
        lock.unlock()
        guard !sorted.isEmpty else { return "frames 0" }
        func at(_ q: Double) -> Double { sorted[min(sorted.count - 1, Int(Double(sorted.count) * q))] }
        return String(format: "frames %d p50 %.2f ms p95 %.2f ms", sorted.count, at(0.5), at(0.95))
    }
}
