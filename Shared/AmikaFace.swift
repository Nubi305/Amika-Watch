// Amika, drawn in code (decision D-006, docs/V15_DESIGN.md section 8). One file, used by every target: the Watch app,
// the watchOS complication, the iPhone app, the iPhone widgets and the Live Activity.
// What each state looks like and how it moves is decided in AmikaCore (Pet.swift, tested on Linux); this only draws it.
import SwiftUI
import WidgetKit
import AmikaCore

/// Amika's face. `animated: false` for widgets and complications (WidgetKit draws still frames).
struct AmikaFace: View {
    let state: PetState
    var size: CGFloat = 120
    var animated: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced

    private var still: Bool { !animated || reduceMotion || luminanceReduced || state == .sleeping }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { context in
            let frame = still
                ? PetFrame.at(0, state: state, reduceMotion: true)
                : PetFrame.at(context.date.timeIntervalSinceReferenceDate, state: state, reduceMotion: false)
            AmikaDrawing(state: state, frame: frame, dimmed: luminanceReduced)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }
}

/// One still frame of Amika in a 100 x 100 design space, scaled to the frame she is given.
struct AmikaDrawing: View {
    let state: PetState
    let frame: PetFrame
    var dimmed = false

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height) / 100
            let look = PetLook.of(state)
            ZStack {
                head(look: look, s: s)
                    .rotationEffect(.degrees(look.headTilt), anchor: UnitPoint(x: 0.5, y: 0.9))
                    .scaleEffect(frame.scale, anchor: .bottom)
                    .offset(y: frame.bounce * s)
                extra(look.extra, s: s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    // MARK: head

    @ViewBuilder
    private func head(look: PetLook, s: CGFloat) -> some View {
        let hair = AmikaColor.hair
        ZStack {
            // Back hair and the two short twin tails: her silhouette, readable even as a single colour.
            UnitShape { p in
                p.addEllipse(in: CGRect(x: 8, y: 12, width: 84, height: 78))
                p.addEllipse(in: CGRect(x: 1, y: 46, width: 20, height: 40))
                p.addEllipse(in: CGRect(x: 79, y: 46, width: 20, height: 40))
            }
            .fill(hair)
            .widgetAccentable()
            // Hair ties.
            UnitShape { p in
                p.addEllipse(in: CGRect(x: 7, y: 44, width: 8, height: 6))
                p.addEllipse(in: CGRect(x: 85, y: 44, width: 8, height: 6))
            }
            .fill(AmikaColor.tie)
            // Face.
            UnitShape { p in p.addEllipse(in: CGRect(x: 19, y: 28, width: 62, height: 60)) }
                .fill(AmikaColor.skin.opacity(dimmed ? 0.8 : 1))
            // Bangs: a soft zigzag fringe.
            UnitShape { p in
                p.move(to: CGPoint(x: 16, y: 54))
                p.addCurve(to: CGPoint(x: 50, y: 14), control1: CGPoint(x: 14, y: 30), control2: CGPoint(x: 30, y: 14))
                p.addCurve(to: CGPoint(x: 84, y: 54), control1: CGPoint(x: 70, y: 14), control2: CGPoint(x: 86, y: 30))
                for (x, y) in [(76, 40), (69, 48), (60, 35), (50, 45), (41, 35), (32, 48), (25, 40), (16, 54)] {
                    p.addLine(to: CGPoint(x: x, y: y))
                }
                p.closeSubpath()
            }
            .fill(hair)
            .widgetAccentable()
            // Shine on the hair.
            UnitShape { p in
                p.move(to: CGPoint(x: 30, y: 26))
                p.addQuadCurve(to: CGPoint(x: 46, y: 19), control: CGPoint(x: 36, y: 20))
            }
            .stroke(Color.white.opacity(0.55), style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round))
            // Ahoge: the single hair that sticks up.
            UnitShape { p in
                p.move(to: CGPoint(x: 50, y: 16))
                p.addQuadCurve(to: CGPoint(x: 60, y: 4), control: CGPoint(x: 48, y: 6))
            }
            .stroke(hair, style: StrokeStyle(lineWidth: 3 * s, lineCap: .round))
            if look.blush {
                UnitShape { p in
                    p.addEllipse(in: CGRect(x: 25, y: 68, width: 10, height: 5))
                    p.addEllipse(in: CGRect(x: 65, y: 68, width: 10, height: 5))
                }
                .fill(AmikaColor.blush.opacity(0.75))
            }
            eyes(look.eyes, s: s)
            mouth(look.mouth, s: s)
        }
    }

    @ViewBuilder
    private func eyes(_ eyes: PetEyes, s: CGFloat) -> some View {
        let line = StrokeStyle(lineWidth: 2.6 * s, lineCap: .round)
        let centers = [CGPoint(x: 38, y: 60), CGPoint(x: 62, y: 60)]
        if frame.blinking {
            UnitShape { p in
                for c in centers {
                    p.move(to: CGPoint(x: c.x - 5, y: c.y))
                    p.addLine(to: CGPoint(x: c.x + 5, y: c.y))
                }
            }
            .stroke(AmikaColor.eye, style: line)
        } else {
            switch eyes {
            case .closed:
                UnitShape { p in
                    for c in centers {
                        p.move(to: CGPoint(x: c.x - 5, y: c.y))
                        p.addQuadCurve(to: CGPoint(x: c.x + 5, y: c.y), control: CGPoint(x: c.x, y: c.y + 5))
                    }
                }
                .stroke(AmikaColor.eye, style: line)
            case .happyArcs:
                UnitShape { p in
                    for c in centers {
                        p.move(to: CGPoint(x: c.x - 5, y: c.y + 2))
                        p.addQuadCurve(to: CGPoint(x: c.x + 5, y: c.y + 2), control: CGPoint(x: c.x, y: c.y - 6))
                    }
                }
                .stroke(AmikaColor.eye, style: line)
            default:
                let height = Self.eyeHeight(eyes)
                let lookUp: CGFloat = eyes == .lookUp ? -3 : 0
                ZStack {
                    UnitShape { p in
                        for c in centers {
                            p.addEllipse(in: CGRect(x: c.x - 5, y: c.y - height / 2, width: 10, height: height))
                        }
                    }
                    .fill(AmikaColor.eye)
                    // Shines: big upper, small lower. Moved up when she looks up.
                    UnitShape { p in
                        for c in centers {
                            p.addEllipse(in: CGRect(x: c.x - 3.5, y: c.y - height / 2 + 1.5 + lookUp, width: 4, height: 4))
                            p.addEllipse(in: CGRect(x: c.x + 1, y: c.y + height / 2 - 4.5 + lookUp, width: 2, height: 2))
                        }
                    }
                    .fill(AmikaColor.eyeShine)
                    if eyes == .focused || eyes == .droopy {
                        // Brows: determined (inward down) when focused, worried (outward down) when sad.
                        UnitShape { p in
                            let inner: CGFloat = eyes == .focused ? 4 : -2
                            p.move(to: CGPoint(x: 32, y: 50 - inner / 2))
                            p.addLine(to: CGPoint(x: 44, y: 50 + inner / 2))
                            p.move(to: CGPoint(x: 68, y: 50 - inner / 2))
                            p.addLine(to: CGPoint(x: 56, y: 50 + inner / 2))
                        }
                        .stroke(AmikaColor.hairShade, style: StrokeStyle(lineWidth: 2 * s, lineCap: .round))
                    }
                }
            }
        }
    }

    private static func eyeHeight(_ eyes: PetEyes) -> CGFloat {
        switch eyes {
        case .wide: 15
        case .focused: 8
        case .droopy: 10
        default: 13
        }
    }

    @ViewBuilder
    private func mouth(_ mouth: PetMouth, s: CGFloat) -> some View {
        let line = StrokeStyle(lineWidth: 2.2 * s, lineCap: .round)
        switch mouth {
        case .smile:
            UnitShape { p in
                p.move(to: CGPoint(x: 45, y: 74))
                p.addQuadCurve(to: CGPoint(x: 55, y: 74), control: CGPoint(x: 50, y: 79))
            }
            .stroke(AmikaColor.mouth, style: line)
        case .bigSmile:
            UnitShape { p in
                p.move(to: CGPoint(x: 43, y: 73))
                p.addQuadCurve(to: CGPoint(x: 57, y: 73), control: CGPoint(x: 50, y: 84))
                p.closeSubpath()
            }
            .fill(AmikaColor.mouth)
        case .open:
            let open = max(0.15, frame.mouthOpen)
            UnitShape { p in p.addEllipse(in: CGRect(x: 45.5, y: 75 - 4 * open, width: 9, height: 8 * open)) }
                .fill(AmikaColor.mouth)
        case .flat:
            UnitShape { p in
                p.move(to: CGPoint(x: 46, y: 75))
                p.addLine(to: CGPoint(x: 54, y: 75))
            }
            .stroke(AmikaColor.mouth, style: line)
        case .frown:
            UnitShape { p in
                p.move(to: CGPoint(x: 45, y: 77))
                p.addQuadCurve(to: CGPoint(x: 55, y: 77), control: CGPoint(x: 50, y: 72))
            }
            .stroke(AmikaColor.mouth, style: line)
        case .small:
            UnitShape { p in p.addEllipse(in: CGRect(x: 48, y: 73.5, width: 4, height: 3.5)) }
                .fill(AmikaColor.mouth)
        }
    }

    // MARK: extras

    @ViewBuilder
    private func extra(_ extra: PetExtra, s: CGFloat) -> some View {
        switch extra {
        case .none:
            EmptyView()
        case .zzz:
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Text("z")
                        .font(.system(size: CGFloat(9 + 4 * i) * s, weight: .heavy, design: .rounded))
                        .foregroundStyle(AmikaColor.sparkle.opacity(i <= frame.step ? 0.95 : 0.3))
                        .position(x: CGFloat(78 + 7 * i) * s, y: CGFloat(30 - 9 * i) * s)
                }
            }
        case .gear:
            Image(systemName: "gearshape.fill")
                .font(.system(size: 20 * s, weight: .bold))
                .foregroundStyle(AmikaColor.gear)
                .rotationEffect(.degrees(frame.gearAngle))
                .position(x: 86 * s, y: 16 * s)
        case .raisedHand:
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 20 * s))
                .foregroundStyle(AmikaColor.skin, AmikaColor.hairShade)
                .rotationEffect(.degrees(frame.bounce * 3))
                .position(x: 88 * s, y: 24 * s + frame.bounce * s)
        case .sparkle:
            ZStack {
                ForEach(Array([(12.0, 18.0, 12.0), (88.0, 14.0, 16.0), (90.0, 40.0, 9.0)].enumerated()), id: \.offset) { i, spot in
                    Image(systemName: "sparkle")
                        .font(.system(size: spot.2 * s, weight: .bold))
                        .foregroundStyle(i % 2 == 0 ? AmikaColor.sparkle : AmikaColor.gear)
                        .opacity(i == frame.step ? 1 : 0.7)
                        .position(x: spot.0 * s, y: spot.1 * s)
                }
            }
        case .earGlow:
            UnitShape { p in
                for side in [CGFloat(-1), 1] {
                    let x: CGFloat = 50 + side * 47
                    p.move(to: CGPoint(x: x, y: 52))
                    p.addQuadCurve(to: CGPoint(x: x, y: 68), control: CGPoint(x: x + side * 5, y: 60))
                    p.move(to: CGPoint(x: x + side * 3, y: 48))
                    p.addQuadCurve(to: CGPoint(x: x + side * 3, y: 72), control: CGPoint(x: x + side * 10, y: 60))
                }
            }
            .stroke(AmikaColor.glow.opacity(frame.step == 1 ? 1 : 0.75), style: StrokeStyle(lineWidth: 2.4 * s, lineCap: .round))
            .shadow(color: AmikaColor.glow, radius: 3 * s)
        case .dots:
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(AmikaColor.sparkle.opacity(i <= frame.step ? 1 : 0.3))
                        .frame(width: 6 * s, height: 6 * s)
                        .position(x: CGFloat(72 + 9 * i) * s, y: CGFloat(12 - 2 * i) * s)
                }
            }
        case .soundWaves:
            UnitShape { p in
                p.move(to: CGPoint(x: 62, y: 70))
                p.addQuadCurve(to: CGPoint(x: 62, y: 80), control: CGPoint(x: 66, y: 75))
                p.move(to: CGPoint(x: 66, y: 67))
                p.addQuadCurve(to: CGPoint(x: 66, y: 83), control: CGPoint(x: 72, y: 75))
            }
            .stroke(AmikaColor.pink.opacity(0.4 + 0.6 * frame.mouthOpen), style: StrokeStyle(lineWidth: 2 * s, lineCap: .round))
        }
    }
}

