// Her full body, alive (docs/briefs/alive-body.md, step 1). What she does each instant is AliveDirector's (with its
// BodyLife) and what she looks like is BodyFigure's, both in AmikaCore and tested on Linux; this file only draws that
// scene. Behind the person's switch, Settings > Appearance > "Show her full body" (FullBodySwitch); off, every screen
// keeps the bust (AmikaAvatar) exactly as before.
import SwiftUI
import AmikaCore
#if canImport(UIKit)
import UIKit
#endif

/// The person's switch for her full body. Off by default until the lead and the person have seen the preview.
enum FullBodySwitch {
    static let key = "amika.fullBody.enabled"
    static let defaultOn = false
    static let title = "Show her full body"
    /// Set once the switch has been turned on for an installed full-body pack.
    static let autoOnKey = "amika.fullBody.autoOnForArt"

    /// The first time a pack with her painted full body is installed, the switch turns on (once: turned off after
    /// that, it stays off). Without such a pack it stays as the person left it.
    @MainActor
    static func turnOnOnceForArt(_ defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: autoOnKey) else { return }
        defaults.set(true, forKey: autoOnKey)
        defaults.set(true, forKey: key)
    }
}

/// Home's wander this instant (HomeStage sets it; HomeWander in AmikaCore). nil: she stands where she is drawn.
private struct HomeWalkKey: EnvironmentKey {
    static let defaultValue: WanderFrame? = nil
}

extension EnvironmentValues {
    var homeWalk: WanderFrame? {
        get { self[HomeWalkKey.self] }
        set { self[HomeWalkKey.self] = newValue }
    }
}

/// Her local hour for the life layer (sleepy late at night, a morning stretch). UI tests pass `-AmikaHour <0...24>`
/// so no test depends on the real hour (R-024).
enum AliveHour {
    static func now(_ date: Date = Date()) -> Double {
        let args = ProcessInfo.processInfo.arguments
        if let k = args.firstIndex(of: "-AmikaHour"), k + 1 < args.count, let fixed = Double(args[k + 1]) { return fixed }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60
    }
}

/// Her full body, drawn from BodyFigure's scene, `height` points tall at `framing`'s aspect. Same accessibility as the
/// bust ("amikaFace", her state in a few words), so every screen and audit reads her the same.
struct AliveBodyView: View {
    let state: PetState
    var framing: BodyFraming = .threeQuarter
    var height: CGFloat = 240
    /// The widest she may be drawn (Home: the screen's width).
    var maxWidth: CGFloat = .infinity

