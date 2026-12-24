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

/// Her page, Home's first screen (app-pro step 1, docs/briefs/app-pro.md): the greeting, her, and her newest lines
/// under her. It is exactly as tall as what is visible above the pinned message bar (HomeBar) and the keyboard, and
/// she keeps a floor of it (PhoneHomeLayout.page): her face is on screen at every moment of a conversation, and longer
/// words (the crisis card, the largest text) scroll in their own band under her. Read by VoiceOver as: her state, her
/// last line, Talk, Look, chat.
struct HomeStage: View {
    @Bindable var model: PhoneModel
    let stage: PhoneHomeLayout.Stage
    /// The page's width (the screen's, less nothing: she runs edge to edge).
    let width: CGFloat
    /// The first screen's height: what is visible above the message bar. The status chips and cards below start
    /// under it, never in the band above the tab bar where the bar's scroll edge effect fades them (CI run 47296620287).
    let height: CGFloat
    /// The keyboard is up or the crisis card shows: the greeting leaves, and she and her words take its room.
    let compact: Bool
    @Binding var look: LookWithMe
    let camera: LookPreviewCamera
    let lookLine: HomeLine?
    let onLook: () -> Void
    @Environment(\.amikaPalette) private var palette
    @AppStorage(FullBodySwitch.key) private var fullBody = FullBodySwitch.defaultOn
    @AppStorage(Live2DSwitch.key) private var live2d = false
    /// Her words' own height, measured (HomeWordsBand).
    @State private var wordsHeight: CGFloat = 0

    /// Her words' height for the plan; before the first measure, two short lines' worth.
    private var wordsNeed: Double { wordsHeight > 0 ? Double(wordsHeight) : 120 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !compact { header }
            GeometryReader { room in
                if stage.overlays, fullBody, !live2d {
                    wholeFigure(room.size)
                } else {
                    portrait(room.size)
                }
            }
            .zIndex(-1)  // her light passes behind the greeting above, never over it
        }
        .frame(width: width, height: max(height, 1), alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeStage")
        // Setup's sheets, opened from the row in the header (SetupHomeRow): held here, on a view that stays when the
        // keyboard or the crisis card takes the header away. Off at the accessibility sizes (the short card has them).
        .modifier(SetupSheets(model: model, onHome: true, on: stage.overlays))
    }

    /// Her whole figure (Settings' "Show her full body": the pack's body). With room beside her for a readable column
    /// (a short page: the keyboard is up) her words go there and she stays whole; else she is above and her words
    /// under her. Nothing lies over her. The accessibility text sizes keep `portrait`.
    @ViewBuilder private func wholeFigure(_ size: CGSize) -> some View {
        let aspect = AliveBodyView.aspect(framing: .threeQuarter)
        let plan = PhoneHomeLayout.fullBodyPlan(width: Double(size.width), height: Double(size.height), aspect: aspect)
        if plan.beside, !careShown {
            HStack(alignment: .center, spacing: AmikaSpacing.s) {
                // Her words beside her: she keeps to her own column (no wander lane).
                figure(width: CGFloat(plan.figureWidth), height: CGFloat(plan.figureHeight), lane: 0,
                       head: CGSize(width: plan.figureWidth, height: plan.figureHeight * PhoneHomeLayout.headShare))
                words(maxHeight: size.height)
                    .frame(width: CGFloat(plan.besideWidth))
            }
            .padding(.horizontal, AmikaSpacing.phonePadding)
            .frame(width: size.width, height: size.height)
        } else {
            // ship-fix 3 and app-pro: in care too she keeps her floor, and the card scrolls in the band under her.
            let page = PhoneHomeLayout.page(height: Double(size.height), words: wordsNeed, tight: compact)
            let head = PhoneHomeLayout.head(slot: page.figure, width: Double(size.width), aspect: aspect, close: page.close)
            VStack(spacing: 0) {
                Group {
                    if page.close {
                        // A short slot: her head and shoulders, her figure drawn bigger and cut at the slot's bottom.
                        figure(width: CGFloat(min(Double(size.width), head.drawn * aspect)), height: CGFloat(head.drawn), lane: 0,
                               head: CGSize(width: head.headWidth, height: head.headHeight))
                            .frame(width: size.width, height: CGFloat(page.figure), alignment: .top)
                            .clipped()
                    } else {
                        let fit = PhoneHomeLayout.fullBodyFit(width: Double(size.width), height: page.figure, aspect: aspect)
                        // She wanders her band above her words, across the screen and back (HomeWander).
                        figure(width: CGFloat(fit.w), height: CGFloat(fit.h),
                               lane: max(0, size.width / 2 - CGFloat(fit.w) * 0.3),
                               head: CGSize(width: fit.w, height: fit.h * PhoneHomeLayout.headShare))
                            .frame(width: size.width, height: CGFloat(page.figure))
                    }
                }
                .zIndex(-1)  // her light passes behind her words below, never over them
                words(maxHeight: CGFloat(page.words))
                    .padding(.horizontal, AmikaSpacing.phonePadding)
            }
            .frame(width: size.width, height: size.height, alignment: .top)
        }
    }

