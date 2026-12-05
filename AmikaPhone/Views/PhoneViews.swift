// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI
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
            }
            Tab("Chat", systemImage: "bubble.left.and.bubble.right", value: PhoneTab.chat) {
                ChatView(model: model).demoModeBanner(model.isDemoMode)
            }
            Tab("Digest", systemImage: "envelope.fill", value: PhoneTab.digest) {
                PhoneDigestView(model: model).demoModeBanner(model.isDemoMode)
            }
            Tab("Camera", systemImage: "eye.fill", value: PhoneTab.camera) {
                CameraView(model: model).demoModeBanner(model.isDemoMode)
            }
            Tab("Settings", systemImage: "gearshape.fill", value: PhoneTab.settings) {
                PhoneSettingsView(model: model).demoModeBanner(model.isDemoMode)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .amikaTheme()  // palette, tint and the user's theme (Shared/AmikaDesign.swift, steal list #38)
        // The Demo Mode banner sits above each tab's NavigationStack in a VStack (DemoModeBanner.swift), so the
        // navigation bar and title lay out below it. As a safe-area inset inside each stack it was drawn over the
        // bar: the large titles lay wholly under the yellow (Settings' "Settings" at y 119-159, banner 0-199, CI run
        // 47091853132). On the TabView itself it didn't inset the tabs' content on iOS 26 (lead run 46865233056).
        .amikaAppLock()
    }
}

