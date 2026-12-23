// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// her-messages step 1 (docs/briefs/her-messages.md): Settings > Reply for Me. The guided setup (the exact Shortcuts
// steps, with the people they chose), whether it is working ("last message she answered: 2 min ago"), the people she
// answers with auto-send or ask me first, the replies she holds for them, pause, quiet hours and the signature.
// Step 2: each person's screen (HerPersonScreen): the person's standing orders for them, typed here or said to her, and
// her thread with them (what came in, what she sent). On this iPhone only; Forget and Delete All remove it.
// The words and rules are AmikaCore's HerMessages; this file only shows them.
import AmikaCore
import SwiftUI

struct HerMessagesScreen: View {
    private let messages = PhoneHerMessages.shared
    @State private var newName = ""
    /// Just added: the person is asked whether they ever write in a group chat.
    @State private var askedAbout: HerMessages.Contact?
    /// The name field: let go once a person is added, so the keyboard leaves the rest of the screen in reach.
    @FocusState private var nameFocused: Bool
    @State private var editing: HerMessages.Held?
    @State private var sendLine: String?
    /// reach: when "Test With a Real Text" was tapped; the row under it watches for a text reaching her since then.
    @State private var testStarted: Date?
    /// The edit sheet's Send: the message sheet comes up once the edit sheet has gone (one presented at a time).
    @State private var pendingSend: PendingSend?

    private var settings: HerMessages.Settings { messages.state.settings }

    private func binding<T>(_ path: WritableKeyPath<HerMessages.Settings, T>) -> Binding<T> {
        Binding(get: { messages.state.settings[keyPath: path] },
                set: { value in messages.update { $0.settings[keyPath: path] = value } })
    }

    var body: some View {
        Form {
            Section {
                Toggle("Reply for Me", isOn: binding(\.enabled))
                    .accessibilityIdentifier("herMessages.enabled")
                // step 4: one tap pauses answering and sending; the same pause as the Control Center control and the Watch
                Toggle("Pause Everything", isOn: Binding(get: { messages.state.settings.paused },
                                                         set: { messages.setPaused($0) }))
                    .accessibilityIdentifier("herMessages.paused")
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    // reach: what is known of her way in, and what to do when it is not known to work (Reach.wayInLine)
                    Text(Reach.wayInLine(messages.state.ledger, enabled: settings.enabled, paused: settings.paused,
                                         chosen: settings.contacts.count, now: context.date))
                        .font(.footnote)
                        .accessibilityIdentifier("herMessages.status")
                }
                // step 5: the background limits measured in the simulator (HerMessagesBackgroundProbe), tests only
                if HerMessagesBackgroundProbe.on {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(HerMessagesBackgroundProbe.recorded ?? "").font(.caption2).accessibilityIdentifier("herMessages.bgProbe")
                    }
                }
            } footer: {
                Text("She answers only the people below, and only messages that arrive after setup. She reads each message for signs someone may need help first: then she sends nothing and tells you at once.")
            }

