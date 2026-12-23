// v1.5 streaming (steal list #31; docs/V15_DESIGN.md 1a): what Chat shows under the conversation. Her words as they
// arrive, a status line (thinking / tool / speaking / N queued) with Stop, the typed messages that wait while she
// is busy (Send Now / Cancel), "Call interrupted Amika" with Resume, and the composer: type to her or tap Talk.
// The texts and rules are AmikaCore's (StreamRelay.swift), tested on Linux.
// NOT COMPILED on Linux; judged by the macOS CI.
import SwiftUI
import AmikaCore
import UIKit

/// Her reply while it streams, with a cursor until it is whole.
struct StreamingDraftRow: View {
    let model: PhoneModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let draft = model.streaming.draft
        if !draft.isEmpty {
            // Paused under Reduce Motion, as the Watch's StreamingTextView (swiftui-pro round 1): the cursor is drawn still
            // then, so a periodic schedule redrew the bubble four times a second for nothing.
            TimelineView(.animation(minimumInterval: StreamingText.blinkPeriod / 2, paused: reduceMotion)) { context in
                ChatBubble(text: draft.display(elapsed: context.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion),
                           fromAmika: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Amika: \(draft.accessibilityText)")
            .accessibilityIdentifier("streamingDraft")
        }
    }
}

/// thinking / tool / speaking / N queued, and Stop while she is busy.
struct ChatStatusBar: View {
    let status: ChatStatus
    let onStop: () -> Void
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        HStack(spacing: AmikaSpacing.s) {
            Label(status.label, systemImage: status.symbol)
                .font(.footnote)
                .foregroundStyle(palette.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(status.accessibilityLabel)
                .accessibilityIdentifier("chatStatus")
            Spacer(minLength: AmikaSpacing.s)
            if status.isBusy {
                Button("Stop", role: .destructive, action: onStop)
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Stop Amika")
                    .accessibilityIdentifier("chatStop")
            }
        }
    }
}

/// The bottom of Chat: banner, queue, status, and the field with Talk and Send.
struct ChatComposer: View {
    let model: PhoneModel
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    /// First-run step 8: whether the keyboard is up, from iOS's own notices, so Done shows while it is. The field's
    /// focus state did not follow the keyboard here (Compile 50677854923: no Done, and Return on the empty field left
    /// the keyboard up), so Done and Return put it away directly (KeyboardAway, as a flagged turn does).
    @State private var keyboardUp = false

