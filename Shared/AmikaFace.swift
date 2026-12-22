// Amika, drawn in code (decision D-006, docs/V15_DESIGN.md section 8). One file, used by every target: the Watch app,
// the watchOS complication, the iPhone app, the iPhone widgets and the Live Activity.
// What each state looks like and how it moves is decided in AmikaCore (Pet.swift, tested on Linux); this only draws it.
import SwiftUI
import os
#if canImport(UIKit)
import UIKit
#endif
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
            AmikaDrawing(state: state, frame: frame(at: context.date), dimmed: luminanceReduced)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }

    /// Computed outside the ViewBuilder (an assignment there does not compile).
    private func frame(at date: Date) -> PetFrame {
        var frame = still
            ? PetFrame.at(0, state: state, reduceMotion: true)
            : PetFrame.at(date.timeIntervalSinceReferenceDate, state: state, reduceMotion: false)
        // Lite Amika's Kokoro voice: her mouth follows the phonemes instead of flapping (LipSyncClock).
        if !still, state == .talking, let open = LipSyncClock.shared.openness(at: date) { frame.mouthOpen = open }
        return frame
    }
}

/// One still frame of Amika in a 100 x 100 design space, scaled to the frame she is given.
struct AmikaDrawing: View {
    let state: PetState
    let frame: PetFrame
    var dimmed = false
    /// Alive runtime (D-27, Shared/AliveAvatar.swift): eye openness, gaze, vowel mouths and sway. nil = PetFrame only.
    var alive: AliveFrame? = nil

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height) / 100
            let look = PetLook.of(state)
            ZStack {
                // Her shoulders (the collar) breathe and stay; her head turns about the neck and shifts on them
                // (AliveFrame.headRoll, headX, headY: docs/briefs/motion.md).
                collar(s: s)
                    .scaleEffect(frame.scale, anchor: .bottom)
                    .offset(y: frame.bounce * s)
                head(look: look, s: s)
                    .rotationEffect(.degrees(look.headTilt + (alive?.headRoll ?? 0)), anchor: UnitPoint(x: 0.5, y: 0.86))
                    .offset(x: CGFloat(alive?.headX ?? 0) * s, y: CGFloat(alive?.headY ?? 0) * s)
                    .scaleEffect(frame.scale, anchor: .bottom)
                    .offset(y: frame.bounce * s)
                extra(look.extra, s: s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    // MARK: head

    /// Her shoulders: a kimono-style collar, white inner edge, red outer, crossing under the chin.
    @ViewBuilder
    private func collar(s: CGFloat) -> some View {
        ZStack {
            UnitShape { p in
                p.move(to: CGPoint(x: 26, y: 100))
                p.addLine(to: CGPoint(x: 38, y: 84))
                p.addLine(to: CGPoint(x: 62, y: 84))
                p.addLine(to: CGPoint(x: 74, y: 100))
                p.closeSubpath()
            }
            .fill(AmikaColor.collarRed)
            UnitShape { p in
                p.move(to: CGPoint(x: 40, y: 85))
                p.addLine(to: CGPoint(x: 50, y: 100))
                p.addLine(to: CGPoint(x: 60, y: 85))
            }
            .stroke(AmikaColor.collarWhite, style: StrokeStyle(lineWidth: 2.6 * s, lineJoin: .round))
        }
    }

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
            // Light-blue ribbons trailing from the twin-tail ties (her portrait).
            UnitShape { p in
                for side in [CGFloat(-1), 1] {
                    let x: CGFloat = 50 + side * 39
                    p.move(to: CGPoint(x: x, y: 47))
                    p.addQuadCurve(to: CGPoint(x: x + side * 7, y: 74), control: CGPoint(x: x + side * 10, y: 58))
                    p.move(to: CGPoint(x: x + side * 2, y: 47))
                    p.addQuadCurve(to: CGPoint(x: x + side * 2, y: 80), control: CGPoint(x: x - side * 2, y: 64))
                }
            }
            .stroke(AmikaColor.ribbon, style: StrokeStyle(lineWidth: 2.4 * s, lineCap: .round))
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
            // Cherry-blossom ornaments: two on the left of the picture, one on the right (as in her portrait).
            Blossom().fill(AmikaColor.blossom).frame(width: 14 * s, height: 14 * s).position(x: 18 * s, y: 30 * s)
            Blossom().fill(AmikaColor.blossom).frame(width: 10 * s, height: 10 * s).position(x: 12 * s, y: 41 * s)
            Blossom().fill(AmikaColor.blossom).frame(width: 11 * s, height: 11 * s).position(x: 83 * s, y: 30 * s)
            UnitShape { p in
                p.addEllipse(in: CGRect(x: 16.5, y: 28.5, width: 3, height: 3))
                p.addEllipse(in: CGRect(x: 11, y: 40, width: 2.2, height: 2.2))
                p.addEllipse(in: CGRect(x: 81.8, y: 28.8, width: 2.4, height: 2.4))
            }
            .fill(AmikaColor.blossomCenter)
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
                // Alive: a half-closed blink squashes the eye; the gaze moves pupil and shines (thinking looks up).
                let height = Self.eyeHeight(eyes) * CGFloat(max(0.25, min(1, alive?.eyeOpenness ?? 1)))
                let lookUp: CGFloat = alive.map { CGFloat($0.gazeY) * 3.5 } ?? (eyes == .lookUp ? -3 : 0)
                let gazeX: CGFloat = alive.map { CGFloat($0.gazeX) * 2.2 } ?? 0
                ZStack {
                    // Blue iris, dark pupil, and a lash line on top (her portrait's eyes).
                    UnitShape { p in
                        for c in centers {
                            p.addEllipse(in: CGRect(x: c.x - 6, y: c.y - height / 2, width: 12, height: height))
                        }
                    }
                    .fill(AmikaColor.iris)
                    UnitShape { p in
                        for c in centers {
                            p.addEllipse(in: CGRect(x: c.x - 3.2 + gazeX, y: c.y - height / 2 + 1 + lookUp, width: 6.4, height: height * 0.6))
                        }
                    }
                    .fill(AmikaColor.eye)
                    UnitShape { p in
                        for c in centers {
                            p.move(to: CGPoint(x: c.x - 6.5, y: c.y - height / 2 + 4))
                            p.addQuadCurve(to: CGPoint(x: c.x + 6.5, y: c.y - height / 2 + 4), control: CGPoint(x: c.x, y: c.y - height / 2 - 3))
                        }
                    }
                    .stroke(AmikaColor.eye, style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round))
                    // Shines: big upper, small lower. Moved up when she looks up.
                    UnitShape { p in
                        for c in centers {
                            p.addEllipse(in: CGRect(x: c.x - 4 + gazeX, y: c.y - height / 2 + 2.5 + lookUp, width: 5, height: 5))
                            p.addEllipse(in: CGRect(x: c.x + 1 + gazeX, y: c.y + height / 2 - 4.5 + lookUp, width: 2, height: 2))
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
        case .wide: 17
        case .focused: 9
        case .droopy: 12
        default: 15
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
            // Alive lip-sync: the vowel sets the mouth's width, her voice's loudness its height (AmikaCore DrawnMouth).
            let rect = DrawnMouth.openRect(vowel: alive?.mouth, openness: frame.mouthOpen)
            UnitShape { p in p.addEllipse(in: rect) }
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
                    // Each "z" is a stroked path, not Text: Apple's accessibility audit measured Text letters for
                    // contrast and Dynamic Type even inside the face's single accessibility element and with
                    // accessibilityHidden (CI runs 47009983251 and 47040633621, Home). The face's label says she is asleep.
                    let h = 0.62 * CGFloat(9 + 4 * i)
                    let w = 0.6 * h
                    let cx = CGFloat(78 + 7 * i)
                    let cy = CGFloat(30 - 9 * i)
                    UnitShape { p in
                        p.move(to: CGPoint(x: cx - w / 2, y: cy - h / 2))
                        p.addLine(to: CGPoint(x: cx + w / 2, y: cy - h / 2))
                        p.addLine(to: CGPoint(x: cx - w / 2, y: cy + h / 2))
                        p.addLine(to: CGPoint(x: cx + w / 2, y: cy + h / 2))
                    }
                    .stroke(AmikaColor.sparkle.opacity(i <= frame.step ? 0.95 : 0.3),
                            style: StrokeStyle(lineWidth: CGFloat(1.4 + 0.5 * Double(i)) * s, lineCap: .round, lineJoin: .round))
                }
            }
            .accessibilityHidden(true)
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
        case .softGlow:
            // Wake-word listening: a faint, slowly pulsing halo by each ear (active listening is the bright earGlow).
            UnitShape { p in
                p.addEllipse(in: CGRect(x: 0, y: 50, width: 9, height: 16))
                p.addEllipse(in: CGRect(x: 91, y: 50, width: 9, height: 16))
            }
            .fill(AmikaColor.glow.opacity(0.18 + 6 * (frame.scale - 1)))
            .blur(radius: 2 * s)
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

/// A five-petal cherry blossom filling its rect.
struct Blossom: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        for i in 0..<5 {
            let a = (Double(i) * 72 - 90) * .pi / 180
            let petal = CGPoint(x: c.x + CGFloat(cos(a)) * r * 0.55, y: c.y + CGFloat(sin(a)) * r * 0.55)
            p.addEllipse(in: CGRect(x: petal.x - r * 0.45, y: petal.y - r * 0.45, width: r * 0.9, height: r * 0.9))
        }
        return p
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
    static let tie = Color(amikaHex: PetPalette.ribbon)
    static let iris = Color(amikaHex: PetPalette.iris)
    static let blossom = Color(amikaHex: PetPalette.blossom)
    static let blossomCenter = Color(amikaHex: PetPalette.blossomCenter)
    static let ribbon = Color(amikaHex: PetPalette.ribbon)
    static let collarRed = Color(amikaHex: PetPalette.collarRed)
    static let collarWhite = Color(amikaHex: PetPalette.collarWhite)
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

/// The Watch home's (and iPhone Home's) Amika: the alive layered art when its manifest is present (D-27), else the private PNG set (git-ignored AmikaWatch/PrivateAssets.xcassets, D-009: amika_idle,
/// _listening, _thinking, _talking, _happy, _alert, _blink) when it has the art for this state, otherwise the
/// code-drawn AmikaFace. CI has no catalog, so CI tests the fallback. Same accessibility either way.
struct AmikaAvatar: View {
    let state: PetState
    var size: CGFloat = 120

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if let art = AliveArtLibrary.shared.art {
            // Alive (D-27): the layered private art (downloaded from the PC, else bundled), blinking, breathing and
            // lip-syncing.
            AliveSpritePlayer(state: state, size: size, art: art)
        } else if let first = state.pngAsset, AmikaArt.has(first) {
            // 20 fps so the 120 ms blink and 300 ms flap land on frames (AmikaCore PetState.pngFrame); paused with the
            // wrist down, in Always On, Reduce Motion, and Low Power while she is quiet (WatchAlive.fixedRateInterval).
            let interval = AliveEnvironment.fixedRateInterval(
                0.05, conditions: AliveEnvironment.conditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced),
                scenePhase: scenePhase)
            let still = interval == nil
            TimelineView(.animation(minimumInterval: interval ?? 1, paused: still)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                let name = state.pngFrame(elapsed: t, reduceMotion: still) ?? first
                let frame = PetFrame.at(t, state: state, reduceMotion: still)
                Image(AmikaArt.has(name) ? name : first)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(frame.scale)
                    .offset(y: frame.bounce * size / 100)
            }
            .frame(width: size, height: size)
            .accessibilityElement()
            .accessibilityLabel(state.spokenLabel)
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("amikaFace")
        } else {
            // No private art (CI, a fresh checkout): the drawn face, alive.
            AliveFace(state: state, size: size)
        }
    }
}

enum AmikaArt {
    /// What the catalog was found to hold, by name: the catalog never changes while the app runs, and the PNG avatar
    /// asks up to 20 times a second (swiftui-pro round 1; each ask was an asset-catalog lookup on main).
    private static let known = OSAllocatedUnfairLock(initialState: [String: Bool]())

    /// True when the app's asset catalog has this image (none ship yet: generated art comes from another session).
    static func has(_ name: String) -> Bool {
        #if canImport(UIKit)
        if let found = known.withLock({ $0[name] }) { return found }
        let found = UIImage(named: name) != nil
        known.withLock { $0[name] = found }
        return found
        #else
        return false
        #endif
    }
}
