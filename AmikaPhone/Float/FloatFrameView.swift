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
    /// Nothing the window can draw: a light that breathes, not a character. `words` say why.
    case light(breath: Double, words: String)

    /// The look's name, for the tests.
    var name: String {
        switch self {
        case .painted(_, let shape, _): shape == .body ? "painted body" : "art pack"
        case .parts: "art pack body"
        case .light: "not imported"
        }
    }
}

/// Her look in the window: HerLookSource decides it (docs/briefs/one-look.md), as for Home. This only picks which of
/// that look's pictures fills the window, by Home's own switch (FullBodySwitch) and in Home's order (AliveBodyView with
/// it on, AmikaAvatar with it off).
@MainActor
enum FloatLook {
    static var fullBody: Bool {
        UserDefaults.standard.object(forKey: FullBodySwitch.key) as? Bool ?? FullBodySwitch.defaultOn
    }

    /// The set shown, and how; nil: her light.
    static func art(_ now: HerLookNow, fullBody: Bool) -> (set: AliveArtSet, shape: FloatFraming.Shape)? {
        guard now.look == .artPack else { return nil }
        if fullBody, let whole = now.wholeBody { return (whole, .body) }
        if let bust = now.bust { return (bust, .bust) }
        return now.wholeBody.map { ($0, .body) }
    }

    /// The figure for one frame of her life layer.
    static func figure(_ now: HerLookNow, fullBody: Bool, frame: AliveFrame) -> FloatFigure {
        guard let (set, shape) = art(now, fullBody: fullBody) else {
            // Her 3D model is in the app but no picture of her is: never ask for what they already brought.
            let has3D = HerLookSource.now(on: .home).look == .model3D
            return .light(breath: frame.scale, words: has3D ? FloatLookText.only3D : HerLookText.bringIn)
        }
        // Her body in parts when Home shows her whole; a part that will not load shows her bust.
        if fullBody, shape == .bust, let canvas = set.manifest.body?.canvasRect(.threeQuarter),
           let items = BodySprites.resolve(art: set, frame: frame) {
            let old = frame.outgoing.flatMap { BodySprites.resolve(art: set, frame: $0, ownsClipCache: false) }
            return .parts(items, old: old, canvas: canvas, opacity: frame.incomingOpacity)
        }
        return .painted(set, shape: shape, frame: frame)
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
        case .light(let breath, let words):
            VStack(spacing: 18) {
                Circle()
                    .fill(RadialGradient(colors: [Color(palette.accentFill).opacity(0.9), Color(palette.accentFill).opacity(0.15)],
                                         center: .center, startRadius: 4, endRadius: 80))
                    .frame(width: 150, height: 150)
                    .scaleEffect(breath)
                Text(words)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color(palette.text))
            }
            .padding(.horizontal, 18)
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
