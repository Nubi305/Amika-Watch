// Amika's design system in SwiftUI (docs/DESIGN.md). The values live in AmikaCore DesignTokens.swift, where every
// colour pair is contrast-tested on Linux; this file only turns them into Colors, Fonts, Animations and haptics.
// Compiled into the iPhone app and the Watch app (and, through Shared/, any extension that lists it), so it uses
// public SwiftUI only and nothing that app extensions can't call.
import SwiftUI
import AmikaCore

// MARK: Colour

extension Color {
    init(_ rgb: RGB) {
        self.init(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)
    }
}

extension EnvironmentValues {
    /// The palette in effect. The Watch sets `AmikaPalette.watch`; the iPhone sets the user's theme (`amikaTheme`).
    @Entry var amikaPalette: Palette = AmikaPalette.watch
}

/// Named colours from the palette in the environment.
struct AmikaColors {
    let palette: Palette
    var background: Color { Color(palette.background) }
    var surface: Color { Color(palette.surface) }
    var text: Color { Color(palette.text) }
    var textSecondary: Color { Color(palette.textSecondary) }
    var accentText: Color { Color(palette.accentText) }
    var accentFill: Color { Color(palette.accentFill) }
    var onAccent: Color { Color(palette.onAccent) }
    var danger: Color { Color(palette.danger) }
    var warning: Color { Color(palette.warning) }
    var success: Color { Color(palette.success) }
    /// Amika pink laid over a ground at the palette's tint strength (chat bubbles, washes). Contrast-tested.
    func wash(over ground: RGB) -> Color { Color(palette.accentFill.over(ground, alpha: palette.chipTintAlpha)) }
}

extension Palette {
    var colors: AmikaColors { AmikaColors(palette: self) }
}

/// The palette's primary text colour as a ShapeStyle: `.foregroundStyle(.amikaText)`. Not `.primary`, which is
/// hierarchical: in a Form footer or header it is the first level of the footer's own grey, and Apple's audit measured
/// those footers as "Contrast nearly passed" on the blush background (CI run 47009983251, Quiet Hours note).
struct AmikaTextStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color { Color(environment.amikaPalette.text) }
}

extension ShapeStyle where Self == AmikaTextStyle {
    static var amikaText: AmikaTextStyle { AmikaTextStyle() }
}

/// A List or Form section header in palette text, not the system header grey: on a pushed iPhone Settings screen the
/// first header ('Voice', 'Report', 'Gmail', all at frame (16, 157.7, 370, 44)) and 'Watch Talk' failed Apple's
/// contrast audit in every CI run from 50428334251 to 50477846239, while 'On this Wi-Fi', the one header already in
/// `.amikaText`, passed on the same screens (ci-green; the footers moved to palette text earlier, D-383).
/// .github/scripts/lint_section_headers.py keeps every iPhone header on it.
struct AmikaSectionHeader: View {
    let text: Text
    var body: some View { text.foregroundStyle(.amikaText) }
}

extension Section where Parent == AmikaSectionHeader, Footer == EmptyView, Content: View {
    /// `Section("Voice") { … }` with its header in palette text.
    init(amika title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { AmikaSectionHeader(text: Text(title)) })
    }

    /// `Section(name) { … }` for a title that is not a literal, header in palette text.
    init<S: StringProtocol>(amika title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { AmikaSectionHeader(text: Text(title)) })
    }
}

// MARK: Themes (steal list #38)

/// The iPhone's chosen theme, stored in UserDefaults (`amikaTheme`: pink, dark, light). UI tests pass
/// `-amikaTheme dark` and `-AmikaScheme dark` as launch arguments, which land in the same defaults.
struct AmikaThemeModifier: ViewModifier {
    @AppStorage("amikaTheme") private var themeRaw = AmikaTheme.pink.rawValue
    /// Screenshot hook: forces light/dark for the Amika Pink theme ("" = follow the system).
    @AppStorage("AmikaScheme") private var schemeOverride = ""
    @Environment(\.colorScheme) private var systemScheme

    func body(content: Content) -> some View {
        let theme = AmikaTheme(rawValue: themeRaw) ?? .pink
        let forced = theme.forcedScheme ?? Scheme(rawValue: schemeOverride)
        let scheme = forced ?? (systemScheme == .dark ? .dark : .light)
        let palette = AmikaPalette.phone(theme, scheme)
        content
            .environment(\.amikaPalette, palette)
            .tint(Color(palette.accentText))
            .preferredColorScheme(forced.map { $0 == .dark ? ColorScheme.dark : .light })
    }
}

extension View {
    /// iPhone: apply the user's theme (palette, tint, forced light/dark).
    func amikaTheme() -> some View { modifier(AmikaThemeModifier()) }

