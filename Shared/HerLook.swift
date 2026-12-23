// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Her look, one source for every surface (docs/briefs/one-look.md; the user, 2026-12-22): `HerLookSource`. Her
// imported 3D model, else her imported art pack, else HerPlaceholder, a soft glow that is no character. The choice is
// AmikaCore HerLook.pick (tested on Linux); this file reads what is kept on this device and draws the two looks that
// every target can draw. Nothing else decides what she looks like, and nothing here or anywhere draws a character of
// our own.
//
// - A SwiftUI surface: AmikaAvatar (a square), AliveBodyView (her whole figure), AmikaStill (widgets, Live Activity,
//   complications), HerLookStage on the iPhone (the one that can also draw her 3D model). Each asks HerLookSource.
// - A surface that draws its own frames (the float window): `HerLookSource.figure(on:frame:framing:)`, drawn by
//   HerFigureView.
import SwiftUI
import AmikaCore
#if !os(watchOS)
import Metal
#endif

extension HerSurface {
    /// The app this code runs in, for the views every target shares.
    static var here: HerSurface {
        #if os(watchOS)
        .watch
        #elseif os(macOS)
        .mac
        #else
        .home
        #endif
    }

    /// The widget extension this code runs in.
    static var stillHere: HerSurface {
        #if os(watchOS)
        .complication
        #else
        .widget
        #endif
    }
}

/// Her look on one surface now, and the art to draw it with.
@MainActor
struct HerLookNow {
    let look: HerLook
    /// Her head and shoulders (or her rigged body) from the pack; nil when the pack has none.
    let bust: AliveArtSet?
    /// Her whole painted body from the pack (phone-full); nil when the pack has none.
    let wholeBody: AliveArtSet?

    /// The art for a square: the bust, else the whole body (drawn cut to AliveManifest.headSquare).
    var square: AliveArtSet? { bust ?? wholeBody }
}

/// One frame of her whole figure, resolved: what HerFigureView draws.
enum HerFigure {
    /// Her pack's rigged body: the parts, the look being left under them, and the part of the canvas shown.
    case rig([BodySprites.Item], old: [BodySprites.Item]?, view: VRect, opacity: Double)
    case picture(AliveArtSet, AliveFrame)
    case glow(AliveFrame)
}

@MainActor
enum HerLookSource {
    /// Whether her 3D model is imported and may load. Set by the iPhone app at launch (PhoneCrashShield.start); the
    /// other apps and the extensions leave it nil: they never hold the model.
    static var model3D: (@MainActor () -> Bool)?
    /// Whether her 3D model is imported and set aside after a crash. Set with `model3D`.
    static var model3DResting: (@MainActor () -> Bool)?

    /// Something of hers is imported and the crash shield holds it back: one still picture of her pack in Safe Mode
    /// (AliveArtLibrary.loadGuarded), else the glow. Her pack or model may be what crashed (SafeMode.heldBack).
    static var resting: Bool {
        if model3DResting?() ?? false { return true }
        guard let shield = AliveArtLibrary.shield, !shield.allows() else { return false }
        return ArtPackFiles.store?.keepsPack ?? false
    }

    /// Safe Mode shows one still picture of her: nothing moves her, on any surface.
    static var stillOnly: Bool { AliveArtLibrary.shared.art?.resting != nil || AliveArtLibrary.shared.fullBody?.resting != nil }

    /// Whether her look can walk: a rigged body steps and a pack may draw a walk; her whole body in one picture without
    /// one would slide across the screen standing still, so she stays where she is (2026-12-22).
    static var walks: Bool {
        let here = now(on: .home)
        guard here.look == .artPack, FullBodySwitch.isOn, let whole = here.wholeBody else { return true }
        return whole.manifest.clipLengths[.walk] != nil
    }

    /// What the checkup says beside an app surface's look.
    static func note(for look: HerLook) -> CheckupNote? {
        if stillOnly { return .lookResting }
        guard look == .placeholder else { return nil }
        if resting { return .lookResting }
        return AliveArtLibrary.shared.damaged ? .lookDamaged : nil
    }

    /// Settings' "Her look": what Home shows, and why when it is not what was imported.
    static var settingsLine: String {
        let look = now(on: .home).look, line = look.line(packVersion: ArtPackFiles.installed?.version)
        switch note(for: look) {
        case .lookResting: return look == .placeholder ? "Resting after a crash" : "\(line), resting after a crash"
        case .lookDamaged: return "Damaged, import it again"
        default: return line
        }
    }

