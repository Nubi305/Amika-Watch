// Amika's components (docs/DESIGN.md): the pieces every screen is built from, so screens stay consistent and every
// state (empty, loading, error: spec 19.4) has a ready-made look. Liquid Glass only on controls (buttons, chips that
// act), never on content (Apple HIG, Materials: "Don't use Liquid Glass in the content layer").
import Accessibility
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import AmikaCore

/// True in the Watch app (components size themselves for the wrist).
var amikaOnWatch: Bool {
    #if os(watchOS)
    true
    #else
    false
    #endif
}

// MARK: AmikaCard

/// A content card: the palette's surface, continuous corners, no glass.
struct AmikaCard<Content: View>: View {
    var padding: CGFloat = amikaOnWatch ? AmikaSpacing.s + 2 : AmikaSpacing.l
    @ViewBuilder var content: Content
    @Environment(\.amikaPalette) var palette

    var body: some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.s) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(Color(palette.surface), in: .amikaCard(watch: amikaOnWatch))
    }
}

// MARK: StatusChip

/// A status pill: colour + word + icon, never colour alone (spec 16.9). Solid on the Watch, tinted on iPhone.
struct StatusChip: View {
    enum Tone: Sendable { case danger, warning, success, accent, neutral }

    let label: String
    let symbol: String
    let tone: Tone
    @Environment(\.amikaPalette) var palette

    init(_ label: String, symbol: String, tone: Tone) {
        self.label = label
        self.symbol = symbol
        self.tone = tone
    }

    /// The digest pill for an urgency (AmikaCore DigestText.pill keeps the words and symbols).
    init(_ urgency: Urgency) {
        let pill = DigestText.pill(urgency)
        let tone: Tone = switch urgency {
        case .needsReply: .danger
        case .waiting: .warning
        case .done: .success
        case .suspicious: .warning
        }
        self.init(pill.label, symbol: pill.symbol, tone: tone)
    }

    private var toneColor: RGB {
        switch tone {
        case .danger: palette.danger
        case .warning: palette.warning
        case .success: palette.success
        case .accent: palette.accentText
        case .neutral: palette.textSecondary
        }
    }

    var body: some View {
        let solid = palette.solidChips && tone != .neutral && tone != .accent
        let fill = solid ? toneColor : toneColor.over(palette.surface, alpha: palette.chipTintAlpha)
        // An HStack, not a Label: inside a List row (the Digest rows) Apple's audit flagged the Label's text
        // "NEEDS REPLY" as "Text clipped" (CI run 47009983251); the text wraps here instead of truncating.
        HStack(spacing: AmikaSpacing.xxs) {
            Image(systemName: symbol).accessibilityHidden(true)
            Text(label).fixedSize(horizontal: false, vertical: true)
        }
        .amikaFont(AmikaType.chip)
        .foregroundStyle(Color(solid ? palette.onAccent : toneColor))
        .padding(.horizontal, AmikaSpacing.s)
        .padding(.vertical, AmikaSpacing.xs)
        .background(Color(fill), in: .capsule)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

// MARK: AmikaButton

/// Buttons. Primary = the Amika pink capsule with dark text (white on pink fails contrast: 2.58:1).
/// Secondary = Liquid Glass (a control, so glass belongs here). Both at least 44 pt tall (HIG, spec 19.1).
struct AmikaButton: View {
    enum Kind: Sendable { case primary, secondary, destructive }

    let title: String
    var systemImage: String?
    var kind: Kind = .primary
    var fullWidth = true
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, kind: Kind = .primary, fullWidth: Bool = true,
         action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.kind = kind
        self.fullWidth = fullWidth
        self.action = action
    }

    /// An HStack, not a Label: in a List row (the thread's Send) Apple's audit flagged the Label's text as
    /// "Text clipped" (CI run 47040633621), as it did the Digest chips and Lab's buttons (CI run 47009983251).
    @ViewBuilder private var label: some View {
        HStack(spacing: AmikaSpacing.xs) {
            if let systemImage { Image(systemName: systemImage).accessibilityHidden(true) }
            Text(title).fixedSize(horizontal: false, vertical: true)
        }
    }

    var body: some View {
        switch kind {
        case .primary:
            Button(action: action) { label.frame(maxWidth: fullWidth ? .infinity : nil) }
                .buttonStyle(AmikaPrimaryButtonStyle())
        case .secondary:
            Button(action: action) {
                label.amikaFont(amikaOnWatch ? AmikaType.watchDigestName : AmikaType.phoneHeadline)
                    .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: AmikaSpacing.minTap - 12)
            }
            .amikaGlassButton()
        case .destructive:
            Button(role: .destructive, action: action) {
                label.amikaFont(amikaOnWatch ? AmikaType.watchDigestName : AmikaType.phoneHeadline)
                    .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: AmikaSpacing.minTap - 12)
            }
            .amikaGlassButton()
        }
    }
}

