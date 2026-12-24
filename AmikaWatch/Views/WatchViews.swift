// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI
import UIKit  // UIFont: the streamed text's line height on Talk
import WatchKit
import AmikaCore

private let pink = Color(red: 1, green: 0x6F / 255, blue: 0xAE / 255)  // spec 19.1 #FF6FAE

// Amika herself: AmikaAvatar (Shared/AmikaAvatar.swift), her look from HerLookSource (Shared/HerLook.swift).

/// Screen 1: Amika home (spec 4.1).
struct AmikaHomeView: View {
    @Bindable var model: WatchViewModel
    @Environment(\.scenePhase) private var scenePhase  // ways in: a Talk from the App Group mailbox, taken in front
    /// Her whole face on Home's first screen (WatchHomeLayout.fittedAvatarSize): the screen's height, and where the
    /// time line ends on it (its top as first laid out, with Home at the top, plus its height now, which follows
    /// Dynamic Type); the hold hint's room, scaled with its text. Lead runs 47008121945 and 47019368397: the scroll
    /// view's geometry (container less insets, then frame less safe area) gave 82 pt on the Ultra's 257 pt screen and
    /// her face fell to the 72 pt floor, so no safe-area reading is used: the time line's place on screen already
    /// includes the system's top bar. Only its first top is kept, so a pull-down at the top doesn't shrink her.
    @State private var timeTop: Double = 0
    @State private var timeHeight: Double = 0
    private let screenHeight = Double(WKInterfaceDevice.current().screenBounds.height)
    @ScaledMetric(relativeTo: .footnote) private var hintRoom: CGFloat = 20
    @Environment(\.dynamicTypeSize) private var typeSize
    private let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
    /// ways-in: the Errand screen is open (Home's row, or the Errand control).
    @State private var errandOpen = ProcessInfo.processInfo.arguments.contains("-AmikaUITestErrand")

