// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// phone-wiring: what the Digest tab shows of the Bridge's mail endpoints (spec 16.6, 19.2, 19.4, 4.9; D-42).
// Rules and text: AmikaCore PhoneWiring.swift.
import SwiftUI
import UIKit
import AmikaCore

/// Spec 19.4 Digest Error: Reconnect when a sign-in expired, Retry otherwise. One list row per problem.
struct DigestProblemBanners: View {
    let model: PhoneModel
    let reconnect: (MessageSource) -> Void

    var body: some View {
        ForEach(Array(model.wiring.digestProblems.enumerated()), id: \.offset) { _, problem in
            Banner(problem.isWarning ? .warning : .error, title: problem.title, message: problem.message,
                   actionTitle: problem.buttonTitle) {
                let fix = problem.fix
                switch fix {
                case .retry: Task { await model.refreshDigest(force: true) }
                case .reconnect(let source): reconnect(source)
                }
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
    }
}

/// Spec 4.2 screen 3: filter by source. Also the line a thread action or a sent reply left behind.
struct DigestSourcePicker: View {
    @Bindable var wiring: PhoneWiring

    var body: some View {
        Picker("Show", selection: $wiring.digestFilter) {
            ForEach(DigestSourceFilter.allCases) { Text($0.title).tag($0) }
        }
        .accessibilityIdentifier("digestSourceFilter")
        if let note = wiring.actionNote {
            Text(note).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("digestNote")
        }
    }
}

/// Spec 23.5: "98 more - Open Gmail to see all".
struct DigestMoreRow: View {
    let digest: DigestResponse?

    var body: some View {
        if let digest, let line = MailLinks.moreLine(count: digest.moreCount) {
            VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                Text(line).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("digestMoreCount")
                ForEach(MailLinks.openAll(for: digest)) { link in
                    Link(link.title, destination: link.url)
                }
            }
        }
    }
}

/// Spec 16.6: paperclip and calendar-invite badges (a word with each icon, spec 16.9).
struct ItemBadges: View {
    let item: DigestItem

    var body: some View {
        if item.hasAttachment { StatusChip("Attachment", symbol: "paperclip", tone: .neutral) }
        if item.isInvite { StatusChip("Invite", symbol: "calendar", tone: .neutral) }
    }
}

/// Long-press on a digest row: Mark Done / Snooze 1h / Mute Sender (spec 19.2).
struct ThreadActionMenu: View {
    let model: PhoneModel
    let item: DigestItem

