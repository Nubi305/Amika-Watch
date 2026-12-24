// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI
import UIKit
import Combine
import AmikaCore

/// Amika pink, readable as text: bright #FF6FAE on dark backgrounds, deep rose #B3125A (6.4:1 on white) on light ones.
/// The bright pink alone is 2.4:1 on white and failed the accessibility audit (spec 16.9, 19.1).
private let pink = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
        ? UIColor(red: 1, green: 0x6F / 255, blue: 0xAE / 255, alpha: 1)
        : UIColor(red: 0xB3 / 255, green: 0x12 / 255, blue: 0x5A / 255, alpha: 1)
})

struct PhoneRootView: View {
    @Bindable var model: PhoneModel
    /// v1.5 alerts: `amika://` links (Bark's url, a notification's Open) select a tab (AmikaCore DeepLink).
    @Bindable private var navigator = AppNavigator.shared

    var body: some View {
        TabView(selection: $navigator.tab) {
            Tab("Amika", systemImage: "sparkles", value: PhoneTab.amika) {
                HomeView(model: model).demoModeBanner(model.isDemoMode && !HomeBisect.hides("banner"))
                    .safeModeBanner()  // crash-shield: Safe Mode, or a step-down said once
                    .liteBanner(!model.isDemoMode && PhoneSetup.shared.showsLiteBanner, home: true)  // review E1: Later, no Mac
            }
            Tab("Chat", systemImage: "bubble.left.and.bubble.right", value: PhoneTab.chat) {
                ChatView(model: model).demoModeBanner(model.isDemoMode).liteBanner(!model.isDemoMode && PhoneSetup.shared.showsLiteBanner)
                    .safeModeBanner()
            }
            // app-pro step 2 (AmikaCore PhoneTabs): nothing dead on the bar. Digest only with mail behind it or in
            // Demo Mode; Camera is Settings > Camera & Eyes (EyesScreen) and Look on Home.
            if model.showsDigestTab {
                Tab("Digest", systemImage: "envelope.fill", value: PhoneTab.digest) {
                    PhoneDigestView(model: model).demoModeBanner(model.isDemoMode).liteBanner(!model.isDemoMode && PhoneSetup.shared.showsLiteBanner)
                }
            }
            Tab("Settings", systemImage: "gearshape.fill", value: PhoneTab.settings) {
                PhoneSettingsView(model: model).demoModeBanner(model.isDemoMode).liteBanner(!model.isDemoMode && PhoneSetup.shared.showsLiteBanner)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        // First-run step 8 (the Fable first-day QA): a flagged turn puts the keyboard away on Home and in Chat, so the
        // crisis card's numbers are not under it. Chat also scrolls the card into view (ChatView).
        .onChange(of: model.chat.last?.id) {
            guard let line = model.chat.last, line.fromAmika,
                  CrisisCard.forReply(line.care, settings: model.settings) != nil else { return }
            KeyboardAway.now()
        }
        .amikaTheme()  // palette, tint and the user's theme (Shared/AmikaDesign.swift, steal list #38)
        // The Demo Mode banner sits above each tab's NavigationStack in a VStack (DemoModeBanner.swift), so the
        // navigation bar and title lay out below it. As a safe-area inset inside each stack it was drawn over the
        // bar: the large titles lay wholly under the yellow (Settings' "Settings" at y 119-159, banner 0-199, CI run
        // 47091853132). On the TabView itself it didn't inset the tabs' content on iOS 26 (lead run 46865233056).
        .amikaAppLock()
        .onChange(of: navigator.tab, initial: true) { _, tab in  // crash-shield: the screen, as a fixed name
            // A link's tab that is not on the bar lands where its content is (PhoneTabs.landing): never a blank tab.
            let to = PhoneTabs.landing(tab, digest: model.showsDigestTab)
            if to.eyes { navigator.settingsPath = []; navigator.eyesShown = true }
            if to.tab != tab { navigator.tab = to.tab; return }
            AppCrashShield.shared.breadcrumbs.screen(ShieldScreen.of(tab))
        }
        .onChange(of: model.showsDigestTab) { _, shown in  // the Mac was unpaired while they were on Digest
            if !shown, navigator.tab == .digest { navigator.tab = .amika }
        }
    }
}

/// Screen 1 (spec 4.2, 13; docs/briefs/phone-amika.md, docs/briefs/app-pro.md): Amika is the screen. Her page
/// (HomeStage, HomeStageViews.swift) is the first screenful: the greeting, her, and their and her newest lines under
/// her, with the message bar (HomeBar: the field, Talk, Look with me, Chat history) pinned under it, above the
/// keyboard. Her face stays on screen while they talk. Below her page, one scroll away, the rest of Home: links,
/// digest, helpers, Our Story.
struct HomeView: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @Bindable private var navigator = AppNavigator.shared
    /// The time Home's dated lines are drawn for (the Morning card): moved on each half minute and on coming back.
    @State private var clock = Date()
    @State private var look = LookWithMe()
    @State private var camera = LookPreviewCamera()
    /// A Look answered on this screen that did not reach the model's lastLook (Demo Mode, a camera problem).
    @State private var lookLine: HomeLine?
    /// Her page's visible height: the scroll view's own, above the pinned message bar (and the keyboard).
    @State private var pageHeight: CGFloat = 0
    @State private var keyboardUp = false

    var body: some View {
        GeometryReader { outer in
            let geo = HomeTestSize.apply(outer.size)
            let window = HomeTestSize.window ?? PhoneWindow.size(fallback: geo)
            let stage = PhoneHomeLayout.stage(windowWidth: Double(window.width), windowHeight: Double(window.height),
                                              accessibilityText: typeSize.isAccessibilitySize)
            // Before the first measure: the view's height less a bar's worth.
            let visible = max(0, (pageHeight > 0 ? pageHeight : geo.height - 64) - AmikaSpacing.s)
            let care = HomeCare.key(model)
            VStack(spacing: 0) {
                ScrollViewReader { proxy in  // ship-fix 3 and app-pro: her page is brought back when a line or the card lands
                ScrollView {
                    VStack(alignment: .leading, spacing: AmikaSpacing.l) {
                        HomeStage(model: model, stage: stage, width: geo.width, height: visible,
                                  compact: keyboardUp || care != nil, look: $look, camera: camera,
                                  lookLine: lookLine, onLook: lookFromWindow)
                            .id(HomeCare.pageID)
                        more.padding(.horizontal, AmikaSpacing.phonePadding)
                    }
                    .padding(.top, AmikaSpacing.s)
                    .padding(.bottom, AmikaSpacing.l)
                }
                .scrollDismissesKeyboard(.interactively)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
                .onChange(of: HomeCareFollow(key: care, lines: model.chat.count, band: keyboardUp ? 1 : 0)) { _, _ in
                    HomeCare.page(proxy)  // the scroll itself is HomeCare's: this file's only scroller is Chat's (ChatFollowsWiringTests)
                }
                }  // ScrollViewReader
                // The message bar, pinned: under her page, above the tab bar and the keyboard.
                HomeBar(model: model, look: $look, keyboardUp: keyboardUp)
            }
            .frame(width: geo.width, height: geo.height)
            .frame(width: outer.size.width, height: outer.size.height, alignment: .topLeading)
        }
        #if DEBUG || targetEnvironment(simulator)  // the Release probe runs on the simulator; never a device build
        .task { ArtPackSync.shared.installUITestFullBodyPack() }  // -AmikaUITestFullBodyPack only
        #endif
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardUp = false
        }
        // The page's own colour, over the layer below: nobody ever sees that small square (it stuck out beside the
        // message field, Stability 50974316515). It is not hidden, faded or shrunk away: covered.
        .background { Color(palette.background).ignoresSafeArea() }
        // Her window's inline layer (docs/briefs/float.md): behind Home, where the system floats her from. Whether iOS
        // still starts the window by itself from a covered layer: not measured (a simulator can't show it).
        .background(alignment: .bottomLeading) {
            FloatLayerHost().frame(width: 30, height: 40).allowsHitTesting(false)
                .onAppear { AmikaFloat.shared.inlineChanged(shown: true) }
                .onDisappear { AmikaFloat.shared.inlineChanged(shown: false) }
        }
        .onChange(of: model.petState, initial: true) { _, state in AmikaFloat.shared.state = state }
        .onChange(of: model.settings.voice, initial: true) { _, on in AmikaFloat.shared.voiceOn = on }
        .amikaScreenBackground()
        .onDisappear { look.close() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { look.close() } else { clock = Date() }
        }
        // One task for as long as Home is on screen (a timer held by the view was made again, and its half minute
        // started again, each time the root view was drawn).
        .task {
            while !Task.isCancelled {
                PhoneBooked.shared.refresh()  // what she has set: what rang leaves Home's row
                try? await Task.sleep(for: .seconds(30))
                clock = Date()
            }
        }
        // What she has set (app-pro): read again after each line of the conversation (her hands book before her line
        // shows) and when the app comes back; the list is a sheet of Home's, held by a view that stays.
        .onChange(of: model.chat.count, initial: true) { _, _ in PhoneBooked.shared.refresh() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { PhoneBooked.shared.refresh() } }
        .sheet(isPresented: $navigator.bookedShown) { HomeBookedSheet() }
    }

