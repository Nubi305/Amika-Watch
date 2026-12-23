// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// phone-amika (docs/briefs/phone-amika.md): iPhone Home with Amika as the screen. She fills it (at least 0.6 of the
// window's height), his and her last lines lie over her lower part with a composer and Talk / Look / Chat, and
// "Look with me" opens a small live camera window over her. The rules (sizes, which lines, the order VoiceOver
// reads, the Look window's states) are AmikaCore PhoneHome.swift, tested there.
import SwiftUI
import UIKit
import AVFoundation
import AmikaCore

/// The window Home is shown in: the whole screen on an iPhone. Not the view's own geometry, which shrinks under the
/// Demo Mode banner and the keyboard: her size must not jump when either comes or goes.
@MainActor
enum PhoneWindow {
    static func size(fallback: CGSize) -> CGSize {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        if let window = scene?.windows.first(where: \.isKeyWindow) ?? scene?.windows.first, window.bounds.height > 0 {
            return window.bounds.size
        }
        return fallback
    }
}

/// DEBUG, with `-AmikaUITestHomeSize WxH` only (e.g. 375x667, the iPhone SE): Home is laid out as in a window of that
/// size, at the top left of the real one, so a UI test on one simulator checks a smaller iPhone's layout
/// (HomeFullBodyUITests). The chrome (status bar, tab bar) keeps the real window's height. Release: nothing.
@MainActor
enum HomeTestSize {
    static let window: CGSize? = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let k = args.firstIndex(of: "-AmikaUITestHomeSize"), k + 1 < args.count else { return nil }
        let parts = args[k + 1].split(separator: "x").compactMap { Double($0) }
        guard parts.count == 2, parts[0] > 0, parts[1] > 0 else { return nil }
        return CGSize(width: parts[0], height: parts[1])
        #else
        return nil
        #endif
    }()

    /// Home's own size in the emulated window: as wide as it, as tall as the real view less the height it lacks.
    static func apply(_ size: CGSize) -> CGSize {
        guard let window else { return size }
        let real = PhoneWindow.size(fallback: size)
        return CGSize(width: min(size.width, window.width),
                      height: max(0, size.height - max(0, real.height - window.height)))
    }
}

/// Her page: the greeting, her (as big as the layout says), and the words over her lower part (or below her at the
/// accessibility text sizes). Read by VoiceOver as: her state, her last line, Talk, Look, chat.
struct HomeStage: View {
    @Bindable var model: PhoneModel
    let stage: PhoneHomeLayout.Stage
    /// The page's width (the screen's, less nothing: she runs edge to edge).
    let width: CGFloat
    /// At least this tall (the visible height of Home's scroll view): she owns the first screen, so the status chips
    /// and cards below start under the tab bar at rest, never in the band above it where the bar's scroll edge effect
    /// fades them (the audit named the chips at y 769 above a bar at 791, CI run 47296620287).
    let minHeight: CGFloat
    @Binding var look: LookWithMe
    let camera: LookPreviewCamera
    let lookLine: HomeLine?
    let onLook: () -> Void
    /// Her page's height with her whole figure: the visible height, at rest and with the keyboard up (ship-fix 8: she
    /// is drawn smaller above the keyboard, her face in view, where she kept her size and only her skirt showed).
    var bodyHeight: CGFloat = 0
    @Environment(\.amikaPalette) private var palette
    @AppStorage(FullBodySwitch.key) private var fullBody = FullBodySwitch.defaultOn
    @AppStorage(Live2DSwitch.key) private var live2d = false
    /// Her words' own height with her whole figure (`words`), measured.
    @State private var wordsHeight: CGFloat = 0

    var body: some View {
        if stage.overlays, fullBody, !live2d {
            wholeFigure
        } else {
            portrait
        }
    }