    var body: some View {
        let face = WatchHomeLayout.fittedAvatarSize(visibleHeight: timeHeight > 0 ? screenHeight : 0,
                                                    aboveStage: timeTop + timeHeight + AmikaSpacing.s,
                                                    belowFace: Double(hintRoom))
        NavigationStack {
            ScrollView {
                VStack(spacing: AmikaSpacing.s) {
                    TimelineView(.everyMinute) { context in
                        // One line, time beside the date (two lines when the text is too big for one).
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline, spacing: AmikaSpacing.xs) { homeTime(context.date) }
                            VStack(spacing: 0) { homeTime(context.date) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                        if timeTop == 0, frame.minY > 0 { timeTop = Double(frame.minY) }
                        timeHeight = Double(frame.height)
                    }
                    // v1.5 #26: hold Amika to talk, let go to send (or tap, per the Talk mode setting). The hold area
                    // wraps design's stage; the Talk screen opens from "Tap to Talk" below.
                    HoldToTalkArea(model: model) {
                        // Design's stage (glow) with her in it: her art pack's look, else the placeholder.
                        Stage(height: WatchHomeLayout.stageHeight(avatar: face)) {
                            AmikaAvatar(state: model.petState, size: face)  // spec 4.1's 120 pt where it fits
                        }
                        .onChange(of: model.petState, initial: true) { model.publishPet() }
                    }
                    .overlay(alignment: .top) {
                        // UI tests only: her face's frame, for the first-screen check (the hold area merges its
                        // children for VoiceOver, so the face isn't an element of its own there).
                        if uiTest {
                            Color.clear.frame(height: WatchHomeLayout.stageHeight(avatar: face))
                                .allowsHitTesting(false)
                                .accessibilityElement()
                                .accessibilityLabel("Amika's face")
                                .accessibilityValue("face \(Int(face)) screen \(Int(screenHeight)) timeTop \(Int(timeTop)) time \(Int(timeHeight)) hint \(Int(hintRoom))")
                                .accessibilityAddTraits(.isImage)
                                .accessibilityIdentifier("homeFaceFrame")
                        }
                    }
                    // Status rows go under her face, so they never push her chin off the first screen.
                    if let banner = model.banner {
                        HomeBanner(model: model, text: banner)  // with Retry where it can help (WatchScreens.swift)
                    }
                    WatchSetupLineView()  // easy setup: the iPhone's next step, her mind's download, then Ready
                    WatchDemoHomeRow(model: model)  // Demo Mode (spec 16.2), only with no Bridge and no digest
                    HoldTraceView(model: model)
                    PetCycleButton()
                    // Twice the lines at accessibility sizes (swiftui-pro round 2): two lines of large text held a few words.
                    Text(model.lastAmikaText).amikaFont(AmikaType.watchAmika)
                        .lineLimit(WatchHomeLayout.lastTextLimit(care: model.crisisCard != nil, accessibilityText: typeSize.isAccessibilitySize))
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    if model.lastReplyMode.madeOnIPhone { WatchLiteBadge(mode: model.lastReplyMode) }
                    ReachWatchButton(model: model)  // reach step 3: Open in Maps under a places answer; their tap opens it
                    if model.lastCare?.showsMedicalNote == true { MedicalNoteView() }  // spec 18.2
                    if let card = model.crisisCard { CrisisCardView(card: card, announceKey: model.crisisCardKey, onClose: { model.closeCrisisCard() }) }  // crisis care, D-31
                    NavigationLink { TalkView(model: model) } label: {
                        Label("Tap to Talk", systemImage: AmikaSymbol.talk).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(AmikaPrimaryButtonStyle())
                    .accessibilityLabel("Talk, double-tap to talk to Amika")
                    HomeButtonGrid(model: model)  // two rows of two: 44 pt on every Watch (WatchScreens.swift)
                    ErrandHomeRow(open: $errandOpen)  // ways-in: one tap does an errand (WristErrandWatch.swift)
                    ListeningStatusLine(engine: model.alwaysListening)  // Always Listening status, only when it is on (D-007)
                    LoneTimerRows()  // watch-alone: timers this Watch started with no iPhone (LoneTimerView.swift)
                    NeedsYouWatchRow()  // needs-you: "Needs you: N", absent at 0 (NeedsYouWatchView.swift)
                    HerSentWatchRow()  // her-messages step 4: She sent, and one tap to pause her (HerSentWatchView.swift)
                    HabitsWatchRow()  // round 3: their habits, one tap Done, streak and week (HabitsWatchView.swift)
                    JobsHomeRow()  // v1.5 approvals and jobs (JobsView.swift)
                    MomentsHomeRow()  // v1.5 heart & rituals: Breathe, Morning, moments (MorningView.swift)
                }
                .padding(.horizontal, AmikaSpacing.watchPadding)
            }
            .modifier(HomeRoutes(model: model))  // swipe left = Digest, swipe up = Settings, "Open Digest" (spec 19.2)
            .navigationDestination(isPresented: $errandOpen) { ErrandView(model: model) }
            .overlay { ApprovalOverlay() }  // v1.5: the approval card is the primary Watch UI (ApprovalCard.swift)
        }
        // "Hey Siri, talk to Amika" / the Action Button (AppIntents.swift) land here.
        .onChange(of: IntentInbox.shared.talkRequests, initial: true) { askedTalk() }
        // Ways in: a Talk asked by the control's intent in the extension, or by an amika://talk link (App Group mailbox).
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            model.cameToFront()  // watch-alive step 3: the wrist is up; the link gets its grace from here
            IntentInbox.shared.takeFromMailbox()
            // ways-in: the Errand control asked (its intent may have run in the extension): open it and listen.
            if let defaults = PetStore.shared, ErrandRequestMailbox(defaults: defaults).take() {
                errandOpen = true
                if ErrandStore.shared.enabled, !ErrandStore.shared.isRecording { ErrandStore.shared.tap() }
            }
        }
    }

    /// A Talk asked from outside: Home closes its Errand screen first, then Talk opens and listens.
    private func askedTalk() {
        guard IntentInbox.shared.takeTalkRequest() else { return }
        if ErrandStore.shared.isRecording { ErrandStore.shared.tap() }  // its mic ends as with a tap: Talk's words are not an errand's
        let closing = errandOpen
        errandOpen = false
        model.talkFromOutside(closing: closing)
    }

    /// Home's time (28 pt, AmikaType.watchHomeTime) and date: smaller than the 48 pt clock so her chin fits.
    @ViewBuilder private func homeTime(_ date: Date) -> some View {
        Text(date, style: .time).amikaFont(AmikaType.watchHomeTime).lineLimit(1).minimumScaleFactor(0.7)
        Text(TimeText.shortDate(date, calendar: .current, locale: .current))
            .amikaFont(AmikaType.watchCaption).foregroundStyle(Color(AmikaPalette.watch.textSecondary)).lineLimit(1)
    }
}

