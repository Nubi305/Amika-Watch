// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI
import AmikaCore

private let pink = Color(red: 1, green: 0x6F / 255, blue: 0xAE / 255)  // spec 19.1 #FF6FAE

// Amika herself: AmikaAvatar (Shared/AmikaFace.swift): the PNG set when the asset catalog has it, else the drawn face.

/// Screen 1: Amika home (spec 4.1).
struct AmikaHomeView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AmikaSpacing.s) {
                    TimelineView(.everyMinute) { context in
                        VStack(spacing: 0) {
                            Text(context.date, style: .time).amikaFont(AmikaType.watchTime)
                                .lineLimit(1).minimumScaleFactor(0.6)
                            Text(TimeText.shortDate(context.date, calendar: .current, locale: .current))
                                .amikaFont(AmikaType.watchCaption).foregroundStyle(Color(AmikaPalette.watch.textSecondary))
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if let banner = model.banner {
                        Banner(Banner.Kind(BannerTone.of(banner)), title: banner)
                    }
                    WatchDemoHomeRow(model: model)  // Demo Mode (spec 16.2), only with no Bridge and no digest
                    // v1.5 #26: hold Amika to talk, let go to send (or tap, per the Talk mode setting). The hold area
                    // wraps design's stage; the Talk screen opens from "Tap to Talk" below.
                    HoldToTalkArea(model: model) {
                        // Design's stage (glow); the pet's AmikaAvatar inside it plays the private art (D-009) for the
                        // pet state when the catalog has it, else draws her.
                        Stage(art: nil) {
                            AmikaAvatar(state: model.petState, size: 96)
                        }
                        .onChange(of: model.petState, initial: true) { model.publishPet() }
                    }
                    HoldTraceView(model: model)
                    PetCycleButton()
                    Text(model.lastAmikaText).amikaFont(AmikaType.watchAmika).lineLimit(3)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    if model.lastReplyMode == .lite { WatchLiteBadge() }
                    NavigationLink { TalkView(model: model) } label: {
                        Label("Tap to Talk", systemImage: AmikaSymbol.talk).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(AmikaPrimaryButtonStyle())
                    .accessibilityLabel("Talk, double-tap to talk to Amika")
                    GlassEffectContainer(spacing: AmikaSpacing.s) {
                        HStack(spacing: AmikaSpacing.s) {
                            NavigationLink { DigestListView(model: model) } label: {
                                // Icon with a count badge: "✉ 3" as a label clipped in a third of a 40 mm screen.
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
                            .accessibilityLabel("Digest, \(model.needsReplyCount) need reply")
                            NavigationLink { LookView(model: model) } label: {
                                Image(systemName: AmikaSymbol.look).frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                            }
                            .accessibilityLabel("Look, double-tap to let Amika see")
                            NavigationLink { WatchSettingsView(model: model) } label: {
                                Image(systemName: AmikaSymbol.settings).frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                            }
                            .accessibilityLabel("Settings")
                            NavigationLink { QuickIdeaView() } label: {  // v1.5 #17
                                Image(systemName: "lightbulb.fill").frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                            }
                            .accessibilityLabel(AccessibilityText.label(.quickIdea))
                            .accessibilityIdentifier("quickIdeaButton")
                        }
                        .buttonStyle(.glass)
                    }
                    ListeningStatusLine(engine: model.alwaysListening)  // Always Listening status, only when it is on (D-007)
                    JobsHomeRow()  // v1.5 approvals and jobs (JobsView.swift)
                    MomentsHomeRow()  // v1.5 heart & rituals: Breathe, Morning, moments (MorningView.swift)
                }
                .padding(.horizontal, AmikaSpacing.watchPadding)
            }
            .overlay { ApprovalOverlay() }  // v1.5: the approval card is the primary Watch UI (ApprovalCard.swift)
        }
        // "Hey Siri, talk to Amika" / the Action Button (AppIntents.swift) land here.
        .onChange(of: IntentInbox.shared.talkRequests, initial: true) { if IntentInbox.shared.takeTalkRequest() { model.talkInput(.tap) } }
    }
}

