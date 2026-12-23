// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import AVFoundation
import Observation
import Foundation
import UIKit
import UserNotifications
import AmikaCore

/// Every notification category the iPhone has, registered in ONE place (docs/V15_DESIGN.md section 9): two calls to
/// setNotificationCategories overwrite each other. The set is AmikaCore's NotificationCatalog (the hourly's and the
/// approvals' own definitions included), and every response goes through AmikaCore's NotificationRouter to the code
/// that already handles it: the hourly's Snooze / Mute (HourlyClipRenderer), approvals (SparksModel), replies
/// (PhoneModel.sendReply, POST /reply confirmed), Mark Done, a job's result, and the Watch's pending Look.
///
/// iPhone notifications are mirrored to the paired Watch when the iPhone is locked, with the same actions: Reply
/// (dictated or scribbled), Mark Done, Approve / Deny work there and on the Lock Screen without opening the app.
/// Approve is `.authenticationRequired`: iOS asks for Face ID or the passcode first.
@MainActor
final class AmikaNotifications: NSObject {
    static let shared = AmikaNotifications()
    private static let pendingLookKey = "amika.pendingLook"

    private weak var model: PhoneModel?
    private(set) var pendingLook: PendingLook?
    /// The Look notification the user tapped while the app was still coming to the front.
    private var tappedLookId: String?
    private let speech = AVSpeechSynthesizerBox()

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.pendingLookKey) {
            pendingLook = try? JSONDecoder().decode(PendingLook.self, from: data)
        }
    }

    /// At launch, before anything else touches the notification center: the delegate and the one set of categories.
    func attach(_ model: PhoneModel) {
        self.model = model
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories(Self.categories())
        // Test isolation: an isolated UI-test launch starts with no notification booked by an earlier launch (the
        // hourly and bedtime ones that launches without -AmikaUITest leave on the simulator).
        if UITestIsolation.clearsNotificationsAtLaunch(arguments: ProcessInfo.processInfo.arguments) {
            center.removeAllPendingNotificationRequests()
            center.removeAllDeliveredNotifications()
        }
    }

    static func categories() -> Set<UNNotificationCategory> {
        Set(NotificationCatalog.all.map { spec in
            // remind-me: her reminders' category names what iOS shows when Show Previews hides the body
            spec.hiddenPreviewsPlaceholder.map {
                UNNotificationCategory(identifier: spec.identifier, actions: spec.actions.map(action), intentIdentifiers: [],
                                       hiddenPreviewsBodyPlaceholder: $0, options: [])
            } ?? UNNotificationCategory(identifier: spec.identifier, actions: spec.actions.map(action), intentIdentifiers: [],
                                        options: [])
        })
    }

    private static func action(_ spec: NotificationActionSpec) -> UNNotificationAction {
        var options: UNNotificationActionOptions = []
        if spec.opensApp { options.insert(.foreground) }
        if spec.destructive { options.insert(.destructive) }
        if spec.authenticationRequired { options.insert(.authenticationRequired) }
        if let button = spec.textInputButton {
            return UNTextInputNotificationAction(identifier: spec.identifier, title: spec.title, options: options,
                                                 textInputButtonTitle: button, textInputPlaceholder: spec.textInputPlaceholder ?? "")
        }
        return UNNotificationAction(identifier: spec.identifier, title: spec.title, options: options)
    }

    // MARK: - Posting

    /// A fetched Bridge alert as a local notification (AlertsFetcher).
    func post(_ alert: BridgeAlert) async {
        let center = UNUserNotificationCenter.current()
        guard await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound, .badge]) else { return }
        let spec = AlertNotificationContent(alert)
        let content = UNMutableNotificationContent()
        content.title = spec.title
        content.body = spec.body
        content.categoryIdentifier = spec.categoryIdentifier
        content.threadIdentifier = spec.threadIdentifier
        content.userInfo = spec.userInfo
        content.sound = spec.playsSound ? .default : nil
        content.interruptionLevel = switch spec.interruption {
        case .passive: .passive
        case .active: .active
        case .timeSensitive: .timeSensitive  // shown as active without the paid-only entitlement (F-hourly-01)
        }
        try? await center.add(UNNotificationRequest(identifier: spec.identifier, content: content, trigger: nil))
    }

    /// crisis-late (the Fable audit, item 7): a late crisis flag on a turn Siri or Shortcuts took. The card is up in
    /// the app (AppNavigator.showCrisis); this brings them to it, with the card's fixed words and Amika's fixed line.
    func postLateCard() async {
        guard await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return }
        let content = UNMutableNotificationContent()
        content.title = CrisisCard.title
        content.body = LateFlag.lineNothingUndone
        content.sound = .default
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: LateFlag.notificationId,
                                                                                content: content, trigger: nil))
    }

    // MARK: - Look while the iPhone is locked (spec 4.7, 16.5)

    /// The Watch asked for a Look and this app is not in front: keep the request, post "Amika wants to look", and
    /// tell the Watch to show "Tap notification on phone to let Amika look" (its 10 s timeout keeps running).
    func requestLook(_ ask: LookAsk) async {
        let pending = PendingLook(id: ask.id, camera: ask.camera, requestedAt: Date().timeIntervalSince1970)
        pendingLook = pending
        if let data = try? JSONEncoder().encode(pending) { UserDefaults.standard.set(data, forKey: Self.pendingLookKey) }
        PhoneConnectivityManager.shared.send(.lookReply(LookAnswer(id: ask.id, description: PendingLook.watchHint,
                                                                   timestamp: Date().timeIntervalSince1970, photoTaken: false,
                                                                   error: PendingLook.awaitingTapError)))
        let center = UNUserNotificationCenter.current()
        guard await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return }
        let content = UNMutableNotificationContent()
        content.title = PendingLook.notificationTitle
        content.body = PendingLook.notificationBody
        content.categoryIdentifier = NotificationCatalog.look
        content.userInfo = ["look_id": ask.id]
        content.sound = .default
        content.interruptionLevel = .timeSensitive  // spec 4.7; active on a free Apple ID (paid-only entitlement)
        try? await center.add(UNNotificationRequest(identifier: pending.notificationIdentifier, content: content, trigger: nil))
    }

    /// After a tap on the Look notification: take the photo for that fresh pending Look and answer the Watch with
    /// the same id, so even a late answer lands on the Watch's Look screen. Review of v15-alerts (privacy): opening
    /// the app by hand never takes it; only the tap does (`tappedId` is required).
    func answerPendingLook(tappedId: String? = nil) async {
        guard let tappedId else { return }
        guard UIApplication.shared.applicationState == .active else {
            tappedLookId = tappedId  // the tap is still opening the app: answered when it is in front
            return
        }
        tappedLookId = nil
        guard let model, let look = PendingLook.take(pendingLook, tappedId: tappedId, now: Date().timeIntervalSince1970) else { return }
        clearPendingLook()
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [look.notificationIdentifier])
        model.soulTurnBegan()  // SOUL.md (the lead's review 4): a Look from the notification is a turn of theirs
        var answer = await model.lookNow(camera: look.side, source: .watchButton)
        answer.id = look.id
        PhoneConnectivityManager.shared.send(.lookReply(answer))
    }

    /// The app came to the front: answer the Look only if its notification was the way in.
    func answerTappedLook() async {
        guard let id = tappedLookId else { return }
        await answerPendingLook(tappedId: id)
    }

    private func clearPendingLook() {
        pendingLook = nil
        UserDefaults.standard.removeObject(forKey: Self.pendingLookKey)
    }

    // MARK: - Actions

    func handle(_ route: NotificationRoute) async {
        guard let model else { return }
        switch route {
        case .hourly(let action):
            await HourlyClipRenderer.shared.handle(action: action.rawValue)
        case .approval(let id, let choice):
            SparksModel.shared.attach(model)
            await SparksModel.shared.refresh()
            // Review of v15-alerts: a failed Approve / Deny says so, as a failed Reply does.
            guard let approval = SparksModel.shared.approvals.first(where: { $0.id == id }) else {
                await notifyFailure(choice == .approve ? "Not approved" : "Not denied",
                                    "Amika couldn't find that request. It may be answered already, or the Bridge is away.")
                return
            }
            let result = await SparksModel.shared.decide(approval, choice)
            if !result.ok && !result.alreadyHandled {
                await notifyFailure(choice == .approve ? "Not approved" : "Not denied",
                                    result.error.isEmpty ? "The Bridge didn't take it. Open Amika to try again." : result.error)
            }
        case .reply(let threadId, let source, let text):
            let item = DigestItem(id: threadId, senderName: "", senderEmail: "", subject: "", snippet: "", urgency: .needsReply,
                                  urgencyReason: "", receivedAt: "", source: source)
            let result = await model.sendReply(item, text: text)
            if result != "Sent" { await notifyFailure("Reply not sent", result) }
        case .markDone(let threadId, let source):
            do {  // review r2 N9: a failure is told, as Reply and Approve do
                let done = try await model.client().markDone(DoneRequest(threadId: threadId, source: source))
                if !done.success { await notifyFailure("Not marked done", "The Bridge didn't take it. Open Amika to try again.") }
            } catch {
                await notifyFailure("Not marked done", "The Bridge didn't take it. Open Amika to try again.")
            }
            await model.refreshDigest(force: true)
        case .hearJobResult(let server, let job):
            SparksModel.shared.attach(model)
            await SparksModel.shared.refresh()
            let found = SparksModel.shared.jobs.first { $0.server == server && $0.id == job }
            speech.speak(found.map { $0.result ?? $0.error ?? "\($0.server) is still working on it." } ?? "I couldn't find that job.")
        case .look(let id):
            await answerPendingLook(tappedId: id)
        case .leaveAnswered(let key, let answer):
            await PhoneLeaveTime.answered(key, answer)  // awake-2 step 5: "On my way" / "10 more minutes" (also from the Watch's mirror)
        case .habitDone(let habit):
            PhoneHabits.shared.done(habit)  // round 3: Done on a habit's check-in (the Lock Screen or the Watch's mirror)
        case .needsYou(let item, let answer):
            // Needs you: Done or Later (1 hour) from the reminder's notification, through the same store call.
            PhoneNeedsYou.shared.attach(model)
            await PhoneNeedsYou.shared.answer(item, answer)
        case .reminderOpened(let item):
            // remind-me: a tap on her reminder opens her with it in context: their next words may move it ("push it
            // to 8") or close it ("done") (PhoneHands.reminderOpened, RemindMeContext)
            PhoneNeedsYou.shared.attach(model)
            PhoneHands.shared.reminderOpened(item: item)
            PhoneReminderSaid.opened(item: item, model: model)  // awake-2 step 6 (D-27852): she opens on that line
            AppNavigator.shared.tab = .chat
        case .talk(let text):
            // speaks-first: the person's answer to her first word (the app is in front: `.foreground`): her line goes into Chat
            // and her history first, then their words as a turn; what they had typed in the composer stays.
            AppNavigator.shared.tab = .chat
            await SpeaksFirstPhone.reply(text, model: model)
        case .open(let link):
            AppNavigator.shared.open(link)  // the app is in front (`.foreground` actions and taps): select the tab
        case .ignore:
            break
        }
    }

    private func notifyFailure(_ title: String, _ body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "amika-action-\(UUID().uuidString)",
                                                                               content: content, trigger: nil))
    }

    /// Delete All (spec 16.8): the pending Look and the notifications this piece posted.
    func wipe() async {
        clearPendingLook()
        tappedLookId = nil
        let center = UNUserNotificationCenter.current()
        let ids = await center.deliveredNotifications().map(\.request.identifier).filter {
            $0.hasPrefix(AlertNotificationContent.identifierPrefix) || $0.hasPrefix(PendingLook.notificationIdentifierPrefix)
        }
        center.removeDeliveredNotifications(withIdentifiers: ids)
        AlertsFetcher.shared.wipe()
    }
}

