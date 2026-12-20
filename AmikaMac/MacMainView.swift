// The full window: Amika and the conversation, messages, approvals, status, settings.
import SwiftUI
import AmikaCore

struct MacMainView: View {
    @Bindable var model: MacModel
    @Environment(\.amikaPalette) private var palette

    // A plain sidebar beside the section, not NavigationSplitView: its AppKit column panes have no description and
    // SwiftUI cannot give them one (Mac UI run 47035176393: four audits failed on them alone), and its vibrant
    // sidebar put system grey text on the desktop's colours (contrast failed for "Status"). Here every colour is a
    // pair from the palette's tested contrast list.
    var body: some View {
        HStack(spacing: 0) {
            MacSidebar(model: model)
                .frame(width: 190)
                .background(Color(palette.surface))
            Divider()
            VStack(spacing: 0) {
                if let notice = model.notice {
                    Banner(.info, title: notice, actionTitle: "OK") { model.notice = nil }
                        .padding([.horizontal, .top], AmikaSpacing.l)
                        .accessibilityIdentifier("notice")
                }
                switch model.section {
                case .home: MacHomeView(model: model)
                case .digest: MacDigestView(model: model)
                case .approvals: MacApprovalsView(model: model)
                case .status: MacStatusView(model: model)
                case .settings: MacSettingsView(model: model)
                }
            }
            // Texts are measured at least this wide, so a long banner never asks for a page-tall window.
            .frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity)
            .amikaScreenBackground()
        }
        .frame(minWidth: 760, minHeight: 520)
        // The window's content as one named container (the audit found it with no description).
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Amika")
        .accessibilityIdentifier("amikaMainContent")
    }
}

/// The sections, one button each; the chosen one sits on the accent wash (text on accent wash: a tested pair).
struct MacSidebar: View {
    @Bindable var model: MacModel
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(MacSection.allCases) { section in
                let chosen = model.section == section
                let count = badge(for: section)
                Button { model.section = section } label: {
                    HStack(spacing: AmikaSpacing.s) {
                        Image(systemName: section.symbol)
                            .foregroundStyle(Color(palette.accentText))
                            .frame(width: 20)
                            .accessibilityHidden(true)
                        Text(section.title)
                            .amikaFont(AmikaType.phoneCallout)
                            .foregroundStyle(Color(palette.text))
                        Spacer(minLength: 0)
                        if count > 0 {
                            Text("\(count)")
                                .amikaFont(AmikaType.phoneCaption)
                                .foregroundStyle(Color(palette.text))
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, AmikaSpacing.s)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .background(chosen ? Color(palette.accentFill.over(palette.surface, alpha: palette.chipTintAlpha)) : .clear,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(count > 0 ? "\(section.title), \(count) waiting" : section.title)
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityIdentifier("sidebar-\(section.rawValue)")
            }
            Spacer(minLength: 0)
        }
        .padding(AmikaSpacing.s)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sections")
    }

    private func badge(for section: MacSection) -> Int {
        switch section {
        case .digest: model.needsReply.count
        case .approvals: model.approvals.count
        default: 0
        }
    }
}

// MARK: Home

struct MacHomeView: View {
    @Bindable var model: MacModel
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        VStack(spacing: AmikaSpacing.m) {
            HStack(alignment: .center, spacing: AmikaSpacing.xl) {
                MacFace(state: model.pet, size: 180)
                VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                    Text(model.phase.caption.isEmpty ? (model.lastLine.isEmpty ? "Hi. I'm here." : model.lastLine) : model.phase.caption)
                        .amikaFont(AmikaType.phoneHeadline)
                        .foregroundStyle(Color(palette.text))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("herLine")
                    if !model.heard.isEmpty {
                        Text("You said: \(model.heard)")
                            .amikaFont(AmikaType.phoneCallout)
                            .foregroundStyle(Color(palette.textSecondary))
                    }
                    // Primary text: in secondary grey at caption size it failed the audit's contrast (run 47036877480).
                    Text(model.hotkeyMessage)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(Color(palette.text))
                    HStack(spacing: AmikaSpacing.s) {
                        MacTalkButton(model: model)
                        if MacTalk.canStop(model.phase) {
                            AmikaButton("Stop", systemImage: "stop.fill", kind: .secondary, fullWidth: false) { model.stopTalking() }
                                .accessibilityIdentifier("stopHer")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, AmikaSpacing.xl)
            .padding(.top, AmikaSpacing.l)

            if model.micDenied {
                Banner(.warning, title: ErrorMatrix.row(.micDenied).phoneText ?? "Mic denied", message: MacConnect.micDenied)
                    .padding(.horizontal, AmikaSpacing.l)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    // Not lazy: at most 200 lines (MacModel), and a LazyVStack's rows were reported as children their
                    // parent does not list ("Parent/Child mismatch", every Home audit in Mac UI run 47036877480).
                    VStack(spacing: AmikaSpacing.s) {
                        if model.chat.isEmpty {
                            EmptyState(symbol: "bubble.left.and.bubble.right", title: MacText.chatEmpty, message: MacText.comingLater)
                        }
                        ForEach(model.chat) { line in
                            if !line.text.isEmpty {
                                ChatBubble(text: line.text, fromAmika: line.fromAmika, time: line.time)
                            }
                            // Crisis care (D-31, D-68): the card and the medical note sit under her line.
                            if line.fromAmika, line.care?.showsMedicalNote == true { MedicalNoteView() }
                            if line.fromAmika, let card = CrisisCard.forReply(line.care, settings: model.shared) {
                                // A new card is brought in from its top: its title and "you can talk to someone" first,
                                // the numbers below it. Mac UI runs 50610894495 and 50615791338: scrolled to the
                                // bottom, its lines sat under the edge (1.82:1), and it can be taller than the view.
                                CrisisCardView(card: card)
                                    .id("card-\(line.id)")
                                    .onAppear {
                                        guard line.id == model.chat.last?.id else { return }
                                        Task { @MainActor in proxy.scrollTo("card-\(line.id)", anchor: .top) }
                                    }
                            }
                            Color.clear.frame(height: 0).id(line.id)
                        }
                    }
                    .padding(AmikaSpacing.l)
                }
                .accessibilityLabel("Conversation")
                .accessibilityIdentifier("conversation")
                .onChange(of: model.chat.last?.id) { _, last in
                    // A line with a crisis card is scrolled by the card itself, to its top (above).
                    guard let last, let line = model.chat.last,
                          !(line.fromAmika && CrisisCard.forReply(line.care, settings: model.shared) != nil) else { return }
                    proxy.scrollTo(last, anchor: .bottom)
                }
            }

            HStack(spacing: AmikaSpacing.s) {
                TextField("Type to Amika", text: $model.typed)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await model.send() } }
                    .accessibilityIdentifier("typeField")
                Button("Send") { Task { await model.send() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.typed.trimmingCharacters(in: .whitespaces).isEmpty || !model.isPaired)
                    .accessibilityIdentifier("sendTyped")
            }
            .padding([.horizontal, .bottom], AmikaSpacing.l)
        }
    }
}

