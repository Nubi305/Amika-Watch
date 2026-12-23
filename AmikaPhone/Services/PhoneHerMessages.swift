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
// Step 3 (and the steal sweep's #7, #23): she sends what the person tells her to, through their Amika Send shortcut. No
// app sends a text by itself on iOS: the app opens Shortcuts' run link for the shortcut (HerMessages.runLink), the
// shortcut asks her Next Message to Send intent for the message (one at a time, never twice) and sends it, and Shortcuts
// comes back with amika://her-sent/<id>. A timed send is a notification at its time: a tap opens the app, which runs it.
// A held reply is approved as it is from its notification (Send: the app opens to run the shortcut) or from the
// shortcut itself, which asks the person in Shortcuts first (requestConfirmation) and never offers one held because the
// message worried her (HerMessages.offerable).
//
// NOT MEASURED (a real iPhone only): whether Shortcuts' Send Message takes a number given as text as its recipient,
// whether the run link's x-success comes back after Send Message, and whether a timed send could run with the iPhone
// locked (here it waits for the person's tap).
//
// NOT MEASURED (a real iPhone only): whether Shortcuts' message automation runs this intent with the phone locked, what
// its Sender gives as text (the contact's name, or the number), how long the automation waits for her reply, and the
// on-device model's time and memory inside an intent run in the background.
import AmikaCore
import Foundation
import UIKit
import UserNotifications

@MainActor @Observable
final class PhoneHerMessages {
    static let shared = PhoneHerMessages()

    /// Her state and the count of Delete Alls (HerMessages.Kept): what was read or drafted before one is not written after.
    private var kept: HerMessages.Kept
    var state: HerMessages.State { kept.state }
    /// The same text delivered twice within seconds is one text (memory only).
    private var arrivals = HerMessages.Arrivals()
    /// A tap on one of her notifications: Settings opens on the setup screen, where held replies wait.
    var showSetup = false
    /// Messages are read one at a time, in the order they came (two at once would each keep a ledger without the other).
    private var last: Task<Pending, Never>?
    /// The newest text of each contact she answers: a reply still in its wait goes only when nothing came after its text.
    private var newest: [String: UUID] = [:]

    /// What reading one message came to: nothing to send, or a reply that starts its short wait (HerMessagesWait).
    private enum Pending: Sendable {
        case done
        case waits(HerMessages.Parked, HerMessages.Decision)
    }

    private init() { kept = HerMessages.Kept(Self.load()) }

    private static func load() -> HerMessages.State {
        guard let data = PhonePrivateFiles.file(PrivateFiles.herMessages).read(),
              let state = try? JSONDecoder().decode(HerMessages.State.self, from: data) else { return HerMessages.State() }
        return state
    }

    private func save() {
        PhonePrivateFiles.write(PrivateFiles.herMessages, try? JSONEncoder().encode(state))
        shareChanges()
    }

    // MARK: - Step 4: one tap pauses everything; the She sent log on the Watch

    /// What the control and the Watch were last given: the pause, on or off, and the log's newest line.
    private var sharedKey: String?

    /// After each save: the App Group's pause flag in step with her settings (the control shows it) and, when the pause
    /// or the log changed, the Watch's list.
    private func shareChanges() {
        let now = "\(state.settings.paused)|\(state.settings.enabled || state.settings.sendsForMe)|"
            + "\(state.sentLog.last?.id ?? "")|\(state.sentLog.count)"
        guard now != sharedKey else { return }
        sharedKey = now
        HerPauseFlag.set(state.settings.paused)
        pushToWatch()
    }

    /// The control's choice (it may have run outside the app), taken before she answers, sends or hands one out.
    func syncPause() {
        guard let flag = HerPauseFlag.stored(), flag != state.settings.paused else { return }
        update { _ = $0.takePause(flag) }
    }

    /// Settings' switch and the Watch's button: one tap, everything (answering, sending, the shortcut's next message).
    func setPaused(_ paused: Bool) {
        update { _ = $0.takePause(paused) }
    }