    var body: some View {
        @Bindable var streaming = model.streaming
        VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            if let message = streaming.interruption.message {
                Banner(.warning, title: message, actionTitle: TalkInterruption.resumeTitle) { streaming.resumeAfterInterruption() }
            }
            // Round 42-2: words typed while she was busy and flagged by the phrase backstop: the card now, not when
            // their turn starts. care-after M5: Chat draws that turn's own card above; here only the one no turn will
            // carry (the queue was full, the words stayed in the field).
            if model.earlyCard == nil {
                if let card = CrisisCard.forReply(streaming.queue.care, settings: model.settings) {
                    CrisisCardView(card: card)
                }
            }
            // Round 46-1: Send or Talk during Delete All: the fixed line, and the card when his words were flagged.
            // 48-1, 48-3: the line while a wipe runs; a card once flagged stays until a turn is next taken.
            if let line = model.busyNotice.line {
                Text(line).font(.footnote).foregroundStyle(palette.colors.text).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("deleteAllBusy")
            }
            if let card = CrisisCard.forReply(model.busyNotice.care, settings: model.settings) { CrisisCardView(card: card) }
            ForEach(streaming.queue.items) { item in
                // At accessibility sizes the words take the full width and the buttons go under them (swiftui-pro round 1):
                // side by side at AX5 the words were a few letters wide and cut to two lines.
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                        queuedText(item)
                        HStack(spacing: AmikaSpacing.s) { queuedButtons(item) }
                    }
                } else {
                    HStack(spacing: AmikaSpacing.s) {
                        queuedText(item)
                        Spacer(minLength: AmikaSpacing.s)
                        queuedButtons(item)
                    }
                }
            }
            if streaming.status.isVisible {
                ChatStatusBar(status: streaming.status) { model.stopAmika() }
            }
            if let note = streaming.note {
                Text(note).font(.footnote).foregroundStyle(palette.colors.text).fixedSize(horizontal: false, vertical: true)
            }
            QuickReplyChips(model: model)  // ways-in step 3: the choices in her question back, one tap each
            NeedsYouAskedAbove()  // needs-you's Tell her: their question above the field, until they send a turn
            LookComposerRow(model: model)  // phone-look: "Looking…" with Stop, and the picture waiting
            // The field and its button stack at accessibility sizes, as Home's composer does (swiftui-pro round 1). One
            // AnyLayout, so the field keeps its identity (and focus) when the size changes.
            let fieldLayout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: AmikaSpacing.s))
                : AnyLayout(HStackLayout(alignment: .bottom, spacing: AmikaSpacing.s))
            fieldLayout {
                TextField("Message Amika", text: $streaming.input, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Message Amika")
                    .accessibilityIdentifier("chatInput")
                    .onSubmit {
                        if model.lookAttachment != nil { model.sendPicture() }  // phone-look: a picture alone can be sent
                        else if ChatQueue.clean(streaming.input) == nil { KeyboardAway.now() } else { model.sendTyped() }
                    }
                    // Step 8 (the QA's "return on the empty field"): Return with nothing typed puts the keyboard
                    // away. The field is multi-line, so its Return can arrive as a new line rather than a submit.
                    .onChange(of: streaming.input) { _, text in
                        if KeyboardReturn.putsAway(text) { streaming.input = ""; KeyboardAway.now() }
                    }
                LookButtons(model: model)  // phone-look: Camera and Photos beside Talk
                if model.lookAttachment != nil {
                    // phone-look: a picture alone can be sent; Send waits while she is busy (one picture turn at a time)
                    AmikaButton("Send", systemImage: AmikaSymbol.send, kind: .primary, fullWidth: false) { model.sendPicture() }
                        .disabled(streaming.isBusy || model.lookingHere)
                        .accessibilityLabel("Send the photo")
                        .accessibilityIdentifier("chatSend")
                } else if ChatQueue.clean(streaming.input) == nil {
                    AmikaButton(streaming.recording ? "Listening" : "Talk", systemImage: streaming.recording ? "waveform" : "mic.fill",
                                kind: .secondary, fullWidth: false) { model.phoneTalkTapped() }
                        .accessibilityLabel(streaming.recording ? "Listening. Tap to cancel" : "Talk to Amika")
                        .accessibilityIdentifier("chatTalk")
                } else {
                    AmikaButton("Send", systemImage: AmikaSymbol.send, kind: .primary, fullWidth: false) { model.sendTyped() }
                        .accessibilityIdentifier("chatSend")
                }
                // Step 8: the keyboard can always be put away (a drag on the conversation does it too).
                if keyboardUp {
                    AmikaButton("Done", systemImage: "keyboard.chevron.compact.down", kind: .secondary, fullWidth: false) { KeyboardAway.now() }
                        .accessibilityHint("Puts the keyboard away")
                        .accessibilityIdentifier("chatKeyboardDone")
                }
            }
        }
        .padding(.horizontal, AmikaSpacing.l)
        .padding(.vertical, AmikaSpacing.s)
        .background(.bar)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
    }

    private func queuedText(_ item: QueuedMessage) -> some View {
        Text(item.text).font(.footnote).lineLimit(typeSize.isAccessibilitySize ? nil : 2).foregroundStyle(palette.colors.text)
            .accessibilityLabel("Waiting: \(item.text)")
    }

    @ViewBuilder private func queuedButtons(_ item: QueuedMessage) -> some View {
        Button("Send Now") { model.sendQueuedNow(item.id) }
            .buttonStyle(.bordered)
            .accessibilityLabel("Send now: \(item.text)")
            .accessibilityIdentifier("queueSendNow")
        Button("Cancel", role: .destructive) { model.cancelQueued(item.id) }
            .buttonStyle(.bordered)
            .accessibilityLabel("Cancel: \(item.text)")
            .accessibilityIdentifier("queueCancel")
    }
}

/// ways-in step 3 (docs/briefs/ways-in.md): quick-reply chips under her latest line when it is one of her hands' own
/// questions back (ErrandChoices.waiting: the bookings a "Which one should I cancel?" listed, a yes or no). A tap sends the chip's words as a
/// typed turn, through the one door. Hidden while she is busy, and once anything was said after her question.
struct QuickReplyChips: View {
    let model: PhoneModel

    var body: some View {
        let last = model.chat.last
        // From what her hands wait for (review-53 MUST 4), never from the words of her line.
        let hands = PhoneHands.shared
        let asked = hands.slot.asked.flatMap { Date().timeIntervalSince($0.at) <= HandsAsked.lasts ? $0 : nil }
        let waiting = ErrandChoices.waiting(listed: asked?.among, confirming: hands.after.confirm != nil || hands.after.proposal != nil)
        let choices = (last?.fromAmika == true && !model.streaming.isBusy) ? waiting : []
        if !choices.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AmikaSpacing.s) {
                    ForEach(choices, id: \.self) { choice in
                        Button(choice.label) {
                            model.streaming.input = choice.reply
                            model.sendTyped()
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .accessibilityLabel("Reply: \(choice.label)")
                        .accessibilityIdentifier("quickReply")
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Quick replies")
            .accessibilityIdentifier("quickReplies")
        }
    }
}