    /// Her figure, `width` x `height`, in her light; the Look window over its top corner when open. `head`: her
    /// head's box from her figure's top (HomeFaceMarker).
    private func figure(width: CGFloat, height: CGFloat, lane: CGFloat, head: CGSize) -> some View {
        HomeFace(model: model, size: height, windowWidth: width, bodyWidth: width)
            .frame(width: width, height: height)
            .overlay(alignment: .top) { HomeFaceMarker(size: head) }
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

    /// Their and her newest lines in a band at most `maxHeight` tall: as tall as they are when they fit, else
    /// scrolling there (one copy, measured: no ViewThatFits, whose unchosen copy would stay in the accessibility tree).
    private func words(maxHeight: CGFloat, stacked: Bool = false) -> some View {
        HomeWordsBand(model: model, look: $look, camera: camera, stacked: stacked, lookLine: lookLine, onLook: onLook,
                      maxHeight: max(0, maxHeight), wordsHeight: $wordsHeight)
    }

    /// The crisis card is on Home (before her line, or beside it).
    private var careShown: Bool { HomeCare.key(model) != nil }

    /// The page with her bust-sized square: her words from below her chin, under her at the accessibility sizes.
    private func portrait(_ size: CGSize) -> some View {
        let page = PhoneHomeLayout.page(height: Double(size.height), words: wordsNeed, tight: compact)
        let face = CGFloat(PhoneHomeLayout.square(stage: stage, slot: page.figure))
        return VStack(spacing: 0) {
            HomeFace(model: model, size: face, windowWidth: width)
                .frame(width: width, height: face)
                // Her face is within 0.19 to 0.81 of her square, her chin at 0.88 at the lowest (PhoneHomeLayout).
                .overlay(alignment: .top) { HomeFaceMarker(size: CGSize(width: min(face, width) * 0.62, height: face * 0.88)) }
                // Her bust glides along her band too (HomeWander). Only where her words lie over her lower part: at
                // the accessibility sizes she stays.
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
                // Her slot: her square may run past its bottom, under her words, from below her chin (wordsStart).
                .frame(width: width, height: CGFloat(page.figure), alignment: .top)
                .zIndex(-1)
            words(maxHeight: CGFloat(page.words), stacked: !stage.overlays)
                .padding(.horizontal, AmikaSpacing.phonePadding)
        }
        .frame(width: size.width, height: size.height, alignment: .top)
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
                        // The day, not the clock (the status bar has it); at the accessibility sizes the greeting alone.
                        if stage.overlays {
                            Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                                .amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                        }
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
                // What she has set for them (HomeBookedViews.swift): the next alarm, timer or reminder, or "Nothing is
                // set"; always there, and it opens the list. Under her page at the accessibility sizes (it places itself).
                HomeBookedRow(place: .header)
                // What still needs them, as one row (SetupViews.swift); under her page at the accessibility sizes.
                if stage.overlays { SetupHomeRow(model: model) }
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

/// Where her head is on Home, for HomeHerFaceUITests (`-AmikaUITestFaceMarker`, DEBUG builds only): a clear box
/// over her head with its own identifier, so the test measures her face's frame and not her whole figure's. Nothing
/// without the switch, and nothing in a Release build.
private struct HomeFaceMarker: View {
    let size: CGSize
    #if DEBUG
    private static let on = ProcessInfo.processInfo.arguments.contains("-AmikaUITestFaceMarker")
    #else
    private static let on = false
    #endif

    var body: some View {
        if Self.on {
            Color.clear
                .frame(width: max(1, size.width), height: max(1, size.height))
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel("Her face")
                .accessibilityIdentifier("homeHerFace")
        }
    }
}

/// What her words' band follows (HomeWordsBand): the card, each line that lands, who said the newest, and the band's
/// own height (the keyboard coming and going).
struct HomeCareFollow: Equatable {
    let key: String?
    let lines: Int
    var newestIsHers = false
    var band = 0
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

    /// The id of the end of Home's lines, and of her newest line (HomeWords).
    static let endID = "homeWordsEnd"
    static let newestID = "homeNewestLine"

    /// Brings the card's first number to the middle of her words' band: the end of her care line above it, the
    /// card's other rows below, one drag away; again once the new rows are laid out (as Chat settles on its card).
    static func show(_ proxy: ScrollViewProxy, key: String) {
        Task { @MainActor in
            for pause in [30, 250, 600] {
                try? await Task.sleep(for: .milliseconds(pause))
                proxy.scrollTo(ChatScroll.numbersID(key), anchor: .center)
            }
        }
    }

    /// Her page's id on Home's scroll, and the way back to it: when a line lands or the keyboard comes up she is
    /// never left scrolled away while they talk (app-pro step 1).
    static let pageID = "homePageTop"
    static func page(_ proxy: ScrollViewProxy) { proxy.scrollTo(pageID, anchor: .top) }

    /// No card: her newest line from its top (a line taller than the band is read from its start; a shorter one
    /// rests on the band's end), or, while her reply is still to come, the end of what they just sent.
    static func newest(_ proxy: ScrollViewProxy, hers: Bool) {
        Task { @MainActor in
            for pause in [30, 250, 600] {
                try? await Task.sleep(for: .milliseconds(pause))
                if hers { proxy.scrollTo(newestID, anchor: .top) } else { proxy.scrollTo(endID, anchor: .bottom) }
            }
        }
    }
}

/// Her words' band on Home: their and her newest lines (and the crisis card), scrolling when taller than the band,
/// and following the newest by itself.
private struct HomeWordsBand: View {
    @Bindable var model: PhoneModel
    @Binding var look: LookWithMe
    let camera: LookPreviewCamera
    let stacked: Bool
    let lookLine: HomeLine?
    let onLook: () -> Void
    let maxHeight: CGFloat
    @Binding var wordsHeight: CGFloat

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                HomeWords(model: model, look: $look, camera: camera, stacked: stacked, lookLine: lookLine, onLook: onLook)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.bottom)
            .frame(height: wordsHeight > 0 ? min(maxHeight, wordsHeight) : maxHeight)
            .onChange(of: HomeCareFollow(key: HomeCare.key(model), lines: model.chat.count,
                                         newestIsHers: model.chat.last?.fromAmika ?? true, band: Int(maxHeight)),
                      initial: true) { _, now in
                if let key = now.key { HomeCare.show(proxy, key: key) } else { HomeCare.newest(proxy, hers: now.newestIsHers) }
            }
        }
    }
}