    /// The Watch's messages (PhoneModel.handle).
    func handleWatch(_ message: HerSentMessage) {
        switch message {
        case .request:
            syncPause()
            pushToWatch()
        case .pause(_, _, let paused):
            setPaused(paused)
        case .push:
            break
        }
    }

    private func pushToWatch() {
        PhoneConnectivityManager.shared.send(.herSent(HerSentMessage.push(state, now: Date())))
    }

    /// The setup screen's changes: saved at once.
    func update(_ change: (inout HerMessages.State) -> Void) {
        kept.change(change)
        save()
    }

    /// A change that began `since` (kept.wipes then), before an await: false when Delete All came between, and nothing of it
    /// is kept, sent or shown.
    @discardableResult
    private func update(since: Int, _ change: (inout HerMessages.State) -> Void) -> Bool {
        guard !PhoneIntentDoor.deleting, kept.change(since: since, change) else { return false }
        save()
        return true
    }

    /// Reply for Me: her reply to `message` from `sender`, or empty (she holds it, ignores it, or alerts the person). A reply
    /// waits a little first (`HerMessages.waitForMore` from when the text came): a second text stops it, and is read with it.
    /// `recipients`: how many people the message went to, when the automation gives it (a group chat is never answered).
    func reply(to message: String, from sender: String, recipients: Int? = nil) async -> String {
        let came = Date(), token = UUID(), since = kept.wipes
        guard !PhoneIntentDoor.deleting else { return "" }
        // delivered twice: the first is being read, and the second must not stop its reply
        guard arrivals.isNew(message, from: sender, at: came) else { return "" }
        let contact = state.settings.contact(for: sender)?.id
        if let contact { newest[contact] = token }
        let previous = last
        let task = Task { @MainActor in
            _ = await previous?.value
            return await self.handle(message, sender, recipients, came: came, since: since)
        }
        last = task
        guard case .waits(let item, let decision) = await task.value else { return "" }
        // the next message is read while this one waits
        var cutOff = false
        do {
            try await Task.sleep(for: .seconds(max(0, HerMessages.waitForMore - Date().timeIntervalSince(came))))
        } catch { cutOff = true }  // the automation was stopped: nothing is sent, the person is asked
        guard !PhoneIntentDoor.deleting, kept.wipes == since else { return "" }
        // a later text of theirs is about to be read, and takes this one with it
        if let contact, newest[contact] != token, state.parked.contains(where: { $0.id == item.id }) { return "" }
        syncPause()
        var ended = HerMessages.Waited.nothing
        guard update(since: since, { ended = $0.finish(item, decision, now: Date(), cutOff: cutOff) }) else { return "" }
        switch ended {
        case .nothing: return ""
        case .send(let text): return text
        case .hold(let held):
            await tell(held, since: since)
            return ""
        }
    }

