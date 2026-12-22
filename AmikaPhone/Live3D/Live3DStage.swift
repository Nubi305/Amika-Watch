// Her live 3D look (D-605, docs/briefs/live-3d.md): a VRM model loaded and drawn by VRMKit 0.12 (MIT, a pinned Swift
// package, project.yml) in a RealityKit RealityView, framed full body in Home's square. It shows once the person has
// imported her model, which is how they choose it (HerLookSource, Shared/HerLook.swift; docs/briefs/one-look.md).
//
// Her model is private (D-009): only the file the person imported is ever shown. Debug builds also hold two made-up
// test models for the UI tests (`-AmikaLive3DModel humanoid` or `rig`); a Release build holds none.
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
import Live3DTune

enum Live3DModel {
    static let testHumanoidName = "TestHumanoid"
    /// The script-made test rig (tools/live3d/make_test_humanoid.py --rig: bones resting turned as VRoid's do, all 18
    /// expression presets), Debug builds only: `-AmikaLive3DModel rig`. Its springs are tuned by the stored choices
    /// (tools/live3d/TestRig_tuning.json, SpringTuner.apply): the repository keeps no tuned copy (review-52).
    static let testRigName = "TestRig"
    static let testRigTuningName = "TestRig_tuning"

    /// The model to load: hers, when the person imported one (Live3DImport.swift); in a UI test the one it asks for.
    static func url(_ bundle: Bundle = .main) -> URL? {
        if let hers = Her3DModelFiles.kept { return hers }
        return test(bundle)
    }

    /// Debug builds, `-AmikaLive3DModel humanoid|rig`: a made-up test model, never hers. nil otherwise, and always in
    /// a Release build. The clip recorder loads only this (Live3DClip.swift).
    static func test(_ bundle: Bundle = .main) -> URL? {
        #if DEBUG
        switch testRequested {
        case "rig": tunedRig(bundle)
        case "humanoid": bundle.url(forResource: testHumanoidName, withExtension: "vrm")
        default: nil
        }
        #else
        nil
        #endif
    }