/// Their and her newest lines, with the crisis card beside her reply.
private struct HomeWords: View {
    @Bindable var model: PhoneModel
    @Binding var look: LookWithMe
    let camera: LookPreviewCamera
    /// True at the accessibility text sizes: the Look window full width among them.
    let stacked: Bool
    let lookLine: HomeLine?
    let onLook: () -> Void

    var body: some View {
        let chat = model.chat.map { HomeLine(fromAmika: $0.fromAmika, text: $0.text, at: $0.at) }
        let lines = PhoneHomeLines.last(chat: chat, look: newestLook)
        let herChatLine = model.chat.last(where: \.fromAmika)
        VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            linesPart(lines, herChatLine: herChatLine)
            Color.clear.frame(height: 1).id(HomeCare.endID).accessibilityHidden(true)  // what the band rests on
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        ForEach(Array((HomeBisect.hides("lines") ? [] : lines).enumerated()), id: \.offset) { offset, line in
            ChatBubble(text: line.text, fromAmika: line.fromAmika, time: line.at)
                .accessibilityIdentifier(line.fromAmika ? "homeHerLine" : "homeHisLine")
                .accessibilitySortPriority(line.fromAmika ? PhoneHomeOrder.herLine.priority : PhoneHomeOrder.hisLine.priority)
                .id(offset == lines.count - 1 ? HomeCare.newestID : "homeLine-\(offset)")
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
            // Its first number carries the id her words' band settles on (HomeCare.show).
            CrisisCardView(card: card, announceKey: key, firstRowID: key.map { ChatScroll.numbersID($0) }).id(key)
        }
    }