extension AmikaNotifications: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let content = response.notification.request.content
        let info = content.userInfo.reduce(into: [String: String]()) { out, pair in
            if let key = pair.key as? String, let value = pair.value as? String { out[key] = value }
        }
        let route = NotificationRouter.route(category: content.categoryIdentifier, action: response.actionIdentifier,
                                             userInfo: info, text: (response as? UNTextInputNotificationResponse)?.userText)
        let done = NotificationCompletion(completionHandler)
        let herMessages = content.categoryIdentifier == HerMessages.notificationCategory
        // her-messages step 3 (#23): Send on a held reply or a due send, Dismiss on a held reply; a tap opens it
        let herSends = content.categoryIdentifier == HerMessages.heldCategory || content.categoryIdentifier == HerMessages.dueCategory
        let herItem = info[HerMessages.itemKey]
        let herAction = response.actionIdentifier
        Task { @MainActor in
            if herMessages { PhoneHerMessages.shared.showSetup = true }  // her-messages: the setup screen, where held replies wait
            if herSends { PhoneHerMessages.shared.notificationAction(herAction, item: herItem) }
            await AmikaNotifications.shared.handle(route)
            done.call()
        }
    }

    /// While the app is open: the hourly, Amika's alerts, bedtime, reminders, the 21:00 summary and her first words
    /// show and sound as when it is closed (AmikaCore ForegroundNotifications, tested); a Look request is not needed
    /// (the app is in front, so the photo was taken directly); others keep the old default (not shown).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let request = notification.request
        let shown = ForegroundNotifications.shows(identifier: request.identifier, category: request.content.categoryIdentifier,
                                                  thread: request.content.threadIdentifier)
        // Under a UI test: no banner over the app (UITestIsolation, AmikaCore).
        let presented = UITestIsolation.presentsInForeground(shown, arguments: ProcessInfo.processInfo.arguments)
        completionHandler(presented ? [.banner, .list, .sound] : [])
        // speaks-first: her line rang with the app open: it is said now (Chat, her history and memory).
        if request.identifier.hasPrefix(SpeaksFirstPlan.identifierPrefix) {
            Task { @MainActor in await AmikaNotifications.shared.herLineRang() }
        }
        // alive-phone step 3: her line or a reminder rang with the app open: she comes to the front and waves.
        let identifier = request.identifier, thread = request.content.threadIdentifier
        Task { @MainActor in
            PhoneAttention.rang(identifier: identifier, thread: thread)
            // awake-2 step 6 (D-27852): a reminder came due with the app open: she says it in Chat, aloud with her voice on
            let me = AmikaNotifications.shared
            PhoneReminderSaid.rang(identifier: identifier, model: me.model) { me.speech.speak($0) }
        }
    }

    /// speaks-first: her rung lines are filed (SpeaksFirstPhone.fileRung).
    func herLineRang() async {
        guard let model else { return }
        await SpeaksFirstPhone.fileRung(model: model)
    }
}

