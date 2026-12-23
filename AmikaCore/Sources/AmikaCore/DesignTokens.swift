import Foundation

// Amika's design system as plain values (spec 19.1, 16.9; docs/DESIGN.md). No UI framework here, so every colour
// pair, size and timing is tested on Linux. Shared/AmikaDesign.swift turns these into SwiftUI.

/// An sRGB colour, "#RRGGBB".
public struct RGB: Sendable, Equatable, Hashable, CustomStringConvertible {
    public let r: Double, g: Double, b: Double

    public init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    /// "#RRGGBB" or "RRGGBB". Anything else is a programming error, so it traps in tests rather than drawing black.
    public init(_ hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        precondition(digits.count == 6, "RGB needs #RRGGBB, got \(hex)")
        let value = Int(digits, radix: 16)!
        self.init(r: Double((value >> 16) & 0xFF) / 255, g: Double((value >> 8) & 0xFF) / 255, b: Double(value & 0xFF) / 255)
    }

    public var hex: String {
        func byte(_ v: Double) -> String {
            let s = String(Int((max(0, min(1, v)) * 255).rounded()), radix: 16, uppercase: true)
            return s.count == 1 ? "0" + s : s
        }
        return "#" + byte(r) + byte(g) + byte(b)
    }

    public var description: String { hex }