/// Screen 3: Talk (spec 4.1). Every waiting state has text and a timeout (spec 16.10).
struct TalkView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        VStack(spacing: AmikaSpacing.s) {
            ScrollView {
                VStack(spacing: AmikaSpacing.xs) {
                    ForEach(Array(model.transcript.enumerated()), id: \.offset) { _, line in
                        ChatBubble(text: line, fromAmika: true)
                    }
                }
            }
            .defaultScrollAnchor(.bottom)
            if !model.streaming.isEmpty {
                StreamingTextView(text: model.streaming)  // #4: her reply as it streams; the Crown scrolls it (#35)
                SendToPhoneButton(text: model.streaming.isFinal ? model.streaming.text : "") { model.sendToPhone($0) }
            }
            AmikaAvatar(state: model.petState, size: 52)
                .onChange(of: model.petState) { model.publishPet() }
            Text(model.talk.state.label).amikaFont(AmikaType.watchTitle).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("talkStateLabel")
            if model.lastReplyMode == .lite { WatchLiteBadge() }
            HStack(spacing: AmikaSpacing.s) {
                Button { model.tapTalk() } label: {
                    Image(systemName: AmikaSymbol.talk).frame(maxWidth: .infinity)
                }
                .buttonStyle(AmikaPrimaryButtonStyle(minHeight: AmikaSpacing.minTap + 4))
                .accessibilityIdentifier("talkButton")
                .accessibilityLabel("Talk, double-tap to talk to Amika")
                .handGestureShortcut(.primaryAction)  // v1.5 #5: the Double Tap gesture presses Talk
                Button(role: .destructive) { model.stopTalking() } label: {
                    Image(systemName: AmikaSymbol.stop).frame(minWidth: AmikaSpacing.minTap, minHeight: AmikaSpacing.minTap)
                }
                .buttonStyle(.glass)
                .accessibilityLabel("Stop")
            }
        }
        .padding(.horizontal, AmikaSpacing.watchPadding)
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
            // Spec 19.4 (ListScreenState, tested in AmikaCore): skeletons while the first digest is on its way, the
            // problem when there is none, "All caught up" only for a real empty digest.
            switch ListScreenState.watchDigest(hasDigest: model.digest != nil, banner: model.banner,
                                          visibleCount: model.visibleItems.count) {
            case .loading:
                ForEach(0..<2, id: \.self) { _ in SkeletonRow().listRowBackground(Color.clear) }
            case .error(let message):
                Banner(.error, title: message, actionTitle: "Retry") { model.refreshDigest() }
                    .listRowBackground(Color.clear)
            case .empty:
                EmptyState(symbol: AmikaSymbol.done, title: DigestText.allCaughtUp)
                    .listRowBackground(Color.clear)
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
    }
}

struct DigestRow: View {
    let item: DigestItem

    var body: some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.senderName).amikaFont(AmikaType.watchDigestName).lineLimit(2)
                Spacer(minLength: AmikaSpacing.xs)
                Text(item.receivedDate.map { TimeText.ago($0, now: Date()) } ?? "").amikaFont(AmikaType.watchCaption)
                    .foregroundStyle(Color(AmikaPalette.watch.textSecondary))
            }
            Text(item.snippet).amikaFont(AmikaType.watchSnippet).foregroundStyle(Color(AmikaPalette.watch.textSecondary))
                .lineLimit(2)
            StatusChip(item.urgency)
        }
        .padding(.vertical, AmikaSpacing.xxs)
        .accessibilityElement(children: .combine)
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
            }
        }
        // Spec 18.3: a write action needs a Yes.
        .confirmationDialog("Send reply to \(item.senderName.split(separator: " ").first.map(String.init) ?? item.senderName)?",
                            isPresented: $confirming) {
            Button("Yes") { model.reply(to: item, text: draft) }
            Button("No", role: .cancel) {}
        }
    }
}

/// Screen 4: Look (spec 4.1, 4.7). Only the description is kept, never a photo.
struct LookView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: AmikaSpacing.s) {
                EmptyStateSymbol(name: AmikaSymbol.look)
                Text(model.look.label).multilineTextAlignment(.center).amikaFont(AmikaType.watchAmika)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("lookStateLabel")
                if case .sees(_, let at) = model.look {
                    Text(at, style: .time).amikaFont(AmikaType.watchCaption).foregroundStyle(Color(AmikaPalette.watch.textSecondary))
                }
                AmikaButton("Look Now", systemImage: AmikaSymbol.camera) { model.lookNow() }
                AmikaButton("Look at me", kind: .secondary) { model.lookNow(camera: .front) }
            }
            .padding(.horizontal, AmikaSpacing.watchPadding)
        }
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
            LabeledContent("iPhone", value: model.iPhoneReachable ? "Connected" : "Not connected")
            Text("Change settings in the Amika app on your iPhone.").font(.footnote).foregroundStyle(.secondary)
            NavigationLink("Always Listening") { AlwaysListeningWatchView(engine: model.alwaysListening) }
                .accessibilityIdentifier("alwaysListeningRow")
            NavigationLink("Amika at :00") { VoiceAtHourWatchView(companion: model.companionMode, chain: model.smartAlarmChain) }
                .accessibilityIdentifier("voiceAtHourRow")
            Section("Debug") {
                NavigationLink("Lab") { WatchLabView(lab: model.lab) }
                    .accessibilityIdentifier("labLink")
            }
        }
    }
}

extension Color {
    /// "#RRGGBB"
    init(hex: String) {
        let value = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