    /// The glow's words for VoiceOver in an app: why she is not here.
    static var placeholderWords: String {
        if resting { return HerLookText.resting }
        return AliveArtLibrary.shared.damaged ? HerLookText.damaged : HerLookText.notImported
    }

    /// Her look on `surface` now. The one place that decides.
    static func now(on surface: HerSurface) -> HerLookNow {
        let bust: AliveArtSet?, whole: AliveArtSet?
        if surface.isStill {
            // An extension's process lives across pack changes: read the folder each time, not the library.
            bust = AliveArtSet.load(targets: AliveArt.targets)
            whole = bust == nil ? AliveArtSet.loadWholeBody() : nil
        } else {
            bust = AliveArtLibrary.shared.art
            whole = AliveArtLibrary.shared.fullBody
        }
        let kept = HerLook.Kept(model3D: model3D?() ?? false, artPack: bust != nil || whole != nil)
        return HerLookNow(look: HerLook.pick(kept, on: surface), bust: bust, wholeBody: whole)
    }

    /// Her whole figure in one frame, for a surface that draws its own frames. `ownsClipCache`: BodySprites.resolve.
    static func figure(on surface: HerSurface, frame: AliveFrame, framing: BodyFraming, ownsClipCache: Bool = true) -> HerFigure {
        let here = Self.now(on: surface)
        if let still = here.square, still.resting != nil { return .picture(still, AliveDirector.still(frame.state)) }
        if let whole = here.wholeBody { return .picture(whole, frame) }
        guard let art = here.bust else { return .glow(frame) }
        return figure(art, frame: frame, framing: framing, ownsClipCache: ownsClipCache)
    }

    /// `art`'s rigged body in this frame; its bust when it has no body, or when a part's picture is missing.
    static func figure(_ art: AliveArtSet, frame: AliveFrame, framing: BodyFraming, ownsClipCache: Bool = true) -> HerFigure {
        guard let view = art.manifest.body?.canvasRect(framing),
              let items = BodySprites.resolve(art: art, frame: frame, ownsClipCache: ownsClipCache) else {
            return .picture(art, frame)
        }
        let old = frame.outgoing.flatMap { BodySprites.resolve(art: art, frame: $0, ownsClipCache: false) }
        return .rig(items, old: old, view: view, opacity: frame.incomingOpacity)
    }
}

/// Draws one resolved frame of her figure inside `box`, standing on its bottom edge.
struct HerFigureView: View {
    let figure: HerFigure
    let box: CGSize
    var dimmed = false
    /// The pack's walk clip faces right: mirrored while she walks left (Home's wander). Only her rigged body.
    var mirrored = false
    /// When this frame's work began (BodyFrameProbe.start), 0 when nobody measures.
    var started: UInt64 = 0
    /// False for a player beside the one on screen (the float window's, drawn inline on Home): it plays no clips and
    /// must not empty the one clip cache under the player that does.
    var ownsClipCache = true

    var body: some View {
        switch figure {
        case .rig(let items, let old, let view, let opacity):
            Canvas { context, size in
                if mirrored {
                    context.translateBy(x: size.width, y: 0)
                    context.scaleBy(x: -1, y: 1)
                }
                if let old { BodySprites.draw(old, view: view, size: size, in: &context) }
                context.opacity = opacity * (dimmed ? 0.7 : 1)
                BodySprites.draw(items, view: view, size: size, in: &context)
                BodyFrameProbe.end(started)
            }
            .frame(width: box.width, height: box.height)
        case .picture(let art, let frame):
            let canvas = art.manifest.canvas
            let k = min(box.width / CGFloat(max(canvas.width, 1)), box.height / CGFloat(max(canvas.height, 1)))
            AliveLayers(art: art, frame: frame, size: CGFloat(canvas.width) * k, ownsClipCache: ownsClipCache)
                .opacity(dimmed ? 0.7 : 1)
                .frame(width: box.width, height: box.height, alignment: .bottom)
        case .glow(let frame):
            HerGlow(size: min(box.width, box.height), frame: frame, dimmed: dimmed)
                .frame(width: box.width, height: box.height)
        }
    }
}