    /// Look from the camera window: the preview stops, one still goes the usual way (deleted after), she answers.
    private func lookFromWindow() {
        guard look.startLook() else { return }
        let side = look.side
        let demo = model.isDemoMode
        Task {
            await camera.stop()
            // Demo Mode has no Bridge to see with: no photo is taken, and she says so.
            let answer: String
            if demo {
                answer = LookWithMe.demoAnswer
            } else {
                model.soulTurnBegan()  // SOUL.md (the lead's review 4): the iPhone's Look is a turn of theirs
                answer = await model.lookNow(camera: side).description
            }
            look.finish(answer: answer)
            if model.lastLook?.text != answer { lookLine = HomeLine(fromAmika: true, text: answer, at: Date()) }
            Announce.queued(answer)  // the answer shows out of focus: VoiceOver hears it (swiftui-pro round 2)
        }
    }

    /// Everything else Home had, below her page.
    @ViewBuilder private var more: some View {
        let colors = palette.colors
        VStack(alignment: .leading, spacing: AmikaSpacing.l) {
            // easy setup: "Her mind is ready", once; and at the accessibility sizes Setup's short card (the row they are
            // on, Show all, Hide). At the other sizes Setup is one row under the greeting (SetupHomeRow, HomeStage).
            HomeBookedRow(place: .below)  // what she has set, at the accessibility sizes (HomeBookedViews.swift)
            SetupHomeCard(model: model)
            FloatOfferCard()  // docs/briefs/float.md: let her float over the screen (once)
            FloatProbeLine()  // DEBUG, -AmikaFloatProbe only
            MorningHomeCard(model: model, now: clock)  // speaks-first: the morning with no Mac (HeartRelay.swift)
            if !PhoneSetup.shared.showsOnHome { MindProgressLine() }  // her mind's download until it is ready
            // No Mac paired: there is nothing to fetch, so no "Bridge offline" here (review E1: the iPhone-only path
            // never says Bridge), and no Digest tab or chip either (app-pro step 2: nothing made up outside Demo Mode).
            if let error = model.digestError, !model.apiKey.isEmpty {
                // Spec 19.4 Home error: what failed, Retry, and how old the last digest is.
                Banner(.error, title: error,
                       message: model.digest.map { "Last digest at \($0.timestamp)" } ?? "No digest yet",
                       actionTitle: "Retry") {
                    Task { await model.refreshDigest(force: true) }
                }
            } else if model.shownDigest == nil {
                HomeWaiting(model: model)  // Home loading; after 10 s "Tap to retry" (spec 19.4). Not in Demo Mode.
            }
            if !HomeBisect.hides("chips") {
                // Laid out once, chosen by text size. Not ViewThatFits: its unchosen copy stays in the accessibility
                // tree, and at accessibilityXXXL Apple's audit reported that copy's chip text as clipped with no
                // element (CI run 47437996197: the bisect's 2 issues went to 0 with only the chips hidden; the same
                // cause as the Digest chips, run 47040633621). check_guards.py: no_view_that_fits_on_iphone.
                if typeSize >= .xLarge {
                    VStack(alignment: .leading, spacing: AmikaSpacing.s) { homeChips }
                } else {
                    HStack(spacing: AmikaSpacing.s) { homeChips }
                }
            }
            if let look = model.lastLook {
                AmikaCard {
                    AmikaSectionHeader(title: "Last look", symbol: AmikaSymbol.look)
                    Text(look.text).amikaFont(AmikaType.phoneBody).foregroundStyle(colors.text)
                    Text(look.at, style: .time).amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                }
            }
            ListeningHomeLine(model: model)  // Always Listening status, only when it is on (D-007)
            HelpersRow(phone: model)  // v1.5 approvals and jobs (HelpersRow.swift)
            if !HomeBisect.hides("habits") {
                HabitsHomeCard()  // round 3: their habits, one tap Done, streak and week; absent with none
            }
            // Our Story is the Mac's journal: no row while no Mac is paired (PhoneOnlyWording; the seeded UI test shows it).
            if !HomeBisect.hides("journal"), PhoneOnlyWording.showsOurStory(macPaired: model.macPaired || JournalModel.seeded) {
                JournalHomeRow(model: model)  // Our Story (JournalView.swift, docs/STORY.md)
            }
            MemoryHomeRow()  // what she remembers (MemoryViews.swift, docs/briefs/memory-see.md)
        }
        .accessibilitySortPriority(PhoneHomeOrder.more.priority)
    }