    @State private var box = AliveDirectorBox()
    /// Home's wander this instant (HomeWander; nil elsewhere): she steps, or loops the pack's walk clip.
    @Environment(\.homeWalk) private var walk
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scenePhase) private var scenePhase

    /// Her figure's width over its height as drawn: the pack's full-body canvas, else `framing`'s.
    @MainActor
    static func aspect(framing: BodyFraming) -> Double {
        if let canvas = AliveArtLibrary.shared.fullBody?.manifest.canvas {
            return canvas.width / max(canvas.height, 1)
        }
        return framing.aspect
    }

    var body: some View {
        // Her painted whole body from the pack (art/MANIFEST.md "Full body"), else the drawn body (the fallback).
        if let art = AliveArtLibrary.shared.fullBody {
            let canvas = art.manifest.canvas
            let fit = PhoneHomeLayout.fullBodyFrame(canvasWidth: canvas.width, canvasHeight: canvas.height,
                                                    face: Double(height), windowWidth: Double(maxWidth), padding: 0)
            AliveSpritePlayer(state: state, size: CGFloat(fit.width), art: art)
                .frame(width: max(CGFloat(fit.width), 1), height: height, alignment: .top)
        } else {
            drawn
        }
    }

    private var drawn: some View {
        let conditions = Self.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced)
        let interval = AliveDebug.interval(AliveEnvironment.bodyFrameInterval(
            state: state, speaking: VoiceMouth.shared.on, conditions: conditions, scenePhase: scenePhase))
        return TimelineView(.animation(minimumInterval: interval ?? 1, paused: interval == nil)) { context in
            let started = BodyFrameProbe.start()
            let alive = box.frame(at: context.date, state: state, conditions: conditions,
                                  clips: AliveArtLibrary.shared.art?.manifest.clipLengths, walk: walk)
            // The pack's walk clip faces right: drawn mirrored while she walks left (only the clip; her front-facing
            // idle body never is).
            let mirror = (walk?.mirrorClip ?? false) && alive.body.clip?.name == .walk
            let pet = PetFrame.at(context.date.timeIntervalSinceReferenceDate, state: alive.state,
                                  reduceMotion: alive.still || AliveDebug.testing)
            // Her own art when the pack has a body (art/MANIFEST.md "Body", D-2701); else the drawn body.
            let sprites = BodySprites.resolve(art: AliveArtLibrary.shared.art, frame: alive)
            let oldSprites = alive.outgoing.flatMap {
                BodySprites.resolve(art: AliveArtLibrary.shared.art, frame: $0, ownsClipCache: false)
            }
            let scene = BodyFigure.scene(alive, extraStep: pet.step, gearAngle: pet.gearAngle, dimmed: luminanceReduced)
            // Emotion change: the old look under the new one while it fades in (AliveFrame.outgoing, as AliveFace).
            let old = alive.outgoing.map { BodyFigure.scene($0, extraStep: pet.step, gearAngle: pet.gearAngle, dimmed: luminanceReduced) }
            let opacity = alive.incomingOpacity
            let view = framing.view
            let canvasView = sprites == nil ? nil : AliveArtLibrary.shared.art?.manifest.body?.canvasRect(framing)
            let dimmed = luminanceReduced
            Canvas { context, size in
                if mirror {
                    context.translateBy(x: size.width, y: 0)
                    context.scaleBy(x: -1, y: 1)
                }
                if let sprites, let canvasView {
                    if let oldSprites { BodySprites.draw(oldSprites, view: canvasView, size: size, in: &context) }
                    context.opacity = opacity * (dimmed ? 0.7 : 1)
                    BodySprites.draw(sprites, view: canvasView, size: size, in: &context)
                } else {
                    if let old { BodyCanvas.draw(old, view: view, size: size, in: &context) }
                    context.opacity = opacity
                    BodyCanvas.draw(scene, view: view, size: size, in: &context)
                }
                BodyFrameProbe.end(started)
            }
        }
        .frame(width: height * CGFloat(framing.aspect), height: height)
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
        .overlay(alignment: .bottom) {
            if BodyFrameProbe.enabled {
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    Text(BodyFrameProbe.summary).font(.caption2).accessibilityIdentifier("bodyFrameProbe")
                }
            }
        }
    }

    /// Computed outside the ViewBuilder (an assignment there does not compile).
    private static func conditions(reduceMotion: Bool, luminanceReduced: Bool) -> AliveConditions {
        var c = AliveEnvironment.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced)
        c.hour = AliveHour.now()
        return c
    }
}

/// Her body from the pack's art: each image with its rig transform (AliveManifest.bodyDrawList), canvas pixels fitted
/// into the view. Images are looked up on the main actor, before the Canvas draws.
enum BodySprites {
    struct Item: Sendable {
        let image: Image
        let draw: AliveManifest.BodyDraw
    }

    /// `ownsClipCache`: this frame is the one shown (not the outgoing look under a fade), so a clip that has ended
    /// empties the clip cache.
    @MainActor
    static func resolve(art: AliveArtSet?, frame: AliveFrame, ownsClipCache: Bool = true) -> [Item]? {
        guard let art, let list = art.manifest.bodyDrawList(for: frame) else { return nil }
        let playing = art.manifest.playingClipFrame(for: frame)
        if playing == nil, ownsClipCache { AliveClipCache.clear() }
        var items: [Item] = []
        for draw in list {
            // A clip frame (or its front, the hand over her head) from a pack: through the clip cache (a few frames
            // ahead, the played ones dropped, a cap).
            if let playing, case .pack(let folder) = art.source {
                let shown = playing.frames[playing.index]
                if draw.file == shown.file || draw.file == shown.front {
                    guard let images = AliveClipCache.frame(clip: playing.clip, index: playing.index, frames: playing.frames,
                                                            folder: folder),
                          let image = draw.file == shown.file ? images.frame : images.front else { return nil }
                    items.append(Item(image: Image(platformImage: image), draw: draw))
                    continue
                }
            }
            // A missing image would leave a hole in her: draw the vector body instead.
            guard let image = art.image(draw.file) else { return nil }
            items.append(Item(image: image, draw: draw))
        }
        return items
    }