            Section(amika: "People She Answers") {
                ForEach(settings.contacts) { contact in
                    ContactRow(contact: contact)
                }
                .onDelete { offsets in
                    for contact in offsets.map({ settings.contacts[$0] }) { messages.forget(contact) }
                }
                HStack {
                    TextField("Name as in Contacts, or number", text: $newName)
                        .textContentType(.name)
                        .focused($nameFocused)
                        .accessibilityIdentifier("herMessages.newName")
                    Button("Add") {
                        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !name.isEmpty, settings.contact(for: name) == nil else { return }
                        let added = HerMessages.Contact(name: name)
                        messages.update { $0.settings.contacts.append(added) }
                        askedAbout = added
                        newName = ""
                        nameFocused = false
                    }
                    .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("herMessages.add")
                }
                if let asked = askedAbout.flatMap({ a in settings.contacts.first { $0.id == a.id } }), asked.onePerson != true {
                    // not a dialog: it may wait, and until it is answered she asks before each reply
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Does \(asked.name) only text you one to one, never in a group chat? Until you say so, she asks you before each reply.")
                            .font(.footnote)
                        Button("Yes, Only One to One") { messages.confirmOnePerson(asked.id, true) }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("herMessages.onePerson")
                    }
                }
            }

            if !messages.state.held.isEmpty {
                Section(amika: "Held for You") {
                    ForEach(messages.state.held.reversed()) { held in
                        HeldRow(held: held, edit: { editing = held }, sendLine: $sendLine)
                    }
                }
            }
            if let sendLine {
                Section { Text(sendLine).font(.footnote) }
            }

            if !messages.state.outbox.isEmpty {
                Section(amika: "Waiting to Send") {
                    ForEach(messages.state.outbox) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("To \(item.name): \(item.text)")
                            Text(item.handed == nil ? "At \(item.due.formatted(date: .omitted, time: .shortened))" : "Handed to your shortcut")
                                .font(.footnote)
                        }
                        .swipeActions { Button("Cancel", role: .destructive) { messages.cancel(item) } }
                    }
                }
            }

            if !messages.state.sentLog.isEmpty {
                // step 4: the She sent log (her own words, a week at most; also in the evening recap and on the Watch)
                Section(amika: "She Sent") {
                    ForEach(messages.state.sentNewestFirst.prefix(20)) { entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("To \(entry.name): \(entry.text)")
                            Text(entry.at.formatted(date: .abbreviated, time: .shortened)).font(.footnote)
                            if entry.unconfirmed == true { Text(HerMessages.notConfirmed).font(.footnote) }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("herMessages.sent")
                    }
                }
            }

            Section {
                Toggle("She Sends for Me", isOn: binding(\.sendsForMe))
                    .accessibilityIdentifier("herMessages.sendsForMe")
                ForEach(Array(HerMessages.sendSetupSteps.enumerated()), id: \.offset) { step in
                    Text("\(step.offset + 1). \(step.element)").font(.footnote)
                }
                Button("Try It") { messages.tryShortcut() }
                    .accessibilityIdentifier("herMessages.tryShortcut")
                if let line = messages.sendLine {
                    Text(line).font(.footnote).accessibilityIdentifier("herMessages.sendLine")
                }
            } header: {
                Text("She Sends for Me").foregroundStyle(.amikaText)
            } footer: {
                Text("Tell her \"text Sam I'm on my way\" or \"text Mom at 6 that I'm running late\" and she sends it through your \(HerMessages.sendShortcutName) shortcut, then tells you. A reply she held can be sent as it is from its notification. Off, she opens the message for you to send.")
            }

            Section {
                ForEach(Array(HerMessages.setupSteps(names: settings.contacts.map(\.name)).enumerated()), id: \.offset) { step in
                    Text("\(step.offset + 1). \(step.element)")
                }
                // reach: the fewest taps: Shortcuts opened from here, then the real thing watched for ten minutes
                Button("Open Shortcuts") {
                    if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                }
                .accessibilityIdentifier("herMessages.openShortcuts")
                Button("Test With a Real Text") { testStarted = Date() }
                    .disabled(!settings.enabled || settings.paused || settings.contacts.isEmpty)
                    .accessibilityIdentifier("herMessages.wayInTest")
                if let testStarted {
                    TimelineView(.periodic(from: .now, by: 5)) { context in
                        let ledger = messages.state.ledger
                        let test = Reach.wayInTest(started: testStarted, reached: [ledger.lastReached, ledger.lastAnswered].compactMap { $0 }.max(),
                                                   now: context.date)
                        Text(Reach.wayInTestLine(test, name: settings.contacts.first?.name))
                            .font(.footnote)
                            .accessibilityIdentifier("herMessages.wayInTestLine")
                    }
                    if let first = settings.contacts.first, let number = first.handles.first(where: { HandsCompose.number($0) != nil }) {
                        Button("Ask \(first.name) to Text Me") {
                            Task { sendLine = await PhoneCompose.result(ComposeOrder(kind: .message, to: number, body: Reach.testAsk)).line }
                        }
                        .accessibilityIdentifier("herMessages.wayInTestAsk")
                    }
                }
            } header: {
                Text("Set Up in Shortcuts").foregroundStyle(.amikaText)
            } footer: {
                Text("Shortcuts gives her the message and who sent it. She never sees your other messages. An app can't start that automation by itself, so the test waits for a real text from someone you chose.")
            }

            Section(amika: "Her Rules") {
                Toggle("Quiet Hours", isOn: binding(\.quietHours.enabled))
                if settings.quietHours.enabled {
                    Text("No sends from \(settings.quietHours.start.text) to \(settings.quietHours.end.text). What comes in then waits for you.")
                        .font(.footnote)
                }
                Toggle("Sign Her Messages", isOn: binding(\.signature))
                Text("By herself she answers only greetings, small talk and good news, about \(Int(HerMessages.waitForMore)) seconds after they write, so a second text can still stop her. Questions wait for you with her draft, and while anything from someone waits, she sends them nothing alone. What she can't place, or what worries her, comes to you with no draft. She never answers a group chat. She also asks you about money, codes and passwords, addresses and places, new times or plans, legal or medical questions, anything tense, anyone asking if they're talking to an AI, and anything she isn't sure of. At most \(HerMessages.maxPerHour) replies to one person an hour.")
                    .font(.footnote)
            }
        }
        .navigationTitle("Reply for Me")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { messages.syncPause() }  // step 4: a pause from Control Center shows here
        .amikaScreenBackground()
        .sheet(item: $editing, onDismiss: {
            guard let send = pendingSend else { return }
            pendingSend = nil
            Task { sendLine = await messages.send(send.held, text: send.text).line }
        }) { held in
            HeldEditSheet(held: held, pendingSend: $pendingSend)
        }
    }
}