    @ViewBuilder private var homeChips: some View {
        StatusChip(model.watchReachable ? "Watch connected" : "Watch not connected", symbol: AmikaSymbol.watch,
                   tone: model.watchReachable ? .success : .neutral)
        if model.showsDigestTab, let digest = model.shownDigest {  // in Demo Mode the mock digest (labelled on the Digest tab)
            StatusChip(digest.needsReplyCount == 0 ? "All caught up" : "\(digest.needsReplyCount) need you",
                       symbol: digest.needsReplyCount == 0 ? AmikaSymbol.done : AmikaSymbol.needsReply,
                       tone: digest.needsReplyCount == 0 ? .success : .danger)
        }
    }
}

/// Screen 2 (spec 4.2). Bridge-held history arrives in M4 (/chat/history); until then the turns relayed this session.
struct ChatView: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Whether Chat follows its newest line, and the one place that scrolls it (ChatFollow below).
    @State private var newest = ChatFollow()

    /// Crash-hunt step 3: Chat follows each new line to the bottom. It only started at the bottom (defaultScrollAnchor)
    /// and its list is lazy: in release probe 50806131934 ("long"; 50718324397, "emoji-only") her reply was relayed
    /// (its stage log) yet no line of hers came on screen, read as landing below the screen. ChatFollowsUITests.
    static let bottomID = "chatBottom"

    /// The only scroll to the newest line: new lines, her words, their Send and the way back all come here. It does
    /// nothing while they are scrolled up, so no caller can pull them away.
    private func follow(_ proxy: ScrollViewProxy) {
        guard newest.mayFollow else { return }
        newest.settle(proxy, to: Self.bottomID, anchor: .bottom, reduceMotion: reduceMotion)
    }

    var body: some View {
        let _ = ReleaseProbe.chatBody()  // proof C: how often Chat's whole body runs (simulator probe only)
        // phone-wiring: the last 50 turns survive a relaunch, load from the Bridge, and can be searched.
        @Bindable var wiring = model.wiring
        let lines = wiring.visibleChat(model.chat)
        // app-pro step 3 (AmikaCore ChatGrouping): each line's place in its group, by its id.
        let marks = Dictionary(zip(lines.map(\.id), ChatGrouping.marks(lines.map { ($0.fromAmika, $0.at) }, calendar: .current)),
                               uniquingKeysWith: { first, _ in first })  // two lines with one id must not stop Chat
        NavigationStack {
            ScrollViewReader { proxy in  // following the newest line, and the crisis card brought into view
            ScrollView {
                LazyVStack(spacing: AmikaSpacing.s) {
                    if !model.chat.isEmpty { ChatSearchField(text: $wiring.chatSearch) }
                    if model.chat.isEmpty {
                        EmptyState(symbol: AmikaSymbol.chat, title: HomeText.chatEmpty, message: HomeText.chatEmptyMessage)
                        if model.isDemoMode { DemoChatTry(model: model) }  // Demo Mode's mock reply (spec 16.2)
                    } else if lines.isEmpty {
                        EmptyState(symbol: "magnifyingglass", title: HomeText.noChatMatches)
                    }
                    if let problem = wiring.chatProblem {
                        Banner(.warning, title: problem)
                    }
                    // care-after M5: the lines, each turn's one crisis card, what follows, and a card whose line has not
                    // come yet, as ONE list (AmikaCore TurnCards.rows): when her line lands the same card moves under it.
                    ForEach(TurnCards.rows(lines, early: model.earlyCard, turn: \.turnId, care: { $0.fromAmika ? $0.care : nil })) { row in
                        switch row {
                        case .line(let line): lineRow(line, last: line.id == lines.last?.id, mark: marks[line.id])
                        case .card(let key, let care):
                            // Crisis care (D-31): beside her reply, or before it: fixed words and the country's numbers.
                            if let card = CrisisCard.forReply(care, settings: model.settings) {
                                CrisisCardView(card: card, announceKey: key, firstRowID: ChatScroll.numbersID(key))
                                    .id(ChatScroll.cardID(key))
                                    // The way back is never over the card (ChatWayBack).
                                    .onGeometryChange(for: ChatWayBack.Band.self) { ChatScroll.band($0) } action: { newest.card(key, at: $0) }
                                    .onDisappear { newest.card(key, at: nil) }
                            }
                        case .tail: tail
                        }
                    }
                    Color.clear.frame(height: 1).id(Self.bottomID).accessibilityHidden(true)  // what follow() scrolls to
                }
                .padding(.horizontal, AmikaSpacing.l)
                .padding(.vertical, AmikaSpacing.s)
            }
            .defaultScrollAnchor(model.chat.isEmpty ? .center : .bottom)
            // Step 8: a drag on the conversation puts the keyboard away (and the composer's Done does too).
            .scrollDismissesKeyboard(.immediately)
            // Her words are followed here, by the conversation's height (a new wrapped line), not by reading her draft:
            // this body must not run per token (freeze-root).
            .onScrollGeometryChange(for: ChatFollowing.Spot.self) { geometry in
                // Not visibleRect: it reaches under the composer and the keyboard (ChatFollowing.Spot).
                ChatFollowing.Spot(offset: geometry.contentOffset.y, containerHeight: geometry.containerSize.height,
                                   coveredBottom: geometry.contentInsets.bottom, contentHeight: geometry.contentSize.height)
            } action: { _, spot in
                if newest.saw(spot) { follow(proxy) }
            }
            .onScrollPhaseChange { _, phase in newest.phase(phase) }
            // A new line is followed unless they scrolled up; one of theirs always is (they just sent it).
            // A flagged turn puts the keyboard away and brings the card into view from its top, its numbers on
            // screen, whatever was scrolled (the QA's crisis fail: the numbers sat under the keyboard).
            .onChange(of: model.chat.last?.id) {
                guard let line = model.chat.last else { return }
                if line.fromAmika, CrisisCard.forReply(line.care, settings: model.settings) != nil {
                    // The card first (a lazy row is made once it is near), then its first number a quarter down:
                    // the title above it at the default size, the numbers first at the largest (Compile 50668553187:
                    // with the card's top at the top, the first number sat at y 1828 at accessibilityXXXL).
                    newest.showCard(proxy, card: TurnCards.key(turn: line.turnId ?? line.id.description), reduceMotion: reduceMotion)
                } else if newest.newLine(fromThem: !line.fromAmika) {
                    follow(proxy)
                }
            }
            .refreshable { await model.wiring.loadChatHistory(userAsked: true) }
            .task { await model.wiring.loadChatHistory() }
            // Over the conversation and above the composer, before the bar: it takes no room, so showing it moves nothing.
            .overlay(alignment: .bottomTrailing) { ChatNewestButton(newest: newest) { follow(proxy) } }
            // v1.5 streaming: status bar, queue, type or Talk. A safe-area bar (iOS 26), not a plain inset: the scroll
            // edge effect then reaches under the composer, so a bubble scrolled behind it is cut off instead of showing
            // through it (the audit failed the last bubble's time there, CI run 47009983251).
            .safeAreaBar(edge: .bottom) {
                ChatComposer(model: model)
            }
            .amikaScreenBackground()
            .navigationTitle("Chat")
            // Inline (app-pro step 3, design-audit's SPEC): the large title left a band of empty screen over the
            // conversation and shrank mid-audit when the list moved (run 49031857745).
            .navigationBarTitleDisplayMode(.inline)
            // With her voice off, VoiceOver hears her reply when it lands (swiftui-pro round 2): nothing else says she
            // answered. Only a line that just came, never one loaded from history; with her voice on she says it herself.
            .onChange(of: model.chat.last?.id) {
                guard !model.settings.voice, let line = model.chat.last, line.fromAmika,
                      abs(line.at.timeIntervalSinceNow) < 30 else { return }
                Announce.queued("Amika: \(line.text)")
            }
            // Her first streamed words (crash-hunt freeze-root cause 5): a stored flag written only when it flips, never the
            // draft. follow() keeps the rule: scrolled up, or a crisis card held in view, nothing moves.
            .onChange(of: model.streaming.draftIsEmpty) { follow(proxy) }
            // care-after M5: a card that came before her reply is brought into view the moment it is up, as one beside a line
            .onChange(of: model.earlyCard?.key) { _, key in
                if let key { newest.showCard(proxy, card: key, reduceMotion: reduceMotion) }
            }
            }  // ScrollViewReader
        }
    }

    /// One line of the conversation and what belongs to it (its crisis card is a row of its own).
    @ViewBuilder private func lineRow(_ line: ChatLine, last: Bool, mark: ChatGrouping.Mark?) -> some View {
        if mark?.day == true {  // the day, once (docs/design/SYSTEM.md, Conversation)
            Text(line.at, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                .amikaFont(AmikaType.phoneCaption).foregroundStyle(palette.colors.textSecondary)
                .frame(maxWidth: .infinity).padding(.top, AmikaSpacing.s)
                .accessibilityAddTraits(.isHeader)
        }
        ChatBubble(text: line.text, fromAmika: line.fromAmika, time: line.at,
                   showsName: mark?.first ?? true, showsTime: mark?.last ?? true)
            // Inside a group the bubbles sit close (the list's own spacing is the gap between groups).
            .padding(.top, mark?.first == false ? AmikaChat.gapInGroup - AmikaSpacing.s : AmikaChat.gapBetweenGroups - AmikaSpacing.s)
            .accessibilityIdentifier(line.fromAmika ? "chatHerLine" : "chatHisLine")  // crash-hunt's probe reads her lines
        if line.fromAmika, last { HandsUndoButton(model: model, line: line.text, turnId: line.turnId) }  // round 30: Undo, 10 s
        // app-pro: her line that reported a booking or a cancel links to the list on Home (HomeBookedViews.swift).
        if line.fromAmika, last, PhoneHands.shared.undoableLine == line.text { HomeBookedLink() }
        if line.mode.madeOnIPhone && line.fromAmika {
            LiteBadge(mode: line.mode).frame(maxWidth: .infinity, alignment: .leading)
        }
        if line.fromAmika, line.care?.showsMedicalNote == true { MedicalNoteView() }  // spec 18.2
    }

    /// What follows the lines: her words as they are made, what she proposes or learned, why she is Lite.
    @ViewBuilder private var tail: some View {
        LiteDraftRow(model: model)  // Lite's words as they arrive
        // SOUL.md: her proposed change, saved only by this tap or their yes (SoulViews.swift)
        if let proposal = model.soulProposal {
            SoulProposalCard(proposal: proposal, save: {
                model.soulProposal = nil
                // only while it is live: in time, no turn since, not dropped by Delete All
                if PhoneSoul.talk?.savePending(proposal) == true { PhoneHerMind.shared.soulChanged() }
            }, discard: {
                model.soulProposal = nil
                PhoneSoul.talk?.discard()
            })
        }
        MemoryLearnedCardsView()  // "She learned": Keep or Forget (MemoryViews.swift, memory-see)
        StreamingDraftRow(model: model)  // v1.5 streaming: her words as they arrive
        if model.showsLite, let reason = model.liteSwitch.reason,
           let line = PhoneOnlyWording.liteBanner(reason, macPaired: model.macPaired, herMindReady: PhoneHerMind.shared.ready) {
            Text(line).font(.footnote).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The crisis card's scroll targets in Chat (first-run step 8).
enum ChatScroll {
    /// `card`: the card's own key (TurnCards.key), the same before her line has come and beside it.
    static func cardID(_ card: String) -> String { "crisisCard-\(card)" }
    static func numbersID(_ card: String) -> String { "crisisNumbers-\(card)" }
    /// Where the card's first number goes: a quarter of the way down.
    static let numbersAnchor = UnitPoint(x: 0.5, y: 0.25)
    /// Where a view is on screen, for ChatWayBack.
    nonisolated static func band(_ geometry: GeometryProxy) -> ChatWayBack.Band {
        let frame = geometry.frame(in: .global)
        return ChatWayBack.Band(top: frame.minY, bottom: frame.maxY)
    }
}

/// Chat's one scroller: AmikaCore's ChatFollowing says whether to follow, this does the scrolling. Only `showsWayBack` is
/// observed, and only the way back's button reads it, so neither a scroll nor her words run ChatView's body.
@MainActor
@Observable
final class ChatFollow {
    private(set) var showsWayBack = false
    @ObservationIgnored private var rules = ChatFollowing()
    @ObservationIgnored private var wayBack = ChatWayBack()
    @ObservationIgnored private var scrolling: Task<Void, Never>?

    /// Whether a scroll to the newest line is allowed now. Read from the rules, so reading it observes nothing.
    var mayFollow: Bool { rules.following }

    /// Written only when it changes: a view that reads it then runs once.
    private func publish() {
        let shows = wayBack.shows(following: rules.following)
        if showsWayBack != shows { showsWayBack = shows }
    }

    /// Where the way back is, or would be.
    func place(_ band: ChatWayBack.Band) {
        wayBack.place = band
        publish()
    }

    /// Where a crisis card is; nil once it left the list.
    func card(_ key: String, at band: ChatWayBack.Band?) {
        wayBack.cards[key] = band
        publish()
    }

    func saw(_ spot: ChatFollowing.Spot) -> Bool {
        defer { publish() }
        return rules.saw(spot)
    }

    func newLine(fromThem: Bool) -> Bool {
        defer { publish() }
        return rules.newLine(fromThem: fromThem)
    }

    func goToNewest() {
        rules.goToNewest()
        publish()
    }

    /// A finger on the conversation (or its glide) is theirs and stops a scroll of ours; an animated scroll not started
    /// here is the status bar's tap, VoiceOver's or the keyboard's (ChatFollowing.Mover).
    func phase(_ phase: ScrollPhase) {
        switch phase {
        case .interacting, .decelerating:
            scrolling?.cancel()
            scrolling = nil
            rules.moved(by: .finger)
        case .animating:
            if scrolling == nil { rules.moved(by: .other) }
        case .idle:
            rules.moved(by: .none)
        default:
            break  // tracking: a finger down that has not moved yet
        }
        publish()
    }

    /// Brings the crisis card into view and holds it there.
    func showCard(_ proxy: ScrollViewProxy, card: String, reduceMotion: Bool) {
        rules.showCard()
        publish()
        settle(proxy, to: ChatScroll.cardID(card), anchor: .top, then: ChatScroll.numbersID(card),
               anchor: ChatScroll.numbersAnchor, reduceMotion: reduceMotion) { [weak self] in
            self?.rules.cardIsShown()
            self?.publish()
        }
    }

    /// Scrolls to `id`, then (if given) to `next`, and does it again once the new row is laid out and the keyboard
    /// has moved: one scroll right after the change landed short (Compile 50668553187: her line 2 ended 32 pt under
    /// the keyboard's top). The same spot each time, so the later scrolls only finish the first. A newer scroll, or a
    /// scroll of theirs, ends it. Reduce Motion: it jumps.
    func settle(_ proxy: ScrollViewProxy, to id: String, anchor: UnitPoint, then next: String? = nil,
                anchor nextAnchor: UnitPoint = .top, reduceMotion: Bool, done: (@MainActor () -> Void)? = nil) {
        scrolling?.cancel()
        scrolling = Task { @MainActor [weak self] in
            for (index, pause) in [30, 200, 450].enumerated() {
                try? await Task.sleep(for: .milliseconds(pause))
                guard !Task.isCancelled else { return }
                if index == 0 {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { proxy.scrollTo(id, anchor: anchor) }
                } else {
                    proxy.scrollTo(next ?? id, anchor: next == nil ? anchor : nextAnchor)
                }
            }
            self?.scrolling = nil
            done?()
        }
    }
}

/// The way back to the newest line, over the conversation while they are scrolled up: a symbol, one tap high at every
/// text size, with nothing behind it, in the margin her lines leave free at the right. Hidden where a crisis card is
/// (ChatWayBack); its place is measured even then.
struct ChatNewestButton: View {
    let newest: ChatFollow
    let goBack: () -> Void
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        ZStack {
            Color.clear.allowsHitTesting(false).accessibilityHidden(true)
            if newest.showsWayBack {
                Button {
                    newest.goToNewest()
                    goBack()
                } label: {
                    Image(systemName: "arrow.down.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(palette.colors.background, palette.colors.text)
                        .font(.system(size: 28))
                        .frame(width: AmikaSpacing.minTap, height: AmikaSpacing.minTap)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Go to the newest message")
                .accessibilityIdentifier("chatNewest")
            }
        }
        .frame(width: AmikaSpacing.minTap, height: AmikaSpacing.minTap)
        .onGeometryChange(for: ChatWayBack.Band.self) { ChatScroll.band($0) } action: { newest.place($0) }
        .padding(.trailing, AmikaSpacing.s)
        .padding(.bottom, AmikaSpacing.xs)
    }
}

/// Lite's words as they arrive: a view of its own, so each token runs this row and not the whole conversation.
struct LiteDraftRow: View {
    let model: PhoneModel

    var body: some View {
        if !model.liteDraft.isEmpty {
            HStack(alignment: .top) { LiteBadge(); Text(model.liteDraft) }
        }
    }
}

/// Return on an empty message field (first-run step 8): the text is nothing but the new line(s) Return made.
enum KeyboardReturn {
    static func putsAway(_ text: String) -> Bool {
        text.contains("\n") && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Puts the keyboard away wherever it is (a flagged turn, first-run step 8). The same call as CrisisCardCover.
@MainActor
enum KeyboardAway {
    static func now() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// Chat's search: a text field at the top of the conversation that grows with Dynamic Type, not the system search
/// bar (as the Digest, D-25): in dark mode Apple's audit measured the system field's placeholder as "Contrast nearly
/// passed" (CI run 47040633621). Palette text and placeholder on the palette surface, both in the contrast proof.
struct ChatSearchField: View {
    @Binding var text: String
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        HStack(alignment: .firstTextBaseline, spacing: AmikaSpacing.xs) {
            Image(systemName: "magnifyingglass").foregroundStyle(colors.textSecondary).accessibilityHidden(true)
            TextField("Search conversation", text: $text,
                      prompt: Text("Search conversation").foregroundStyle(colors.textSecondary), axis: .vertical)
                .lineLimit(1...3).textInputAutocapitalization(.never).autocorrectionDisabled()
                .foregroundStyle(colors.text)
                .accessibilityLabel("Search conversation")
                .accessibilityIdentifier("chatSearchField")
        }
        .amikaFont(AmikaType.phoneBody)
        .padding(.horizontal, AmikaSpacing.m)
        .padding(.vertical, AmikaSpacing.s)
        .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap, alignment: .leading)
        .background(colors.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Screen 3 (spec 4.2, 16.6): 50 items, search, pull to refresh, reply with suggested reply chip.
struct PhoneDigestView: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) var palette
    @State var loadingTooLong = false
    @State private var reconnecting: MessageSource?

    var body: some View {
        let visible = model.wiring.visibleDigest(model.searchedDigest)  // phone-wiring: the source filter
        let filtered = !model.digestSearch.isEmpty || model.wiring.digestFilter != .all
        NavigationStack {
            List {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField("Name, subject or text", text: $model.digestSearch, axis: .vertical)
                        .lineLimit(1...3).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityLabel("Search messages")
                }
                .listRowBackground(Color(palette.surface))
                DigestSourcePicker(wiring: model.wiring).listRowBackground(Color(palette.surface))
                if model.showsDemoDigest {
                    DemoDigestHeader().listRowSeparator(.hidden).listRowBackground(Color.clear)  // spec 16.2: labelled Demo
                } else {
                    // Spec 19.4 Digest Error: Reconnect when a sign-in expired, else Retry (DigestWiringViews.swift).
                    DigestProblemBanners(model: model) { reconnecting = $0 }
                }
                // Spec 19.4, decided in AmikaCore (ListScreenState, tested): an error is never an "All caught up".
                switch ListScreenState.digest(hasDigest: model.shownDigest != nil,
                                              error: model.showsDemoDigest ? nil : model.digestError,
                                              visibleCount: visible.count, loadingTooLong: loadingTooLong) {
                case .loading(let slow):
                    if slow {
                        Banner(.warning, title: "Still waiting for the Bridge", message: "Check the Mac is on.", actionTitle: "Retry") {
                            Task { await model.refreshDigest(force: true) }
                        }
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                    // Three skeleton rows, not a spinner; after 10 s the banner above offers Retry.
                    ForEach(0..<3, id: \.self) { _ in
                        SkeletonRow().listRowSeparator(.hidden).listRowBackground(Color.clear)
                    }
                case .empty:
                    EmptyState(symbol: AmikaSymbol.done, title: filtered ? "No matches" : DigestText.allCaughtUp,
                               message: filtered ? "No match for that search." : "Amika will tell you when someone needs you.")
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                case .error, .items:
                    EmptyView()  // the error Banner is above; rows are below
                }
                ForEach(visible.suspiciousApart.regular) { item in
                    NavigationLink { ThreadScreen(model: model, item: item) } label: { PhoneDigestRow(item: item) }
                        .contextMenu { ThreadActionMenu(model: model, item: item) }
                        .listRowBackground(Color(palette.surface))
                }
                // The real mailbox's "N more" only: the Demo digest has no mailbox behind it.
                DigestMoreRow(digest: model.showsDemoDigest ? nil : model.digest).listRowBackground(Color(palette.surface))
                // D-53: messages that read like orders to an AI, apart and under a warning. Never counted or spoken.
                if !visible.suspiciousApart.suspicious.isEmpty {
                    Section {
                        Banner(.warning, title: DigestWarningText.suspiciousTitle, message: DigestWarningText.suspiciousMessage)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                        ForEach(visible.suspiciousApart.suspicious) { item in
                            NavigationLink { ThreadScreen(model: model, item: item) } label: { PhoneDigestRow(item: item) }
                                .contextMenu { ThreadActionMenu(model: model, item: item) }
                                .listRowBackground(Color(palette.surface))
                        }
                    }
                }
            }
            .amikaScreenBackground()
            .sheet(item: $reconnecting) { source in ReconnectSheet(model: model, source: source) }
            .refreshable {
                await model.wiring.clearActionNote()
                await model.refreshDigest(force: true)
            }
            .task { await model.refreshDigest() }
            .task {
                try? await Task.sleep(for: .seconds(10))
                loadingTooLong = true
            }
            .navigationTitle(model.digest.map { "\($0.needsReplyCount) need you" } ?? "Digest")
        }
    }
}

/// One digest row: who, when, what, and the status chip (colour + word + icon, spec 16.9).
struct PhoneDigestRow: View {
    let item: DigestItem
    @Environment(\.amikaPalette) var palette
    /// At the accessibility text sizes the snippet is not cut to two lines (meant for the audit's "Text clipped" check; not yet run in CI).
    @Environment(\.dynamicTypeSize) var typeSize

    var body: some View {
        let colors = palette.colors
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.senderName).amikaFont(AmikaType.phoneHeadline).foregroundStyle(colors.text)
                Spacer()
                Text(item.source.rawValue.capitalized).amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
            }
            Text(item.subject).amikaFont(AmikaType.phoneCallout).foregroundStyle(colors.text)
            Text(item.snippet).amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
            // Stacked at the accessibility sizes, side by side otherwise. Not ViewThatFits: inside the List row Apple's
            // audit flagged the chip's "NEEDS REPLY" as "Text clipped" there (CI run 47040633621, Digest and Demo Mode).
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: AmikaSpacing.xs) { StatusChip(item.urgency); ItemBadges(item: item) }
                } else {
                    HStack(spacing: AmikaSpacing.s) { StatusChip(item.urgency); ItemBadges(item: item) }
                }
            }
            .padding(.top, AmikaSpacing.xxs)
        }
        .padding(.vertical, AmikaSpacing.xs)
        .accessibilityElement(children: .combine)
    }
}