/// Her whole drawn figure, bent live (AmikaCore BodyBend; docs/ALIVE.md "Her body, bent"): her head turns, her weight
/// moves, her chest breathes, all on the picture she already has. Only where this process has the shader
/// (AmikaPhone/Pet/BodyBend.metal: the iPhone's and the Mac's app). Without it (the Watch, widgets, the Live Activity, a
/// build that lost it), in a square, and in the float window's own frames she is drawn as before.
@MainActor
enum HerBend {
    static let shader = "amikaBodyBend"

    #if os(watchOS)
    static let isOn = false
    #else
    static let isOn = MTLCreateSystemDefaultDevice()?.makeDefaultLibrary()?.makeFunction(name: shader) != nil
    #endif

    private static var known: (version: String, target: String, measures: BodyBend.Measures?)?

    /// Where her parts are, read once for each pack; nil: she cannot be bent here.
    static func measures(_ art: AliveArtSet) -> BodyBend.Measures? {
        guard isOn, art.resting == nil, art.manifest.isFullBody else { return nil }
        guard let version = art.version else { return BodyBend.Measures(manifest: art.manifest) }
        let target = art.manifest.target ?? ""
        if let known, known.version == version, known.target == target { return known.measures }
        let measures = BodyBend.Measures(manifest: art.manifest)
        known = (version, target, measures)
        return measures
    }

    /// The field that bends this frame; nil: it is drawn as before.
    static func field(_ art: AliveArtSet, _ frame: AliveFrame) -> BodyBend.Field? {
        guard let pose = frame.bend, let measures = measures(art) else { return nil }
        // Her head on a gesture's frame is where that frame has it.
        return BodyBend.Field(measures: measures.headMoved(by: art.manifest.clipHeadShift(for: frame)), pose: pose)
    }
}

/// The finished figure through the bend's field, else leaned about her feet as a whole.
private struct HerMoving: ViewModifier {
    let field: BodyBend.Field?
    let width: CGFloat
    let height: CGFloat
    /// Canvas pixels to points.
    let scale: Double
    let bounce: Double
    let lean: Double
    let about: UnitPoint

    func body(content: Content) -> some View {
        #if os(watchOS)
        content.rotationEffect(.degrees(lean), anchor: about)
        #else
        if let field, let uniforms = field.uniforms(view: .scale(scale)) {
            let reach = CGFloat(field.reach * scale)
            content
                .frame(width: width, height: height, alignment: .topLeading)
                .distortionEffect(ShaderLibrary.amikaBodyBend(.floatArray(uniforms)),
                                  maxSampleOffset: CGSize(width: reach, height: reach))
                .offset(y: CGFloat(bounce) * width / 100)
        } else {
            content.rotationEffect(.degrees(lean), anchor: about)
        }
        #endif
    }
}

/// One frame of the art with the look being left under the new one while it fades in (AliveFrame.outgoing).
/// `square`: a whole body cut to her head and shoulders, `size` on each side.
struct AliveLayers: View {
    let art: AliveArtSet
    let frame: AliveFrame
    let size: CGFloat
    var square = false
    var ownsClipCache = true

    var body: some View {
        if square, let crop = art.manifest.headSquare {
            let k = size / CGFloat(crop.width)
            layers(CGFloat(art.manifest.canvas.width) * k)
                .offset(x: -CGFloat(crop.x) * k, y: -CGFloat(crop.y) * k)
                .frame(width: size, height: size, alignment: .topLeading)
                .clipped()
        } else {
            layers(size)
        }
    }