/// The Talk button. The hotkey is held; the button is pressed once to start and once to send, so it also works with
/// VoiceOver, Switch Control and a trackpad tap.
struct MacTalkButton: View {
    @Bindable var model: MacModel
    var compact = false

    var body: some View {
        let listening = model.phase == .listening
        AmikaButton(listening ? "Send" : "Talk", systemImage: listening ? "arrow.up.circle.fill" : "mic.fill",
                    kind: .primary, fullWidth: false) {
            Task {
                if listening { await model.talkReleased() } else { await model.talkPressed() }
            }
        }
        // Never disabled while she thinks: he can cut her off at any moment (barge-in).
        .accessibilityHint(listening ? "Sends what you said to Amika"
                           : MacTalk.canStop(model.phase) ? "Stops Amika and starts listening. Press again to send."
                           : "Starts listening. Press again to send.")
        .accessibilityIdentifier(compact ? "deskTalk" : "talkButton")
    }
}

// MARK: Messages

struct MacDigestView: View {
    @Bindable var model: MacModel
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.m) {
                if model.digest == nil {
                    EmptyState(symbol: "envelope", title: model.isPaired ? "No digest yet." : MacConnect.notPaired,
                               message: model.isPaired ? "It appears when the Bridge has read your mail." : nil)
                } else if model.needsReply.isEmpty && model.waiting.isEmpty {
                    EmptyState(symbol: "checkmark.circle", title: MacText.digestEmpty)
                }
                if !model.needsReply.isEmpty {
                    AmikaSectionHeader(title: "Needs reply", symbol: "exclamationmark.bubble.fill")
                    ForEach(model.needsReply) { item in row(item, canReply: true) }
                }
                if !model.waiting.isEmpty {
                    AmikaSectionHeader(title: "Waiting", symbol: "hourglass")
                    ForEach(model.waiting) { item in row(item, canReply: false) }
                }
            }
            .padding(AmikaSpacing.l)
        }
        .confirmationDialog(MacText.sendQuestion, isPresented: Binding(get: { model.confirming != nil },
                                                                       set: { if !$0 { model.confirming = nil } }),
                            presenting: model.confirming) { item in
            // The only place a reply is sent from: the user's own Yes (spec 18.3).
            Button(MacText.sendYes) { Task { await model.sendReply(to: item) } }
            Button(MacText.sendNo, role: .cancel) { model.confirming = nil }
        } message: { item in
            Text("To \(item.senderName): \(model.draft(for: item))")
        }
    }

    private func row(_ item: DigestItem, canReply: Bool) -> some View {
        AmikaCard {
            HStack {
                Text(item.senderName).amikaFont(AmikaType.phoneHeadline).foregroundStyle(Color(palette.text))
                Spacer()
                StatusChip(item.urgency)
            }
            Text(item.subject).amikaFont(AmikaType.phoneBody).foregroundStyle(Color(palette.text))
            Text(item.snippet).amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.textSecondary))
                .fixedSize(horizontal: false, vertical: true)
            if canReply {
                HStack(spacing: AmikaSpacing.s) {
                    TextField("Your reply", text: Binding(get: { model.draft(for: item) }, set: { model.drafts[item.id] = $0 }),
                              axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Reply to \(item.senderName)")
                        .accessibilityIdentifier("reply-\(item.id)")
                    Button("Reply…") { model.confirming = item }
                        .disabled(model.draft(for: item).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("replyButton-\(item.id)")
                }
            }
        }
    }
}