struct PendingSend {
    let held: HerMessages.Held
    let text: String
}

private struct ContactRow: View {
    let contact: HerMessages.Contact

    var body: some View {
        NavigationLink {
            HerPersonScreen(contactId: contact.id)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(contact.name).font(.body)
                Text(summary).font(.footnote)
                if contact.flagged || contact.unlooked != nil {
                    Text(HerMessages.waitsForLook(contact))
                        .font(.footnote)
                } else if PhoneHerMessages.shared.state.waits(on: contact.id) {
                    Text(HerMessages.answerFirst).font(.footnote)
                }
            }
        }
        .accessibilityIdentifier("herMessages.person.\(contact.name)")
    }

    private var summary: String {
        let mode = contact.mode == .autoSend ? "Sends for you" : "Asks you first"
        guard let until = contact.until else { return mode }
        return until > Date() ? mode + ", until \(HerMessages.said(until, now: Date(), calendar: .current))" : "Not answering now"
    }
}

private struct HeldRow: View {
    let held: HerMessages.Held
    let edit: () -> Void
    @Binding var sendLine: String?
    private var messages: PhoneHerMessages { PhoneHerMessages.shared }
    private var asksWho: Bool { held.reasons.contains(.whichPerson) }
    private var old: Bool { held.tooOld(at: Date()) }
    /// It may be someone who needs them, or who is at the door: a call is offered (not for a group chat, where no one is known as its writer).
    private var careful: Bool { held.inGroup != true && (HerMessages.reachesAtOnce(held) || held.reasons.contains(.unclear) || held.reasons.contains(.arrived)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // someone who may not be them is shown as their phone names them, never as the person's contact
            Text("\(asksWho ? HerMessages.shown(held.sender ?? "Someone", 60) : HerMessages.writer(held)): \(HerMessages.shown(held.incoming, 2000))")
                .font(.body)
            if old { Text(HerMessages.tooOldLine).font(.callout) } else if let draft = held.draft { Text("Her draft: \(draft)").font(.callout) }
            Text("Held: " + held.reasons.map(HerMessages.why).joined(separator: ", ")).font(.footnote)
            if asksWho {
                Button("This Is \(held.contactName)") { messages.confirmSender(held) }
                    .buttonStyle(.borderless)
                    .accessibilityHint("Reply for Me answers this sender as \(held.contactName) from now on")
            }
            HStack {
                if careful {
                    Button("Call") { Task { sendLine = await messages.call(held).line } }
                        .buttonStyle(.borderless)
                }
                if let draft = held.draft, !old {
                    Button("Send") { Task { sendLine = await messages.send(held, text: draft).line } }
                        .buttonStyle(.borderless)
                }
                Button(old ? "Write" : held.draft == nil ? "Answer" : "Edit", action: edit).buttonStyle(.borderless)
                Spacer()
                Button("Dismiss") { messages.dismiss(held) }.buttonStyle(.borderless)
            }
        }
    }
}

private struct HeldEditSheet: View {
    let held: HerMessages.Held
    @Binding var pendingSend: PendingSend?
    @State private var text = ""
    @Environment(\.dismiss) private var close

    var body: some View {
        NavigationStack {
            Form {
                Section(amika: "\(HerMessages.writer(held)) wrote") { Text(HerMessages.shown(held.incoming, HerMessages.maxKept)) }
                Section(amika: "Your reply") {
                    TextField("Reply", text: $text, axis: .vertical)
                        .accessibilityIdentifier("herMessages.editText")
                }
            }
            .navigationTitle("Reply to \(held.contactName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { close() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        pendingSend = PendingSend(held: held, text: text)
                        close()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { text = held.tooOld(at: Date()) ? "" : held.draft ?? "" }
        }
    }
}

/// Step 2: one person she answers: the person's standing orders for them and her thread with them.
struct HerPersonScreen: View {
    let contactId: String
    private var messages: PhoneHerMessages { PhoneHerMessages.shared }
    @State private var newOrder = ""
    @State private var orderLine: String?
    @State private var adding = false
    @Environment(\.dismiss) private var close