/// The pink capsule: onAccent text (contrast-tested), a press squeeze that stays still under Reduce Motion.
struct AmikaPrimaryButtonStyle: ButtonStyle {
    var minHeight: CGFloat = amikaOnWatch ? AmikaSpacing.watchPrimaryTap : 52
    @Environment(\.amikaPalette) var palette
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.isEnabled) var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        // A rounded rectangle that reads as a capsule at one line (radius 26 on a 52 pt button) and still fits two
        // lines at large Dynamic Type sizes without clipping (CI's audit flagged clipped text in a true capsule).
        let shape = RoundedRectangle(cornerRadius: minHeight / 2, style: .continuous)
        configuration.label
            .amikaFont(amikaOnWatch ? AmikaType.watchDigestName : AmikaType.phoneHeadline)
            .multilineTextAlignment(.center)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)  // grows instead of clipping (CI audit "Text clipped")
            .foregroundStyle(Color(palette.onAccent))
            .padding(.horizontal, AmikaSpacing.l)
            .padding(.vertical, AmikaSpacing.m + 2)
            .frame(minHeight: minHeight)
            .background(Color(palette.accentFill).opacity(isEnabled ? 1 : 0.45), in: shape)
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(.amika(AmikaMotion.press, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// A secondary action drawn on a card: palette text on the opaque palette surface, both from the palette so the
/// pair is in the contrast proof (AmikaCore "text on surface", "Home secondary buttons" test). Used for the Home
/// helpers row instead of `.bordered`, whose translucent system fill measured below 4.5:1 in dark mode on CI.
struct AmikaCardButtonStyle: ButtonStyle {
    @Environment(\.amikaPalette) var palette
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        configuration.label
            .foregroundStyle(Color(palette.text))
            .padding(.horizontal, AmikaSpacing.m)
            .padding(.vertical, AmikaSpacing.xs)
            .background(Color(palette.surface), in: shape)
            .overlay(shape.strokeBorder(Color(palette.textSecondary).opacity(0.35), lineWidth: 1))
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.amika(AmikaMotion.press, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// A quiet text action (docs/design/SYSTEM.md, Buttons: tertiary): her colour, no box, a 44 pt target. For an action
/// beside a note, where a boxed button would be louder than the note.
struct AmikaQuietButtonStyle: ButtonStyle {
    @Environment(\.amikaPalette) var palette
    @Environment(\.isEnabled) var isEnabled
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .amikaFont(AmikaType.phoneHeadline)
            .foregroundStyle(isEnabled ? palette.colors.accentText : palette.colors.textSecondary)
            .frame(minWidth: AmikaSpacing.minTap, minHeight: AmikaSpacing.minTap, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(.amika(AmikaMotion.press, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

// MARK: ChatBubble

/// One chat line. Amika: pink wash on the left with her name; you: surface on the right.
struct ChatBubble: View {
    let text: String
    let fromAmika: Bool
    var time: Date?
    /// Grouping (AmikaCore ChatGrouping, docs/design/SYSTEM.md): her name once a run of her lines, the time once a
    /// group. Both true is a line standing alone, as everywhere outside Chat. VoiceOver hears the name and the time
    /// of every line either way (the label and value below).
    var showsName = true
    var showsTime = true
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        HStack(alignment: .bottom) {
            if !fromAmika { Spacer(minLength: amikaOnWatch ? 12 : 48) }
            VStack(alignment: .leading, spacing: AmikaSpacing.xxs) {
                if fromAmika, showsName {
                    Text("Amika").amikaFont(AmikaType.chip).foregroundStyle(colors.accentText)
                }
                Text(text)
                    .amikaFont(amikaOnWatch ? AmikaType.watchAmika : AmikaType.phoneBody)
                    .foregroundStyle(colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let time, showsTime {
                    Text(time, style: .time).amikaFont(AmikaType.chip).foregroundStyle(colors.textSecondary)
                }
            }
            .padding(.horizontal, amikaOnWatch ? AmikaSpacing.s + 2 : AmikaSpacing.m + 2)
            .padding(.vertical, amikaOnWatch ? AmikaSpacing.s : AmikaSpacing.m - 2)
            .background(fromAmika ? colors.wash(over: palette.background) : colors.surface,
                        in: UnevenRoundedRectangle(
                            topLeadingRadius: AmikaRadius.bubble, bottomLeadingRadius: fromAmika ? 6 : AmikaRadius.bubble,
                            bottomTrailingRadius: fromAmika ? AmikaRadius.bubble : 6, topTrailingRadius: AmikaRadius.bubble,
                            style: .continuous))
            if fromAmika { Spacer(minLength: amikaOnWatch ? 12 : 48) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(fromAmika ? "Amika" : "You"): \(text)")
        // The label replaces the combined children, so the time shown is read as the value (swiftui-pro round 1).
        .accessibilityValue(time.map { $0.formatted(date: .omitted, time: .shortened) } ?? "")
    }
}

// MARK: Banner

/// A one-line problem with a way out (spec 16.10, 19.4): "Bridge offline" + Retry, never a blank screen.
struct Banner: View {
    enum Kind: Sendable {
        case error, warning, info, success

        /// From AmikaCore's tested text rule (the Watch model reports banners as strings).
        init(_ tone: BannerTone) {
            switch tone {
            case .error: self = .error
            case .warning: self = .warning
            case .info: self = .info
            case .success: self = .success
            }
        }
    }

    let kind: Kind
    let title: String
    var message: String?
    var actionTitle: String?
    var action: (() -> Void)?
    @Environment(\.amikaPalette) var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ kind: Kind, title: String, message: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.kind = kind
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    private var tone: RGB {
        switch kind {
        case .error: palette.danger
        case .warning: palette.warning
        case .info: palette.accentText
        case .success: palette.success
        }
    }

    private var symbol: String {
        switch kind {
        case .error: "exclamationmark.triangle.fill"
        case .warning: AmikaSymbol.offline
        case .info: "info.circle.fill"
        case .success: AmikaSymbol.done
        }
    }

    var body: some View {
        let colors = palette.colors
        VStack(spacing: AmikaSpacing.xs) {
            HStack(alignment: .center, spacing: AmikaSpacing.s) {
                Image(systemName: symbol).foregroundStyle(Color(tone)).accessibilityHidden(true)
                    .amikaFont(amikaOnWatch ? AmikaType.watchDigestName : AmikaType.phoneHeadline)
                VStack(alignment: .leading, spacing: AmikaSpacing.xxs) {
                    Text(title).amikaFont(amikaOnWatch ? AmikaType.watchSnippet : AmikaType.phoneHeadline)
                        .foregroundStyle(colors.text)
                    if let message {
                        Text(message).amikaFont(amikaOnWatch ? AmikaType.watchCaption : AmikaType.phoneCaption)
                            .foregroundStyle(colors.textSecondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                if let actionTitle, let action, !amikaOnWatch, !typeSize.isAccessibilitySize {
                    Button(actionTitle, action: action).amikaGlassButton()
                }
            }
            // On the Watch the action goes under the text, full width, so it keeps a 44 pt target.
            if let actionTitle, let action, amikaOnWatch {
                Button(actionTitle, systemImage: AmikaSymbol.retry, action: action)
                    .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
            }
            // On the iPhone at accessibility sizes too (swiftui-pro round 2): beside a large button the words were squeezed.
            if let actionTitle, let action, !amikaOnWatch, typeSize.isAccessibilitySize {
                Button(actionTitle, action: action).amikaGlassButton()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.leading, AmikaSpacing.xs)
        .padding(amikaOnWatch ? AmikaSpacing.s : AmikaSpacing.m)
        .background(Color(palette.surface), in: .amikaCard(watch: amikaOnWatch))
        .overlay(alignment: .leading) {
            Capsule().fill(Color(tone)).frame(width: 4).padding(.vertical, AmikaSpacing.m).padding(.leading, 6)
                .accessibilityHidden(true)
        }
    }
}

// MARK: EmptyState

/// Never a blank screen (spec 19.4): an icon or Amika, a sentence, and the next step.
struct EmptyState<Art: View>: View {
    let title: String
    var message: String?
    var actionTitle: String?
    var action: (() -> Void)?
    @ViewBuilder var art: Art
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        VStack(spacing: amikaOnWatch ? AmikaSpacing.s : AmikaSpacing.m) {
            art
            Text(title)
                .amikaFont(amikaOnWatch ? AmikaType.watchDigestName : AmikaType.phoneHeadline)
                .foregroundStyle(colors.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let message {
                Text(message)
                    .amikaFont(amikaOnWatch ? AmikaType.watchSnippet : AmikaType.phoneCallout)
                    .foregroundStyle(colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                AmikaButton(actionTitle, fullWidth: amikaOnWatch, action: action)
                    .padding(.top, AmikaSpacing.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, amikaOnWatch ? AmikaSpacing.s : AmikaSpacing.xl)
    }
}

extension EmptyState where Art == EmptyStateSymbol {
    init(symbol: String, title: String, message: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.init(title: title, message: message, actionTitle: actionTitle, action: action) {
            EmptyStateSymbol(name: symbol)
        }
    }
}

/// The SF Symbol in a soft pink disc that heads an empty state.
struct EmptyStateSymbol: View {
    let name: String
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let side: CGFloat = amikaOnWatch ? 44 : 72
        Image(systemName: name)
            .font(.system(size: side * 0.42, weight: .semibold, design: .rounded))
            .foregroundStyle(Color(palette.accentText))
            .frame(width: side, height: side)
            .background(palette.colors.wash(over: palette.background), in: .circle)
            .accessibilityHidden(true)
    }
}

// MARK: SkeletonRow

/// A loading row (spec 19.4: skeletons, not spinners). Shimmers unless Reduce Motion is on.
struct SkeletonRow: View {
    var lines = 2
    @Environment(\.amikaPalette) var palette
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var lit = false

    var body: some View {
        let base = Color(palette.textSecondary)
        VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            Capsule().fill(base.opacity(0.28)).frame(width: amikaOnWatch ? 70 : 120, height: amikaOnWatch ? 10 : 14)
            ForEach(0..<max(1, lines), id: \.self) { index in
                Capsule().fill(base.opacity(0.18)).frame(height: amikaOnWatch ? 8 : 11)
                    .frame(maxWidth: index == lines - 1 ? (amikaOnWatch ? 90 : 200) : .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(amikaOnWatch ? AmikaSpacing.s : AmikaSpacing.l)
        .background(Color(palette.surface), in: .amikaCard(watch: amikaOnWatch))
        .opacity(lit ? 0.55 : 1)
        .onAppear {
            guard let shimmer = AmikaMotion.shimmer.resolved(reduceMotion: reduceMotion) else { return }
            withAnimation(.easeInOut(duration: shimmer.duration / 2).repeatForever(autoreverses: true)) { lit = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Loading")
    }
}

// MARK: Stage

/// Where Amika stands: a soft pink glow behind `content`, a view that shows her (HerLookSource's look).
struct Stage<Content: View>: View {
    var height: CGFloat = amikaOnWatch ? 110 : 240
    @ViewBuilder var content: Content
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let glow = Color(palette.accentFill)
        ZStack {
            if !amikaOnWatch {
                RoundedRectangle(cornerRadius: AmikaRadius.stage, style: .continuous)
                    .fill(Color(palette.surface))
            }
            // At most Palette.stageGlowAlpha, the strength the caption's contrast is tested at. Faded to nothing at the
            // stage's edge: nothing is cut there.
            RadialGradient(colors: [glow.opacity(amikaOnWatch ? Palette.stageGlowAlpha : 0.26), glow.opacity(0)],
                           center: .center, startRadius: CGFloat(Palette.glowStart), endRadius: height / 2)
                .clipShape(amikaOnWatch ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: AmikaRadius.stage, style: .continuous)))
                .accessibilityHidden(true)
            content
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }
}

// MARK: Section header

/// A screen section title: rounded, secondary, sentence case.
struct AmikaSectionHeader: View {
    let title: String
    var symbol: String?
    @Environment(\.amikaPalette) var palette

    var body: some View {
        HStack(spacing: AmikaSpacing.xs) {
            if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
            Text(title)
        }
        .amikaFont(amikaOnWatch ? AmikaType.watchCaption : AmikaType.phoneCaption)
        .foregroundStyle(Color(palette.textSecondary))
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: Glass buttons

extension View {
    /// Liquid Glass button style. The Mac app also runs on macOS Sequoia (D-61), which has no glass: bordered there.
    @ViewBuilder func amikaGlassButton() -> some View {
        #if os(macOS)
        if #available(macOS 26.0, *) { buttonStyle(.glass) } else { buttonStyle(.bordered) }
        #else
        buttonStyle(.glass)
        #endif
    }
}

// MARK: VoiceOver announcements

/// Something VoiceOver should hear that appeared out of focus (a Look's answer, her finished reply), queued behind what
/// VoiceOver is saying so nothing is cut off (swiftui-pro round 2). Nothing happens without VoiceOver running.
enum Announce {
    @MainActor static func queued(_ words: String) {
        guard !words.isEmpty else { return }
        var text = AttributedString(words)
        text.accessibilitySpeechAnnouncementPriority = .low
        AccessibilityNotification.Announcement(text).post()
    }
}