/// The delegate's completion handler, carried into the main-actor task that finishes the action.
private struct NotificationCompletion: @unchecked Sendable {
    // isolation: holds the framework's own completion handler as given, never a literal from @MainActor code
    let call: () -> Void
    init(_ call: @escaping () -> Void) { self.call = call }
}

/// Hear Result: the job's result read aloud with the system voice (the app is in front: `.foreground` action). Her
/// mouth moves with it and she nods (Shared/MouthSpeech.swift; mouth-everywhere).
@MainActor
final class AVSpeechSynthesizerBox {
    private let synthesizer = MouthSpeech()

    func speak(_ text: String) {
        synthesizer.speak(AVSpeechUtterance(string: text))
    }
}

/// Keep her memory's sheets, presented from the app's root (AppNavigator.memorySheet), not from a row of Settings'
/// list: there a sheet went when the list rebuilt the row (Compile 47659449489, at the largest size).
struct MemorySheet: Identifiable {
    enum Kind { case export, bring(PickedMemory?) }
    let id = UUID()
    let kind: Kind
}

/// Which tab the iPhone shows; `amika://` links select one (AmikaCore DeepLink, review of v15-alerts).
@MainActor
@Observable
final class AppNavigator {
    static let shared = AppNavigator()
    var tab: PhoneTab = .amika
    /// The Settings tab's pushed groups (SettingsGroupViews.swift); empty = Settings' root list.
    var settingsPath: [SettingsGroup] = []
    /// Needs you's list screen on screen (Home's row, or "Open on iPhone" from the Watch).
    var needsYouShown = false