// MARK: Approvals

struct MacApprovalsView: View {
    @Bindable var model: MacModel
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.m) {
                if model.approvals.isEmpty {
                    EmptyState(symbol: "checkmark.shield", title: MacText.approvalsEmpty,
                               message: "When Amika wants to do something that needs your Yes, it waits here. Nothing is approved on its own.")
                }
                ForEach(model.approvals) { approval in
                    AmikaCard {
                        HStack {
                            Text(approval.title).amikaFont(AmikaType.phoneHeadline).foregroundStyle(Color(palette.text))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            StatusChip(approval.risk == .high ? "High risk" : "Low risk",
                                       symbol: approval.risk == .high ? "exclamationmark.triangle.fill" : "shield.fill",
                                       tone: approval.risk == .high ? .danger : .neutral)
                        }
                        if !approval.detail.isEmpty {
                            Text(approval.detail).amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.textSecondary))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(spacing: AmikaSpacing.s) {
                            AmikaButton(MacText.approve, systemImage: "checkmark", kind: .primary, fullWidth: false) {
                                Task { await model.decide(approval, .approve) }
                            }
                            .accessibilityIdentifier("approve-\(approval.id)")
                            AmikaButton(MacText.deny, systemImage: "xmark", kind: .secondary, fullWidth: false) {
                                Task { await model.decide(approval, .deny) }
                            }
                            .accessibilityIdentifier("deny-\(approval.id)")
                        }
                        .disabled(model.busyApprovals.contains(approval.id))
                    }
                }
            }
            .padding(AmikaSpacing.l)
        }
    }
}

// MARK: Status

struct MacStatusView: View {
    @Bindable var model: MacModel
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        let status = model.status
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.m) {
                Banner(Banner.Kind(status.tone), title: status.line, message: status.fix)
                    .accessibilityIdentifier("statusBanner")
                if let fix = status.fix {
                    // The fix again as plain text that can be selected and copied into Terminal.
                    Text(fix).amikaFont(AmikaType.phoneCallout).textSelection(.enabled)
                        .foregroundStyle(Color(palette.text))
                        .accessibilityIdentifier("statusFix")
                }
                AmikaCard {
                    AmikaSectionHeader(title: "Bridge", symbol: "desktopcomputer")
                    TextField("Bridge address", text: $model.bridgeURLText)
                        .textFieldStyle(.roundedBorder)
                        .disabled(model.isPaired)
                        .accessibilityIdentifier("bridgeAddress")
                    if let message = model.pairingMessage {
                        Text(message).amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.text))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("pairingMessage")
                    }
                    HStack(spacing: AmikaSpacing.s) {
                        if model.isPaired {
                            AmikaButton("Check again", systemImage: "arrow.clockwise", kind: .secondary, fullWidth: false) {
                                Task { await model.refresh() }
                            }
                            AmikaButton("Unpair this Mac", kind: .secondary, fullWidth: false) { model.unpair() }
                                .accessibilityIdentifier("unpair")
                        } else {
                            AmikaButton(MacConnect.pairButton, systemImage: "link", kind: .primary, fullWidth: false) {
                                Task { await model.pair() }
                            }
                            .disabled(model.pairing)
                            .accessibilityIdentifier("pair")
                        }
                    }
                    Text("Pairing asks the Bridge on this Mac for a one-time code and stores the key in the Keychain. You never type the key.")
                        .amikaFont(AmikaType.phoneCaption).foregroundStyle(Color(palette.textSecondary))
                        .fixedSize(horizontal: false, vertical: true)
                }
                MacArtCard()
            }
            .padding(AmikaSpacing.l)
        }
    }
}

/// Where her art comes from: the pack downloaded from the Bridge, or the drawn face.
struct MacArtCard: View {
    @State private var art = MacArtSync.shared
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        AmikaCard {
            AmikaSectionHeader(title: "Amika's art", symbol: "paintpalette")
            Text(art.statusLine).amikaFont(AmikaType.phoneBody).foregroundStyle(Color(palette.text))
                .accessibilityIdentifier("artPackStatus")
            if let problem = art.problem {
                Text(problem).amikaFont(AmikaType.phoneCaption).foregroundStyle(Color(palette.textSecondary))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Her art is fetched from the Bridge on this Mac and kept in this app's own folder. Delete All removes it.")
                .amikaFont(AmikaType.phoneCaption).foregroundStyle(Color(palette.textSecondary))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
