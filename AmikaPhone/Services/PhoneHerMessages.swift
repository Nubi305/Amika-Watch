// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// her-messages steps 1 and 2 (docs/briefs/her-messages.md): Reply for Me on the iPhone, her thread per person and the
// person's standing orders. The rules are AmikaCore's
// HerMessages (tested on Linux): who she answers, crisis first on the message and her draft, what she holds, the
// flood guard, quiet hours. This file gives them the bundled crisis screen, her drafter, the notifications and the file.
//
// Her drafter in step 1 is Apple's on-device model (Foundation Models: free, on the iPhone, no network; R-001). Step 5
// puts her own mind first. When no model can answer, she holds the message and asks the person: never a canned reply.
//
// Privacy (D-009): their contacts' messages stay on this iPhone: in her one file (Application Support/Private, out of
// backups, PrivateFiles.herMessages) and in the person's own notifications. Nothing is logged. Delete All removes the
// file (PhonePrivateFiles.deleteAll) and every notification, and `wipe()` forgets what is in memory.
//
// NOT MEASURED (a real iPhone only): whether Shortcuts' message automation runs this intent with the phone locked, what
// its Sender gives as text (the contact's name, or the number), how long the automation waits for her reply, and the
// on-device model's time and memory inside an intent run in the background.
import AmikaCore
import Foundation
import UserNotifications

@MainActor @Observable
final class PhoneHerMessages {
    static let shared = PhoneHerMessages()

    private(set) var state: HerMessages.State
    /// A tap on one of her notifications: Settings opens on the setup screen, where held replies wait.
    var showSetup = false
    /// Messages are read one at a time, in the order they came (two at once would each keep a ledger without the other).
    private var last: Task<String, Never>?

    private init() { state = Self.load() }

    private static func load() -> HerMessages.State {
        guard let data = PhonePrivateFiles.file(PrivateFiles.herMessages).read(),
              let state = try? JSONDecoder().decode(HerMessages.State.self, from: data) else { return HerMessages.State() }
        return state
    }

    private func save() {
        PhonePrivateFiles.write(PrivateFiles.herMessages, try? JSONEncoder().encode(state))
    }

    /// The setup screen's changes: saved at once.
    func update(_ change: (inout HerMessages.State) -> Void) {
        change(&state)
        save()
    }

    /// Reply for Me: her reply to `message` from `sender`, or empty (she holds it, ignores it, or alerts the person).
    func reply(to message: String, from sender: String) async -> String {
        let previous = last
        let task = Task { @MainActor in
            _ = await previous?.value
            return await self.handle(message, sender)
        }
        last = task
        return await task.value
    }

    private func handle(_ message: String, _ sender: String) async -> String {
        guard !PhoneIntentDoor.deleting else { return "" }
        let name = PhoneIntentDoor.model?.persona.userName
        let now = Date()
        // step 2: her thread with them and the person's standing orders go into her draft (HerMessages.prompt)
        let thread = state.settings.contact(for: sender).flatMap { state.threads[$0.id] } ?? HerMessages.Conversation()
        let decision = await HerMessages.decide(
            incoming: message, sender: sender, now: now, calendar: .current, settings: state.settings, ledger: state.ledger,
            thread: thread, personName: name, screen: Self.screen,
            draft: { @Sendable _, prompt in await Self.draft(prompt: prompt, personName: name) })
        // Delete All while she read it: nothing of it is kept or sent.
        guard !PhoneIntentDoor.deleting else { return "" }
        // The person paused, turned it off or forgot them while she drafted: nothing is sent.
        if case .send(let id, _) = decision.outcome, !stillSends(to: id, at: now) {
            state.apply(decision, sending: false)
            save()
            return ""
        }
        state.apply(decision)
        save()
        switch decision.outcome {
        case .alert(let id, let contactName, let incoming):
            await notify(id: HerMessages.alertId(id), title: HerMessages.alertTitle(contactName),
                         body: HerMessages.alertBody(contactName, incoming: incoming), level: .timeSensitive)
        case .hold(let held):
            // A worried message reaches them at once; quiet hours are shown without a sound.
            let level: UNNotificationInterruptionLevel = held.reasons.contains(.worried) ? .timeSensitive
                : held.reasons.contains(.quietHours) ? .passive : .active
            await notify(id: HerMessages.heldId(held.id), title: HerMessages.holdTitle(held), body: HerMessages.holdBody(held),
                         level: level)
        case .send, .ignored:
            break
        }
        return decision.outcome.reply
    }