    /// The storage-full banner's Delete All (spec 23.5): straight to Settings > Privacy & Data, where Delete All My
    /// Amika Data is, not the root list and a second hop (lead's decision: at the largest text two hops are too many
    /// when storage is the problem).
    func openDeleteAll() {
        settingsPath = [.privacy]
        tab = .settings
    }

    /// Keep her memory's sheet on screen: export, or bring (with an .amikamemory file they opened in Amika, from Files
    /// or the share sheet, or nil when they choose one in it).
    var memorySheet: MemorySheet?
    /// UI tests only (amika://memory-file-then-crisis): run once, in the turn the next memory sheet is set.
    @ObservationIgnored private var uiTestAfterSheet: (() -> Void)?
    /// The last export's or import's line, for Settings' Keep her memory section.
    var memoryLine: String?

    func open(_ url: URL) {
        // her-messages step 3: Shortcuts' word back after the Amika Send shortcut ran (amika://her-sent/<id>)
        if PhoneHerMessages.shared.shortcutSaid(url) { return }
        // UI tests only (KeepMemoryUITests, the lead's order: Open in Amika with a sheet already up): amika://memory-file
        // puts a made-up file in the Inbox iOS hands an opened file to and opens it through the same path below, which
        // reads it and deletes it (DeleteAll.knownStoringCalls).
        if url.scheme == DeepLink.scheme, url.host == "memory-file",
           ProcessInfo.processInfo.arguments.contains("-AmikaUITestMemoryLink") {
            let inbox = PhoneMemoryFiles.inbox()
            try? FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
            let file = inbox.appendingPathComponent("made-up.\(KeepMemoryWords.fileExtension)")
            try? (Data("AMIKAMEM".utf8) + Data(repeating: 1, count: 96)).write(to: file)
            return open(file)
        }
        // UI tests only (WaysInUITests, round 54-3): the moments round 51-1 names, produced in the app, since two links
        // from the test never overlap a sheet's animation. amika://memory-file-then-crisis: the card is set in the same
        // turn the import sheet starts coming in. amika://close-sheet-then-crisis: the sheet is closed and the card set
        // in the same turn, while the sheet is going.
        if url.scheme == DeepLink.scheme, ProcessInfo.processInfo.arguments.contains("-AmikaUITestMemoryLink") {
            switch url.host {
            case "memory-file-then-crisis":
                uiTestAfterSheet = { [weak self] in self?.open(AmikaLink.crisis) }
                return open(URL(string: "\(DeepLink.scheme)://memory-file")!)
            case "close-sheet-then-crisis":
                memorySheet = nil
                return open(AmikaLink.crisis)
            default: break
            }
        }
        if url.isFileURL {
            guard url.pathExtension.lowercased() == KeepMemoryWords.fileExtension else { return }
            // Read off the main actor, its size and first bytes before its body (review 15-5): a file far too large
            // still opens the sheet, which says so. iOS's copy in Documents/Inbox is deleted once read, whatever
            // happens next (a wrong passphrase, Cancel, an error): the bytes are in memory now (review 15-3).
            Task {
                let scoped = url.startAccessingSecurityScopedResource()
                let file = await PickedMemory.load(url)
                if scoped { url.stopAccessingSecurityScopedResource() }
                let inbox = PhoneMemoryFiles.inbox().resolvingSymlinksInPath().path + "/"
                if url.resolvingSymlinksInPath().path.hasPrefix(inbox) { try? FileManager.default.removeItem(at: url) }
                memorySheet = MemorySheet(kind: .bring(file))
                uiTestAfterSheet?()  // UI tests only: the card while this sheet comes in (nil otherwise)
                uiTestAfterSheet = nil
            }
            return
        }
        if let link = AmikaLink(url: url) { open(link) }  // the one link type (ways-in): tab, and Talk for amika://talk
    }