    /// Her last Look: the model's (a real answer) or this screen's (Demo Mode, a camera problem), the newer.
    private var newestLook: HomeLine? {
        let kept = model.lastLook.map { HomeLine(fromAmika: true, text: $0.text, at: $0.at) }
        guard let lookLine else { return kept }
        guard let kept else { return lookLine }
        return lookLine.at > kept.at ? lookLine : kept
    }
}

/// Home's message bar (app-pro step 1), pinned under her page and above the keyboard: the field, Send, Talk, Look
/// with me and Chat history. One row of named icon buttons at the default sizes; at the accessibility sizes the field
/// on its own row and the buttons, bigger, under it (away while they type, so her words keep their room).
struct HomeBar: View {
    @Bindable var model: PhoneModel
    @Binding var look: LookWithMe
    let keyboardUp: Bool
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            PhoneTalkProblem(model: model)  // what went wrong with the last Talk, above the bar
            if typeSize.isAccessibilitySize {
                if !HomeBisect.hides("composer") {
                    HomeComposer(model: model)
                        .accessibilitySortPriority(PhoneHomeOrder.composer.priority)
                }
                if !keyboardUp, !HomeBisect.hides("actions") {
                    HStack(spacing: AmikaSpacing.m) { actions(side: 56) }
                }
            } else {
                HStack(alignment: .bottom, spacing: AmikaSpacing.s) {
                    if !HomeBisect.hides("composer") {
                        HomeComposer(model: model)
                            .accessibilitySortPriority(PhoneHomeOrder.composer.priority)
                    }
                    if !HomeBisect.hides("actions") { actions(side: AmikaSpacing.minTap) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AmikaSpacing.phonePadding)
        .padding(.top, AmikaSpacing.xs)
        .padding(.bottom, AmikaSpacing.s)
        .background(Color(palette.background))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeMessageBar")
    }

    @ViewBuilder private func actions(side: CGFloat) -> some View {
        PhoneTalkButton(model: model, compact: true, side: side)  // phone-wiring: Talk on the iPhone (HomeWiringViews.swift)
            .accessibilitySortPriority(PhoneHomeOrder.talk.priority)
        HomeActionButton(title: look.isOpen ? LookWithMe.closeTitle : LookWithMe.openTitle,
                         systemImage: look.isOpen ? "xmark" : AmikaSymbol.look, side: side) {
            if look.isOpen { look.close() } else { look.open() }
        }
        .accessibilityIdentifier("lookWithMeButton")
        .accessibilitySortPriority(PhoneHomeOrder.look.priority)
        HomeActionButton(title: "Chat history", systemImage: AmikaSymbol.chat, side: side) {
            AppNavigator.shared.tab = .chat
        }
        .accessibilityHint("Opens the whole conversation")
        .accessibilityIdentifier("homeChatHistory")
        .accessibilitySortPriority(PhoneHomeOrder.chatHistory.priority)
    }
}

/// A round icon button in Home's bar, named for VoiceOver and for the large content viewer: opaque palette surface
/// with palette text (a contrast-tested pair).
private struct HomeActionButton: View {
    let title: String
    let systemImage: String
    /// Its side: 44 pt, bigger at the accessibility sizes.
    var side: CGFloat = AmikaSpacing.minTap
    let action: () -> Void
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        let colors = palette.colors
        Button(action: action) {
            Image(systemName: systemImage)
                .font((side > 50 ? Font.title2 : Font.body).weight(.semibold))
                .foregroundStyle(colors.text)
                .frame(width: side, height: side)
                .background(colors.surface, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityShowsLargeContentViewer { Label(title, systemImage: systemImage) }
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
