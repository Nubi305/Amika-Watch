// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// UI tests only (DEBUG, `-AmikaLive3DClip`; docs/briefs/live-3d.md round 3, item 3): the app records its own 3D look
// offscreen, 30 frames a second for 8 s, so the lead can watch her move: idle for 4 s, then she says a line (silently,
// through the system voice's plan, as Live3DSayProbe does). It runs its own copy of the 3D look on a fixed clock
// (1/30 s a frame, VRMKit's automatic update off), so the clip is not bound by how fast the simulator draws or how
// fast a UI test can take screenshots. Each frame is one PNG: her whole body on the left, her face on the right at 2x
// the pixels (a 0.3 m close-up), so the mouth can be seen moving. Files go to Documents/live3d-clip, named with no "."
// but the extension ("clip3d-f000-t00000ms.png"); Compile prints them (compile.yml). They are renders of the
// placeholder or the VRoid sample, never her imported model: the recorder loads Live3DModel.bundled() by name. Delete All removes
// the folder with her model's (DeleteAll.Store.her3DModel).
//
// Round 4: the recorder also measures the pose stream (Live3DMotionMeasure, Live3DTune: her upper arms against the
// bind pose and an A-pose while her arms are idle, the chest's pitch range, the hips' sideways travel, a wrist while
// she talks, the largest mouth weight) and puts the numbers in its status for Compile. And it leaves Home's own 3D look
// alone: it starts only once Home's stage has loaded (round 3's recorder loaded its model at the same moment, blocking
// the main thread with its renders, and Home's stage then drew nothing), takes its renderer apart when done, and
// then has Home rebuild its stage (`homeRevision`), so Home draws again whatever the renderer left behind.
#if DEBUG
import CoreGraphics
import Foundation
import ImageIO
import Metal
import RealityKit
import SwiftUI
import UniformTypeIdentifiers
import VRMKit
import VRMRealityKit
import Live3DTune

@MainActor
@Observable
final class Live3DClip {
    static let shared = Live3DClip()
    static let requested = ProcessInfo.processInfo.arguments.contains("-AmikaLive3DClip")
    static let fps = 30.0
    static let seconds = 8.0
    static let talkAt = 4.0
    static let line = "Hi! I'm right here, and I'm listening to you. Tell me about your day."
    /// Pixels: the body pane, and the face pane at 2x.
    static let bodyWidth = 360, height = 720, faceSide = 720

    /// For the UI test: "recording 12", then "done 240 frames; talking 98; mouth open 61; written 240; motion …; bars
    /// met" (or "bars missed: …"), or "failed: …".
    private(set) var status = "idle"
    /// Bumped when a recording ends: Home rebuilds its 3D stage (Live2DStage's id), so it draws afresh.
    private(set) var homeRevision = 0