    /// Watch: the black OLED palette (spec 19.1), Amika pink tint.
    func amikaWatchStyle() -> some View {
        environment(\.amikaPalette, AmikaPalette.watch)
            .tint(Color(AmikaPalette.watch.accentFill))
    }

    /// The palette's screen background, edge to edge.
    func amikaScreenBackground() -> some View { modifier(ScreenBackground()) }
}

private struct ScreenBackground: ViewModifier {
    @Environment(\.amikaPalette) private var palette

    func body(content: Content) -> some View {
        #if os(macOS)
        // The Mac has no floating tab bar, and macOS Sequoia (D-61) has no scroll edge effect.
        content
            .scrollContentBackground(.hidden)
            .background(Color(palette.background).ignoresSafeArea())
        #else
        content
            .scrollContentBackground(.hidden)
            // A hard edge under the floating tab bar: text scrolled behind it stays legible (the audit measured
            // rows half under the glass bar as failing contrast). The top too: the soft edge under the navigation
            // bar faded the text just below it (Chat's crisis card title and her reply, CI run 47009983251).
            .scrollEdgeEffectStyle(.hard, for: .all)
            // Section headers in the label colour, larger: the default grey header on the blush background measured
            // "Contrast nearly passed" (Debug "Status", Pair "On this Wi-Fi", the thread's sender; CI run
            // 47009983251). Settings had this already and its headers passed.
            .headerProminence(.increased)
            .background(Color(palette.background).ignoresSafeArea())
        #endif
    }
}

// MARK: Type (SF Rounded, scales with Dynamic Type)

extension TypeToken.TextStyle {
    var swiftUI: Font.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .body: .body
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption
        case .caption2: .caption2
        }
    }
}

extension TypeToken.Weight {
    var swiftUI: Font.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        }
    }
}

/// Dynamic Type (spec 16.9). iPhone: the system text style itself (its default size is spec 19.1's, within 2 pt
/// for the 36 pt time), because Apple's accessibility audit only accepts text styles as Dynamic Type support (it
/// flagged @ScaledMetric sizes on CI). Watch: spec 19.1's exact size, scaled with @ScaledMetric (the Watch audit
/// passes with it, and watchOS text style sizes differ from spec 19.1's).
private struct AmikaFont: ViewModifier {
    let token: TypeToken
    @ScaledMetric private var size: CGFloat

    init(_ token: TypeToken) {
        self.token = token
        _size = ScaledMetric(wrappedValue: token.size, relativeTo: token.relativeTo.swiftUI)
    }

    func body(content: Content) -> some View {
        #if os(watchOS)
        content.font(.system(size: size, weight: token.weight.swiftUI, design: .rounded))
        #else
        content.font(.system(token.relativeTo.swiftUI, design: .rounded, weight: token.weight.swiftUI))
        #endif
    }
}

extension View {
    func amikaFont(_ token: TypeToken) -> some View { modifier(AmikaFont(token)) }
}

// MARK: Motion (Reduce Motion stops every loop)

extension MotionToken {
    var animation: Animation {
        let base: Animation = switch curve {
        case .easeInOut: .easeInOut(duration: duration)
        case .linear: .linear(duration: duration)
        case .spring: .spring(response: duration, dampingFraction: 0.82)
        }
        return repeats ? base.repeatForever(autoreverses: curve != .linear) : base
    }
}

extension Animation {
    /// The token's animation, or nil when Reduce Motion says not to animate (then state changes jump).
    static func amika(_ token: MotionToken, reduceMotion: Bool) -> Animation? {
        token.resolved(reduceMotion: reduceMotion)?.animation
    }
}

// MARK: Haptics (spec 16.9, 19.2)

extension DesignHaptic {
    /// The SwiftUI feedback for this event (WatchKit's own player in WatchSystem.swift keeps spec 19.2's names).
    var feedback: SensoryFeedback {
        switch self {
        case .hourly: .impact(weight: .heavy)
        case .needsReply: .warning
        case .sent, .lookSuccess, .approved: .success
        case .error: .error
        case .talkStart: .start
        case .talkStop: .stop
        case .denied: .decrease
        case .selection: .selection
        }
    }
}

extension View {
    /// Plays the event's haptic when `trigger` changes, unless the user turned haptics off (spec 16.9).
    func amikaHaptic<T: Equatable>(_ event: DesignHaptic, trigger: T, enabled: Bool = true) -> some View {
        sensoryFeedback(trigger: trigger) { _, _ in enabled ? event.feedback : nil }
    }
}

// MARK: Shapes

extension Shape where Self == RoundedRectangle {
    static func amikaCard(watch: Bool = false) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: watch ? AmikaRadius.watchCard : AmikaRadius.card, style: .continuous)
    }
}

