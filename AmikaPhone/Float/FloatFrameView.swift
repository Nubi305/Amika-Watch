// The field report on build 51 (docs/briefs/float.md): one frame of her window. She fills it, edge to edge, before the
// same background and glow as Home's stage, with the line saying what is going on along its bottom. Never the drawn
// body (R-27806): her imported look, or a soft light and "Bring her look in".
import SwiftUI
import AmikaCore

/// What her window draws of her this frame.
enum FloatFigure {
    /// A painted set (her whole body or her bust) with the frame's patches, and the look it fades from.
    case painted(AliveArtSet, shape: FloatFraming.Shape, frame: AliveFrame)
    /// Her pack's body in parts and its clips.
    case parts([BodySprites.Item], old: [BodySprites.Item]?, canvas: VRect, opacity: Double)
    /// No look imported: a light that breathes, not a character.
    case none(breath: Double)

    /// The look's name, for her checkup and the tests.
    var name: String {
        switch self {
        case .painted(_, let shape, _): shape == .body ? "painted body" : "art pack"
        case .parts: "art pack body"
        case .none: "not imported"
        }
    }
}

/// Which look she has, asked in this one place. It follows Home's choice for an imported pack. When claude/v15-one-look
/// lands its shared source (3D model, else art pack, else its placeholder), this asks that instead and goes.
@MainActor
enum FloatLook {
    enum Source {
        case body(AliveArtSet)
        case pack(AliveArtSet)
        case none
    }

    static var source: Source {
        let library = AliveArtLibrary.shared
        let whole = UserDefaults.standard.bool(forKey: FullBodySwitch.key)
        if whole, let body = library.fullBody { return .body(body) }
        if let art = library.art { return .pack(art) }
        return .none
    }

    /// The figure for one frame of her life layer.
    static func figure(_ source: Source, frame: AliveFrame) -> FloatFigure {
        switch source {
        case .body(let art):
            return .painted(art, shape: .body, frame: frame)
        case .pack(let art):
            // Her body in parts when Home shows her whole; a part that will not load shows her bust, never a drawing.
            if UserDefaults.standard.bool(forKey: FullBodySwitch.key),
               let canvas = art.manifest.body?.canvasRect(.threeQuarter),
               let items = BodySprites.resolve(art: art, frame: frame) {
                let old = frame.outgoing.flatMap { BodySprites.resolve(art: art, frame: $0, ownsClipCache: false) }
                return .parts(items, old: old, canvas: canvas, opacity: frame.incomingOpacity)
            }
            return .painted(art, shape: .bust, frame: frame)
        case .none:
            return .none(breath: frame.scale)
        }
    }

    /// Home's colours, read where there is no view to give them.
    static var palette: Palette {
        let defaults = UserDefaults.standard
        let theme = defaults.string(forKey: "amikaTheme").flatMap(AmikaTheme.init(rawValue:)) ?? .pink
        let forced = theme.forcedScheme ?? defaults.string(forKey: "AmikaScheme").flatMap(Scheme.init(rawValue:))
        let scene = UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first
        let system: Scheme = scene?.traitCollection.userInterfaceStyle == .dark ? .dark : .light
        return AmikaPalette.phone(theme, forced ?? system)
    }
}

struct FloatFrameView: View {
    let figure: FloatFigure
    let palette: Palette
    /// Her walk's place (FloatStroll's x) and her lift, in points of the window.
    var stroll: Double = 0
    var lift: Double = 0
    /// The line along the bottom, and her words over it when she wants their attention (step 3).
    var status: FloatStatusFrame?
    var bubble: String?

    static let size = CGSize(width: FloatWindowSize.width, height: FloatWindowSize.height)
    static let bringHerIn = "Bring her look in"

    var body: some View {
        ZStack {
            Color(palette.background)
            RadialGradient(colors: [Color(palette.accentFill).opacity(Palette.stageGlowAlpha), Color(palette.accentFill).opacity(0)],
                           center: UnitPoint(x: 0.5, y: 0.42), startRadius: 4, endRadius: Self.size.height * 0.62)
            her
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .overlay(alignment: .bottom) { words }
        .clipped()
    }

    @ViewBuilder private var her: some View {
        switch figure {
        case .painted(let art, let shape, let frame):
            let canvas = art.manifest.canvas
            let rect = FloatFraming.rect(shape, aspect: canvas.width / max(canvas.height, 1))
            ZStack(alignment: .topLeading) {
                if let old = frame.outgoing { AliveComposite(art: art, frame: old, size: CGFloat(rect.width)) }
                AliveComposite(art: art, frame: frame, size: CGFloat(rect.width)).opacity(frame.incomingOpacity)
            }
            .frame(width: CGFloat(rect.width), height: CGFloat(rect.height), alignment: .topLeading)
            .position(x: CGFloat(rect.x + rect.width / 2 + FloatFraming.offset(stroll, in: rect)),
                      y: CGFloat(rect.y + rect.height / 2 - lift))
        case .parts(let items, let old, let canvas, let opacity):
            let rect = FloatFraming.rect(.body, aspect: canvas.width / max(canvas.height, 1))
            let moved = VRect(x: rect.x + FloatFraming.offset(stroll, in: rect), y: rect.y - lift, width: rect.width,
                              height: rect.height)
            let view = FloatFraming.canvas(canvas, at: moved)
            Canvas { context, size in
                if let old { BodySprites.draw(old, view: view, size: size, in: &context) }
                context.opacity = opacity
                BodySprites.draw(items, view: view, size: size, in: &context)
            }
        case .none(let breath):
            VStack(spacing: 18) {
                Circle()
                    .fill(RadialGradient(colors: [Color(palette.accentFill).opacity(0.9), Color(palette.accentFill).opacity(0.15)],
                                         center: .center, startRadius: 4, endRadius: 80))
                    .frame(width: 150, height: 150)
                    .scaleEffect(breath)
                Text(Self.bringHerIn)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(palette.text))
            }
            .offset(y: -30)
        }
    }

    /// The words lie on the scene's own colour, fading up into her: no box, no bar.
    @ViewBuilder private var words: some View {
        if let bubble {
            line(bubble, lines: 4).modifier(FloatWordsGround(palette: palette))
        } else if let status {
            ZStack {
                if let from = status.from { line(from, lines: 2).opacity(1 - status.mix) }
                line(status.text, lines: 2).opacity(status.mix)
            }
            .modifier(FloatWordsGround(palette: palette))
        }
    }

    private func line(_ text: String, lines: Int) -> some View {
        Text(text)
            .font(.system(size: 21, weight: .semibold, design: .rounded))
            .foregroundStyle(Color(palette.text))
            .multilineTextAlignment(.center)
            .lineLimit(lines)
            .minimumScaleFactor(0.75)
    }
}

private struct FloatWordsGround: ViewModifier {
    let palette: Palette

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 18)
            .padding(.top, 34)
            .padding(.bottom, 16)
            .background {
                LinearGradient(stops: [.init(color: Color(palette.background).opacity(0), location: 0),
                                       .init(color: Color(palette.background).opacity(0.92), location: 0.34),
                                       .init(color: Color(palette.background), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
    }
}