/// Settings > Camera & Eyes (was the Camera tab; spec 4.2 screen 4, 19.3; app-pro step 2): what she last saw, Look
/// Now, the switches, iOS's permission in one line, and the log proving no photo is kept. Pushed in Settings' stack.
struct EyesScreen: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) var palette
    @State private var looking = false
    @State private var answer = ""

    var body: some View {
        let colors = palette.colors
        Group {
            // A ScrollView of cards like Home, not a List: Apple's audit flagged these two List rows (the empty
            // line and Look Now) as "Text clipped" even with vertical fixedSize; Home's identical controls pass.
            ScrollView {
                VStack(alignment: .leading, spacing: AmikaSpacing.l) {
                    Group {
                        if let look = model.lastLook {
                            VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                                AmikaSectionHeader(title: "She sees", symbol: AmikaSymbol.look)
                                Text(look.text).amikaFont(AmikaType.phoneBody).foregroundStyle(colors.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(look.at, style: .time).amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                            }
                        } else {
                            Label {
                                Text("Amika hasn't looked yet - Tap Look Now").amikaFont(AmikaType.phoneBody)
                                    .foregroundStyle(colors.text)
                            } icon: {
                                Image(systemName: AmikaSymbol.look).foregroundStyle(colors.accentText)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(AmikaSpacing.l)
                    .background(colors.surface, in: .amikaCard())
                    AmikaButton(looking ? "Amika is looking..." : "Look Now", systemImage: AmikaSymbol.camera) {
                        looking = true
                        model.soulTurnBegan()  // SOUL.md: a Look is a turn of theirs
                        Task {
                            answer = await model.lookNow().description
                            looking = false
                            Announce.queued(answer)  // shown in the card above, out of focus (swiftui-pro round 2)
                        }
                    }
                    .disabled(looking)
                    .accessibilityIdentifier("lookNowButton")
                    if !answer.isEmpty {
                        Text(answer).amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                        AmikaSectionHeader(title: "Toggles")
                        VStack(spacing: AmikaSpacing.m) {
                            Toggle("Manual Look", isOn: $model.settings.manualLook)
                            Divider()
                            Toggle("Auto Look", isOn: $model.settings.autoLook)
                            Divider()
                            // phone-wiring (CameraWiringViews.swift): iOS's permission, with Open Settings when denied.
                            VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                                CameraPermissionRow(looking: looking)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .amikaFont(AmikaType.phoneBody)
                        .foregroundStyle(colors.text)
                        .padding(AmikaSpacing.l)
                        .background(colors.surface, in: .amikaCard())
                    }
                    VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                        AmikaSectionHeader(title: "Log")
                        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                            if model.cameraLog.isEmpty {
                                Text("No photos taken").amikaFont(AmikaType.phoneBody).foregroundStyle(colors.text)
                            }
                            ForEach(model.cameraLog, id: \.self) {
                                Text($0).amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(AmikaSpacing.l)
                        .background(colors.surface, in: .amikaCard())
                    }
                }
                .padding(.horizontal, AmikaSpacing.phonePadding)
                .padding(.vertical, AmikaSpacing.m)
            }
            .onChange(of: model.settings) { model.pushSettings() }
            .amikaScreenBackground()
            .navigationTitle("Eyes")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Screen 5 (spec 4.2): Bridge connection + every setting, synced to the Watch. The root is a short list of groups
/// that push their own screens (SettingsGroupViews.swift); the settings themselves are synced from there.
struct PhoneSettingsView: View {
    @Bindable var model: PhoneModel
    /// The pushed groups live on AppNavigator, so the storage banner can open Privacy & Data directly.
    @Bindable private var navigator = AppNavigator.shared
    @Bindable private var herMessages = PhoneHerMessages.shared
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack(path: $navigator.settingsPath) {
            Form {
                SideloadExpiryWarning()  // spec 16.14: only in the last day before the install expires
                Section {
                    // Easy setup: her mind, the Watch, the Mac, the install's expiry (SetupViews.swift).
                    NavigationLink { SetupScreen(model: model) } label: { Text("Setup") }
                        .accessibilityIdentifier("settingsSetup")
                    // her-messages: she answers the people they chose (HerMessagesViews.swift, docs/briefs/her-messages.md)
                    NavigationLink { HerMessagesScreen() } label: { Text("Reply for Me") }
                        .accessibilityIdentifier("settingsHerMessages")
                    // "Is she working?" (docs/briefs/first-run.md step 7): every part green or amber, with the fix.
                    NavigationLink { WorkingScreen() } label: { Text(WorkingCheck.title) }
                        .accessibilityIdentifier("settingsWorking")
                    ForEach(SettingsGroup.allCases) { group in
                        NavigationLink(value: group) { Text(group.title(macPaired: !model.apiKey.isEmpty)) }
                            .accessibilityIdentifier(group.identifier)
                    }
                }
                // app-pro step 2: what the Camera tab held (EyesScreen); amika://look pushes the same screen
                // (navigator.eyesShown, below). After the groups, in a section of its own: the rows above keep their
                // places (at the largest text the Mac group's row must be in the list as Settings opens, SettingsNav).
                Section {
                    NavigationLink { EyesScreen(model: model) } label: { Text("Camera & Eyes") }
                        .accessibilityIdentifier("settingsEyes")
                }
            }
            .headerProminence(.increased)
            .amikaScreenBackground()
            .navigationTitle("Settings")
            // An inline title at the accessibility sizes. Probe run 47522393927: at accessibilityXXXL, with the root
            // list scrolled to its last row, a faded large "Settings" was half-visible under the bar while the audit
            // gave one 'Text clipped' with no element. The large title collapsing is one of two candidates (the other:
            // the first row under the bar). Taking it away settles which: if the clip stays, it is the row.
            .navigationBarTitleDisplayMode(typeSize.isAccessibilitySize ? .inline : .automatic)
            .navigationDestination(for: SettingsGroup.self) { group in SettingsGroupScreen(group: group, model: model) }
            // A tap on one of her messages' notifications (an alert, a reply she holds) opens the setup screen.
            .navigationDestination(isPresented: $herMessages.showSetup) { HerMessagesScreen() }
            .navigationDestination(isPresented: $navigator.eyesShown) { EyesScreen(model: model) }
        }
    }
}

/// Settings > Delete All My Amika Data (spec 20.2, docs/DECISIONS.md D-29): type DELETE, then the Bridge (and its
/// backups), this iPhone and the Watch are wiped. The text is AmikaCore's `DeleteAll.confirmation`, word for word.
struct DeleteAllSection: View {
    let model: PhoneModel
    @State private var asking = false
    @State private var typed = ""
    @State private var working = false
    @State private var outcome: DeleteAll.Outcome?
    @State private var askingForce = false
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        // Palette danger on palette surface (contrast-tested in AmikaCore, "danger on surface"), not the system red on
        // the system cell: the CI audit failed Settings' contrast in light and dark after this section arrived.
        let danger = Color(palette.danger)
        Section {
            Button(role: .destructive) {
                typed = ""
                asking = true
            } label: {
                Text("Delete All My Amika Data").foregroundStyle(danger)
            }
            .disabled(working)
            .accessibilityIdentifier("deleteAllButton")
            if working { ProgressView() }
            if let outcome {
                Text(outcome.line).font(.footnote).foregroundStyle(Color(palette.text))
                if outcome.offerForce {  // review N4: OpenAmika was busy; her memory is not wiped yet
                    Button(role: .destructive) { askingForce = true } label: {
                        Text(DeleteAll.forceButton).foregroundStyle(danger)
                    }
                    .disabled(working)
                    .accessibilityIdentifier("deleteAllForceButton")
                }
            }
        } footer: {
            Text(DeleteAll.confirmation + " " + DeleteAll.exportedFiles).foregroundStyle(.amikaText)  // full contrast (D-25)
        }
        .listRowBackground(Color(palette.surface))
        .alert("Delete All My Amika Data?", isPresented: $asking) {
            TextField("Type \(DeleteAll.confirmWord)", text: $typed)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("Delete", role: .destructive) {
                guard typed.trimmingCharacters(in: .whitespaces) == DeleteAll.confirmWord else {
                    outcome = DeleteAll.Outcome(line: "Type \(DeleteAll.confirmWord) to confirm")
                    return
                }
                run(force: false)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(DeleteAll.confirmation)
        }
        .alert("\(DeleteAll.forceButton)?", isPresented: $askingForce) {
            Button(DeleteAll.forceButton, role: .destructive) { run(force: true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(DeleteAll.forceWarning)
        }
    }

    private func run(force: Bool) {
        working = true
        Task {
            outcome = await model.deleteAllMyData(force: force)
            working = false
        }
    }
}

/// A Settings status line: title over value, both scaling with Dynamic Type, read as one element.
struct StatusRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(value).font(.subheadline).foregroundStyle(.amikaText)
        }
        .accessibilityElement(children: .combine)
    }
}