/// Screen 1 (spec 4.2, 13; docs/briefs/phone-amika.md): Amika is the screen. Her page (HomeStage, HomeStageViews.swift)
/// fills the first screenful: her, at least 0.6 of the window's height, with his and her last lines, a composer and
/// Talk / Look with me / Chat history over her lower part. Below it, the rest of Home: links, digest, helpers, Our Story.
struct HomeView: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var look = LookWithMe()
    @State private var camera = LookPreviewCamera()
    /// A Look answered on this screen that did not reach the model's lastLook (Demo Mode, a camera problem).
    @State private var lookLine: HomeLine?

    var body: some View {
        GeometryReader { geo in
            let window = PhoneWindow.size(fallback: geo.size)
            let stage = PhoneHomeLayout.stage(windowWidth: Double(window.width), windowHeight: Double(window.height),
                                              accessibilityText: typeSize.isAccessibilitySize)
            ScrollView {
                VStack(alignment: .leading, spacing: AmikaSpacing.l) {
                    HomeStage(model: model, stage: stage, width: geo.size.width,
                              minHeight: max(0, geo.size.height - AmikaSpacing.s), look: $look, camera: camera,
                              lookLine: lookLine, onLook: lookFromWindow)
                    more.padding(.horizontal, AmikaSpacing.phonePadding)
                }
                .padding(.top, AmikaSpacing.s)
                .padding(.bottom, AmikaSpacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .amikaScreenBackground()
        .onDisappear { look.close() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { look.close() } }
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
                answer = await model.lookNow(camera: side).description
            }
            look.finish(answer: answer)
            if model.lastLook?.text != answer { lookLine = HomeLine(fromAmika: true, text: answer, at: Date()) }
        }
    }

    /// Everything else Home had, below her page.
    @ViewBuilder private var more: some View {
        let colors = palette.colors
        VStack(alignment: .leading, spacing: AmikaSpacing.l) {
            if let error = model.digestError {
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
            if !HomeBisect.hides("journal") {
                JournalHomeRow(model: model)  // Our Story (JournalView.swift, docs/STORY.md)
            }
        }
        .accessibilitySortPriority(PhoneHomeOrder.more.priority)
    }

    @ViewBuilder private var homeChips: some View {
        StatusChip(model.watchReachable ? "Watch connected" : "Watch not connected", symbol: AmikaSymbol.watch,
                   tone: model.watchReachable ? .success : .neutral)
        if let digest = model.shownDigest {  // in Demo Mode the mock digest (labelled on the Digest tab)
            StatusChip(digest.needsReplyCount == 0 ? "All caught up" : "\(digest.needsReplyCount) need you",
                       symbol: digest.needsReplyCount == 0 ? AmikaSymbol.done : AmikaSymbol.needsReply,
                       tone: digest.needsReplyCount == 0 ? .success : .danger)
        }
    }
}

/// Screen 2 (spec 4.2). Bridge-held history arrives in M4 (/chat/history); until then the turns relayed this session.
struct ChatView: View {
    @Bindable var model: PhoneModel

    var body: some View {
        // phone-wiring: the last 50 turns survive a relaunch, load from the Bridge, and can be searched.
        @Bindable var wiring = model.wiring
        let lines = wiring.visibleChat(model.chat)
        NavigationStack {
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
                    ForEach(lines) { line in
                        ChatBubble(text: line.text, fromAmika: line.fromAmika, time: line.at)
                        if line.mode.madeOnIPhone && line.fromAmika {
                            LiteBadge(mode: line.mode).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if line.fromAmika, line.care?.showsMedicalNote == true { MedicalNoteView() }  // spec 18.2
                        // Crisis care (D-31): beside her reply, fixed words and the country's numbers.
                        if line.fromAmika, let card = CrisisCard.forReply(line.care, settings: model.settings) {
                            CrisisCardView(card: card)
                        }
                    }
                    if !model.liteDraft.isEmpty {
                        HStack(alignment: .top) { LiteBadge(); Text(model.liteDraft) }
                    }
                    StreamingDraftRow(model: model)  // v1.5 streaming: her words as they arrive
                    if model.showsLite, let reason = model.liteSwitch.reason {
                        Text(reason.banner).font(.footnote).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, AmikaSpacing.l)
                .padding(.vertical, AmikaSpacing.s)
            }
            .defaultScrollAnchor(model.chat.isEmpty ? .center : .bottom)
            .refreshable { await model.wiring.loadChatHistory(userAsked: true) }
            .task { await model.wiring.loadChatHistory() }
            // v1.5 streaming: status bar, queue, type or Talk. A safe-area bar (iOS 26), not a plain inset: the scroll
            // edge effect then reaches under the composer, so a bubble scrolled behind it is cut off instead of showing
            // through it (the audit failed the last bubble's time there, CI run 47009983251).
            .safeAreaBar(edge: .bottom) { ChatComposer(model: model) }
            .amikaScreenBackground()
            .navigationTitle("Chat")
        }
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

/// Screen 4 (spec 4.2, 19.3): last description, Look Now, and the log proving no photo is kept.
struct CameraView: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) var palette
    @State private var looking = false
    @State private var answer = ""

    var body: some View {
        let colors = palette.colors
        NavigationStack {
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
                        Task {
                            answer = await model.lookNow().description
                            looking = false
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
                            // phone-wiring (CameraWiringViews.swift): the permission row and the Desk Mode line.
                            VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                                CameraPermissionRow(looking: looking)
                                DeskModePlaceholder()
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
        }
    }
}

/// Screen 5 (spec 4.2): Bridge connection + every setting, synced to the Watch.
struct PhoneSettingsView: View {
    @Bindable var model: PhoneModel
    @AppStorage("amikaTheme") var theme = AmikaTheme.pink.rawValue
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        NavigationStack {
            Form {
                SideloadExpiryWarning()  // spec 16.14: only in the last day before the install expires
                Section("Bridge") {
                    // Placeholders in the palette's secondary text colour: the system placeholder grey has no
                    // element of its own and is the likeliest "Contrast failed" with no element in Settings dark
                    // (CI run 47009983251).
                    TextField("http://192.168.1.10:8000", text: $model.bridgeURL,
                              prompt: Text("http://192.168.1.10:8000").foregroundStyle(Color(palette.textSecondary)), axis: .vertical)
                        .lineLimit(1...3).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .onChange(of: model.bridgeURL) { _, url in
                            let oneLine = url.filter { !$0.isNewline }
                            if oneLine != url { model.bridgeURL = oneLine }
                        }
                    SecureField("Bridge API key", text: $model.apiKey,
                                prompt: Text("Bridge API key").foregroundStyle(Color(palette.textSecondary)))
                    Button("Save & Test Connection") {
                        model.saveConnection()
                        Task { await model.testConnection() }
                    }
                    // Title over value, so a long status never squeezes the title at large text sizes; no row
                    // icons here, which the audit flagged as only partly scaling (D-25).
                    StatusRow(title: "Bridge", value: model.bridgeStatus)
                    StatusRow(title: "OpenAmika", value: OpenAmikaStatus.text(model.openAmikaStatus))
                    ConnectionHelpRows(model: model)  // phone-wiring: clock, hints, "Bridge moved?"
                    if let warning = model.urlWarning {
                        Text(warning).font(.footnote).foregroundStyle(.amikaText)
                    }
                    PublicWiFiNote()  // resilience: this Wi-Fi is not home (spec 20.1 threat 7)
                    NavigationLink { PairingView(model: model) } label: { Text("Pair Bridge").font(.body) }
                        .accessibilityIdentifier("pairBridgeButton")
                }
                Section("Hourly") {
                    Toggle("Hourly Time Voice", isOn: $model.settings.hourlyTimeVoice)
                    Toggle("Hourly Digest", isOn: $model.settings.hourlyDigest)
                    Toggle("Quiet Hours", isOn: $model.settings.quietHours.enabled)
                    QuietHoursLink(model: model)
                    Toggle("Haptics only", isOn: $model.settings.hapticsOnly)
                    // Wrist part 1: an hour with no new message that needs you.
                    Picker("Hour with nothing new", selection: $model.settings.nothingNewHour) {
                        ForEach(NothingNewHour.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .accessibilityIdentifier("nothingNewHourPicker")
                }
                Section {
                    ArtPackRow()
                    Live2DToggle()
                } header: {
                    Text("Amika")
                } footer: {
                    Text("Amika's art downloads from your Mac through the Bridge when it has one. The Live2D switch shows OpenAmika's own Live2D model on Home instead. Off: the drawn Amika.")
                }
                Section("Voice") {
                    Toggle("Amika voice", isOn: $model.settings.voice)
                    Picker("Voice speed", selection: $model.settings.voiceSpeed) {
                        ForEach(VoiceSpeed.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    Toggle("Voice during workouts", isOn: $model.settings.voiceDuringWorkout)
                    Toggle("Amika voice with VoiceOver", isOn: $model.settings.voiceWithVoiceOver)
                    Toggle("Haptics", isOn: $model.settings.haptics)
                }
                VoiceAtHourSettingsSection(model: model)  // voice at :00 (docs/VOICE.md)
                PresenceSettingsSection(model: model)  // presence: "Mm." while she thinks (docs/PRESENCE.md)
                Section {
                    Picker("Talk mode", selection: $model.settings.talkMode) {
                        ForEach(TalkMode.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .accessibilityIdentifier("talkModePicker")
                    Text(model.settings.talkMode.detail).font(.footnote)
                    LabeledContent("Quick Ideas", value: model.ideaRelay.waitingLine ?? "All sent")
                    if let problem = model.ideaRelay.lastError { Text(problem).font(.footnote) }  // refused, dropped or Bridge off
                } header: {
                    Text("Watch Talk")
                } footer: {
                    Text("Hands-free: Double Tap the Talk button, or run \"Talk to Amika\" from the Shortcuts app.")
                }
                Section("Privacy") {
                    Toggle("Health Context", isOn: $model.settings.healthContext)
                    FaceIDLockToggle()
                }
                Section {
                    CrisisSettingsRows(settings: $model.settings)
                } header: {
                    Text("Crisis support")
                } footer: {
                    Text("If something you say sounds like you're in crisis, a card with free helplines shows beside her reply. Nothing about it is saved.")
                }
                DeleteAllSection(model: model)
                Section("Message sources") {
                    Toggle("Gmail", isOn: $model.settings.gmail)
                    Toggle("Outlook", isOn: $model.settings.outlook)
                    // D-45: no iMessage switch (it needs a Mac Bridge that v1 does not have).
                    NavigationLink("Accounts") { MailAccountsScreen(model: model) }
                        .accessibilityIdentifier("mailAccountsLink")
                }
                DayContextSettingsSection(model: model)  // calendar, weather, home (docs/CONTEXT.md)
                BrainSettingsSection(model: model)  // Her mind: Auto, Mac, iPhone (docs/PHONE_BRAIN.md)
                LiteSettingsSection(model: model)
                MindDownloadSection()  // her mind's download: size, licence, Wi-Fi (ModelDownloadViews.swift)
                MomentsSettingsSection(model: model)  // v1.5 heart & rituals (HeartRelay.swift)
                Section("Appearance") {
                    // Steal list #38: Amika Pink (follows light/dark) / Dark / Light. Applied by .amikaTheme().
                    Picker("Theme", selection: $theme) {
                        ForEach(AmikaTheme.allCases, id: \.rawValue) { Text($0.title).tag($0.rawValue) }
                    }
                    .accessibilityIdentifier("themePicker")
                }
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")
                    ShowSetupAgainRow()  // spec 16.2: first-run again (Onboarding/OnboardingViews.swift)
                    SideloadExpiryRow()
                }
                Section("Debug") {
                    NavigationLink("Lab") { PhoneLabView(lab: model.lab) }
                        .accessibilityIdentifier("labLink")
                    NavigationLink("Lab: her two minds") { BrainLabScreen(model: model) }  // docs/LAB.md, docs/PHONE_BRAIN.md
                        .accessibilityIdentifier("brainLabLink")
                    NavigationLink("Debug Info") { DebugScreen(model: model) }
                        .accessibilityIdentifier("debugInfoLink")
                    NavigationLink("Feedback & My Data") { FeedbackScreen(model: model) }
                        .accessibilityIdentifier("feedbackLink")
                    WatchLinkRows()  // resilience: activation, paired, Watch app installed (spec 17.6)
                }
                AlwaysListeningSettingsSection(model: model)
            }
            .onChange(of: model.settings) { model.pushSettings() }
            .headerProminence(.increased)
            .amikaScreenBackground()
            .navigationTitle("Settings")
        }
    }
}

/// Settings > Delete All My Amika Data (spec 20.2, docs/DECISIONS.md D-29): type DELETE, then the Bridge (and its
/// backups), this iPhone and the Watch are wiped. The text is AmikaCore's `DeleteAll.confirmation`, word for word.
private struct DeleteAllSection: View {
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
            Text(DeleteAll.confirmation).foregroundStyle(.amikaText)  // full contrast for the audit (D-25)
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
private struct StatusRow: View {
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