    static func folder() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("live3d-clip", isDirectory: true)
    }

    static func removeAll() { try? FileManager.default.removeItem(at: folder()) }

    func record() async {
        guard status == "idle" else { return }
        status = "recording 0"
        do {
            status = try await run()
        } catch {
            status = "failed: \(error)"
        }
        homeRevision += 1
    }

    private enum Failure: Error { case noMetal, noScene, noImage, timedOut }

    private func run() async throws -> String {
        guard let device = MTLCreateSystemDefaultDevice() else { throw Failure.noMetal }
        let runtime = Live3DRuntime()
        runtime.reseed(7)
        // A bundled model, named here: never her imported one, even if one is kept (review-52).
        guard let model = Live3DModel.bundled() else { throw Failure.noScene }
        guard let scene = await runtime.prepare(model: model), let vrm = runtime.model,
              let bodyCamera = scene.first(where: { $0 is PerspectiveCamera }) else { throw Failure.noScene }
        vrm.isAutomaticUpdateEnabled = false
        guard let driver = runtime.poseDriver, let instance = vrm.instance else { throw Failure.noScene }
        // The bind pose, read before the first frame moves her.
        driver.rest()
        var measure = Live3DMotionMeasure(instance, facing: runtime.facing)
        let renderer = try RealityRenderer()
        defer {
            // Nothing of the recording outlives it: its entities leave its renderer, and its model stops updating.
            renderer.entities.removeAll()
            vrm.isAutomaticUpdateEnabled = false
        }
        for item in scene { renderer.entities.append(item) }
        let faceCamera = PerspectiveCamera()
        faceCamera.camera.fieldOfViewInDegrees = 30
        renderer.entities.append(faceCamera)
        renderer.cameraSettings.colorBackground = .color(CGColor(red: 0.98, green: 0.93, blue: 0.95, alpha: 1))
        let body = try Self.target(device, Self.bodyWidth, Self.height)
        let face = try Self.target(device, Self.faceSide, Self.faceSide)

        Self.removeAll()
        try FileManager.default.createDirectory(at: Self.folder(), withIntermediateDirectories: true)
        let dt = 1 / Self.fps
        let frames = Int(Self.seconds * Self.fps)
        var talking = 0, open = 0, written = 0
        var said = false
        for k in 0..<frames {
            let t = Double(k) * dt
            if !said, t >= Self.talkAt {
                said = true
                Live3DSpeech.shared.systemVoiceStarted(text: Self.line, rate: 0.5)
            }
            // One fixed step: her drive (the update handler), constraints, gaze, springs, skinning.
            vrm.update(deltaTime: dt)
            if runtime.talking { talking += 1 }
            if runtime.mouthOpen > 0.15 { open += 1 }
            measure.record(talking: runtime.talking,
                           armsIdle: runtime.trace.map { $0.gesture == nil && $0.variant == nil } ?? true,
                           mouth: runtime.mouthOpen)
            // The face: 0.3 m tall around a point a little above the head bone, straight on.
            if let head = vrm.entity(for: .head) {
                let s: Float = vrm.frontDirection.z >= 0 ? 1 : -1
                let center = head.position(relativeTo: nil) + SIMD3<Float>(0, 0.06, 0)
                let distance = Float(0.15) / tan(15 * .pi / 180)
                faceCamera.look(at: center, from: center + SIMD3<Float>(0, 0, distance * s), relativeTo: nil)
            }
            try Self.render(renderer, camera: bodyCamera, into: body)
            try Self.render(renderer, camera: faceCamera, into: face)
            // Let the status reach the screen between frames.
            await Task.yield()
            let name = String(format: "clip3d-f%03d-t%05dms.png", k, Int((t * 1000).rounded()))
            if Self.writePNG(body: body, face: face, to: Self.folder().appendingPathComponent(name)) { written += 1 }
            status = "recording \(k + 1)"
        }
        Live3DSpeech.shared.stopped()
        let n = measure.numbers
        let bars = n.failures.isEmpty ? "bars met" : "bars missed: " + n.failures.joined(separator: ", ")
        // One line for Compile's log (compile.yml prints it as LIVE3D-MOTION): made-up test data, no model in it.
        try? Data("simulator \(n.summary); \(bars)".utf8).write(to: Self.folder().appendingPathComponent("motion.txt"))
        return "done \(frames) frames; talking \(talking); mouth open \(open); written \(written); motion \(n.summary); \(bars)"
    }

    private static func target(_ device: MTLDevice, _ width: Int, _ height: Int) throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead, .shaderWrite]
        d.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: d) else { throw Failure.noMetal }
        return texture
    }

    /// One pass into `texture`, waited for as VRMKit's own offscreen renderer waits (its completion comes on another
    /// thread), bounded at 30 s.
    private static func render(_ renderer: RealityRenderer, camera: Entity, into texture: MTLTexture) throws {
        renderer.activeCamera = camera
        let finished = DispatchSemaphore(value: 0)
        try renderer.updateAndRender(deltaTime: 1 / 240,
                                     cameraOutput: try RealityRenderer.CameraOutput(.singleProjection(colorTexture: texture)),
                                     onComplete: { _ in finished.signal() })
        guard finished.wait(timeout: .now() + 30) == .success else { throw Failure.timedOut }
    }

    private static func image(_ texture: MTLTexture) -> CGImage? {
        let w = texture.width, h = texture.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        bytes.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return }
            texture.getBytes(base, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    /// Body on the left, face on the right, as one PNG.
    private static func writePNG(body: MTLTexture, face: MTLTexture, to url: URL) -> Bool {
        guard let b = image(body), let f = image(face),
              let ctx = CGContext(data: nil, width: bodyWidth + faceSide, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
        ctx.draw(b, in: CGRect(x: 0, y: 0, width: bodyWidth, height: height))
        ctx.draw(f, in: CGRect(x: bodyWidth, y: height - faceSide, width: faceSide, height: faceSide))
        guard let joined = ctx.makeImage(),
              let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(out, joined, nil)
        return CGImageDestinationFinalize(out)
    }
}

/// The recorder's state on screen, for the UI test: starts the recording once Home's own 3D stage has loaded.
struct Live3DClipStatus: View {
    /// Home's stage is up (its runtime's status is ready).
    let homeReady: Bool
    private var clip: Live3DClip { Live3DClip.shared }

    var body: some View {
        Text(clip.status)
            .font(.caption2)
            .accessibilityIdentifier("live3DClip")
            .task(id: homeReady) { if homeReady { await clip.record() } }
    }
}
#endif
