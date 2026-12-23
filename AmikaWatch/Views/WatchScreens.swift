// Written on Linux (docs/DECISIONS.md D-07); compiled and UI-tested by the macOS CI. Device behaviour is not measured.
import SwiftUI
import WatchKit
import AmikaCore

// The Watch screens piece (docs/SPEC_STATUS.md 2.8; spec 4.1, 19): the parts added to the screens in WatchViews.swift.
// Every decision and text is AmikaCore's (WatchScreens.swift, tested on Linux); these views only draw them.

// MARK: - Home

/// The status banner, with Retry where trying again can help (spec 19.4 Home Error, 16.10).
struct HomeBanner: View {
    let model: WatchViewModel
    let text: String

    var body: some View {
        if model.bannerRetry != nil {
            Banner(Banner.Kind(BannerTone.of(text)), title: text, actionTitle: BannerRetry.title) { model.retryBanner() }
        } else {
            Banner(Banner.Kind(BannerTone.of(text)), title: text)
        }
    }
}

/// Digest, Look, Settings and Quick Idea in rows of two: four in one row were about 30 pt wide on 40 mm, under the
/// 44 pt minimum (spec 19.1). The column count is AmikaCore's, tested for every Watch width.
struct HomeButtonGrid: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        let width = Double(WKInterfaceDevice.current().screenBounds.width)
        let oneRow = WatchHomeLayout.buttonColumns(screenWidth: width, buttons: 4) >= 4
        GlassEffectContainer(spacing: AmikaSpacing.s) {
            // A Grid, not a lazy one: all four exist before the page is scrolled to them (VoiceOver, UI tests).
            Grid(horizontalSpacing: WatchHomeLayout.buttonGap, verticalSpacing: WatchHomeLayout.buttonGap) {
                if oneRow {
                    GridRow {
                        digest
                        look
                        settings
                        quickIdea
                    }
                } else {
                    GridRow {
                        digest
                        look
                    }
                    GridRow {
                        settings
                        quickIdea
                    }
                }
            }
            .buttonStyle(.glass)
        }
    }

    // Digest and Settings go through `model.route`, the one path the swipes and "Open Digest" also use: a tap during a
    // swipe could push the Digest twice when each had its own link (swiftui-pro round 3, C9).
    private var digest: some View {
        Button { model.route = .digest } label: {
            // Icon with a count badge: "✉ 3" as a label clipped on a 40 mm screen.
            Image(systemName: AmikaSymbol.digest)
                .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                .overlay(alignment: .topTrailing) {
                    if model.needsReplyCount > 0 {
                        Text(ComplicationText.circular(needsReply: model.needsReplyCount))
                            .amikaFont(AmikaType.chip)
                            .foregroundStyle(Color(AmikaPalette.watch.onAccent))
                            .padding(.horizontal, 4)
                            .background(Color(AmikaPalette.watch.accentFill), in: .capsule)
                    }
                }
        }
        .accessibilityLabel(AccessibilityText.digestButton(needsReply: model.needsReplyCount))  // "1 needs reply", "all caught up"
    }

    private var look: some View {
        NavigationLink { LookView(model: model) } label: {
            Image(systemName: AmikaSymbol.look).frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
        }
        .accessibilityLabel("Look, double-tap to let Amika see")
    }

    private var settings: some View {
        Button { model.route = .settings } label: {
            Image(systemName: AmikaSymbol.settings).frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
        }
        .accessibilityLabel("Settings")
    }

    private var quickIdea: some View {  // v1.5 #17
        NavigationLink { QuickIdeaView() } label: {
            Image(systemName: "lightbulb.fill").frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
        }
        .accessibilityLabel(AccessibilityText.label(.quickIdea))
        .accessibilityIdentifier("quickIdeaButton")
    }
}

/// Home's routes that are not buttons (spec 19.2, 4.4 step 7): swipe left opens the Digest, swipe up at the end of
/// the page opens Settings, and "Open Digest" on the hourly sets `model.route`. On the Home ScrollView.
struct HomeRoutes: ViewModifier {
    @Bindable var model: WatchViewModel
    @State private var atBottom = false
    @State private var dragStart: CGPoint?
    /// Where the page was when the finger came down: a swipe that scrolls to the end is a scroll, not "Settings".
    @State private var startedAtBottom = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.visibleRect.maxY >= geometry.contentSize.height - 8
            } action: { _, isAtBottom in
                atBottom = isAtBottom
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 30)
                    .onChanged { value in
                        if dragStart != value.startLocation {
                            dragStart = value.startLocation
                            startedAtBottom = atBottom
                        }
                    }
                    .onEnded { value in
                        dragStart = nil
                        if let route = WatchSwipe.homeRoute(dx: Double(value.translation.width), dy: Double(value.translation.height),
                                                            atBottom: startedAtBottom, holdingToTalk: model.isHolding,
                                                            approvalShowing: ApprovalsWatchModel.shared.card != nil) {
                            model.route = route
                        }
                    }
            )
            .navigationDestination(item: $model.route) { route in
                switch route {
                case .digest: DigestListView(model: model)
                case .settings: WatchSettingsView(model: model)
                case .talk: TalkView(model: model)
                }
            }
    }
}