    private func layers(_ width: CGFloat) -> some View {
        // Bent, the picture is drawn at rest (her face and her gesture live) and the field moves all of it at once.
        let field = square ? nil : HerBend.field(art, self.frame)
        let frame = field == nil ? self.frame : self.frame.flat
        // Her gesture over her painted whole body (BodyClip.swift): never in a square (her head and shoulders), whose
        // small faces must not take the clip's frames from her whole figure.
        let clip = square ? nil : BodySprites.overPainted(art: art, frame: frame, ownsClipCache: ownsClipCache)
        let canvas = art.manifest.canvas
        let height = width * CGFloat(canvas.height / max(canvas.width, 1))
        // Her weight on one leg, then the other: the whole figure leans about her feet, a gesture's frames with it.
        let lean = square ? 0 : art.manifest.figureLean(frame)
        return ZStack(alignment: .topLeading) {
            if clip?.covers != true {
                if let old = frame.outgoing { AliveComposite(art: art, frame: old, size: width) }
                AliveComposite(art: art, frame: frame, size: width).opacity(frame.incomingOpacity)
            }
            if let clip {
                let old = frame.outgoing.flatMap { BodySprites.overPainted(art: art, frame: $0, ownsClipCache: false) }
                Canvas { context, size in
                    let view = VRect(x: 0, y: 0, width: canvas.width, height: canvas.height)
                    if let old { BodySprites.draw(old.items, view: view, size: size, in: &context) }
                    context.opacity = frame.incomingOpacity
                    BodySprites.draw(clip.items, view: view, size: size, in: &context)
                }
                .frame(width: width, height: height)
                .offset(y: CGFloat(frame.bobY) * width / 100)  // as her painted body under it (AliveComposite)
            }
        }
        .modifier(HerMoving(field: field, width: width, height: height, scale: Double(width) / max(canvas.width, 1),
                            bounce: self.frame.bounce, lean: lean,
                            about: UnitPoint(x: art.manifest.leanAnchor.x, y: art.manifest.leanAnchor.y)))
    }
}

/// The placeholder's light: a soft glowing circle in her colour. No face, no body, nothing that could be read as one.
/// It breathes with the life layer and brightens with her voice.
struct HerGlow: View {
    let size: CGFloat
    let frame: AliveFrame
    var dimmed = false

    var body: some View {
        Circle()
            .fill(RadialGradient(stops: [.init(color: AmikaColor.pink.opacity(0.95), location: 0),
                                         .init(color: AmikaColor.pink.opacity(0.6), location: 0.45),
                                         .init(color: AmikaColor.pink.opacity(0), location: 1)],
                                 center: .center, startRadius: 0, endRadius: size * 0.36))
            .frame(width: size * 0.72, height: size * 0.72)
            .scaleEffect(CGFloat(frame.scale + 0.08 * frame.mouthOpen))
            .opacity(dimmed ? 0.6 : 1)
            .frame(width: size, height: size)
    }
}

/// Nothing of hers is imported (or it is set aside after a crash): the glow, alive, read by VoiceOver as her state.
struct HerPlaceholder: View {
    let state: PetState
    let width: CGFloat
    let height: CGFloat
    var box: AliveDirectorBox?

    @State private var ownBox = AliveDirectorBox()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.aliveCare) private var shownInCare

    var body: some View {
        let conditions = AliveEnvironment.inCare(
            AliveEnvironment.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced), shownInCare)
        let interval = AliveDebug.interval(AliveEnvironment.frameInterval(
            state: state, speaking: VoiceMouth.shared.on, conditions: conditions, scenePhase: scenePhase))
        TimelineView(.animation(minimumInterval: interval ?? 1, paused: interval == nil)) { context in
            HerGlow(size: min(width, height),
                    frame: (box ?? ownBox).frame(at: context.date, state: state, conditions: conditions),
                    dimmed: luminanceReduced)
                .frame(width: width, height: height)
        }
        .frame(width: width, height: height)
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityValue(HerLookSource.placeholderWords)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }
}

/// Her still for widgets, Live Activities and complications: no motion. Without the App Group an extension cannot read
/// the app's files, and a Live Activity's whole state is 4 KB, too small for a clear picture of her: the glow stays.
struct AmikaStill: View {
    let state: PetState
    var size: CGFloat = 44
    var surface: HerSurface = .stillHere
    /// A crisis episode, as the app wrote it with the state (an extension cannot ask): the calm picture, whatever the
    /// state. In an app it is asked here too.
    var care = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let art = HerLookSource.now(on: surface).square
        let calm = care || AliveCareSource.now
        let shown = calm ? state.inCare : state
        let frame = AliveDirector.still(shown, care: calm)
        ZStack {
            if let art {
                AliveLayers(art: art.decoded(for: size * displayScale), frame: frame, size: size, square: true)
            } else {
                HerGlow(size: size, frame: frame)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(shown.spokenLabel)
        .accessibilityValue(art == nil ? HerLookText.still(sharesAppGroup: ArtPackFiles.groupRoot != nil,
                                                           damaged: ArtPackFiles.store?.keepsPack ?? false) : "")
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }
}