/// Screen 3: Talk (spec 4.1). Every waiting state has text and a timeout (spec 16.10).
/// From her first words until the next turn, her streamed words replace the transcript bubble, with at least three
/// lines (AmikaCore WatchTalkLayout), and her face gives way: smaller, beside the state line. Run 47069135932: with the
/// transcript and the stream as two flexible scroll views beside her face, the words got no height on the 40 mm Watch.
struct TalkView: View {
    @Bindable var model: WatchViewModel
    private let screenHeight = Double(WKInterfaceDevice.current().screenBounds.height)
    /// The height Talk is given (below the system's top bar), measured; 0 until then.
    @State private var visibleHeight: Double = 0

    var body: some View {
        let room = WatchTalkLayout.room(streamText: model.streaming.text, cardUp: model.crisisCard != nil)
        let retries = model.talk.state.failureAction == .retry
        VStack(spacing: room == .lines ? AmikaSpacing.s : AmikaSpacing.xs) {
            if room == .words {
                StreamingTextView(text: model.streaming, minHeight: streamMinHeight, announcesWhenFinal: !model.settings.voice) {
                    // Under her words, in the same scroll: the care she is due.
                    if model.lastCare?.showsMedicalNote == true { MedicalNoteView() }  // spec 18.2
                    if let card = model.crisisCard { CrisisCardView(card: card, announceKey: model.crisisCardKey, onClose: { model.closeCrisisCard() }) }  // crisis care, D-31
                }
                .layoutPriority(1)
                // Her face takes the room left (32 to 64 pt, WatchTalkLayout.streamFace), with Send to Phone beside her
                // once she is done (not in the scroll, where it took her words' room). The state line is not shown:
                // her words say she is answering. It stays for VoiceOver and the UI tests, at the top of her face's row.
                HStack(spacing: AmikaSpacing.s) {
                    TalkStage(model: model, faceSize: streamFace)
                    if model.streaming.isFinal {
                        SendToPhoneButton(text: model.streaming.text, compact: true) { model.sendToPhone($0) }
                    }
                }
                .frame(maxWidth: .infinity)
                .overlay(alignment: .top) {
                    Color.clear.frame(height: 1)
                        .accessibilityElement()
                        .accessibilityLabel(model.talkLabel)
                        .accessibilityAddTraits(.isStaticText)
                        .accessibilityIdentifier("talkStateLabel")
                }
            } else if room == .card, model.talk.state.failureAction == nil, let card = model.crisisCard {
                // care-after: the card came before any of her words. It has their room, its title at the top, and her face
                // gives way beside the state line; what she said before is under it. After a failed turn the branch below has it.
                ScrollView {
                    VStack(spacing: AmikaSpacing.xs) {
                        CrisisCardView(card: card, announceKey: model.crisisCardKey, onClose: { model.closeCrisisCard() })  // crisis care, D-31
                        if model.lastCare?.showsMedicalNote == true { MedicalNoteView() }  // spec 18.2
                        ForEach(Array(model.transcript.enumerated()), id: \.offset) { _, line in
                            ChatBubble(text: line, fromAmika: true)
                        }
                    }
                }
                .frame(minHeight: streamMinHeight)
                .focusable()  // the Crown scrolls the card
                .layoutPriority(1)
                HStack(spacing: AmikaSpacing.s) {
                    TalkStage(model: model, faceSize: WatchTalkLayout.smallestStreamFace)
                    Text(model.talkLabel).amikaFont(AmikaType.watchCaption).lineLimit(2).minimumScaleFactor(0.7)
                        .accessibilityIdentifier("talkStateLabel")
                }
                .frame(maxWidth: .infinity)
            } else {
                // With a crisis card up, everything above the buttons scrolls and starts with what Talk says, then the
                // helplines (review-64): beside "Not sent" and her face, a 40 mm screen left the card about 19 pt.
                let card = model.crisisCard
                ScrollView {
                    VStack(spacing: AmikaSpacing.xs) {
                        if let card {
                            TalkStateLine(text: model.talkLabel)
                            if model.talk.state.failureAction == .typeInstead { TalkStage(model: model) }
                            CrisisCardView(card: card, announceKey: model.crisisCardKey, onClose: { model.closeCrisisCard() })  // crisis care, D-31
                        }
                        ForEach(Array(model.transcript.enumerated()), id: \.offset) { _, line in
                            ChatBubble(text: line, fromAmika: true)
                        }
                        ReachWatchButton(model: model)  // reach step 3: Open in Maps under a places answer
                        if model.lastCare?.showsMedicalNote == true { MedicalNoteView() }  // spec 18.2
                    }
                }
                .defaultScrollAnchor(card == nil ? .bottom : .top)
                if card == nil {
                    // Amika, or Type instead when the mic is not allowed (spec 16.10); Retry is the Talk button below.
                    if WatchTalkLayout.showsStage(model.talk.state) { TalkStage(model: model) }
                    TalkStateLine(text: model.talkLabel)
                }
            }
            if model.lastReplyMode.madeOnIPhone { WatchLiteBadge(mode: model.lastReplyMode) }
            HStack(spacing: AmikaSpacing.s) {
                Button { model.tapTalk() } label: {
                    TalkButtonLabel(retries: retries)
                }
                .buttonStyle(AmikaPrimaryButtonStyle(minHeight: WatchTalkLayout.buttonRowHeight))
                .accessibilityIdentifier(retries ? "talkRetryButton" : "talkButton")
                .accessibilityLabel(retries ? TalkFailureAction.retry.title : "Talk, double-tap to talk to Amika")
                .handGestureShortcut(.primaryAction)  // v1.5 #5: the Double Tap gesture presses Talk
                if model.talk.state.offersTypingToo { TypeBesideRetry(model: model) }  // watch-alone
                // After a failed turn there is nothing to stop, so Retry has the row (Replay stays when there is one).
                if !retries || model.canReplay { TalkStopOrReplay(model: model) }  // Stop, or Replay of her last answer (spec 4.1)
            }
            .modifier(TalkSwipeCancel(model: model))  // spec 19.2: swipe down on Talk = cancel
        }
        .padding(.horizontal, AmikaSpacing.watchPadding)
        // The height Talk is given is set by the screen, not by what is in it, so measuring it cannot feed back.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { visibleHeight = $0 }
        .onDisappear { model.talkOnScreen = false }
        .onAppear { model.talkScreenAppeared() }  // watch-real: the session and the mic engine warm off the main thread
        .navigationTitle(WatchScreenTitle.talk)  // HIG 8 (watch-link step 7)
    }