// MARK: - Talk

/// Under the transcript: Amika, or the next step of a failed turn in her place (a 40 mm screen has no room for both).
/// "No Silent Failures: every error must show a message + a next action" (spec 16.10).
struct TalkStage: View {
    @Bindable var model: WatchViewModel
    /// Her face's size: 52 pt, smaller while her streamed words are up (WatchTalkLayout.streamFace).
    var faceSize: Double = 52

    var body: some View {
        switch model.talk.state.failureAction {
        case .typeInstead?:
            NavigationLink { TypedTalkView(model: model) } label: {
                Label(TalkFailureAction.typeInstead.title, systemImage: "keyboard")
                    .amikaFont(AmikaType.watchDigestName)
                    .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap - 12)
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier("typeInsteadButton")
        case .retry?, nil:  // Retry is the Talk button itself (TalkButtonLabel)
            AmikaAvatar(state: model.petState, size: faceSize)
                .onChange(of: model.petState) { model.publishPet() }
        }
    }
}

/// watch-alone: beside Retry when there is no iPhone: typed words are read and kept on the Watch, spoken ones are not.
struct TypeBesideRetry: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        NavigationLink { TypedTalkView(model: model) } label: {
            Image(systemName: "keyboard").frame(minWidth: AmikaSpacing.minTap, minHeight: AmikaSpacing.minTap)
        }
        .buttonStyle(.glass)
        .accessibilityLabel(TalkFailureAction.typeInstead.title)
        .accessibilityIdentifier("typeBesideRetryButton")
    }
}

/// The Talk button's label: the mic, or Retry after a failed turn (the same tap: it listens again). Its word shows
/// when the button has the width for it (alone in its row; next to Replay it is the symbol).
struct TalkButtonLabel: View {
    let retries: Bool

    var body: some View {
        if retries {
            ViewThatFits(in: .horizontal) {
                Label(TalkFailureAction.retry.title, systemImage: AmikaSymbol.retry).lineLimit(1)
                Image(systemName: AmikaSymbol.retry)
            }
            .frame(maxWidth: .infinity)
        } else {
            Image(systemName: AmikaSymbol.talk).frame(maxWidth: .infinity)
        }
    }
}

/// Next to the Talk button: Stop, or Replay when her last reply can be heard again and nothing is playing
/// (spec 4.1 "Tap to replay audio").
struct TalkStopOrReplay: View {
    let model: WatchViewModel

    var body: some View {
        if model.canReplay {
            Button { model.replayLast() } label: {
                Image(systemName: "speaker.wave.2.fill").frame(minWidth: AmikaSpacing.minTap, minHeight: AmikaSpacing.minTap)
            }
            .buttonStyle(.glass)
            .accessibilityLabel(ReplyReplay.accessibilityLabel)
            .accessibilityIdentifier("replayButton")
        } else {
            Button(role: .destructive) { model.stopTalking() } label: {
                Image(systemName: AmikaSymbol.stop).frame(minWidth: AmikaSpacing.minTap, minHeight: AmikaSpacing.minTap)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Stop")
        }
    }
}

/// Spec 19.2: "Swipe down on Talk = cancel". On the part of the Talk screen that does not scroll.
struct TalkSwipeCancel: ViewModifier {
    let model: WatchViewModel
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 30).onEnded { value in
                    if WatchSwipe.cancelsTalk(dx: Double(value.translation.width), dy: Double(value.translation.height)) {
                        model.stopTalking()
                        dismiss()
                    }
                }
            )
    }
}

/// The typed fallback when the mic is not allowed (spec 16.10): the system's text input, sent as `text_request`.
struct TypedTalkView: View {
    @Bindable var model: WatchViewModel
    @State private var draft = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: AmikaSpacing.s) {
                TextField(TypedTalk.prompt, text: $draft)
                    .accessibilityIdentifier("typedField")
                AmikaButton(TypedTalk.sendTitle, systemImage: AmikaSymbol.send) {
                    model.typed(draft)
                    dismiss()
                }
                .disabled(TypedTalk.cleaned(draft) == nil)
                .accessibilityIdentifier("typedSendButton")
                if let waiting = WatchLoneStore.shared.outbox.waitingLine {
                    Text(waiting).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .accessibilityIdentifier("typedWaitingLine")
                }
            }
            .padding(.horizontal, AmikaSpacing.watchPadding)
        }
        .navigationTitle("Type")
    }
}