/// A shape drawn in a 100 x 100 space and scaled to its rect.
struct UnitShape: Shape {
    let build: @Sendable (inout Path) -> Void

    init(_ build: @escaping @Sendable (inout Path) -> Void) {
        self.build = build
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var p = Path()
        build(&p)
        let scale = min(rect.width, rect.height) / 100
        let dx = rect.minX + (rect.width - 100 * scale) / 2
        let dy = rect.minY + (rect.height - 100 * scale) / 2
        return p.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: dx, ty: dy))
    }
}

/// Amika's palette (spec 19.1 pink plus her own tones), from AmikaCore PetPalette.
enum AmikaColor {
    static let pink = Color(amikaHex: PetPalette.pink)
    static let hair = Color(amikaHex: PetPalette.hair)
    static let hairShade = Color(amikaHex: PetPalette.hairShade)
    static let skin = Color(amikaHex: PetPalette.skin)
    static let eye = Color(amikaHex: PetPalette.eye)
    static let eyeShine = Color(amikaHex: PetPalette.eyeShine)
    static let blush = Color(amikaHex: PetPalette.blush)
    static let glow = Color(amikaHex: PetPalette.accentGlow)
    static let gear = Color(amikaHex: PetPalette.gear)
    static let sparkle = Color(amikaHex: PetPalette.sparkle)
    static let mouth = Color(amikaHex: "#B23A6E")
    static let tie = Color(amikaHex: "#FFFFFF")
}

extension Color {
    /// "#RRGGBB". Named apart from the Watch's own `Color(hex:)` so both can live in one target.
    init(amikaHex hex: String) {
        let value = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}

/// Every state side by side: for the screenshot UI tests (brief must 2) and SwiftUI previews.
struct AmikaPetGallery: View {
    var size: CGFloat = 60

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: size + 8))], spacing: 8) {
            ForEach(PetState.allCases, id: \.self) { state in
                VStack(spacing: 2) {
                    AmikaFace(state: state, size: size, animated: false)
                    Text(state.rawValue).font(.system(size: 10, design: .rounded)).foregroundStyle(.secondary)
                }
            }
        }
    }
}

#Preview("All states") {
    AmikaPetGallery().padding().background(.black)
}