    private func handle(_ message: String, _ sender: String, _ recipients: Int?, came: Date, since: Int) async -> Pending {
        guard !PhoneIntentDoor.deleting, kept.wipes == since else { return .done }
        syncPause()  // step 4: the Control Center control's pause, taken first
        await recoverCutOff()
        guard !PhoneIntentDoor.deleting, kept.wipes == since else { return .done }
        let name = PhoneIntentDoor.model?.persona.userName
        // step 2: her thread with them and the person's standing orders go into her draft (HerMessages.ask)
        let contact = state.settings.contact(for: sender)?.id
        let thread = contact.flatMap { state.threads[$0] } ?? HerMessages.Conversation()
        let busy = contact == nil ? nil : await Self.busy(now: came)
        guard !PhoneIntentDoor.deleting, kept.wipes == since else { return .done }
        // their text before this one, whose reply had not gone yet: both are one now
        var before: String?
        if let contact { update { before = $0.takeParked(contact: contact) } }
        let decision = await HerMessages.decide(
            incoming: message, sender: sender, now: came, calendar: .current, settings: state.settings, ledger: state.ledger,
            thread: thread, personName: name, busy: busy, before: before,
            waiting: contact.map { state.waits(on: $0) } ?? false,
            waited: contact.map { state.waited(contact: $0, sender: sender) } ?? [], recipients: recipients, screen: Self.screen,
            draft: Self.drafter(mind: PhoneHerMind.shared.textDrafter(
                inFront: UIApplication.shared.applicationState == .active)))
        // Delete All while she read it, still running or already over: nothing of it is kept, sent or shown (`since`).
        if case .send = decision.outcome {
            var item: HerMessages.Parked?
            update(since: since) { item = $0.park(decision, sender: sender) }
            return item.map { .waits($0, decision) } ?? .done
        }
        let shown = Set(state.held.map(\.id))
        guard update(since: since, { $0.apply(decision) }) else { return .done }
        // what was read into the new held text is no longer shown by itself
        let gone = shown.subtracting(state.held.map(\.id)).map(HerMessages.heldId)
        if !gone.isEmpty { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: gone) }
        switch decision.outcome {
        case .alert(let id, let contactName, let incoming):
            await notify(id: HerMessages.alertId(id), title: HerMessages.alertTitle(contactName),
                         body: HerMessages.alertBody(contactName, incoming: incoming), level: .timeSensitive, since: since)
        case .hold(let held):
            // as it was kept: a contact forgotten meanwhile has none, and a draft may be too old already
            if let item = state.held.first(where: { $0.id == held.id }) { await tell(item, since: since) }
        case .send, .ignored:
            break
        }
        return .done
    }

    /// The person is asked about a reply she holds. A worried message, or one the screen could not read in time, reaches
    /// them at once (crisis-audit r9); quiet hours are shown without a sound. A draft she may offer as it is gets Send on
    /// the notification (#23).
    private func tell(_ held: HerMessages.Held, since: Int) async {
        let level: UNNotificationInterruptionLevel = switch HerMessages.level(held) {
        case .atOnce: .timeSensitive
        case .normal: .active
        case .quiet: .passive
        }
        let offered = HerMessages.offerable(held, now: Date())
        await notify(id: HerMessages.heldId(held.id), title: HerMessages.holdTitle(held), body: HerMessages.holdBody(held),
                     level: level, category: offered ? HerMessages.heldCategory : HerMessages.notificationCategory,
                     item: offered ? held.id : nil, since: since)
    }

    /// Replies whose wait the app did not live through: the person is asked about them.
    private func recoverCutOff() async {
        guard !state.parked.isEmpty else { return }
        var cut: [HerMessages.Held] = []
        update { cut = $0.recoverParked(now: Date()) }
        let since = kept.wipes, late = cut
        guard !late.isEmpty else { return }
        // one bound for all of them: a new text, maybe a crisis, is read right after
        await HerMessages.tell { @Sendable in
            for held in late { await self.tell(held, since: since) }
        }
    }

    /// The person answered them: nothing of theirs waits any more.
    func answered(_ contact: HerMessages.Contact) {
        let ids = state.held.filter { $0.contactId == contact.id }.map { HerMessages.heldId($0.id) }
        update { $0.answered(contact: contact.id) }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }

    // MARK: - The screen and her drafter

    /// The bundled crisis screen (its model, and the phrases), on the text alone: nothing of a contact's message is
    /// paired with the person's own turns (CrisisScreen.flags keeps nothing). Off the main thread: the first reading
    /// may load the model file. Without the model's own reading she sends nothing (crisis-audit r10 B).
    nonisolated static let screen: HerMessages.Screen = HerMessages.screen(by: PhoneCrisisScreen.shared)

    /// Step 5: when the person is busy today and tomorrow, as times only (HerMessages.busy), only when they turned
    /// Calendar on in Settings and allowed it; nil otherwise. Read from EventKit on this iPhone; it never leaves it.
    /// Off the main thread and at most 2 s: their text is read for a crisis right after, and without an answer she drafts
    /// as if she didn't know.
    private static func busy(now: Date) async -> [String]? {
        guard PhoneIntentDoor.model?.settings.calendarContext ?? PhoneModel.loadSettings().calendarContext else { return nil }
        let source = EventKitCalendarSource()
        guard source.access == .granted,
              let end = Calendar.current.date(byAdding: .day, value: 2, to: Calendar.current.startOfDay(for: now)),
              let events = await Deadline.value(within: 2, { await source.read(from: now.addingTimeInterval(-86_400), to: end) }) else { return nil }
        return HerMessages.busy(events, now: now, calendar: .current)
    }

    /// Step 5: her mind first (when it is made; in the background only when her model is already loaded), then Apple's
    /// on-device model; nil from both, and she holds and asks (HerMessages.drafting). Never a canned reply.
    nonisolated static func drafter(mind: HerMessagesMindDraft?) -> HerMessages.Drafter {
        let mindDrafter: HerMessages.Drafter? = mind.map { mind in
            { @Sendable _, ask in await mind.draft(ask) }
        }
        return HerMessages.drafting(mind: mindDrafter,
                                    onDevice: { @Sendable _, ask in await Self.draft(ask) })
    }

    /// Her draft from the on-device model (LiteAmika.draftText), or nil (not available, refused, failed): she then
    /// holds and asks. `ask`: HerMessages.ask (the rules apart from the contact's own words).
    nonisolated static func draft(_ ask: HerMessages.Ask) async -> String? {
        await LiteAmika.draftText(instructions: ask.rules, prompt: ask.message)
    }

    // MARK: - The person's notifications

    private func notify(id: String, title: String, body: String, level: UNNotificationInterruptionLevel,
                        category: String = HerMessages.notificationCategory, item: String? = nil, at date: Date? = nil, since: Int? = nil) async {
        let since = since ?? kept.wipes
        await HerMessages.tell { @Sendable in
            await self.post(id: id, title: title, body: body, level: level, category: category, item: item, at: date, since: since)
        }
    }

    /// Only from `notify`: iOS's question may wait for the person's tap with no end.
    private func post(id: String, title: String, body: String, level: UNNotificationInterruptionLevel,
                      category: String, item: String?, at date: Date?, since: Int) async {
        guard await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return }
        // Delete All took every notification away: none of what came before it is shown after
        guard !PhoneIntentDoor.deleting, kept.wipes == since else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = category
        content.threadIdentifier = HerMessages.notificationCategory
        content.interruptionLevel = level
        content.sound = level == .passive ? nil : .default
        var info: [String: String] = [NotificationRouter.deepLinkKey: AmikaLink.settings.string]
        if let item { info[HerMessages.itemKey] = item }
        content.userInfo = info
        var trigger: UNNotificationTrigger?
        if let date, date.timeIntervalSinceNow > 1 {
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: date.timeIntervalSinceNow, repeats: false)
        }
        let center = UNUserNotificationCenter.current()
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // MARK: - What the setup screen does

    /// A held reply: the message sheet, prefilled with her draft, to them; the person taps Send there.
    func send(_ held: HerMessages.Held, text: String) async -> HandsErrandResult {
        // a draft that went stale while its row was on screen is not sent: a newer text came, or it is half a day old
        guard state.maySend(text, for: held, now: Date()) else { return .failed(HerMessages.tooOldLine) }
        // to the one who wrote (crisis-audit r9 MUST 6); an older held reply has no sender: the contact, as before
        let to = held.sender ?? state.settings.contacts.first { $0.id == held.contactId }.map { $0.handles.first ?? $0.name }
            ?? held.contactName
        let result = await PhoneCompose.result(ComposeOrder(kind: .message, to: to, body: text))
        if !result.failed {  // the sheet is up with her words; a failure keeps it held
            dismiss(held)
            update { $0.wrote(to: held.contactId, at: Date()) }
        }
        return result
    }

    /// The person's own message sheet to someone she answers ("text Sam …"): drafts to their earlier texts are old.
    func wrote(to name: String) {
        let known = HerMessages.contact(named: name, in: state.settings.contacts) ?? state.settings.contact(for: name)
        guard let known else { return }
        update { $0.wrote(to: known.id, at: Date()) }
    }

    /// Call them: iOS asks before it dials.
    func call(_ held: HerMessages.Held) async -> HandsErrandResult {
        await PhoneCompose.result(ComposeOrder(kind: .call, to: held.sender ?? held.contactName, body: nil))
    }

    /// The person says who wrote: the sender is this contact, answered as them from now on (HerMessages.State.confirm).
    func confirmSender(_ held: HerMessages.Held) {
        update { $0.confirm(sender: held.id) }
    }

    func dismiss(_ held: HerMessages.Held) {
        update { $0.dismiss(held: held.id) }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [HerMessages.heldId(held.id)])
    }

    /// The person said whether this contact only writes to them one to one.
    func confirmOnePerson(_ id: String, _ yes: Bool) {
        update { s in
            if let i = s.settings.contacts.firstIndex(where: { $0.id == id }) { s.settings.contacts[i].onePerson = yes ? true : nil }
        }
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
        let since = kept.wipes
        if await Self.screen(words) == .flagged {
            PhoneIntentDoor.model?.typedOrderReadsAsCrisis(words, screened: CareNotice(categories: [.selfHarm], sources: ["user"]))
            return false
        }
        update(since: since) { $0.addOrder(words, contact: contact.id, now: Date(), calendar: .current) }
        return true
    }

    func removeOrder(_ order: HerMessages.Order, contact: HerMessages.Contact) {
        update { $0.removeOrder(order.id, contact: contact.id) }
    }

    // MARK: - She sends (step 3, #7, #23)

    /// The line she said last about a send ("Sent to Sam: …"), for the Reply for Me screen.
    private(set) var sendLine: String?
    /// The message the app gave the shortcut it just ran: the intent hands it over, and Shortcuts' word back names it.
    private var inFlight: String?
    private var probe: String?
    private var activeObserver: NSObjectProtocol?

    /// At launch: what waits to be sent goes when the app comes in front (a timed send's tap, the app opened).
    func start() {
        guard activeObserver == nil else { return }
        shareChanges()  // the control shows her pause from the first launch of this build
        HerMessagesBackgroundProbe.start()  // step 5: only with its launch argument (HerMessagesUITests)
        activeObserver = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil,
                                                                queue: .main) { @Sendable _ in
            Task { @MainActor in await PhoneHerMessages.shared.appActive() }
        }
    }

    func appActive() async {
        guard !PhoneIntentDoor.deleting else { return }
        syncPause()
        await recoverCutOff()
        var missed: [HerMessages.Outgoing] = []
        var went: [HerMessages.Outgoing] = []
        update {
            went = $0.settleGiven(now: Date(), olderThan: HerMessages.wordBackWithin)
            missed = $0.dropMissed(now: Date())
        }
        for item in went { loggedSent(item) }
        for item in missed {
            await notify(id: HerMessages.dueId(item.id), title: "Not sent", body: HerMessages.missedLine(item), level: .active)
        }
        if state.hasDue(now: Date()) { runShortcut() }
    }

    /// Their order to send a text, when She Sends for Me is on; nil otherwise (the message sheet takes it, as before).
    func sendOrder(_ text: String) -> HerMessages.SendOrder? {
        guard state.settings.sendsForMe else { return nil }
        return HerMessages.sendOrder(text, now: Date(), calendar: .current)
    }

    /// Books their order: who it goes to (a person she answers, or their contact's number), then now (the shortcut
    /// runs) or at its time (a notification then). Her line for the turn.
    func queueSend(_ order: HerMessages.SendOrder) async -> String {
        syncPause()
        guard !state.settings.paused else { return HerMessages.pausedLine }
        let now = Date(), since = kept.wipes
        var name = order.to
        var to: String
        var contactId: String?
        if let chosen = HerMessages.contact(named: order.to, in: state.settings.contacts),
           let handle = chosen.handles.first(where: { HandsCompose.number($0) != nil }) {
            (name, to, contactId) = (chosen.name, handle, chosen.id)
        } else {
            let match: HandsCompose.Match?
            do { match = try await PhoneCompose.lookUp(order.to) } catch { return HandsCompose.contactsSlow }
            switch match {
            case .number(let n)?: to = n
            // the name as they said it: her line is filed in her history, and carries no name from their contacts
            case .one(_, let number)?: to = number
            case .several?: return HandsCompose.several(order.to)
            case .none?: return HandsCompose.notFound(order.to)
            case nil: return HandsCompose.contactsDenied
            }
            contactId = HerMessages.contact(named: order.to, in: state.settings.contacts)?.id
        }
        let item = HerMessages.Outgoing(kind: order.due == nil ? .ordered : .timed, contactId: contactId, name: name, to: to,
                                        text: order.text, due: order.due ?? now, made: now)
        guard update(since: since, { $0.queue(item) }) else { return "" }
        if let due = order.due, due > now.addingTimeInterval(60) {
            await notify(id: HerMessages.dueId(item.id), title: HerMessages.dueTitle(item), body: HerMessages.dueBody(item),
                         level: .timeSensitive, category: HerMessages.dueCategory, item: item.id, at: due, since: since)
        } else {
            runShortcut()
        }
        return HerMessages.queuedLine(item, now: now, calendar: .current)
    }

    /// Runs the Amika Send shortcut for the next message due, when the app is in front (iOS opens Shortcuts only then).
    /// Otherwise it waits, and goes the next time the app comes in front.
    func runShortcut() {
        guard UIApplication.shared.applicationState == .active, !PhoneIntentDoor.deleting else { return }
        var next: HerMessages.Outgoing?
        update { next = $0.handNext(now: Date()) }
        guard let next, let link = HerMessages.runLink(for: next) else { return }
        inFlight = next.id
        let id = next.id
        Task { @MainActor in
            if await !UIApplication.shared.open(link) { PhoneHerMessages.shared.shortcutSaid(id: id, sent: false) }
        }
    }

    /// Try It: the shortcut runs with nothing to send, and she says whether it came back.
    func tryShortcut() {
        let id = UUID().uuidString
        probe = id
        var c = URLComponents(string: "shortcuts://x-callback-url/run-shortcut")
        c?.queryItems = [URLQueryItem(name: "name", value: HerMessages.sendShortcutName),
                         URLQueryItem(name: "x-success", value: "\(AmikaLink.scheme)://\(HerMessages.sentHost)/\(id)"),
                         URLQueryItem(name: "x-error", value: "\(AmikaLink.scheme)://\(HerMessages.notSentHost)/\(id)"),
                         URLQueryItem(name: "x-cancel", value: "\(AmikaLink.scheme)://\(HerMessages.notSentHost)/\(id)")]
        guard let link = c?.url else { return }
        Task { @MainActor in
            if await !UIApplication.shared.open(link) { PhoneHerMessages.shared.sendLine = "Shortcuts didn't open." }
        }
    }

    /// Shortcuts' word back (amika://her-sent/<id>, amika://her-not-sent/<id>): true when the link was one of these.
    func shortcutSaid(_ url: URL) -> Bool {
        guard let back = HerMessages.callback(url) else { return false }
        shortcutSaid(id: back.id, sent: back.sent)
        return true
    }

    private func shortcutSaid(id: String, sent: Bool) {
        if id == probe {
            probe = nil
            sendLine = sent ? "Your \(HerMessages.sendShortcutName) shortcut ran. She's ready to send for you."
                : "Your \(HerMessages.sendShortcutName) shortcut didn't run. Check its name and steps in Shortcuts."
            return
        }
        if inFlight == id { inFlight = nil }
        var item: HerMessages.Outgoing?
        update { item = sent ? $0.sent(id, now: Date()) : $0.notSent(id) }
        guard let item else { return }
        let line = sent ? HerMessages.sentLine(item) : HerMessages.notSentLine(item)
        sendLine = line
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [HerMessages.dueId(item.id)])
        Task { await notify(id: HerMessages.dueId(item.id), title: sent ? "Sent" : "Not sent", body: line, level: .passive) }
        if sent, state.hasDue(now: Date()) { runShortcut() }
    }

    /// The Next Message to Send intent: the message the app just gave the shortcut, or (the shortcut run on its own)
    /// the next one due; "" when none.
    func handOut() -> String {
        guard !PhoneIntentDoor.deleting else { return "" }
        syncPause()
        // review-65 MUST 7: a text is given to one run only; one an earlier run took with no word back went with it,
        // and is logged in She sent here
        var given: (next: HerMessages.Outgoing?, went: [HerMessages.Outgoing]) = (nil, [])
        update { given = $0.giveToShortcut(now: Date()) }
        for item in given.went { loggedSent(item) }
        guard let next = given.next else { return "" }
        inFlight = next.id
        return HerMessages.payload(next)
    }

    /// A text the shortcut took and never spoke of again: She sent has it as not confirmed, and she says so quietly.
    private func loggedSent(_ item: HerMessages.Outgoing) {
        if inFlight == item.id { inFlight = nil }
        let line = HerMessages.handedLine(item)
        sendLine = line
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [HerMessages.dueId(item.id)])
        Task { await notify(id: HerMessages.dueId(item.id), title: HerMessages.handedTitle, body: line, level: .passive) }
    }

    /// The newest held reply she may offer as it is (#23), for the shortcut to ask the person about.
    func offerableHeld() -> HerMessages.Held? {
        syncPause()
        guard !state.settings.paused else { return nil }
        let now = Date()
        return state.held.last { HerMessages.offerable($0, now: now) }
    }

    /// The person said yes in Shortcuts: the held reply, bound to its person and its words (#7), handed to the shortcut.
    func approveForShortcut(_ heldId: String) -> String {
        guard !PhoneIntentDoor.deleting, !state.settings.paused else { return "" }
        var item: HerMessages.Outgoing?
        update { s in
            guard let approved = s.approve(held: heldId, now: Date()) else { return }
            if let i = s.outbox.firstIndex(where: { $0.id == approved.id }) { (s.outbox[i].handed, s.outbox[i].given) = (Date(), Date()) }
            item = s.outbox.first { $0.id == approved.id }
        }
        guard let item else { return "" }
        inFlight = item.id
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [HerMessages.heldId(heldId)])
        return HerMessages.payload(item)
    }

    /// Send on a held reply's notification (#23): approved as it is, then the shortcut runs (the app is in front).
    func approveAndSend(_ heldId: String) {
        guard state.settings.sendsForMe else { showSetup = true; return }
        var approved: HerMessages.Outgoing?
        update { approved = $0.approve(held: heldId, now: Date()) }
        guard approved != nil else {
            // too old by now (a newer text, half a day, or they wrote themself): the screen shows it, to write a new one
            if state.held.first(where: { $0.id == heldId })?.tooOld(at: Date()) == true { sendLine = HerMessages.tooOldLine }
            showSetup = true
            return
        }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [HerMessages.heldId(heldId)])
        runShortcut()
    }

    func cancel(_ item: HerMessages.Outgoing) {
        update { $0.cancel(outgoing: item.id) }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [HerMessages.dueId(item.id)])
    }

    /// A notification's button: Send on a held reply or a due send, Dismiss on a held reply.
    func notificationAction(_ action: String, item: String?) {
        guard let item else { showSetup = true; return }
        switch action {
        case HerMessages.sendAction:
            if state.held.contains(where: { $0.id == item }) { approveAndSend(item) } else { runShortcut() }
        case HerMessages.sendDueAction:
            runShortcut()
        case HerMessages.dismissAction:
            if let held = state.held.first(where: { $0.id == item }) { dismiss(held) }
        default:
            if state.outbox.contains(where: { $0.id == item }) { runShortcut() } else { showSetup = true }
        }
    }

    /// Forget a person: they, her thread with them, their orders, what she holds of theirs and her ledger of them go.
    func forget(_ contact: HerMessages.Contact) {
        let ids = state.held.filter { $0.contactId == contact.id }.map { HerMessages.heldId($0.id) } + [HerMessages.alertId(contact.id)]
        update { $0.forget(contact: contact.id) }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// Delete All: everything in memory (the file goes with the private files, the notifications with all of them).
    func wipe() {
        kept.wipe()  // and what is being read or drafted now is refused when it is done
        arrivals = HerMessages.Arrivals()
        newest = [:]
        showSetup = false
        sendLine = nil
        inFlight = nil
        probe = nil
        sharedKey = nil
        HerPauseFlag.clear()  // step 4: the control's flag goes with her settings
        PhonePrivateFiles.file(PrivateFiles.herMessages).remove()
    }
}