    /// Three lines of the streamed text's font, or more on a larger Watch.
    private var streamMinHeight: Double {
        let font = UIFont.systemFont(ofSize: WatchTalkLayout.streamFontSize)
        return WatchTalkLayout.streamMinHeight(screenHeight: screenHeight, lineHeight: Double(font.lineHeight))
    }

    /// Her face while her words are up: the room left, 32 to 64 pt (the Lite badge's line comes out of it).
    private var streamFace: Double {
        let badge = model.lastReplyMode.madeOnIPhone ? 16 + AmikaSpacing.xs : 0
        return WatchTalkLayout.streamFace(visibleHeight: visibleHeight, streamMinHeight: streamMinHeight, extra: badge)
    }
}

/// What Talk says now (its state, or why it failed).
private struct TalkStateLine: View {
    let text: String

    var body: some View {
        Text(text).amikaFont(AmikaType.watchTitle).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("talkStateLabel")
    }
}

/// Screen 2: Digest (spec 4.1). Crown scrolls the list.
struct DigestListView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        List {
            Section {
                Picker("Show", selection: $model.filter) {
                    Text("All").tag(DigestFilter.all)
                    Text("Needs Reply").tag(DigestFilter.needsReply)
                    Text("Waiting").tag(DigestFilter.waiting)
                }
            } header: {
                Text(TimeText.digestHeader(at: Date(), needsReply: model.needsReplyCount, calendar: .current,
                                           clock: HourClock.preferred()))
            }
            if let fresh = model.digestFreshness {
                Button("\(fresh) - Tap to retry", systemImage: AmikaSymbol.retry) { model.refreshDigest() }
                    .amikaFont(AmikaType.watchSnippet)
            }
            // mail-truth, spec 16.6: "Gmail disconnected - Reconnect" when the Bridge could not read an account.
            ForEach(model.digest?.badges ?? [], id: \.self) { badge in
                Label(badge, systemImage: "exclamationmark.triangle.fill")
                    .amikaFont(AmikaType.watchSnippet)
                    .accessibilityIdentifier("mailBadge")
            }
            // Spec 19.4 (ListScreenState, tested in AmikaCore): skeletons while the first digest is on its way, the
            // problem when there is none, "All caught up" only for a real empty digest.
            switch ListScreenState.watchDigest(hasDigest: model.digest != nil, banner: model.banner,
                                          visibleCount: model.visibleItems.count,
                                          waited: model.digestTimedOut ? ErrorMatrix.spinnerTimeout + 1 : nil) {
            case .loading:
                ForEach(0..<2, id: \.self) { _ in SkeletonRow().listRowBackground(Color.clear) }
            case .error(let message):
                Banner(.error, title: message, actionTitle: "Retry") { model.refreshDigest() }
                    .listRowBackground(Color.clear)
            case .empty:
                if let note = model.digest?.emptyNote {  // mail-truth: no mail, or an account not read: not "caught up"
                    if model.digest?.noMailConnected == true { Text(note).amikaFont(AmikaType.watchSnippet) }
                } else {
                    AllCaughtUp()  // with her happy face (spec 19.4)
                        .listRowBackground(Color.clear)
                }
            case .items:
                EmptyView()
            }
            ForEach(model.visibleItems.suspiciousApart.regular) { item in
                NavigationLink { ThreadDetailView(model: model, item: item) } label: { DigestRow(item: item) }
            }
            // D-53: messages that read like orders to an AI, apart and under a warning. Never counted or spoken.
            if !model.visibleItems.suspiciousApart.suspicious.isEmpty {
                Section {
                    ForEach(model.visibleItems.suspiciousApart.suspicious) { item in
                        NavigationLink { ThreadDetailView(model: model, item: item) } label: { DigestRow(item: item) }
                    }
                } header: {
                    Text(DigestWarningText.suspiciousTitle)
                } footer: {
                    Text(DigestWarningText.suspiciousMessage)
                }
            }
            if let more = DigestText.moreLine(model.digest?.moreCount ?? 0) {
                Text(more).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .onAppear { model.refreshDigest() }
        .navigationTitle(WatchScreenTitle.digest)  // HIG 8
    }
}