    /// The test model a UI test asks for; it counts as her imported model (HerLookSource.model3D).
    static let testRequested: String? = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let k = args.firstIndex(of: "-AmikaLive3DModel"), k + 1 < args.count else { return nil }
        return args[k + 1]
        #else
        return nil
        #endif
    }()

    /// Her 3D model is here and may load (not in Safe Mode, not set aside after a crash in it).
    @MainActor static var ready: Bool {
        (Her3DModel.shared.kept || testRequested != nil) && AppCrashShield.allows(.look3D)
    }

    /// The tuned rig's file name in Caches starts with this (Her3DModelFiles.deleteAll removes them, and the earlier
    /// builds' tuned sample files, which started with the second).
    static let tunedRigPrefix = "test-rig-tuned-"
    static let earlierTunedPrefix = "vroid-sample-tuned-"

    #if DEBUG
    /// The test rig with the stored tuning applied, written once to Caches (rebuilt when the tuning changes).
    static func tunedRig(_ bundle: Bundle) -> URL? {
        guard let source = bundle.url(forResource: testRigName, withExtension: "vrm"),
              let tuningURL = bundle.url(forResource: testRigTuningName, withExtension: "json"),
              let tuningData = try? Data(contentsOf: tuningURL),
              let tuning = try? JSONDecoder().decode(SpringTuner.Tuning.self, from: tuningData),
              let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let out = caches.appendingPathComponent("\(tunedRigPrefix)\(tuning.sha256.prefix(12)).vrm")
        if FileManager.default.fileExists(atPath: out.path) { return out }
        guard let data = try? Data(contentsOf: source),
              let tuned = try? SpringTuner.apply(tuning.choices, to: data),
              (try? tuned.write(to: out, options: .atomic)) != nil else { return nil }
        return out
    }
    #endif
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
    /// MotionDirector's frames onto the model (Live3DTune: the same code springcheck measures on Linux).
    @ObservationIgnored private var driver: Live3DPoseDriver?
    @ObservationIgnored private var side: Double = 1
    @ObservationIgnored private var speechSerial = 0
    @ObservationIgnored private var planEnd: TimeInterval = -1
    /// The person's loudness while she listens (AliveCue.hear) as nods and readying (MotionStageFeed, ListenCues).
    @ObservationIgnored private var feed = MotionStageFeed()
    @ObservationIgnored private var heardSeen = AliveCue.heardSerial
    /// The tone of her line now: the face her mind tagged in it (`[face:]`) as a tone cue (take 3).
    @ObservationIgnored private var tone: MotionToneCue?
    /// Her mouth from her audio alone (a streamed sentence): MotionAudioMouth's caps, hold and rates (take 2).
    @ObservationIgnored private var audioMouth = MotionAudioMouth()
    /// What she is doing and whether the person asked for less motion; the stage keeps these current.
    @ObservationIgnored var input = MotionInput(state: .idle)
    /// The largest of the five mouth weights set in the last frame: the clip recorder reports it.
    @ObservationIgnored private(set) var mouthOpen = 0.0
    /// The last frame's trace (which idle, variant and gesture played): the clip recorder measures her idle arms by it.
    @ObservationIgnored private(set) var trace: MotionTrace?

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
    /// `model`: the file to load; nil loads Live3DModel.url().
    func prepare(model: URL? = nil) async -> [Entity]? {
        guard entity == nil, !loading else { return nil }
        loading = true
        defer { loading = false }
        guard let url = model ?? Live3DModel.url() else {
            status = .failed("no model is kept")
            return nil
        }
        // crash-shield step 4: a crash while her model loads and is set up sets her 3D look aside for this build.
        AppCrashShield.shared.begin(.look3D)
        defer { AppCrashShield.shared.end(.look3D) }
        let vrm: VRMEntity
        do {
            vrm = try await VRMEntityLoader(withURL: url).loadEntity()
        } catch {
            status = .failed("VRMEntityLoader: \(error)")
            return nil
        }
        guard let instance = vrm.instance else {
            status = .failed("VRMEntity has no instance")
            return nil
        }
        entity = vrm
        // VRM 1.0 faces +Z, VRM 0.x -Z; MotionRetarget mirrors the turns for -Z.
        side = vrm.frontDirection.z >= 0 ? 1 : -1
        driver = Live3DPoseDriver(instance, facing: side)
        // Her hair swings with her chest and her clothes with her hips, so a weight shift does not whip them.
        // The file (tens of MB) is read off main (crash-audit item 15); the springs are set here, on the entities' actor.
        let glb = await Task.detached(priority: .userInitiated) { try? Data(contentsOf: url) }.value
        if let glb { _ = try? Live3DSpringCenter.apply(glb: glb, to: instance) }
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
        // isolation: VRMKit 0.12.0 types this handler @MainActor and calls it from its RealityKit System under
        // MainActor.assumeIsolated (VRMEntity.setUpdateHandler; crash-read sweep, site 5, read on its source).
        vrm.setUpdateHandler({ [weak self] dt in self?.tick(dt) }, at: .afterAnimation)
        status = .ready
        return [vrm, light, camera]
    }

    /// The loaded model, for the clip recorder.
    var model: VRMEntity? { entity }

    /// What puts MotionDirector's frames on the model, for the clip recorder's measure.
    var poseDriver: Live3DPoseDriver? { driver }

    /// Which way the model faces (+1: +Z, VRM 1.0; -1: -Z, VRM 0.x), for the clip recorder's measure.
    var facing: Double { side }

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
                if let face = plan.face, let t = MotionTone.of(face: face) { tone = MotionToneCue(tone: t, at: clock) }
            } else {
                director.stopSpeaking()
                planEnd = -1
            }
        }
        // Her line, or audio VoiceMouth follows without one (a streamed sentence): she is talking.
        let voiceOnly = planEnd < clock && VoiceMouth.shared.speaking
        let nowTalking = planEnd >= clock || voiceOnly
        if nowTalking != talking { talking = nowTalking }
        // What the person said while she listened: each reading at its own time on her clock.
        if heardSeen != AliveCue.heardSerial {
            let now = Date()
            for reading in AliveCue.heard where reading.serial > heardSeen {
                for (cue, at) in feed.hear(level: reading.level, at: clock - now.timeIntervalSince(reading.at)) {
                    director.cue(cue, at: at)
                }
            }
            heardSeen = AliveCue.heardSerial
        }
        // Her voice's loudness (VoiceMouth follows the audio) moves her head on its peaks (take 6).
        let level = nowTalking && VoiceMouth.shared.speaking ? VoiceMouth.shared.shape(at: Date())?.open : nil
        let input = MotionStageFeed.input(state: self.input.state, reduceMotion: self.input.conditions.reduceMotion,
                                          talking: nowTalking, voiceLevel: level, care: AliveCareSource.now, tone: tone)
        let frame = director.frame(at: clock, input: input)
        trace = frame.trace
        var mouth: [Double]?
        if voiceOnly {
            let heard = Live3DSpeech.vowels(VoiceMouth.shared.shape(at: Date()))
            mouth = audioMouth.step(volume: heard.volume, vowels: heard.vowels, dt: dt)
        } else {
            audioMouth = MotionAudioMouth()
        }
        apply(frame, mouth: mouth)
        if Live3DFrameProbe.enabled { Live3DFrameProbe.recordWork(CFAbsoluteTimeGetCurrent() - started) }
    }

    /// One MotionDirector frame onto the model's pose: each bone turned from its rest, the hips moved, the expressions
    /// set (the five mouth weights from `mouth` when given: audio without a line).
    private func apply(_ frame: MotionFrame, mouth: [Double]? = nil) {
        guard let driver else { return }
        mouthOpen = driver.apply(frame, mouth: mouth)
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
    /// The model did not load: whoever shows her falls back to her art pack.
    var onFailure: () -> Void = {}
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
            .onChange(of: runtime.status) {
                guard case .failed(let why) = runtime.status else { return }
                AmikaLog.app.error("her 3D model did not load: \(why, privacy: .private)")
                // A UI test reads the reason on the stage itself.
                if Live3DModel.testRequested == nil { onFailure() }
            }
            .onChange(of: state) { runtime.input = Self.input(state, reduceMotion: reduceMotion) }
            .onChange(of: reduceMotion) { runtime.input = Self.input(state, reduceMotion: reduceMotion) }
            #if DEBUG
            if Live3DClip.requested { Live3DClipStatus(homeReady: runtime.status == .ready) }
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
    /// Home's stage is rebuilt when this changes: her own model imported or removed, or (UI tests) the clip recorder
    /// done, so Home draws afresh after it.
    @MainActor static var revision: String {
        #if DEBUG
        "\(Her3DModel.shared.revision)-\(Live3DClip.shared.homeRevision)"
        #else
        "\(Her3DModel.shared.revision)"
        #endif
    }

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