    /// Her whole figure (Settings' "Show her full body": the pack's body; the lead's round of
    /// 2026-12-19): head to shoes in the space between the greeting and the message bar, a margin around her, her
    /// words beside her when there is room for them, else above her, scrolling in their band when long
    /// (PhoneHomeLayout.fullBodyPlan). Nothing lies over her. The accessibility text sizes keep `portrait`.
    private var wholeFigure: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            GeometryReader { geo in
                let aspect = AliveBodyView.aspect(framing: .threeQuarter)
                let plan = PhoneHomeLayout.fullBodyPlan(width: Double(geo.size.width), height: Double(geo.size.height),
                                                        aspect: aspect, care: careShown)
                if plan.beside {
                    HStack(alignment: .center, spacing: AmikaSpacing.s) {
                        // Her words beside her: she keeps to her own column (no wander lane).
                        figure(width: CGFloat(plan.figureWidth), height: CGFloat(plan.figureHeight), lane: 0)
                        words(maxHeight: geo.size.height)
                            .frame(width: CGFloat(plan.besideWidth))
                    }
                    .padding(.horizontal, AmikaSpacing.phonePadding)
                    .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    VStack(spacing: 0) {
                        words(maxHeight: CGFloat(plan.aboveHeight))
                            .padding(.horizontal, AmikaSpacing.phonePadding)
                        GeometryReader { rest in
                            let fit = PhoneHomeLayout.fullBodyFit(width: Double(rest.size.width),
                                                                  height: Double(rest.size.height), aspect: aspect)
                            // She wanders her band below her words, across the screen and back
                            // (HomeWander): never over the person's text.
                            figure(width: CGFloat(fit.w), height: CGFloat(fit.h),
                                   lane: max(0, rest.size.width / 2 - CGFloat(fit.w) * 0.3))
                                .frame(width: rest.size.width, height: rest.size.height)
                        }
                        .zIndex(-1)  // her light passes behind her words above, never over them
                    }
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                }
            }
            .zIndex(-1)  // and behind the greeting
            HomeWords(model: model, look: $look, camera: camera, stacked: false, lookLine: lookLine, onLook: onLook,
                      part: .bar)
                .padding(.horizontal, AmikaSpacing.phonePadding)
                .padding(.bottom, AmikaSpacing.s)
        }
        .frame(width: width, height: max(bodyHeight, minHeight), alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeStage")
    }

    /// Her figure, `width` x `height`, in her light; the Look window over its top corner when open.
    private func figure(width: CGFloat, height: CGFloat, lane: CGFloat) -> some View {
        HomeFace(model: model, size: height, windowWidth: width, bodyWidth: width)
            .frame(width: width, height: height)
            .homeWander(lane: lane, state: model.petState)
            .background { HomeGlow(size: height) }
            .overlay(alignment: .top) { HomeBringHerLookIn(size: height) }
            .overlay(alignment: .topTrailing) {
                if look.isOpen {
                    LookWithMeWindow(look: $look, camera: camera, compact: true, onLook: onLook)
                        .accessibilitySortPriority(PhoneHomeOrder.look.priority)
                }
            }
            .accessibilitySortPriority(PhoneHomeOrder.face.priority)
    }

    /// Their and her last lines, at most `maxHeight` tall: as tall as they are when they fit, else scrolling in that
    /// band (one copy, measured: no ViewThatFits, whose unchosen copy would stay in the accessibility tree).
    private func words(maxHeight: CGFloat) -> some View {
        let band = max(0, maxHeight)
        return ScrollView {
            lines.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        // ship-fix 3: in care, words taller than all the room there is rest on their end: "call 911" and the card.
        .defaultScrollAnchor(careShown ? .bottom : nil)
        .frame(height: wordsHeight > 0 ? min(band, wordsHeight) : band)
    }

    /// ship-fix 3: the crisis card is on Home (before her line, or beside it): her words get all the room (fullBodyPlan).
    private var careShown: Bool { HomeCare.key(model) != nil }

    private var lines: some View {
        HomeWords(model: model, look: $look, camera: camera, stacked: false, lookLine: lookLine, onLook: onLook,
                  part: .lines)
    }

    /// The page with her bust-sized square: her words over her lower part, or below her at the accessibility sizes.
    private var portrait: some View {
        let face = CGFloat(stage.face)
        return VStack(alignment: .leading, spacing: 0) {
            header

            HomeFace(model: model, size: face, windowWidth: width)
                .frame(width: width, height: face)
                // Her bust glides along her band too (HomeWander), behind the words over her lower part. Only
                // where the words lie over her: at the accessibility sizes the words stack below and she stays.
                .homeWander(lane: stage.overlays ? max(0, width / 2 - min(face, width) * 0.3) : 0, state: model.petState)
                .background { HomeGlow(size: face) }
                .overlay(alignment: .top) { HomeBringHerLookIn(size: face) }
                .overlay(alignment: .topTrailing) {
                    if stage.overlays, look.isOpen {
                        LookWithMeWindow(look: $look, camera: camera, compact: true, onLook: onLook)
                            .padding(.trailing, AmikaSpacing.l)
                            .padding(.top, AmikaSpacing.s)
                            .accessibilitySortPriority(PhoneHomeOrder.look.priority)
                    }
                }
                .accessibilitySortPriority(PhoneHomeOrder.face.priority)
                .zIndex(-1)  // her light passes behind the greeting above, never over it

            HomeWords(model: model, look: $look, camera: camera, stacked: !stage.overlays, lookLine: lookLine, onLook: onLook)
                .padding(.horizontal, AmikaSpacing.phonePadding)
                // Over her lower part, from just below her chin (PhoneHomeLayout.wordsStart): her words never cover her face.
                .padding(.top, stage.overlays ? -CGFloat(stage.wordsOverlap) : AmikaSpacing.l)
        }
        .frame(width: width, alignment: .leading)
        .frame(minHeight: minHeight, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeStage")
    }

    /// The greeting, the date and the link banners.
    @ViewBuilder private var header: some View {
        let colors = palette.colors
        // The header: padded as a whole. PetCycleButton and LinkBanners render nothing most of the time, so they
        // carry no modifier of their own: a padding or sort priority on an empty view still makes a box, which
        // Apple's audit failed as a 40 x 4 pt element with no description (CI run 47296620287;
        // check_guards.py no_modifiers_on_views_that_may_be_empty).
        if !HomeBisect.hides("header") {
            VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                TimelineView(.everyMinute) { context in
                    VStack(alignment: .leading, spacing: AmikaSpacing.xxs) {
                        Text(HomeGreeting.text(for: context.date)).amikaFont(AmikaType.phoneHeadline).foregroundStyle(colors.text)
                        Text(context.date, format: .dateTime.weekday(.wide).month().day().hour().minute())
                            .amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                // -AmikaPetCycle only (PetUITests): above her, where the tab bar never covers it.
                PetCycleButton()
                // resilience: Airplane Mode, No internet, PC asleep, public Wi-Fi, storage, Low Power. Above her: when
                // she can't reach anyone, that is the first thing to know. Nothing shows when all is well.
                LinkBanners(macPaired: model.macPaired)
                // No art pack: "Bring her to life: import her art", once (alive-phone step 5). Nothing otherwise.
                HomeArtCard()
            }
            .padding(.horizontal, AmikaSpacing.phonePadding)
            .padding(.bottom, AmikaSpacing.s)
            // One group (never empty: the greeting is always there), read after her words, banners included.
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(PhoneHomeOrder.header.priority)
        }
    }
}

/// Her, alive (blink, breath, mouth), as big as the stage says; hold on her to talk.
private struct HomeFace: View {
    let model: PhoneModel
    let size: CGFloat
    /// The screen's width: her whole body is never drawn past it (PhoneHomeLayout.fullBodyFrame).
    let windowWidth: CGFloat
    /// Her whole figure's width (HomeStage.wholeFigure): her body's own box, not her square. nil: her square.
    var bodyWidth: CGFloat? = nil
    /// Her view's size, for FingerLook (a finger's point as -1...1 across her).
    @State private var faceSize = CGSize.zero

    var body: some View {
        let talk = model.wiring.talk
        let canHold = talk.startsOnHold && !model.listening.phoneEnabled
        HomeAvatar(state: model.petState, size: size, windowWidth: windowWidth, bodyWidth: bodyWidth,
                   client: { try? model.client() })
            .contentShape(Rectangle())
            // She answers touch (TouchReply, alive-phone step 4): a tap, she looks up and smiles or waves; held, she
            // comes close (and walks home if she was out) while it is held, and the hold still starts a talk where
            // hold-to-talk is on. In care she only looks at them, calmly.
            .onGeometryChange(for: CGSize.self) { $0.size } action: { faceSize = $0 }
            // A finger moved on her: her eyes follow it (FingerLook, steal #20). Alongside the tap and the hold; a
            // move of 8 points or more ends the hold, as before.
            .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { drag in
                guard let point = FingerLook.point(x: drag.location.x, y: drag.location.y,
                                                   width: faceSize.width, height: faceSize.height) else { return }
                AliveCue.follow(x: point.x, y: point.y)
            })
            // Where the tap lands answers too (TouchArea, steal #17): her head, her face, her hand or the rest of her.
            .onTapGesture { location in
                let point = FingerLook.point(x: location.x, y: location.y, width: faceSize.width, height: faceSize.height)
                AliveCue.touch(.tap, area: point.map { TouchArea.at(x: $0.x, y: $0.y, fullBody: bodyWidth != nil) })
            }
            .onLongPressGesture(minimumDuration: 0.35) {
                AliveCue.touch(.hold)
                guard canHold else { return }
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                model.wiring.talkTapped()
            } onPressingChanged: { pressing in
                if !pressing { AliveCue.letGo() }
            }
            // Offered only when it works (swiftui-pro round 2): with hold off (Always Listening on) "Talk" did nothing.
            .accessibilityHint(canHold ? "Swipe up or down for Talk" : "")
            .accessibilityActions {
                if canHold { Button("Talk") { model.wiring.talkTapped() } }
            }
            .onChange(of: model.petState, initial: true) { model.publishPet() }
    }
}

/// The soft pink light she stands in: at most the palette's stage glow, the strength text contrast is tested at. In a
/// square of its own, wider than she is, that ends where the light has faded to nothing; as a background it moves
/// nothing, and it catches no touch. Behind the words around her (zIndex where she is placed).
private struct HomeGlow: View {
    let size: CGFloat
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        let radius = CGFloat(Palette.glowRadius(size: Double(size)))
        RadialGradient(colors: [Color(palette.accentFill).opacity(Palette.stageGlowAlpha), Color(palette.accentFill).opacity(0)],
                       center: .center, startRadius: CGFloat(Palette.glowStart), endRadius: radius)
            .frame(width: radius * 2, height: radius * 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// What Home's page follows (HomeCare): the card, and each line that lands while it is up (her line comes in above it).
struct HomeCareFollow: Equatable {
    let key: String?
    let lines: Int
}

/// ship-fix 3 (docs/briefs/ship-fix.md): the crisis card on Home. Her fixed care line and the card's numbers are never
/// cut there: her whole figure gives her words all the room (HomeStage), and the page brings the card into view
/// (HomeView), at every text size.
@MainActor
enum HomeCare {
    /// The key of the card Home shows now (HomeWords draws it under this id), nil with none: the early card of a
    /// turn still running, else the card beside her newest line. Off in Settings: none.
    static func key(_ model: PhoneModel) -> String? {
        guard model.settings.crisisCard else { return nil }
        if let early = model.earlyCard { return early.key }
        guard let line = model.chat.last(where: \.fromAmika), line.care?.showsCard == true else { return nil }
        return TurnCards.key(turn: line.turnId ?? line.id.uuidString)
    }

    /// The message field's place in Home's page (ship-fix 8).
    static let barID = "homeMessageBarPlace"

    /// ship-fix 8: the page rests with the message field at the bottom of what is visible: just above the keyboard
    /// when one is up. With her whole figure her page is exactly that tall then, so her face and her newest line are
    /// in view above it, and never the cards below Home's first screen. Again once the keyboard has moved.
    static func rest(_ proxy: ScrollViewProxy) {
        Task { @MainActor in
            for pause in [30, 300, 600] {
                try? await Task.sleep(for: .milliseconds(pause))
                proxy.scrollTo(barID, anchor: .bottom)
            }
        }
    }

    /// Brings the card to the bottom of what is visible, her care line above it; again once the new rows are laid
    /// out (as Chat settles on its card, ChatFollowing).
    static func show(_ proxy: ScrollViewProxy, key: String) {
        Task { @MainActor in
            for pause in [30, 250, 600] {
                try? await Task.sleep(for: .milliseconds(pause))
                proxy.scrollTo(Optional(key), anchor: .bottom)  // the card's id is the optional key (HomeWords)
            }
        }
    }
}

/// Their and her last lines, the composer, and Talk / Look / Chat.
private struct HomeWords: View {
    @Bindable var model: PhoneModel
    @Binding var look: LookWithMe
    let camera: LookPreviewCamera
    /// True at the accessibility text sizes: below her, the Look window full width among them.
    let stacked: Bool
    let lookLine: HomeLine?
    let onLook: () -> Void
    /// What it shows: everything, or (her whole figure, HomeStage.wholeFigure) only the lines or only the bar.
    var part: Part = .all
    @Environment(\.dynamicTypeSize) private var typeSize

    enum Part { case all, lines, bar }

    var body: some View {
        let chat = model.chat.map { HomeLine(fromAmika: $0.fromAmika, text: $0.text, at: $0.at) }
        let lines = part == .bar ? [] : PhoneHomeLines.last(chat: chat, look: newestLook)
        let herChatLine = model.chat.last(where: \.fromAmika)
        VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            if part != .bar {
                linesPart(lines, herChatLine: herChatLine)
            }
            if part != .lines {
                barPart
            }
        }
    }

    @ViewBuilder private func linesPart(_ lines: [HomeLine], herChatLine: ChatLine?) -> some View {
        if stacked, look.isOpen {
            LookWithMeWindow(look: $look, camera: camera, compact: false, onLook: onLook)
                .accessibilitySortPriority(PhoneHomeOrder.look.priority)
        }
        if lines.isEmpty, !HomeBisect.hides("lines") {
            ChatBubble(text: HomeText.chatEmpty, fromAmika: true)
                .accessibilityIdentifier("homeHerLine")
                .accessibilitySortPriority(PhoneHomeOrder.herLine.priority)
        }
        ForEach(Array((HomeBisect.hides("lines") ? [] : lines).enumerated()), id: \.offset) { _, line in
            ChatBubble(text: line.text, fromAmika: line.fromAmika, time: line.at)
                .accessibilityIdentifier(line.fromAmika ? "homeHerLine" : "homeHisLine")
                .accessibilitySortPriority(line.fromAmika ? PhoneHomeOrder.herLine.priority : PhoneHomeOrder.hisLine.priority)
        }
        // Care beside her reply, as in Chat (spec 18.2, D-31).
        if let line = herChatLine, lines.last?.text == line.text {
            if line.care?.showsMedicalNote == true { MedicalNoteView() }
        }
        // care-after M5: one place for the card: before her line lands (TurnCards) and beside it after, the same view
        // under the same key.
        let landed = lines.last.flatMap { last in herChatLine.flatMap { $0.text == last.text ? $0 : nil } }
        if let card = CrisisCard.forReply(model.earlyCard?.care ?? landed?.care, settings: model.settings) {
            let key = model.earlyCard?.key ?? landed.map { TurnCards.key(turn: $0.turnId ?? $0.id.uuidString) }
            CrisisCardView(card: card, announceKey: key).id(key)
        }
    }

    @ViewBuilder private var barPart: some View {
        if typeSize.isAccessibilitySize {
            // The accessibility sizes: full buttons with words, one under another, then the composer.
            if !HomeBisect.hides("actions") {
                VStack(alignment: .leading, spacing: AmikaSpacing.s) { actions(compact: false) }
            }
            if !HomeBisect.hides("composer") {
                HomeComposer(model: model)
                    .accessibilitySortPriority(PhoneHomeOrder.composer.priority)
            }
        } else {
            // A messaging bar: the composer, then Talk, Look with me and Chat history as named icon buttons, so
            // her bubbles and the bar fit under her chin on one screen (PhoneTalkProblem says what went wrong).
            PhoneTalkProblem(model: model)
            HStack(alignment: .bottom, spacing: AmikaSpacing.s) {
                HomeComposer(model: model)
                    .accessibilitySortPriority(PhoneHomeOrder.composer.priority)
                actions(compact: true)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("homeMessageBar")
            .id(HomeCare.barID)  // ship-fix 8: Home's page rests on the message field (HomeCare.rest)
        }
    }

    /// Her last Look: the model's (a real answer) or this screen's (Demo Mode, a camera problem), the newer.
    private var newestLook: HomeLine? {
        let kept = model.lastLook.map { HomeLine(fromAmika: true, text: $0.text, at: $0.at) }
        guard let lookLine else { return kept }
        guard let kept else { return lookLine }
        return lookLine.at > kept.at ? lookLine : kept
    }

    @ViewBuilder private func actions(compact: Bool) -> some View {
        PhoneTalkButton(model: model, compact: compact)  // phone-wiring: Talk on the iPhone (HomeWiringViews.swift)
            .accessibilitySortPriority(PhoneHomeOrder.talk.priority)
        HomeActionButton(title: look.isOpen ? LookWithMe.closeTitle : LookWithMe.openTitle,
                         systemImage: look.isOpen ? "xmark" : AmikaSymbol.look, compact: compact) {
            if look.isOpen { look.close() } else { look.open() }
        }
        .accessibilityIdentifier("lookWithMeButton")
        .accessibilitySortPriority(PhoneHomeOrder.look.priority)
        HomeActionButton(title: "Chat history", systemImage: AmikaSymbol.chat, compact: compact) {
            AppNavigator.shared.tab = .chat
        }
        .accessibilityHint("Opens the whole conversation")
        .accessibilityIdentifier("homeChatHistory")
        .accessibilitySortPriority(PhoneHomeOrder.chatHistory.priority)
    }
}

/// A button over her: opaque palette surface with palette text (a contrast-tested pair), not glass, which would let
/// her picture show through behind the words.
private struct HomeActionButton: View {
    let title: String
    let systemImage: String
    /// A 44 pt round icon button named for VoiceOver (the messaging bar); false: icon and words, full width.
    var compact = false
    let action: () -> Void
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        let colors = palette.colors
        Button(action: action) {
            if compact {
                Image(systemName: systemImage)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(colors.text)
                    .frame(width: AmikaSpacing.minTap, height: AmikaSpacing.minTap)
                    .background(colors.surface, in: Circle())
                    .contentShape(Circle())
            } else {
                let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
                HStack(spacing: AmikaSpacing.xs) {
                    Image(systemName: systemImage).accessibilityHidden(true)
                    Text(title).fixedSize(horizontal: false, vertical: true)
                }
                .amikaFont(AmikaType.phoneHeadline)
                .foregroundStyle(colors.text)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, AmikaSpacing.l)
                .padding(.vertical, AmikaSpacing.m)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .background(colors.surface, in: shape)
                .contentShape(shape)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// Type to her from Home. The same draft as Chat's composer (model.streaming.input) and the same send.
private struct HomeComposer: View {
    let model: PhoneModel
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var focused: Bool
    /// The placeholder's wrapped height and one line's, measured: the field reserves that many lines.
    @State private var placeholderHeight: CGFloat = 0
    @State private var lineHeight: CGFloat = 0
    private static let placeholder = "Message Amika"

    /// Lines the placeholder wraps to at this width and text size (1 before the first measure). CI run 47385559777
    /// showed the field one line tall (63 pt) under a two-line placeholder text (125 pt) at accessibilityXXXL, the
    /// element-less clip at homeInput; the field now keeps at least these lines.
    private var placeholderLines: Int {
        guard lineHeight > 0 else { return 1 }
        return max(1, Int((placeholderHeight / lineHeight).rounded()))
    }

    var body: some View {
        @Bindable var streaming = model.streaming
        let colors = palette.colors
        HStack(alignment: .bottom, spacing: AmikaSpacing.s) {
            // The placeholder is our own Text, wrapping to as many lines as it needs: a TextField's prompt does not
            // grow the field, and at accessibilityXXXL Apple's audit found it clipped (CI run 47296620287, an element
            // with no label at the field). It sizes the field; the field lies over it; a tap anywhere focuses it.
            ZStack(alignment: .topLeading) {
                Text(verbatim: "M")
                    .amikaFont(AmikaType.phoneBody)
                    .lineLimit(1)
                    .hidden()
                    .accessibilityHidden(true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lineHeight = $0 }
                Text(Self.placeholder)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(streaming.input.isEmpty ? 1 : 0)
                    .accessibilityHidden(true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { placeholderHeight = $0 }
                TextField(Self.placeholder, text: $streaming.input, prompt: Text(""), axis: .vertical)
                    .lineLimit(placeholderLines...max(placeholderLines, typeSize.isAccessibilitySize ? 12 : 4))
                    .fixedSize(horizontal: false, vertical: true)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.text)
                    .focused($focused)
                    .accessibilityLabel(Self.placeholder)
                    .accessibilityIdentifier("homeInput")
                    .onSubmit { if ChatQueue.clean(streaming.input) == nil { KeyboardAway.now() } else { model.sendTyped() } }
                    .onChange(of: streaming.input) { _, text in  // step 8: Return on the empty field (ChatComposer)
                        if KeyboardReturn.putsAway(text) { streaming.input = ""; KeyboardAway.now() }
                    }
            }
            .padding(.horizontal, AmikaSpacing.m)
            .padding(.vertical, AmikaSpacing.s)
            .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap, alignment: .leading)
            .background(colors.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .onTapGesture { focused = true }
            if ChatQueue.clean(streaming.input) != nil {
                Button { model.sendTyped() } label: {
                    Image(systemName: "arrow.up")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color(palette.onAccent))
                        .frame(width: AmikaSpacing.minTap, height: AmikaSpacing.minTap)
                        .background(colors.accentFill, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Send")
                .accessibilityIdentifier("homeSend")
            }
        }
    }
}

// MARK: - Look with me

/// The small camera window over her: the live preview (or, with no camera, a placeholder with the same identifier),
/// Look, front/back and close. The preview is never recorded; Look takes one still through the usual path
/// (PhoneModel.lookNow: sent to the Bridge, deleted after, never in Photos, spec 17).
struct LookWithMeWindow: View {
    @Binding var look: LookWithMe
    let camera: LookPreviewCamera
    /// Over her (a small portrait window, icon buttons); false at the accessibility sizes (full width, below her).
    let compact: Bool
    let onLook: () -> Void

    var body: some View {
        VStack(spacing: AmikaSpacing.xs) {
            LookPreviewArea(camera: camera, side: look.side, looking: look.phase == .looking)
                .frame(width: compact ? 140 : nil, height: compact ? 176 : 240)
                .frame(maxWidth: compact ? nil : .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            if compact {
                HStack(spacing: AmikaSpacing.xs) { buttons }
            } else {
                VStack(alignment: .leading, spacing: AmikaSpacing.s) { buttons }
            }
        }
        .padding(AmikaSpacing.xs)
        .background(Color.black, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Look with me")
        .accessibilityIdentifier("lookWithMeWindow")
        .task(id: look.previewRuns ? look.side.rawValue : "off") {
            if look.previewRuns { await camera.start(look.side) } else { await camera.stop() }
        }
        .onDisappear { Task { await camera.stop() } }
    }

    @ViewBuilder private var buttons: some View {
        windowButton(look.phase == .looking ? LookWithMe.lookingTitle : LookWithMe.lookTitle, symbol: AmikaSymbol.camera,
                     id: "lookFromPreview", enabled: look.canLook, action: onLook)
        windowButton(LookWithMe.flipTitle(look.side), symbol: "arrow.triangle.2.circlepath.camera",
                     id: "lookFlipCamera", enabled: look.phase != .looking) { look.flip() }
        windowButton(LookWithMe.closeTitle, symbol: "xmark", id: "lookClose", enabled: true) { look.close() }
    }

    /// Compact: a 44 pt icon button named for VoiceOver. Full: icon and words.
    private func windowButton(_ title: String, symbol: String, id: String, enabled: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if compact {
                Image(systemName: symbol).font(.body.weight(.semibold))
                    .frame(width: AmikaSpacing.minTap, height: AmikaSpacing.minTap)
            } else {
                HStack(spacing: AmikaSpacing.xs) {
                    Image(systemName: symbol).accessibilityHidden(true)
                    Text(title).fixedSize(horizontal: false, vertical: true)
                }
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap, alignment: .leading)
            }
        }
        .foregroundStyle(.white)
        .disabled(!enabled)
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }
}

/// The preview itself, or what stands in for it. Identifier "lookPreview" either way (the UI test finds it on the
/// simulator, which has no camera).
private struct LookPreviewArea: View {
    let camera: LookPreviewCamera
    let side: CameraSide
    let looking: Bool

    var body: some View {
        ZStack {
            Color.black
            switch camera.availability {
            case .running:
                LookPreviewLayerView(camera: camera)
            case .noCamera, .denied, .starting:
                VStack(spacing: AmikaSpacing.xs) {
                    Image(systemName: camera.availability == .denied ? "video.slash.fill" : AmikaSymbol.look)
                        .font(.title2).accessibilityHidden(true)
                    Text(placeholder).font(.footnote).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(.white)
                .padding(AmikaSpacing.s)
            }
            if looking { ProgressView().tint(.white).accessibilityHidden(true) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LookWithMe.previewLabel(side) + (camera.availability == .running ? "" : ". " + placeholder))
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("lookPreview")
    }

    private var placeholder: String {
        switch camera.availability {
        case .noCamera: LookWithMe.noCamera
        case .denied: "Camera not allowed - enable in iPhone Settings"
        case .starting, .running: "Opening the camera"
        }
    }
}

/// The capture session, touched off the main thread only (startRunning and stopRunning block).
private struct PreviewSession: @unchecked Sendable {
    let session = AVCaptureSession()
}

/// A camera input handed to the session's queue, where alone it is used.
private struct PreviewInput: @unchecked Sendable {
    let input: AVCaptureDeviceInput
}

/// The live preview's own session: it runs only while the window is open and no shot is being taken, and stops on
/// close, on Look (CameraManager opens its own session for the shot) and when Home goes away. Nothing is recorded.
@MainActor @Observable
final class LookPreviewCamera {
    enum Availability: Equatable { case starting, running, noCamera, denied }

    private(set) var availability: Availability = .starting
    /// Made on first use (swiftui-pro round 1): HomeView's `@State` default is evaluated on every init of the view, and
    /// SwiftUI keeps only the first, so an eager session was a throwaway AVCaptureSession per Home re-init.
    @ObservationIgnored private lazy var box = PreviewSession()
    private let queue = DispatchQueue(label: "amika.look.preview")
    @ObservationIgnored private(set) var device: AVCaptureDevice?
    var session: AVCaptureSession { box.session }
    /// Bumped by every start and stop (swiftui-pro round 2): a start that resumes from the permission prompt after the
    /// window closed (its stop ran meanwhile) starts nothing, so the camera never runs with no window showing.
    @ObservationIgnored private var generation = 0

    func start(_ side: CameraSide) async {
        generation += 1
        let mine = generation
        let position: AVCaptureDevice.Position = side == .front ? .front : .back
        // No camera (the simulator): say so without asking for a permission that could not be used.
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
            await stop()
            availability = .noCamera
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else { availability = .denied; return }
        default:
            availability = .denied
            return
        }
        guard let input = (try? AVCaptureDeviceInput(device: device)).map(PreviewInput.init) else {
            availability = .noCamera
            return
        }
        // The last check before the session's queue: stop() queues after this on the same serial queue.
        guard generation == mine, !Task.isCancelled else { return }
        availability = .starting
        let box = box, queue = queue
        let started: Bool = await withCheckedContinuation { done in
            queue.async {
                let session = box.session
                session.beginConfiguration()
                session.sessionPreset = .medium  // a preview only: the still is CameraManager's
                for old in session.inputs { session.removeInput(old) }
                let ok = session.canAddInput(input.input)
                if ok { session.addInput(input.input) }
                session.commitConfiguration()
                if ok, !session.isRunning { session.startRunning() }
                done.resume(returning: ok)
            }
        }
        guard generation == mine else { return }  // stopped while it started: stop()'s own state stands
        self.device = started ? device : nil
        availability = started ? .running : .noCamera
    }

    func stop() async {
        generation += 1
        let box = box, queue = queue
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            queue.async {
                if box.session.isRunning { box.session.stopRunning() }
                done.resume()
            }
        }
        if availability == .running { availability = .starting }
    }
}

/// AVCaptureVideoPreviewLayer in a view, upright however the iPhone is held.
private struct LookPreviewLayerView: UIViewRepresentable {
    let camera: LookPreviewCamera

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = camera.session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.device = camera.device
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        if view.device !== camera.device { view.device = camera.device }
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer {
            // layerClass above makes this cast always succeed.
            layer as? AVCaptureVideoPreviewLayer ?? AVCaptureVideoPreviewLayer()
        }
        private var rotation: AVCaptureDevice.RotationCoordinator?
        var device: AVCaptureDevice? {
            didSet {
                rotation = device.map { AVCaptureDevice.RotationCoordinator(device: $0, previewLayer: previewLayer) }
                setNeedsLayout()
            }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard let rotation, let connection = previewLayer.connection else { return }
            let angle = rotation.videoRotationAngleForHorizonLevelPreview
            if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
        }
    }
}