struct DigestRow: View {
    let item: DigestItem

    var body: some View {
        let ago = item.receivedDate.map { TimeText.ago($0, now: Date()) } ?? ""
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            HStack(alignment: .center, spacing: AmikaSpacing.xs) {
                DigestInitial(name: item.senderName)
                // Spec 4.1: the name is bold when the message needs a reply.
                Text(item.senderName).amikaFont(AmikaType.watchDigestName)
                    .fontWeight(DigestRowText.nameIsBold(item.urgency) ? .bold : .regular).lineLimit(2)
                Spacer(minLength: AmikaSpacing.xs)
                Text(ago).amikaFont(AmikaType.watchCaption)
                    .foregroundStyle(Color(AmikaPalette.watch.textSecondary))
            }
            Text(item.snippet).amikaFont(AmikaType.watchSnippet).foregroundStyle(Color(AmikaPalette.watch.textSecondary))
                .lineLimit(DigestRowText.snippetLines)
            HStack(spacing: AmikaSpacing.xs) {
                StatusChip(item.urgency)
                Text(DigestRowText.sourceBadge(item.source)).amikaFont(AmikaType.chip)
                    .foregroundStyle(Color(AmikaPalette.watch.textSecondary))
            }
        }
        .padding(.vertical, AmikaSpacing.xxs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(DigestRowText.accessibilityLabel(item, ago: ago))
    }
}