    private var contact: HerMessages.Contact? { messages.state.settings.contacts.first { $0.id == contactId } }
    private var thread: HerMessages.Conversation { messages.state.threads[contactId] ?? HerMessages.Conversation() }

    var body: some View {
        Form {
            if let contact {
                Section {
                    Picker("When she replies", selection: Binding(
                        get: { contact.mode },
                        set: { mode in messages.update { s in
                            if let i = s.settings.contacts.firstIndex(where: { $0.id == contact.id }) { s.settings.contacts[i].mode = mode }
                        } })) {
                        Text("Send for Me").tag(HerMessages.Mode.autoSend)
                        Text("Ask Me First").tag(HerMessages.Mode.askFirst)
                    }
                    Toggle("Only Texts Me One to One", isOn: Binding(get: { contact.onePerson == true },
                                                                    set: { messages.confirmOnePerson(contact.id, $0) }))
                        .accessibilityIdentifier("herMessages.onePersonToggle")
                    if contact.onePerson != true {
                        Text("She can't tell a group chat from a text to you alone, so she asks you before each reply. Turn this on if \(contact.name) never writes to you in a group chat.")
                            .font(.footnote)
                    }
                    if contact.flagged || contact.unlooked != nil {
                        Text(HerMessages.waitsForLook(contact))
                            .font(.footnote)
                        Button("I've Checked on Them") { messages.update { $0.clearFlag(contact: contact.id) } }
                    } else if messages.state.held.contains(where: { $0.contactId == contact.id }) {
                        Text(HerMessages.answerFirst).font(.footnote)
                        Button("I've Answered Them") { messages.answered(contact) }
                            .accessibilityHint("Clears every reply held for \(contact.name), so she can answer them again")
                    }
                    if let until = contact.until, until <= Date() {
                        Button("Answer Them Again") { _ = messages.take(.answer(name: contact.name, until: nil)) }
                    }
                }
                orders(contact)
                lines(contact)
                Section {
                    Button("Forget \(contact.name)", role: .destructive) {
                        messages.forget(contact)
                        close()
                    }
                    .accessibilityIdentifier("herMessages.forgetPerson")
                } footer: {
                    Text("Removes them, her thread with them and your orders for them from this iPhone.")
                }
            } else {
                Text("She no longer answers them.")
            }
        }
        .navigationTitle(contact?.name ?? "Reply for Me")
        .navigationBarTitleDisplayMode(.inline)
        .amikaScreenBackground()
    }

    private func orders(_ contact: HerMessages.Contact) -> some View {
        let first = contact.name.split(separator: " ").first.map(String.init) ?? contact.name
        return Section {
            let now = Date()
            let standing = thread.orders(at: now)
            if standing.isEmpty {
                Text("No orders yet.").font(.footnote)
            }
            ForEach(standing) { order in
                VStack(alignment: .leading, spacing: 2) {
                    Text(order.text)
                    if let until = order.until {
                        Text("Until \(HerMessages.said(until, now: now, calendar: .current))").font(.footnote)
                    }
                }
                .swipeActions {
                    Button("Remove", role: .destructive) { messages.removeOrder(order, contact: contact) }
                }
            }
            HStack {
                TextField("What she should do for \(first)", text: $newOrder)
                    .accessibilityIdentifier("herMessages.newOrder")
                Button("Add") {
                    let words = newOrder
                    adding = true
                    Task {
                        let kept = await messages.addOrder(words, contact: contact)
                        adding = false
                        if kept { newOrder = "" }
                        orderLine = kept ? nil : "I didn't keep that."
                    }
                }
                .disabled(adding || newOrder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("herMessages.addOrder")
            }
            if let orderLine { Text(orderLine).font(.footnote) }
        } header: {
            Text("Your Orders").foregroundStyle(.amikaText)
        } footer: {
            Text("You can also tell her: \"tell \(first) I'm busy until 5\", \"be warm with \(first)\", \"forget my orders for \(first)\". She still holds money, codes, places, new plans and anything worrying for you.")
        }
    }

    private func lines(_ contact: HerMessages.Contact) -> some View {
        Section {
            if thread.lines.isEmpty {
                Text("Nothing yet. Messages from them that reach her show here.").font(.footnote)
            }
            ForEach(thread.lines.reversed()) { line in
                VStack(alignment: .leading, spacing: 2) {
                    Text((line.from == .her ? "She sent" : contact.name) + " · " + line.at.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                    Text(line.text)
                    if line.keptFromDrafts { Text("She didn't answer this one or use it in her replies.").font(.footnote) }
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Her Thread").foregroundStyle(.amikaText)
        } footer: {
            Text("Only what arrived after setup, on this iPhone only.")
        }
    }
}