    /// WCAG 2.x relative luminance.
    public var luminance: Double {
        func channel(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    /// This colour at `alpha` laid over `background` (how a tinted chip or card really looks).
    public func over(_ background: RGB, alpha: Double) -> RGB {
        RGB(r: r * alpha + background.r * (1 - alpha), g: g * alpha + background.g * (1 - alpha),
            b: b * alpha + background.b * (1 - alpha))
    }
}

public enum Contrast {
    /// WCAG contrast ratio, 1...21.
    public static func ratio(_ a: RGB, _ b: RGB) -> Double {
        let (hi, lo) = a.luminance >= b.luminance ? (a.luminance, b.luminance) : (b.luminance, a.luminance)
        return (hi + 0.05) / (lo + 0.05)
    }

    /// WCAG AA: 4.5:1 for body text, 3:1 for large text (>= 18 pt, or >= 14 pt bold) and for icons/controls.
    public static func passesAA(_ text: RGB, on background: RGB, large: Bool = false) -> Bool {
        ratio(text, background) >= (large ? 3.0 : 4.5)
    }
}

/// The three looks the user can pick on iPhone (steal list #38). The Watch is always the black Watch palette.
public enum AmikaTheme: String, Sendable, CaseIterable, Codable {
    /// Amika Pink (default): follows the system light/dark setting, with blush-tinted surfaces.
    case pink
    /// Always dark, neutral surfaces.
    case dark
    /// Always light, neutral surfaces.
    case light

    public var title: String {
        switch self {
        case .pink: "Amika Pink"
        case .dark: "Dark"
        case .light: "Light"
        }
    }

    /// nil = follow the system.
    public var forcedScheme: Scheme? {
        switch self {
        case .pink: nil
        case .dark: .dark
        case .light: .light
        }
    }
}

public enum Scheme: String, Sendable, CaseIterable { case light, dark }

/// One palette: where things sit (backgrounds), what is drawn on them (text), and the brand fills.
public struct Palette: Sendable, Equatable {
    /// Screen background.
    public let background: RGB
    /// Cards and grouped rows, on the background.
    public let surface: RGB
    /// Primary text.
    public let text: RGB
    /// Secondary text (timestamps, snippets, captions).
    public let textSecondary: RGB
    /// Amika pink used AS TEXT (links, names, tinted labels). Readable on every background here.
    public let accentText: RGB
    /// Amika pink used as a FILL (Talk button, tab tint, badges). Text on it uses `onAccent`.
    public let accentFill: RGB
    /// Text and symbols drawn on `accentFill`.
    public let onAccent: RGB
    /// NEEDS REPLY / errors, as text.
    public let danger: RGB
    /// WAITING, as text.
    public let warning: RGB
    /// DONE / all clear / connected, as text.
    public let success: RGB
    /// How strongly a status colour (or Amika pink) tints a chip, bubble or wash behind text.
    public let chipTintAlpha: Double
    /// Watch: solid status pills (spec 19.1's red/yellow/green fills, dark text). iPhone: tinted chips, status-coloured text.
    public let solidChips: Bool

    /// The text colours, by name (docs/DESIGN.md).
    public var textColors: [(name: String, color: RGB)] {
        [("text", text), ("textSecondary", textSecondary), ("accentText", accentText),
         ("danger", danger), ("warning", warning), ("success", success)]
    }

    /// Every text-on-background pair the components draw (Shared/AmikaComponents.swift), for the contrast proof.
    public var contrastPairs: [(name: String, text: RGB, background: RGB)] {
        var pairs: [(String, RGB, RGB)] = []
        let grounds = [("background", background), ("surface", surface)]
        for (groundName, ground) in grounds {
            for (textName, color) in textColors { pairs.append(("\(textName) on \(groundName)", color, ground)) }
            // Amika's chat bubble, the accent wash: primary and accent text on pink-tinted ground.
            let wash = accentFill.over(ground, alpha: chipTintAlpha)
            pairs.append(("text on accent wash over \(groundName)", text, wash))
            pairs.append(("accentText on accent wash over \(groundName)", accentText, wash))
            pairs.append(("textSecondary on accent wash over \(groundName)", textSecondary, wash))  // bubble time
            // The stage's fallback caption, at the glow's strongest (centre); the Watch stage sits on the background,
            // the iPhone's on a card, so both grounds.
            let glow = accentFill.over(ground, alpha: Palette.stageGlowAlpha)
            pairs.append(("textSecondary on stage glow over \(groundName)", textSecondary, glow))
            for (statusName, status) in [("danger", danger), ("warning", warning), ("success", success)] {
                if solidChips {
                    pairs.append(("onAccent on solid \(statusName) chip", onAccent, status))
                } else {
                    pairs.append(("\(statusName) on its chip over \(groundName)", status, status.over(ground, alpha: chipTintAlpha)))
                }
            }
        }
        pairs.append(("onAccent on accentFill", onAccent, accentFill))
        // StatusChip's .neutral and .accent tones are always tinted (never solid), on cards.
        for (toneName, tone) in [("textSecondary", textSecondary), ("accentText", accentText)] {
            pairs.append(("\(toneName) on its chip over surface", tone, tone.over(surface, alpha: chipTintAlpha)))
        }
        return pairs
    }

    /// The stage's pink glow at its centre (Shared/AmikaComponents.swift Stage draws at most this).
    public static let stageGlowAlpha = 0.30
    /// Her light on the iPhone's Home reaches this share of her height from her middle.
    public static let glowReach = 0.62
    /// How far her light reaches, `size` tall as she is. Its own square is twice this wide, so it ends where it has faded
    /// to nothing: in her narrow figure's frame it was a pink box with hard sides (Stability 50974316515).
    public static func glowRadius(size: Double) -> Double { max(1, size * glowReach) }
    /// Where the light starts to fade, from its middle.
    public static let glowStart = 4.0
    /// The light's strength (0 to `stageGlowAlpha`) `distance` from its middle: a straight fade, as RadialGradient draws it.
    public static func glowAlpha(at distance: Double, radius: Double) -> Double {
        guard radius > glowStart else { return 0 }
        return stageGlowAlpha * min(1, max(0, (radius - distance) / (radius - glowStart)))
    }
}

/// The brand, spec 19.1.
public enum Brand {
    /// Amika pink, the fill and accent everywhere.
    public static let pink = RGB("#FF6FAE")
    /// Deep rose: Amika pink readable as text on light backgrounds (#FF6FAE on white is 2.58:1 by WCAG; the CI audit's rendered
    /// measure said 2.4:1).
    public static let rose = RGB("#B3125A")
    /// Watch statuses (spec 19.1).
    public static let red = RGB("#FF453A")
    public static let yellow = RGB("#FFD60A")
    public static let green = RGB("#30D158")
    public static let gray = RGB("#8E8E93")
}

public enum AmikaPalette {
    /// Watch: pure black for OLED and Always On (spec 19.1), white time, gray secondary.
    public static let watch = Palette(
        background: RGB("#000000"), surface: RGB("#1C1C1E"),
        // Not spec 19.1's #8E8E93: that grey fails AA on the pink wash and stage glow (3.1-4.1:1, tested).
        text: RGB("#FFFFFF"), textSecondary: RGB("#AEAEB2"),
        accentText: Brand.pink, accentFill: Brand.pink, onAccent: RGB("#1A0710"),
        danger: Brand.red, warning: Brand.yellow, success: Brand.green, chipTintAlpha: 0.22, solidChips: true)

    /// iPhone, by theme and the scheme in effect.
    public static func phone(_ theme: AmikaTheme, _ scheme: Scheme) -> Palette {
        let effective = theme.forcedScheme ?? scheme
        let blush = theme == .pink
        switch effective {
        case .light:
            return Palette(
                background: blush ? RGB("#FFF4F8") : RGB("#F2F2F7"),
                surface: RGB("#FFFFFF"),
                text: RGB("#1C1C1E"), textSecondary: RGB("#58585D"),
                accentText: Brand.rose, accentFill: Brand.pink, onAccent: RGB("#1A0710"),
                danger: RGB("#B0121A"), warning: RGB("#8A5300"), success: RGB("#146C2E"), chipTintAlpha: 0.12,
                solidChips: false)
        case .dark:
            return Palette(
                background: blush ? RGB("#12080D") : RGB("#000000"),
                surface: blush ? RGB("#24141C") : RGB("#1C1C1E"),
                text: RGB("#FFFFFF"), textSecondary: RGB("#AEAEB2"),
                accentText: Brand.pink, accentFill: Brand.pink, onAccent: RGB("#1A0710"),
                danger: RGB("#FF6961"), warning: Brand.yellow, success: Brand.green, chipTintAlpha: 0.16,
                solidChips: false)
        }
    }

    /// Every palette the apps can show, named, for the contrast proof.
    public static var all: [(name: String, palette: Palette)] {
        [("watch", watch)] + AmikaTheme.allCases.flatMap { theme in
            Scheme.allCases.map { ("phone \(theme.rawValue) \($0.rawValue)", phone(theme, $0)) }
        }
    }
}

/// A text style: spec 19.1 sizes, SF Rounded, scaled with Dynamic Type relative to `relativeTo`.
public struct TypeToken: Sendable, Equatable {
    public enum Weight: String, Sendable { case regular, medium, semibold, bold, heavy }
    /// The Dynamic Type style it scales with (names match SwiftUI's Font.TextStyle).
    public enum TextStyle: String, Sendable {
        case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2
    }

    public let size: Double
    public let weight: Weight
    public let relativeTo: TextStyle

    /// Large text for WCAG: 18 pt, or 14 pt bold.
    public var isLarge: Bool { size >= 18 || (size >= 14 && (weight == .bold || weight == .heavy)) }
}

public enum AmikaType {
    // Watch, spec 19.1.
    public static let watchTime = TypeToken(size: 48, weight: .bold, relativeTo: .largeTitle)
    /// Home's time, one line beside the date above her face: 48 pt pushed her chin off the 40 mm Watch's first
    /// screen (art-proof run 46999081091), and the system clock is already in the corner.
    public static let watchHomeTime = TypeToken(size: 28, weight: .bold, relativeTo: .title2)
    public static let watchTitle = TypeToken(size: 17, weight: .semibold, relativeTo: .headline)
    public static let watchAmika = TypeToken(size: 14, weight: .regular, relativeTo: .body)
    public static let watchDigestName = TypeToken(size: 15, weight: .semibold, relativeTo: .headline)
    public static let watchSnippet = TypeToken(size: 13, weight: .regular, relativeTo: .footnote)
    public static let watchCaption = TypeToken(size: 12, weight: .medium, relativeTo: .caption2)
    // iPhone, spec 19.1: time 36, body 17.
    public static let phoneTime = TypeToken(size: 36, weight: .bold, relativeTo: .largeTitle)
    public static let phoneTitle = TypeToken(size: 28, weight: .bold, relativeTo: .title)
    public static let phoneHeadline = TypeToken(size: 17, weight: .semibold, relativeTo: .headline)
    public static let phoneBody = TypeToken(size: 17, weight: .regular, relativeTo: .body)
    public static let phoneCallout = TypeToken(size: 15, weight: .regular, relativeTo: .subheadline)
    public static let phoneCaption = TypeToken(size: 13, weight: .medium, relativeTo: .footnote)
    public static let chip = TypeToken(size: 12, weight: .bold, relativeTo: .caption)
}

/// Spacing on a 4 pt grid. Watch: 8 pt padding, 12 pt between sections (spec 19.1).
public enum AmikaSpacing {
    public static let xxs: Double = 2
    public static let xs: Double = 4
    public static let s: Double = 8
    public static let m: Double = 12
    public static let l: Double = 16
    public static let xl: Double = 24
    public static let xxl: Double = 32
    public static let watchPadding: Double = 8
    public static let watchSection: Double = 12
    public static let phonePadding: Double = 20
    /// Apple HIG minimum control size on iPhone and Watch, and spec 19.1.
    public static let minTap: Double = 44
    /// The Watch's main action (Talk) is bigger than the minimum: spec 4.1 "'Tap to Talk' button (big, 60pt)".
    public static let watchPrimaryTap: Double = 60
}

/// Corner radii (continuous corners in SwiftUI).
public enum AmikaRadius {
    public static let chip: Double = 8
    public static let watchCard: Double = 16
    public static let card: Double = 22
    public static let bubble: Double = 20
    public static let stage: Double = 34
}

/// Motion (spec 19.1). Under Reduce Motion every looping animation stops and transitions become fades or nothing.
public struct MotionToken: Sendable, Equatable {
    public enum Curve: String, Sendable { case easeInOut, spring, linear }
    public let duration: Double
    public let curve: Curve
    public let repeats: Bool

    /// What to actually run: nil means "don't animate" (Reduce Motion on, or a loop while dimmed).
    public func resolved(reduceMotion: Bool) -> MotionToken? {
        if reduceMotion { return repeats ? nil : MotionToken(duration: min(duration, 0.2), curve: .linear, repeats: false) }
        return self
    }
}

public enum AmikaMotion {
    /// Breathing: scale 1.0 -> 1.03 over 2 s, easeInOut, repeat (spec 19.1).
    public static let breathe = MotionToken(duration: 2.0, curve: .easeInOut, repeats: true)
    public static let breatheScale: Double = 1.03
    /// Blink: 100 ms every 4 s.
    public static let blink = MotionToken(duration: 0.1, curve: .linear, repeats: true)
    public static let blinkEvery: Double = 4
    /// Talking: swap mouth frames every 300 ms.
    public static let talkSwap = MotionToken(duration: 0.3, curve: .linear, repeats: true)
    /// Skeleton shimmer.
    public static let shimmer = MotionToken(duration: 1.4, curve: .linear, repeats: true)
    /// Cards and banners appearing.
    public static let appear = MotionToken(duration: 0.35, curve: .spring, repeats: false)
    /// Button press feedback.
    public static let press = MotionToken(duration: 0.15, curve: .easeInOut, repeats: false)

    // The design language's four named timings for the interface (docs/design/SYSTEM.md, Motion; design-audit's SPEC).
    // New interface motion uses one of these and no other number: `press` above; `arrive` for a thing that comes
    // (a bubble, a card, a row); `settle` for a thing that changes size or place (her page's crop, the bar growing,
    // a scroll-to); `ambient` for the one slow loop (her glow while she thinks). The tokens above it are her own
    // drawing's (breathing, blinking, her mouth), not the interface's.
    public static let arrive = MotionToken(duration: 0.35, curve: .spring, repeats: false)
    public static let settle = MotionToken(duration: 0.5, curve: .spring, repeats: false)
    public static let ambient = MotionToken(duration: 2.0, curve: .easeInOut, repeats: true)
}

/// The conversation's layout (docs/design/SYSTEM.md, Conversation): one bubble style on Home and in Chat.
public enum AmikaChat {
    /// Lines from the same side within this long form a group: her name once above it, one time under it.
    public static let groupWindow: TimeInterval = 5 * 60
    /// Between bubbles in a group, and between groups.
    public static let gapInGroup: Double = 2
    public static let gapBetweenGroups: Double = 12
    /// The most of the row a bubble takes: the rest is the side it leans away from.
    public static let bubbleShare: Double = 0.78
    public static let bubbleShareLargeText: Double = 0.92
}

/// Where each line of a conversation stands in its group (her name once a run, the time once a group, the day once a
/// day), decided here so Home and Chat draw the same and the rule is tested on Linux.
public enum ChatGrouping {
    public struct Mark: Sendable, Equatable {
        /// A new calendar day starts at this line: the day is named above it.
        public let day: Bool
        /// First of its group: her name shows above it (hers only), and the wider gap is above it.
        public let first: Bool
        /// Last of its group: the time shows under it.
        public let last: Bool

        public var gapAbove: Double { first ? AmikaChat.gapBetweenGroups : AmikaChat.gapInGroup }
    }

    /// `lines` oldest first: who said each and when.
    public static func marks(_ lines: [(fromAmika: Bool, at: Date)], calendar: Calendar) -> [Mark] {
        func joined(_ a: (fromAmika: Bool, at: Date), _ b: (fromAmika: Bool, at: Date)) -> Bool {
            a.fromAmika == b.fromAmika && abs(b.at.timeIntervalSince(a.at)) <= AmikaChat.groupWindow
                && calendar.isDate(a.at, inSameDayAs: b.at)
        }
        return lines.indices.map { i in
            let before = i > 0 ? lines[i - 1] : nil, after = i + 1 < lines.count ? lines[i + 1] : nil
            return Mark(day: before.map { !calendar.isDate($0.at, inSameDayAs: lines[i].at) } ?? true,
                        first: before.map { !joined($0, lines[i]) } ?? true,
                        last: after.map { !joined(lines[i], $0) } ?? true)
        }
    }
}

/// What the user feels, per event (spec 16.9, 19.2). `watch` is the WKHapticType name, `phone` the iPhone feedback.
public enum DesignHaptic: String, Sendable, CaseIterable {
    case hourly, needsReply, sent, error, talkStart, talkStop, lookSuccess, approved, denied, selection

    public var watch: String {
        switch self {
        case .hourly: "notification"
        case .needsReply: "alert"  // spec 19.2; WKHapticType has no alert, WatchSystem.swift plays it as .retry
        case .sent, .lookSuccess, .approved: "success"
        case .error: "failure"
        case .talkStart: "click"  // spec 19.2
        case .talkStop: "stop"
        case .denied: "directionDown"
        case .selection: "click"
        }
    }

    public var phone: String {
        switch self {
        case .hourly, .needsReply: "warning"
        case .sent, .lookSuccess, .approved: "success"
        case .error: "error"
        case .talkStart, .talkStop: "impactMedium"
        case .denied: "impactLight"
        case .selection: "selection"
        }
    }
}

/// SF Symbols only (spec 19.1), one name per meaning.
public enum AmikaSymbol {
    public static let talk = "mic.fill"
    public static let digest = "envelope.fill"
    public static let look = "eye.fill"
    public static let settings = "gearshape.fill"
    public static let done = "checkmark.circle.fill"
    public static let needsReply = "exclamationmark.circle.fill"
    public static let waiting = "clock.fill"
    public static let chat = "bubble.left.and.bubble.right.fill"
    public static let amika = "sparkles"
    public static let offline = "wifi.exclamationmark"
    public static let retry = "arrow.clockwise"
    public static let send = "arrow.up.circle.fill"
    public static let watch = "applewatch"
    public static let bridge = "desktopcomputer"
    public static let camera = "camera.fill"
    public static let stop = "stop.fill"
}