    var body: some View {
        ForEach(ThreadAction.allCases) { action in
            Button(action.title, systemImage: action.symbol) {
                Task { await model.wiring.perform(action, on: item) }
            }
        }
    }
}

/// One thread: read, reply (confirmed every time, spec 20.1), and the three actions. A reply that failed keeps
/// its draft and offers Retry (spec 4.9).
struct ThreadScreen: View {
    let model: PhoneModel
    let item: DigestItem
    @State private var draft = ""
    @State private var outcome: ReplyOutcome?
    @State private var sending = false
    @State private var confirming = false
    @State private var reconnecting: MessageSource?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Form {
            Section {
                Text(item.snippet)
                ItemBadges(item: item)
            } header: {
                Text("\(item.senderName) - \(item.subject)").foregroundStyle(.amikaText)
            }
            if let note = DigestWarningText.note(for: item) {  // D-53 suspicious / D-59 a sender never written to
                Section { Label(note, systemImage: "exclamationmark.shield.fill").accessibilityIdentifier("threadWarning") }
            }
            Section {
                // A line range, as every other growing field here has (Feedback, Chat, Digest search pass the audit):
                // the thread was the one screen with an element-less "Text clipped" (CI runs 47230154742,
                // 47246593839) and this the one vertical field without a limit. Not measured as the cause.
                TextField("Reply", text: $draft, axis: .vertical)
                    .lineLimit(1...6)
                    // Rebuilt when the text size changes: an empty vertical field that grew at a larger size kept the
                    // height when the size came back. Apple's audit changes the text size for its Dynamic Type check:
                    // in CI run 47457820967 the empty field went from one line to about three during the audit,
                    // everything below moved 42 pt, and the contrast pass sampled 'Yes, 7 works.' mid-move (both
                    // iterations; the before and after screenshots). The draft is this screen's state, so it stays.
                    .id(typeSize)
                    .accessibilityIdentifier("replyField")
                if let suggestion = ReplySuggestion.shown(for: item) {  // none for a stranger or a suspicious message (D-59)
                    // A chip, never auto-sent (spec 19.3). Not .glass: with the glass style "Yes, 7 works." was still
                    // reported "Text clipped" at larger text sizes after the label was made to wrap (CI runs
                    // 47172303568, 47208824525), and the screenshot showed the row cut off around the chip. A plain
                    // button with its own outline, in the tint the thread's action rows use on this background.
                    // An icon and a wrapping text, not a Label: a Label in a Form row is laid out by the list's own
                    // icon column, and with the outline style it was still "Text clipped" at 167 x 44 pt in CI run
                    // 47230154742. The chip takes the row's full width, so the text wraps only when the row does.
                    Button { draft = suggestion } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: AmikaSymbol.amika).accessibilityHidden(true)
                            Text(suggestion)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .layoutPriority(1)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.tint, lineWidth: 1))
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(suggestion)
                    .accessibilityIdentifier("suggestedReplyChip")
                }
                AmikaButton(sending ? "Sending..." : "Send", systemImage: AmikaSymbol.send) { confirming = true }
                    .disabled(draft.isEmpty || sending)
                    .accessibilityIdentifier("replySendButton")
                    .listRowBackground(Color.clear)
                if let outcome {
                    Text(outcome.message).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("replyStatus")
                    if outcome.offerRetry {
                        Button("Retry", systemImage: AmikaSymbol.retry) { confirming = true }
                            .disabled(draft.isEmpty || sending)
                            .accessibilityIdentifier("replyRetryButton")
                    }
                    if let source = outcome.reconnect {
                        Button(MailReconnect.title(source)) { reconnecting = source }
                    }
                }
            }
            Section(amika: "Actions") {
                ForEach(ThreadAction.allCases) { action in
                    Button(action.title, systemImage: action.symbol) { run(action) }
                        .accessibilityIdentifier("threadAction-\(action.rawValue)")
                }
            }
        }
        .amikaScreenBackground()
        // An alert, not a confirmationDialog: on iOS 26 the dialog is a popover from the Send button that hides its
        // Cancel button (CI run 47009983251), and spec 18.3 wants a visible way out before anything is sent.
        .alert("Send reply to \(item.senderName)?", isPresented: $confirming) {
            Button("Send Reply") { send() }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(item: $reconnecting) { source in ReconnectSheet(model: model, source: source) }
    }

    private func send() {
        let text = draft
        sending = true
        Task {
            let result = await model.wiring.sendReply(item, text: text)
            sending = false
            outcome = result
            if !result.keepDraft { draft = "" }
            if result.sent { dismiss() }  // the Digest list shows "Reply sent to ..."
        }
    }

    private func run(_ action: ThreadAction) {
        Task {
            await model.wiring.perform(action, on: item)
            if model.digest?.items.contains(where: { $0.id == item.id }) != true { dismiss() }  // it left the digest
        }
    }
}

/// D-42: mail sign-in stays on the PC. Reconnect explains the PC step, then checks again.
struct ReconnectSheet: View {
    let model: PhoneModel
    let source: MessageSource
    @State private var checking = false
    @State private var result = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Array(MailReconnect.steps(source).enumerated()), id: \.offset) { index, step in
                        Text("\(index + 1). \(step)")
                    }
                }
                Section {
                    Text(MailReconnect.command(source)).font(.body.monospaced()).textSelection(.enabled)
                        .accessibilityIdentifier("reconnectCommand")
                    Button("Copy Command", systemImage: "doc.on.doc") { UIPasteboard.general.string = MailReconnect.command(source) }
                }
                Section {
                    Button(checking ? "Checking..." : "Check Again", systemImage: AmikaSymbol.retry) {
                        checking = true
                        Task {
                            let connected = await model.wiring.checkAgain(source)
                            result = MailReconnect.checked(source, connected: connected)
                            checking = false
                        }
                    }
                    .disabled(checking)
                    .accessibilityIdentifier("reconnectCheckAgainButton")
                    if !result.isEmpty {
                        Text(result).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("reconnectResult")
                    }
                }
            }
            .amikaScreenBackground()
            .navigationTitle(MailReconnect.title(source))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
