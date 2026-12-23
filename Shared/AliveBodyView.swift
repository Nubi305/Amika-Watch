// Her full body, alive (docs/briefs/alive-body.md). What she does each instant is AliveDirector's (with its BodyLife),
// in AmikaCore and tested on Linux; what she looks like is her art pack's (HerLookSource, Shared/HerLook.swift). Behind
// the person's switch, Settings > Appearance > "Show her full body" (FullBodySwitch); off, every screen keeps the
// bust (AmikaAvatar).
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
    static var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? defaultOn }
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

/// Her whole figure from her art pack, `height` points tall, else the placeholder (HerLookSource). Same accessibility
/// as the bust ("amikaFace", her state in a few words), so every screen and audit reads her the same.
struct AliveBodyView: View {
    let state: PetState
    var framing: BodyFraming = .threeQuarter
    var height: CGFloat = 240
    /// The widest she may be drawn (Home: the screen's width).
    var maxWidth: CGFloat = .infinity

    @State private var box = AliveDirectorBox()
    /// everywhere step 5: 60 frames a second while a gesture, clip or change moves her, 20 while only her idle does.
    @State private var moving = true
    /// Home's wander this instant (HomeWander; nil elsewhere): she steps, or loops the pack's walk clip.
    @Environment(\.homeWalk) private var walk
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scenePhase) private var scenePhase

    /// Her figure's width over its height as drawn: the pack's full-body canvas, its bust's when that is all it has,
    /// else `framing`'s (the rigged body, the 3D model's room and the placeholder).
    @MainActor
    static func aspect(framing: BodyFraming) -> Double {
        let now = HerLookSource.now(on: .here)
        guard now.look == .artPack, let manifest = (now.wholeBody ?? now.bust)?.manifest,
              now.wholeBody != nil || manifest.body == nil else { return framing.aspect }
        return manifest.canvas.width / max(manifest.canvas.height, 1)
    }

    var body: some View {
        let now = HerLookSource.now(on: .here)
        if let art = now.wholeBody {
            painted(art)  // art/MANIFEST.md "Full body"
        } else if let art = now.bust, art.manifest.body != nil {
            rigged(art)  // art/MANIFEST.md "Body", D-2701
        } else if let art = now.bust {
            painted(art)  // a pack with her head and shoulders only
        } else {
            HerPlaceholder(state: state, width: min(height * CGFloat(framing.aspect), maxWidth), height: height)
        }
    }

    /// Her picture whole, fitted into `height` and `maxWidth`.
    private func painted(_ art: AliveArtSet) -> some View {
        let canvas = art.manifest.canvas
        let fit = PhoneHomeLayout.fullBodyFrame(canvasWidth: canvas.width, canvasHeight: canvas.height,
                                                face: Double(height), windowWidth: Double(maxWidth), padding: 0)
        return AliveSpritePlayer(state: state, size: CGFloat(fit.width), art: art)
            .frame(width: max(CGFloat(fit.width), 1), height: height, alignment: .top)
    }

    private func rigged(_ art: AliveArtSet) -> some View {
        let conditions = Self.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced)
        let full = AliveEnvironment.bodyFrameInterval(
            state: state, speaking: VoiceMouth.shared.on, conditions: conditions, scenePhase: scenePhase)
        let interval = AliveDebug.interval(AlivePace.paced(full, state: state, speaking: VoiceMouth.shared.on,
                                                           moving: moving || walk?.walking == true))
        let size = CGSize(width: height * CGFloat(framing.aspect), height: height)
        return TimelineView(.animation(minimumInterval: interval ?? 1, paused: interval == nil)) { context in
            let started = BodyFrameProbe.start()
            let alive = box.frame(at: context.date, state: state, conditions: conditions, clips: art.manifest.clipLengths,
                                  walk: walk)
            // The pack's walk clip faces right: drawn mirrored while she walks left (only the clip; her front-facing
            // idle body never is).
            let mirror = (walk?.mirrorClip ?? false) && alive.body.clip?.name == .walk
            HerFigureView(figure: HerLookSource.figure(art, frame: alive, framing: framing), box: size,
                          dimmed: luminanceReduced, mirrored: mirror, started: started)
        }
        .frame(width: size.width, height: size.height)
        .onAppear { [box] in box.onPaceChange = { moving = $0 } }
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
            if BodyFrameProbe.auditBait {
                VStack {
                    // Words nobody can read: nearly white on white, a fixed size, cut off.
                    Text("Bait words nobody can read")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(white: 0.88))
                        .lineLimit(1)
                        .frame(width: 120, height: 24)
                        .background(Color.white)
                        .accessibilityIdentifier("bodyAuditBaitText")
                    Button("Bait") {}
                        .buttonStyle(.plain)
                        .font(.system(size: 6))
                        .frame(width: 10, height: 10)
                        .clipped()
                        .accessibilityIdentifier("bodyAuditBait")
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
        return items(list, art: art, frame: frame, ownsClipCache: ownsClipCache)
    }

    /// The gesture over her painted whole body this frame (AliveManifest.paintedClip); nil: none plays, or a picture of
    /// it is missing, and her painted body shows as it is.
    @MainActor
    static func overPainted(art: AliveArtSet, frame: AliveFrame, ownsClipCache: Bool = true) -> (items: [Item], covers: Bool)? {
        guard art.manifest.isFullBody, art.manifest.clips?.isEmpty == false else { return nil }
        guard let clip = art.manifest.paintedClip(for: frame) else {
            if ownsClipCache { AliveClipCache.clear() }
            return nil
        }
        return items(clip.draws, art: art, frame: frame, ownsClipCache: ownsClipCache).map { ($0, clip.covers) }
    }

    @MainActor
    private static func items(_ list: [AliveManifest.BodyDraw], art: AliveArtSet, frame: AliveFrame,
                              ownsClipCache: Bool) -> [Item]? {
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
            // A missing image would leave a hole in her: her bust is drawn instead (HerLookSource.figure).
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

/// DEBUG, with `-AmikaBodyFrameProbe` only: how long each frame of her body takes to build and draw, read by the
/// frame-time UI test from a small label under her ("frames N p50 X ms p95 Y ms"). Release: nothing. The Canvas
/// draws off the main actor's isolation, so the times are kept behind a lock.
enum BodyFrameProbe {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-AmikaBodyFrameProbe")
    /// Words on her that nobody can read and a button far too small to tap, so a UI test can show the accessibility
    /// audit fails on both, by name.
    static let auditBait = ProcessInfo.processInfo.arguments.contains("-AmikaBodyAuditBait")
    #else
    static let enabled = false
    static let auditBait = false
    #endif
    private static let lock = NSLock()
    nonisolated(unsafe) private static var times: [Double] = []
    /// When each frame ended (uptime seconds), for the frames-a-second figure (everywhere step 5).
    nonisolated(unsafe) private static var ends: [Double] = []

    static func start() -> UInt64 { enabled ? DispatchTime.now().uptimeNanoseconds : 0 }

    static func end(_ started: UInt64) {
        guard enabled, started > 0 else { return }
        let ms = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
        lock.lock()
        defer { lock.unlock() }
        times.append(ms)
        if times.count > 600 { times.removeFirst(times.count - 600) }
        let now = Double(DispatchTime.now().uptimeNanoseconds) / 1e9
        ends.append(now)
        ends.removeAll { now - $0 > 5 }
    }

    static var summary: String {
        lock.lock()
        let sorted = times.sorted()
        let now = Double(DispatchTime.now().uptimeNanoseconds) / 1e9
        let recent = ends.filter { now - $0 <= 5 }.count
        lock.unlock()
        guard !sorted.isEmpty else { return "frames 0" }
        func at(_ q: Double) -> Double { sorted[min(sorted.count - 1, Int(Double(sorted.count) * q))] }
        return String(format: "frames %d p50 %.2f ms p95 %.2f ms fps %.1f", sorted.count, at(0.5), at(0.95), Double(recent) / 5)
    }
}