    private func stillSends(to id: String, at now: Date) -> Bool {
        state.settings.enabled && !state.settings.paused
            && state.settings.contacts.contains { $0.id == id && !$0.flagged && $0.answered(at: now) }
    }

    // MARK: - The screen and her drafter

    /// The bundled crisis screen (its model, and the phrases), on the text alone: nothing of a contact's message is
    /// paired with the person's own turns (CrisisScreen.flags keeps nothing). Off the main thread: the first reading
    /// may load the model file.
    nonisolated static let screen: HerMessages.Screen = { text in
        let flagged = await Task.detached(priority: .userInitiated) { PhoneCrisisScreen.shared.flags(text) }.value
        return flagged ? CareNotice(categories: [.selfHarm], sources: ["user"]) : nil
    }

    /// Her draft from the on-device model (LiteAmika.draftText), or nil (not available, refused, failed): she then
    /// holds and asks. `prompt`: HerMessages.prompt (their standing orders, the recent thread, their message).
    nonisolated static func draft(prompt: String, personName: String?) async -> String? {
        await LiteAmika.draftText(instructions: HerMessages.instructions(personName: personName), prompt: prompt)
    }

    // MARK: - The person's notifications

    private func notify(id: String, title: String, body: String, level: UNNotificationInterruptionLevel) async {
        guard await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = HerMessages.notificationCategory
        content.threadIdentifier = HerMessages.notificationCategory
        content.interruptionLevel = level
        content.sound = level == .passive ? nil : .default
        content.userInfo = [NotificationRouter.deepLinkKey: AmikaLink.settings.string]
        let center = UNUserNotificationCenter.current()
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    // MARK: - What the setup screen does

    /// A held reply: the message sheet, prefilled with her draft, to them; the person taps Send there.
    func send(_ held: HerMessages.Held, text: String) async -> HandsErrandResult {
        let to = state.settings.contacts.first { $0.id == held.contactId }.map { $0.handles.first ?? $0.name } ?? held.contactName
        let result = await PhoneCompose.result(ComposeOrder(kind: .message, to: to, body: text))
        if !result.failed { dismiss(held) }  // the sheet is up with her words; a failure keeps it held
        return result
    }

    func dismiss(_ held: HerMessages.Held) {
        update { $0.dismiss(held: held.id) }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [HerMessages.heldId(held.id)])
    }

    // MARK: - The person's orders (step 2)

    /// An order the person said or typed to her about the people she answers ("tell Sam I'm busy until 5", "reply to
    /// Alex for me today"); nil when the words are not one (HerMessages.command). Read in her hands' turn after its
    /// crisis screen: PhoneHands.line.
    func command(_ text: String, now: Date = Date()) -> HerMessages.Command? {
        HerMessages.command(text, contacts: state.settings.contacts, now: now, calendar: .current)
    }

    /// Carries out the order and gives her line for it.
    func take(_ command: HerMessages.Command, now: Date = Date()) -> String {
        var line = ""
        update { line = $0.take(command, now: now, calendar: .current) }
        return line
    }

    /// The person typed an order on a person's screen. Their own words, read by the crisis screen first as every
    /// typed word of theirs is: false when it flagged (nothing kept; the screen shows where to get help).
    func addOrder(_ text: String, contact: HerMessages.Contact) async -> Bool {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return true }
        if let flagged = await Self.screen(words) {
            PhoneIntentDoor.model?.typedOrderReadsAsCrisis(words, screened: flagged)
            return false
        }
        guard !PhoneIntentDoor.deleting else { return true }
        update { $0.addOrder(words, contact: contact.id, now: Date(), calendar: .current) }
        return true
    }

    func removeOrder(_ order: HerMessages.Order, contact: HerMessages.Contact) {
        update { $0.removeOrder(order.id, contact: contact.id) }
    }

    /// Forget a person: they, her thread with them, their orders, what she holds of theirs and her ledger of them go.
    func forget(_ contact: HerMessages.Contact) {
        let ids = state.held.filter { $0.contactId == contact.id }.map { HerMessages.heldId($0.id) } + [HerMessages.alertId(contact.id)]
        update { $0.forget(contact: contact.id) }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// Delete All: everything in memory (the file goes with the private files, the notifications with all of them).
    func wipe() {
        state = HerMessages.State()
        showSetup = false
        PhonePrivateFiles.file(PrivateFiles.herMessages).remove()
    }
}