    static func draw(_ items: [Item], view: VRect, size: CGSize, in context: inout GraphicsContext) {
        let k = min(size.width / CGFloat(view.width), size.height / CGFloat(view.height))
        var c = context
        c.translateBy(x: (size.width - CGFloat(view.width) * k) / 2, y: (size.height - CGFloat(view.height) * k) / 2)
        c.scaleBy(x: k, y: k)
        c.translateBy(x: -CGFloat(view.x), y: -CGFloat(view.y))
        #if !os(watchOS)
        // Canvas pixels to the Canvas's points, for the skinned arms' shader (it works in the layer's points).
        let toView = VTransform.translation(-view.x, -view.y).then(.scale(Double(k)))
            .then(.translation(Double((size.width - CGFloat(view.width) * k) / 2),
                               Double((size.height - CGFloat(view.height) * k) / 2)))
        #endif
        for item in items {
            // The idle body under a clip that is fully in (BodyClip.swift).
            if item.draw.opacity <= 0 { continue }
            let t = item.draw.transform, r = item.draw.rect
            #if !os(watchOS)
            // A skinned arm (ArmSkin.swift): the painting at rest, bent per pixel by ArmSkin.metal. watchOS has no
            // SwiftUI shaders: there it is drawn rigid with its torso, below.
            if let skin = item.draw.skin, let uniforms = skin.arm.shaderUniforms(skin.bones, view: toView) {
                var outer = context
                outer.opacity = context.opacity * item.draw.opacity
                // Only where the arm can reach this frame (ArmSkin.reach): the shader runs on that box, not the screen.
                let reach = ArmSkin.reach(of: r, bones: skin.bones)
                let p0 = toView.apply(VPoint(reach.x, reach.y))
                let p1 = toView.apply(VPoint(reach.x + reach.width, reach.y + reach.height))
                outer.clip(to: Path(CGRect(x: min(p0.x, p1.x), y: min(p0.y, p1.y), width: abs(p1.x - p0.x),
                                           height: abs(p1.y - p0.y))))
                outer.drawLayer { layer in
                    layer.addFilter(.layerShader(ShaderLibrary.amikaArmSkin(.floatArray(uniforms)), maxSampleOffset: size))
                    var painted = layer
                    painted.concatenate(CGAffineTransform(a: CGFloat(toView.a), b: CGFloat(toView.b), c: CGFloat(toView.c),
                                                          d: CGFloat(toView.d), tx: CGFloat(toView.tx), ty: CGFloat(toView.ty)))
                    painted.draw(item.image, in: CGRect(x: r.x, y: r.y, width: r.width, height: r.height))
                }
                continue
            }
            #endif
            var layer = c
            layer.opacity = context.opacity * item.draw.opacity
            layer.concatenate(CGAffineTransform(a: CGFloat(t.a), b: CGFloat(t.b), c: CGFloat(t.c), d: CGFloat(t.d),
                                                tx: CGFloat(t.tx), ty: CGFloat(t.ty)))
            let rect = CGRect(x: r.x, y: r.y, width: r.width, height: r.height)
            if item.draw.feather > 0 {
                // Her live head on a clip: its bottom edge fades to clear over `feather` canvas pixels, into the
                // clip's hair and neck (art/bodyrig.py's _feathered draws the same).
                let band = min(CGFloat(item.draw.feather), rect.height)
                layer.drawLayer { head in
                    head.draw(item.image, in: rect)
                    head.blendMode = .destinationOut
                    head.fill(Path(CGRect(x: rect.minX, y: rect.maxY - band, width: rect.width, height: band)),
                              with: .linearGradient(Gradient(colors: [.clear, .black]),
                                                    startPoint: CGPoint(x: rect.midX, y: rect.maxY - band),
                                                    endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
                }
            } else {
                layer.draw(item.image, in: rect)
            }
        }
    }
}

/// The playing clip's decoded frames (ClipFrameCache, AmikaCore): never the whole clip, at most 64 MB, emptied when
/// the clip ends (BodySprites.resolve), when the art reloads and on a memory warning. Clip frames never go into
/// AliveImageCache, which keeps everything it has decoded.
@MainActor
enum AliveClipCache {
    /// A clip frame's images: the frame, and what lies over her head in it (its `front`), kept and counted together.
    struct Images {
        let frame: AmikaPlatformImage
        let front: AmikaPlatformImage?
    }

    private static var cache = ClipFrameCache<Images>()
    #if !os(watchOS)
    /// The playing video clip's reader (step 7b): one at a time, read in order as the cache asks a few frames ahead.
    private static var video: ClipVideoDecoder?
    #endif

    static func frame(clip: String, index: Int, frames: [AliveManifest.BodyClip.Frame], folder: URL) -> Images? {
        AliveMemoryWarning.watch()
        return cache.frame(clip: clip, index: index, frames: frames) { frame in
            #if !os(watchOS)
            // A video clip's frame: decoded from its .mov, then the same cache, draw and live head as a PNG frame.
            if let n = frame.videoFrame {
                let url = folder.appendingPathComponent(frame.file)
                if video?.url != url { video = ClipVideoDecoder(url: url) }
                guard let image = video?.frame(n) else { return nil }
                return (Images(frame: platformImage(image), front: nil), max(1, image.width * image.height) * 4)
            }
            #endif
            guard let image = decode(frame.file, in: folder) else { return nil }
            guard let front = frame.front else { return (Images(frame: image.image, front: nil), image.bytes) }
            // A front that will not decode: the frame is not shown without it (the last good one stays).
            guard let over = decode(front, in: folder) else { return nil }
            return (Images(frame: image.image, front: over.image), image.bytes + over.bytes)
        }
    }

    /// One image decoded now (not on its first draw), with the bytes it holds.
    private static func decode(_ file: String, in folder: URL) -> (image: AmikaPlatformImage, bytes: Int)? {
        guard let image = AmikaPlatformImage(contentsOfFile: folder.appendingPathComponent(file).path) else { return nil }
        #if canImport(UIKit)
        // The bytes counted are the bytes held (watchOS has no preparingForDisplay, and never plays a clip: it keeps
        // the bust).
        #if os(watchOS)
        let ready = image
        #else
        let ready = image.preparingForDisplay() ?? image
        #endif
        let pixels = (ready.cgImage?.width ?? 0) * (ready.cgImage?.height ?? 0)
        return (ready, max(1, pixels) * 4)
        #else
        let rep = image.representations.first
        let pixels = (rep?.pixelsWide ?? Int(image.size.width)) * (rep?.pixelsHigh ?? Int(image.size.height))
        return (image, max(1, pixels) * 4)
        #endif
    }

    #if !os(watchOS)
    private static func platformImage(_ image: CGImage) -> AmikaPlatformImage {
        #if canImport(UIKit)
        UIImage(cgImage: image)
        #else
        NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        #endif
    }
    #endif

    static func clear() {
        if cache.clip != nil { cache.clear() }
        #if !os(watchOS)
        video = nil
        #endif
    }

    /// Whether it holds a clip's frames (tests).
    static var holdsFrames: Bool { cache.clip != nil }
}

/// Draws a VScene into a Canvas, `view` (design units) fitted into `size`.
enum BodyCanvas {
    static func draw(_ scene: VScene, view: VRect, size: CGSize, in context: inout GraphicsContext) {
        let k = min(size.width / CGFloat(view.width), size.height / CGFloat(view.height))
        var c = context
        c.translateBy(x: (size.width - CGFloat(view.width) * k) / 2, y: (size.height - CGFloat(view.height) * k) / 2)
        c.scaleBy(x: k, y: k)
        c.translateBy(x: -CGFloat(view.x), y: -CGFloat(view.y))
        for shape in scene.shapes {
            let path = Self.path(shape.path)
            var layer = c
            layer.opacity = context.opacity * shape.opacity
            if let fill = shape.fill { layer.fill(path, with: .color(Color(amikaHex: fill))) }
            if let stroke = shape.stroke {
                layer.stroke(path, with: .color(Color(amikaHex: stroke)),
                             style: StrokeStyle(lineWidth: CGFloat(shape.lineWidth), lineCap: .round, lineJoin: .round))
            }
        }
    }

    static func path(_ v: VPath) -> Path {
        var p = Path()
        for command in v.commands {
            switch command {
            case .move(let q): p.move(to: CGPoint(x: q.x, y: q.y))
            case .line(let q): p.addLine(to: CGPoint(x: q.x, y: q.y))
            case .curve(let c1, let c2, let q):
                p.addCurve(to: CGPoint(x: q.x, y: q.y), control1: CGPoint(x: c1.x, y: c1.y), control2: CGPoint(x: c2.x, y: c2.y))
            case .close: p.closeSubpath()
            }
        }
        return p
    }
}

/// DEBUG, with `-AmikaBodyFrameProbe` only: how long each frame of her body takes to build and draw, read by the
/// frame-time UI test from a small label under her ("frames N p50 X ms p95 Y ms"). Release: nothing. The Canvas
/// draws off the main actor's isolation, so the times are kept behind a lock.
enum BodyFrameProbe {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-AmikaBodyFrameProbe")
    #else
    static let enabled = false
    #endif
    private static let lock = NSLock()
    nonisolated(unsafe) private static var times: [Double] = []

    static func start() -> UInt64 { enabled ? DispatchTime.now().uptimeNanoseconds : 0 }

    static func end(_ started: UInt64) {
        guard enabled, started > 0 else { return }
        let ms = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
        lock.lock()
        defer { lock.unlock() }
        times.append(ms)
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