    func open(_ link: String) {
        if let link = AmikaLink(string: link) { open(link) }
    }

    /// amika://crisis on screen (reviewer round 38-3a): the card at once, by itself, not waiting for her line in Chat.
    private(set) var crisisCard: ShownCrisisCard?  // set through showCrisis only

    /// The one link type (AmikaCore AmikaLink, ways-in), as AmikaLink.action says: the tab, and for amika://crisis the
    /// card. A link never starts the microphone (D-447): amika://talk opens the Amika tab, where the Talk button is.
    /// Before first run is finished a link changes no tab (first run stays on screen); the crisis card still shows.
    /// `care`: the verdict when the link comes from a flagged intent turn in this process (its own card: harm to others
    /// has its own); a bare link has none and shows the self-harm card,
    /// even with the card off in Settings (the lead's ruling, round 57).
    func open(_ link: AmikaLink, care: CareNotice? = nil) {
        let action = link.action(firstRunDone: PhoneOnboarding.shared.firstRunDone)
        if let tab = action.tab { self.tab = tab }
        // A bare link is the person's ask: its card shows even with the card switched off in Settings (the lead's
        // ruling, round 57; CrisisCard.forLink). A flagged intent turn's own verdict is the app's screening: its card
        // keeps to the switch (forReply), as every card the app shows by itself does.
        if action.showsCrisisCard, let settings = PhoneIntentDoor.model?.settings,
           let card = CrisisCard.forLinkOpened(care: care, settings: settings) {
            showCrisis(ShownCrisisCard(card: card))
        }
    }

    /// Sets the card owed and tells the cover at once (round 51): the view that follows `crisisCard` is under the card
    /// while it is up and is not updated there, so Done's clear never reached the cover through it (Compile
    /// 49018503882: the card still on screen after Done). nil takes the card away.
    func showCrisis(_ shown: ShownCrisisCard?) {
        crisisCard = shown
        CrisisCardCover.shared.show(shown)
    }
}

/// The crisis card a link put on screen (AppNavigator.crisisCard).
struct ShownCrisisCard: Identifiable {
    let id = UUID()
    let card: CrisisCard
}