// MARK: - Digest

/// The circle at the start of a Digest row: the sender's initial (spec 4.1 screen 2).
struct DigestInitial: View {
    let name: String

    var body: some View {
        Text(DigestRowText.initial(name))
            .amikaFont(AmikaType.chip)
            .foregroundStyle(Color(AmikaPalette.watch.text))
            .frame(width: 24, height: 24)
            .background(Color(AmikaPalette.watch.surface), in: .circle)
            .accessibilityHidden(true)
    }
}

/// "All caught up" with her happy face (spec 19.4 Digest Empty). The avatar is the alive piece's; this places it.
struct AllCaughtUp: View {
    var body: some View {
        EmptyState(title: DigestText.allCaughtUp) {
            AmikaAvatar(state: .happy, size: 56)
        }
    }
}

/// The thread screen's reply status and actions (spec 4.1 ThreadDetailView, 4.9): Sending / Sent / Not sent + Retry,
/// Mark Done, Open on iPhone.
struct ThreadActions: View {
    @Bindable var model: WatchViewModel
    let item: DigestItem
    @Environment(\.dismiss) private var dismiss
    /// Mark Done was tapped here: only then does the thread leaving the digest close this screen (a digest push
    /// that drops the thread must not close it under a reply being written).
    @State private var markingDone = false

    var body: some View {
        VStack(spacing: AmikaSpacing.s) {
            if let status = model.replyStatus(threadId: item.id) {
                Text(status.text)
                    .amikaFont(AmikaType.watchSnippet)
                    .foregroundStyle(Color(AmikaPalette.watch.textSecondary))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("replyStatus")
                if status.offersRetry {
                    AmikaButton(BannerRetry.title, systemImage: AmikaSymbol.retry, kind: .secondary) {
                        model.retryReply(threadId: item.id)
                    }
                    .accessibilityIdentifier("replyRetryButton")
                }
            }
            AmikaButton(ThreadActionKind.markDone.title, systemImage: ThreadActionKind.markDone.symbol, kind: .secondary) {
                markingDone = true
                model.threadAction(.markDone, on: item)
            }
            .accessibilityIdentifier("markDoneButton")
            AmikaButton(ThreadActionKind.openOnPhone.title, systemImage: ThreadActionKind.openOnPhone.symbol, kind: .secondary) {
                model.threadAction(.openOnPhone, on: item)
            }
            .accessibilityIdentifier("openOnPhoneButton")
        }
        // Marked done: the thread left the digest, so this screen closes.
        .onChange(of: model.hasThread(item.id)) { _, present in
            if !present && markingDone { dismiss() }
        }
    }
}

// MARK: - Settings

/// Rows the spec's Settings screen lists and the Watch did not show (spec 4.1 screen 5). Read-only like the others:
/// the iPhone is the source of truth.
struct WatchSettingsMoreRows: View {
    let model: WatchViewModel

    var body: some View {
        let s = model.settings
        LabeledContent("Health Context", value: WatchSettingsText.onOff(s.healthContext))
        LabeledContent("Gmail", value: WatchSettingsText.onOff(s.gmail))
        LabeledContent("Outlook", value: WatchSettingsText.onOff(s.outlook))
        // iMessage: hidden until there is a Mac Bridge (docs/DECISIONS.md D-45).
        LabeledContent("Voice Speed", value: WatchSettingsText.voiceSpeed(s.voiceSpeed))
    }
}

/// Her voice's level on this Watch (spec 4.1 "Volume: Slider"). The one setting made on the Watch itself.
struct WatchVolumeRow: View {
    let model: WatchViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            Text("Volume \(VoiceVolume.percent(model.voiceVolume))")
                .accessibilityHidden(true)
            Slider(value: Binding(get: { model.voiceVolume }, set: { model.setVoiceVolume($0) }),
                   in: VoiceVolume.minimum...1, step: VoiceVolume.step)
                .accessibilityLabel("Volume")
                .accessibilityValue(VoiceVolume.percent(model.voiceVolume))
                .accessibilityIdentifier("volumeSlider")
        }
    }
}

struct WatchAboutSection: View {
    let model: WatchViewModel

    var body: some View {
        Section("About") {
            LabeledContent("Bridge", value: WatchSettingsText.connection(model.bridgeConnected))
            LabeledContent("OpenAmika", value: WatchSettingsText.connection(model.openAmikaConnected))
            LabeledContent("Version", value: model.appVersion)
        }
    }
}
