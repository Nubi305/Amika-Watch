// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import AVFoundation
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
    }

    static func categories() -> Set<UNNotificationCategory> {
        Set(NotificationCatalog.all.map { spec in
            UNNotificationCategory(identifier: spec.identifier, actions: spec.actions.map(action), intentIdentifiers: [],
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
        guard (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false else { return }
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
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false else { return }
        let content = UNMutableNotificationContent()
        content.title = PendingLook.notificationTitle
        content.body = PendingLook.notificationBody
        content.categoryIdentifier = NotificationCatalog.look
        content.userInfo = ["look_id": ask.id]
        content.sound = .default
        content.interruptionLevel = .timeSensitive  // spec 4.7; active on a free Apple ID (paid-only entitlement)
        try? await center.add(UNNotificationRequest(identifier: pending.notificationIdentifier, content: content, trigger: nil))
    }

    /// The app is in front (after the tap, or opened by hand): take the photo for a fresh pending Look and answer the
    /// Watch with the same id, so even a late answer lands on the Watch's Look screen.
    func answerPendingLook(tappedId: String? = nil) async {
        guard let model, UIApplication.shared.applicationState == .active,
              let look = PendingLook.take(pendingLook, tappedId: tappedId, now: Date().timeIntervalSince1970) else { return }
        clearPendingLook()
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [look.notificationIdentifier])
        var answer = await model.lookNow(camera: look.side, source: .watchButton)
        answer.id = look.id
        PhoneConnectivityManager.shared.send(.lookReply(answer))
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
            if let approval = SparksModel.shared.approvals.first(where: { $0.id == id }) {
                _ = await SparksModel.shared.decide(approval, choice)
            }
        case .reply(let threadId, let source, let text):
            let item = DigestItem(id: threadId, senderName: "", senderEmail: "", subject: "", snippet: "", urgency: .needsReply,
                                  urgencyReason: "", receivedAt: "", source: source)
            let result = await model.sendReply(item, text: text)
            if result != "Sent" { await notifyFailure("Reply not sent", result) }
        case .markDone(let threadId, let source):
            _ = try? await model.client().markDone(DoneRequest(threadId: threadId, source: source))
            await model.refreshDigest(force: true)
        case .hearJobResult(let server, let job):
            SparksModel.shared.attach(model)
            await SparksModel.shared.refresh()
            let found = SparksModel.shared.jobs.first { $0.server == server && $0.id == job }
            speech.speak(found.map { $0.result ?? $0.error ?? "\($0.server) is still working on it." } ?? "I couldn't find that job.")
        case .look(let id):
            await answerPendingLook(tappedId: id)
        case .open:
            break  // the app is already in front (`.foreground` actions and taps); its tabs stay where they were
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
        Task { @MainActor in
            await AmikaNotifications.shared.handle(route)
            done.call()
        }
    }

    /// While the app is open: the hourly and Amika's alerts show and sound as when it is closed; a Look request is not
    /// needed (the app is in front, so the photo was taken directly); others keep the old default (not shown).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let request = notification.request
        let shown = request.content.categoryIdentifier == HourlyNotification.categoryIdentifier
            || request.identifier.hasPrefix(AlertNotificationContent.identifierPrefix)
        completionHandler(shown ? [.banner, .list, .sound] : [])
    }
}

/// The delegate's completion handler, carried into the main-actor task that finishes the action.
private struct NotificationCompletion: @unchecked Sendable {
    let call: () -> Void
    init(_ call: @escaping () -> Void) { self.call = call }
}

/// Hear Result: the job's result read aloud with the system voice (the app is in front: `.foreground` action).
@MainActor
final class AVSpeechSynthesizerBox {
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String) {
        synthesizer.speak(AVSpeechUtterance(string: text))
    }
}