struct ThreadDetailView: View {
    @Bindable var model: WatchViewModel
    let item: DigestItem
    @State private var draft = ""
    @State private var confirming = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(item.senderName).font(.headline)
                Text(item.subject).font(.subheadline)
                Text(item.snippet).font(.footnote)
                if let note = DigestWarningText.note(for: item) {  // D-53 suspicious / D-59 a sender never written to
                    Label(note, systemImage: "exclamationmark.shield.fill").font(.footnote)
                }
                TextField("Dictate Reply", text: $draft)
                if let suggestion = item.suggestedReply {
                    Button(suggestion) { draft = suggestion }.font(.footnote)
                }
                Button("Send") { confirming = !draft.isEmpty }
                    .disabled(draft.isEmpty)
                ThreadActions(model: model, item: item)  // reply status + Retry, Mark Done, Open on iPhone
            }
        }
        // Spec 18.3: a write action is confirmed first; HIG 7 (watch-link step 7): with verbs, not Yes / No.
        .confirmationDialog("Send reply to \(item.senderName.split(separator: " ").first.map(String.init) ?? item.senderName)?",
                            isPresented: $confirming) {
            Button(WatchSendConfirm.send) { model.reply(to: item, text: draft) }
                .accessibilityIdentifier("replyConfirmSend")
            Button(WatchSendConfirm.cancel, role: .cancel) {}
                .accessibilityIdentifier("replyConfirmCancel")
        }
        .navigationTitle(WatchScreenTitle.message)  // HIG 8
    }
}

/// Screen 4: Look (spec 4.1, 4.7). Only the description is kept, never a photo.
struct LookView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: AmikaSpacing.s) {
                EmptyStateSymbol(name: AmikaSymbol.look)
                Text(model.lookText).multilineTextAlignment(.center).amikaFont(AmikaType.watchAmika)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("lookStateLabel")
                if let at = model.lookTime {
                    Text(at, style: .time).amikaFont(AmikaType.watchCaption).foregroundStyle(Color(AmikaPalette.watch.textSecondary))
                }
                if model.lookOffersTryAgain {
                    // Spec 16.5: a Look that failed offers Try Again and Cancel.
                    AmikaButton(LookStage.tryAgain, systemImage: AmikaSymbol.retry) { model.tryLookAgain() }
                        .accessibilityIdentifier("lookTryAgainButton")
                    AmikaButton(LookStage.cancel, kind: .secondary) { model.cancelLook() }
                        .accessibilityIdentifier("lookCancelButton")
                } else {
                    AmikaButton("Look Now", systemImage: AmikaSymbol.camera) { model.lookNow() }
                    AmikaButton("Look at me", kind: .secondary) { model.lookNow(camera: .front) }
                }
            }
            .padding(.horizontal, AmikaSpacing.watchPadding)
        }
        .navigationTitle(WatchScreenTitle.look)  // HIG 8
    }
}

/// Screen 5: Settings (spec 4.1). The iPhone is the source of truth (spec 4.2), so the Watch shows them.
struct WatchSettingsView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        let s = model.settings
        List {
            LabeledContent("Hourly Time Voice", value: s.hourlyTimeVoice ? "On" : "Off")
            LabeledContent("Hourly Digest", value: s.hourlyDigest ? "On" : "Off")
            LabeledContent("Voice", value: s.voice ? "On" : "Off")
            LabeledContent("Haptics", value: s.haptics ? "On" : "Off")
            LabeledContent("Quiet Hours", value: "\(s.quietHours.start.text)-\(s.quietHours.end.text)")
            LabeledContent("Manual Look", value: s.manualLook ? "On" : "Off")
            LabeledContent("Auto Look", value: s.autoLook ? "On" : "Off")
            LabeledContent("Talk Mode", value: s.talkMode.title)
            WatchSettingsMoreRows(model: model)  // Health Context, sources, voice speed (WatchScreens.swift)
            WatchVolumeRow(model: model)
            LabeledContent("iPhone", value: model.iPhoneReachable ? "Connected" : "Not connected")
            Text(WatchLone.settingsLine(fileHere: WatchCrisisScreen.shared.isHere)).font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("aloneScreenLine")  // watch-alone
            Text("Change settings in the Amika app on your iPhone.").font(.footnote).foregroundStyle(.secondary)
            NavigationLink("Always Listening") { AlwaysListeningWatchView(engine: model.alwaysListening) }
                .accessibilityIdentifier("alwaysListeningRow")
            NavigationLink("Amika at :00") { VoiceAtHourWatchView(companion: model.companionMode, chain: model.smartAlarmChain) }
                .accessibilityIdentifier("voiceAtHourRow")
            WatchAboutSection(model: model)
            Section("Debug") {
                NavigationLink("Lab") { WatchLabView(lab: model.lab) }
                    .accessibilityIdentifier("labLink")
            }
        }
        .navigationTitle(WatchScreenTitle.settings)  // HIG 8
    }
}

extension Color {
    /// "#RRGGBB"
    init(hex: String) {
        let value = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
