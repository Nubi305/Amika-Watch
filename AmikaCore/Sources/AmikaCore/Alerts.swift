import Foundation

// v1.5 alerts, scheduled tasks and actionable notifications (docs/V15_DESIGN.md sections 5, 6, 9; bridge/alerts.py,
// bridge/scheduler.py). Plain logic only: the iPhone's Notifications.swift turns NotificationCatalog into
// UNNotificationCategory objects and hands every response to NotificationRouter, so both are tested here on Linux.

// MARK: - Bridge models (GET /alerts, /scheduled-tasks)

public enum AlertKind: String, Codable, Sendable, CaseIterable {
    /// Rings (Bark call=1, Time Sensitive where the account allows it). Quiet hours and Focus make it a `notify`.
    case call
    case notify
    /// Shown in Notification Center without sound or a banner (interruption level `.passive`).
    case passive
}

public struct BridgeAlert: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    /// After any quiet-hours / Focus downgrade on the Bridge.
    public var kind: AlertKind
    public var requestedKind: AlertKind
    public var title: String
    public var body: String
    public var deepLink: String
    /// One of NotificationCatalog's identifiers, or nil for a plain notification.
    public var category: String?
    /// Small strings the category's actions need (thread_id + source, approval_id, server + job...).
    public var data: [String: String]
    public var proactive: Bool
    /// UTC, microseconds: also the `since` cursor for the next fetch.
    public var createdAt: String
    /// After this the iPhone does not post it (AlertPostingPolicy). Nil from a Bridge older than this field.
    public var expiresAt: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, kind, requestedKind = "requested_kind", title, body, deepLink = "deep_link", category, data, proactive,
             createdAt = "created_at", expiresAt = "expires_at"
    }

    public init(id: String, kind: AlertKind, requestedKind: AlertKind? = nil, title: String, body: String,
                deepLink: String = "amika://home", category: String? = nil, data: [String: String] = [:],
                proactive: Bool = false, createdAt: String) {
        self.id = id
        self.kind = kind
        self.requestedKind = requestedKind ?? kind
        self.title = title
        self.body = body
        self.deepLink = deepLink
        self.category = category
        self.data = data
        self.proactive = proactive
        self.createdAt = createdAt
    }
}

public struct AlertsResponse: Codable, Sendable, Equatable {
    public var alerts: [BridgeAlert]
    public var quietHours: Bool
    public var focus: Bool

    enum CodingKeys: String, CodingKey { case alerts, quietHours = "quiet_hours", focus }
}

/// POST /alerts/focus: the iPhone's Focus, so the Bridge downgrades alerts while it is on.
public struct FocusReport: Codable, Sendable, Equatable {
    public var focus: Bool
    public var until: String?

    public init(focus: Bool, until: String? = nil) {
        self.focus = focus
        self.until = until
    }
}

public struct AlertDelivery: Codable, Sendable, Equatable {
    public var delivered: Bool
    public var alertId: String?
    public var kind: AlertKind
    public var requestedKind: AlertKind
    public var downgradedBy: String?
    public var capped: Bool
    public var channels: [String: String]

    enum CodingKeys: String, CodingKey {
        case delivered, alertId = "alert_id", kind, requestedKind = "requested_kind", downgradedBy = "downgraded_by", capped, channels
    }
}

public enum ScheduledDelivery: String, Codable, Sendable, CaseIterable {
    case call, notify
    /// Waits in the app as a passive alert.
    case digest
}

public struct ScheduledTask: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var cron: String
    public var prompt: String
    public var enabled: Bool
    public var deliver: ScheduledDelivery
    public var builtin: Bool
    /// "devices": the hourly, booked by the Watch and the iPhone themselves (docs/HOURLY.md); not editable.
    public var runsOn: String
    public var proactive: Bool
    public var nextRun: String?
    public var lastRunAt: String?
    public var lastStatus: String?

    enum CodingKeys: String, CodingKey {
        case id, title, cron, prompt, enabled, deliver, builtin, runsOn = "runs_on", proactive, nextRun = "next_run",
             lastRunAt = "last_run_at", lastStatus = "last_status"
    }

    public var editable: Bool { runsOn == "bridge" }
}

public struct ScheduledTasksResponse: Codable, Sendable, Equatable {
    public var tasks: [ScheduledTask]
}

public struct ScheduledTaskCreate: Codable, Sendable, Equatable {
    public var cron: String
    public var prompt: String
    public var enabled: Bool
    public var deliver: ScheduledDelivery

    public init(cron: String, prompt: String, enabled: Bool = true, deliver: ScheduledDelivery = .notify) {
        self.cron = cron
        self.prompt = prompt
        self.enabled = enabled
        self.deliver = deliver
    }
}

/// PATCH /scheduled-tasks/{id}: fields left nil keep their value (encoded as null, which the Bridge reads as "keep").
public struct ScheduledTaskUpdate: Codable, Sendable, Equatable {
    public var cron: String?
    public var prompt: String?
    public var enabled: Bool?
    public var deliver: ScheduledDelivery?

    public init(cron: String? = nil, prompt: String? = nil, enabled: Bool? = nil, deliver: ScheduledDelivery? = nil) {
        self.cron = cron
        self.prompt = prompt
        self.enabled = enabled
        self.deliver = deliver
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(cron, forKey: .cron)
        try c.encode(prompt, forKey: .prompt)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(deliver, forKey: .deliver)
    }

    enum CodingKeys: String, CodingKey { case cron, prompt, enabled, deliver }
}

public struct ScheduledTaskRun: Codable, Sendable, Equatable {
    public var ok: Bool
    public var status: String
    public var delivery: AlertDelivery?
}

// MARK: - The fetch cursor (AlertsFetcher on the iPhone)

/// What the iPhone has already shown: `since` for the next GET /alerts and the ids it posted, so a refetch (the same
/// `since` after a failed save, a clock change) never posts one alert twice.
public struct AlertsCursor: Codable, Sendable, Equatable {
    public static let rememberedIds = 200
    public private(set) var since: String?
    public private(set) var shown: [String] = []

    public init(since: String? = nil) { self.since = since }

    /// The alerts to post now (new ids only, oldest first), and the cursor moved past all of them.
    public mutating func take(_ alerts: [BridgeAlert]) -> [BridgeAlert] {
        let seen = Set(shown)
        let fresh = alerts.filter { !seen.contains($0.id) }
        shown.append(contentsOf: fresh.map(\.id))
        if shown.count > Self.rememberedIds { shown.removeFirst(shown.count - Self.rememberedIds) }
        if let last = alerts.map(\.createdAt).max(), last > (since ?? "") { since = last }
        return fresh
    }

    /// First fetch after install or Delete All: older alerts are not posted, newer ones are. With nothing fetched
    /// yet, the cursor starts at `now` (the iPhone's clock; a PC clock behind it by more than the gap could hide an
    /// alert made in that gap, not measured).
    public mutating func startIfNeeded(at now: Date) {
        if since == nil { since = Self.stamp(now) }
    }

    /// The Bridge's `created_at` form: UTC with microseconds, so the two compare as text.
    public static func stamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
        return formatter.string(from: date)
    }
}

// MARK: - Notification categories, one catalog (V15_DESIGN section 9)

/// Apple's identifiers for a plain tap and a dismissal (UNNotificationDefaultActionIdentifier, ...DismissAction...).
public enum SystemNotificationAction {
    public static let tap = "com.apple.UNNotificationDefaultActionIdentifier"
    public static let dismiss = "com.apple.UNNotificationDismissActionIdentifier"
}

public struct NotificationActionSpec: Sendable, Equatable {
    public var identifier: String
    public var title: String
    /// Brings the app to the front (UNNotificationActionOptions.foreground).
    public var opensApp: Bool
    public var destructive: Bool
    /// Needs the device unlocked (Face ID / passcode) first: Approve (V15_DESIGN section 2).
    public var authenticationRequired: Bool
    /// A text field (UNTextInputNotificationAction): sending it is the user's confirmation (D-11).
    public var textInputButton: String?
    public var textInputPlaceholder: String?

    public init(_ identifier: String, _ title: String, opensApp: Bool = false, destructive: Bool = false,
                authenticationRequired: Bool = false, textInputButton: String? = nil, textInputPlaceholder: String? = nil) {
        self.identifier = identifier
        self.title = title
        self.opensApp = opensApp
        self.destructive = destructive
        self.authenticationRequired = authenticationRequired
        self.textInputButton = textInputButton
        self.textInputPlaceholder = textInputPlaceholder
    }
}

public struct NotificationCategorySpec: Sendable, Equatable {
    public var identifier: String
    public var actions: [NotificationActionSpec]
    /// What iOS shows in place of the body when Show Previews hides it; nil: iOS's own words.
    public var hiddenPreviewsPlaceholder: String? = nil
}

public enum NotificationCatalog {
    public static let digestItem = "amika-digest-item"
    public static let job = "amika-job"
    public static let idea = "amika-idea"
    public static let look = "amika-look"

    public static let reply = "amika-digest-item.reply"
    public static let markDone = "amika-digest-item.done"
    public static let hearResult = "amika-job.hear"
    public static let openJob = "amika-job.open"
    public static let openIdea = "amika-idea.open"
    public static let letLook = "amika-look.look"
    /// speaks-first: her own first word (SpeaksFirstPlan). Reply opens the app with what the person typed as a turn.
    public static let first = SpeaksFirstPlan.categoryIdentifier
    public static let answerHer = "amika.first.reply"

    /// Every category the iPhone registers, in one call (two registrations overwrite each other). The hourly's
    /// identifier and actions are the hourly piece's (HourlyNotification, HourlyNotificationAction), the approval's
    /// the approvals piece's (ApprovalNotification): reused, never redefined.
    public static let all: [NotificationCategorySpec] = [
        NotificationCategorySpec(identifier: HourlyNotification.categoryIdentifier, actions: HourlyNotificationAction.allCases.map {
            NotificationActionSpec($0.rawValue, $0.title, opensApp: $0.opensApp, destructive: $0 == .muteToday)
        }),
        NotificationCategorySpec(identifier: digestItem, actions: [
            // Lead decision (review of v15-alerts): it sends an email, so a locked phone asks for Face ID first.
            NotificationActionSpec(reply, "Reply", authenticationRequired: true, textInputButton: "Send",
                                   textInputPlaceholder: "Your reply"),
            NotificationActionSpec(markDone, "Mark Done"),
        ]),
        NotificationCategorySpec(identifier: ApprovalNotification.category, actions: [
            NotificationActionSpec(ApprovalNotification.approveAction, "Approve", authenticationRequired: true),
            NotificationActionSpec(ApprovalNotification.denyAction, "Deny", destructive: true),
        ]),
        NotificationCategorySpec(identifier: job, actions: [
            NotificationActionSpec(hearResult, "Hear Result", opensApp: true),
            NotificationActionSpec(openJob, "Open", opensApp: true),
        ]),
        NotificationCategorySpec(identifier: idea, actions: [NotificationActionSpec(openIdea, "Open", opensApp: true)]),
        NotificationCategorySpec(identifier: look, actions: [NotificationActionSpec(letLook, "Let Amika Look", opensApp: true)]),
        // Needs you (docs/NEEDS_YOU.md): a reminder she booked on the iPhone, answered from the notification
        // (remind-me item 1: Done, In 10 minutes, Tonight, Tomorrow morning; none opens the app, a tap does).
        NotificationCategorySpec(identifier: NeedsYouNotification.category,
                                 actions: NeedsYouNotification.buttons.map { NotificationActionSpec($0.0, $0.1) },
                                 hiddenPreviewsPlaceholder: HerReminder.hiddenPreviewsPlaceholder),
        // Round 3: a habit's check-in, Done without opening the app (on the Lock Screen and the Watch's mirror).
        NotificationCategorySpec(identifier: HabitNotification.category,
                                 actions: [NotificationActionSpec(HabitNotification.doneAction, "Done")]),
        // Her mind runs in the foreground (the GPU is not hers in the background), so Reply opens the app.
        NotificationCategorySpec(identifier: first, actions: [
            NotificationActionSpec(answerHer, "Reply", opensApp: true, textInputButton: "Send", textInputPlaceholder: "Answer her"),
        ]),
        // her-messages (#23): a reply she held, with her draft, sent as it is from the notification (the app opens to run
        // the person's Amika Send shortcut; a locked iPhone asks for Face ID first); a timed send that is due.
        NotificationCategorySpec(identifier: HerMessages.heldCategory, actions: [
            NotificationActionSpec(HerMessages.sendAction, "Send", opensApp: true, authenticationRequired: true),
            NotificationActionSpec(HerMessages.dismissAction, "Dismiss", destructive: true),
        ]),
        NotificationCategorySpec(identifier: HerMessages.dueCategory, actions: [
            NotificationActionSpec(HerMessages.sendDueAction, "Send", opensApp: true, authenticationRequired: true),
        ]),
    ]

    public static func category(_ identifier: String) -> NotificationCategorySpec? {
        all.first { $0.identifier == identifier }
    }
}

// MARK: - Routing a notification response

public enum NotificationRoute: Sendable, Equatable {
    /// Snooze 1h / Mute Today / Open Digest: the hourly piece's own handler (HourlyClipRenderer.handle).
    case hourly(HourlyNotificationAction)
    /// The approvals piece's decision path (ApprovalQueue / POST /approvals/{id}). Approve arrives only after the
    /// system asked for Face ID or the passcode (`.authenticationRequired`).
    case approval(id: String, ApprovalChoice)
    /// POST /reply with `confirmed: true`: typing and sending the reply is the confirmation.
    case reply(threadId: String, source: MessageSource, text: String)
    case markDone(threadId: String, source: MessageSource)
    case hearJobResult(server: String, job: String)
    /// The Watch's pending Look (spec 4.7): open the app, take the photo, answer the Watch.
    case look(id: String)
    /// Needs you: Done or a snooze on a reminder's notification, for the item `item` (NeedsYouList.reminderId).
    case needsYou(item: String, NeedsYouAnswer)
    /// remind-me: a tap on her reminder's notification opens her with it in context ("push it to 8").
    case reminderOpened(item: String)
    /// Round 3: Done on a habit's check-in, for the habit `habit` (the day is the iPhone's day when it is tapped).
    case habitDone(habit: String)
    /// speaks-first: the person answered her first word; the app opens and sends it as a turn with her.
    case talk(text: String)
    case open(deepLink: String)
    /// Nothing to do (a dismissal, an unknown action, missing data).
    case ignore
}

public enum NotificationRouter {
    public static let deepLinkKey = "deep_link"

    /// `userInfo` is the notification's string user info (BridgeAlert.data plus `deep_link`); `text` is the typed
    /// reply for a text-input action.
    public static func route(category: String, action: String, userInfo: [String: String], text: String? = nil) -> NotificationRoute {
        if action == SystemNotificationAction.dismiss { return .ignore }
        let link = userInfo[deepLinkKey].flatMap { $0.hasPrefix("amika://") ? $0 : nil }
        let tap = action == SystemNotificationAction.tap
        switch category {
        case HourlyNotification.categoryIdentifier:
            if tap { return .hourly(.openDigest) }
            return HourlyNotificationAction(rawValue: action).map { .hourly($0) } ?? .ignore
        case ApprovalNotification.category:
            guard let id = userInfo["approval_id"], !id.isEmpty else { return .ignore }
            switch action {
            case ApprovalNotification.approveAction: return .approval(id: id, .approve)
            case ApprovalNotification.denyAction: return .approval(id: id, .deny)
            case _ where tap: return .open(deepLink: link ?? "amika://approvals")
            default: return .ignore
            }
        case NotificationCatalog.digestItem:
            guard let thread = userInfo["thread_id"], !thread.isEmpty,
                  let source = userInfo["source"].flatMap(MessageSource.init(rawValue:)) else {
                return tap ? .open(deepLink: link ?? "amika://digest") : .ignore
            }
            switch action {
            case NotificationCatalog.reply:
                let typed = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                return typed.isEmpty ? .ignore : .reply(threadId: thread, source: source, text: typed)
            case NotificationCatalog.markDone: return .markDone(threadId: thread, source: source)
            case _ where tap: return .open(deepLink: link ?? "amika://digest")
            default: return .ignore
            }
        case NotificationCatalog.job:
            switch action {
            case NotificationCatalog.hearResult:
                guard let server = userInfo["server"], let job = userInfo["job"], !server.isEmpty, !job.isEmpty else {
                    return .open(deepLink: "amika://sparks")
                }
                return .hearJobResult(server: server, job: job)
            case NotificationCatalog.openJob: return .open(deepLink: link ?? "amika://sparks")
            case _ where tap: return .open(deepLink: link ?? "amika://sparks")
            default: return .ignore
            }
        case NotificationCatalog.idea:
            return action == NotificationCatalog.openIdea || tap ? .open(deepLink: link ?? "amika://ideas") : .ignore
        case NotificationCatalog.first:
            if action == NotificationCatalog.answerHer {
                let typed = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                return typed.isEmpty ? .open(deepLink: "amika://home") : .talk(text: typed)
            }
            return tap ? .open(deepLink: "amika://home") : .ignore
        case NotificationCatalog.look:
            guard let id = userInfo["look_id"], !id.isEmpty, action == NotificationCatalog.letLook || tap else { return .ignore }
            return .look(id: id)
        case NeedsYouNotification.category:
            guard let item = userInfo[NeedsYouNotification.itemKey], item.hasPrefix("reminder:") else {
                return tap ? .open(deepLink: link ?? "amika://home") : .ignore
            }
            if tap { return .reminderOpened(item: item) }
            return NeedsYouNotification.answer(action: action).map { .needsYou(item: item, $0) } ?? .ignore
        case HabitNotification.category:
            guard let habit = userInfo[HabitNotification.habitKey], !habit.isEmpty else {
                return tap ? .open(deepLink: link ?? "amika://home") : .ignore
            }
            if action == HabitNotification.doneAction { return .habitDone(habit: habit) }
            return tap ? .open(deepLink: link ?? "amika://home") : .ignore
        default:
            return tap ? .open(deepLink: link ?? "amika://home") : .ignore
        }
    }
}

// MARK: - How a fetched alert is shown on the iPhone

public enum NotificationInterruption: String, Sendable, Equatable {
    case passive, active, timeSensitive
}

public struct AlertNotificationContent: Sendable, Equatable {
    public static let threadIdentifier = "amika-alerts"
    public static let identifierPrefix = "amika-alert-"

    public var identifier: String
    public var title: String
    public var body: String
    public var categoryIdentifier: String
    public var threadIdentifier: String
    public var interruption: NotificationInterruption
    public var playsSound: Bool
    public var userInfo: [String: String]

    /// `call` asks for Time Sensitive. On a free Apple ID the app has no Time Sensitive entitlement (paid only,
    /// F-hourly-01), and iOS then shows it as an ordinary (active) notification with sound; the ring comes from Bark.
    public init(_ alert: BridgeAlert) {
        identifier = Self.identifierPrefix + alert.id
        title = alert.title
        body = alert.body
        categoryIdentifier = alert.category.flatMap { NotificationCatalog.category($0)?.identifier } ?? ""
        threadIdentifier = Self.threadIdentifier
        interruption = switch alert.kind {
        case .call: .timeSensitive
        case .notify: .active
        case .passive: .passive
        }
        playsSound = alert.kind != .passive
        userInfo = alert.data.merging([NotificationRouter.deepLinkKey: alert.deepLink, "alert_id": alert.id]) { _, new in new }
    }
}

// MARK: - Look while the iPhone is locked (spec 4.7, 16.5)

/// The Watch asked for a Look while the iPhone app was not in front: the camera can't run, so the iPhone posts a
/// notification and keeps the request until the user taps it (or it goes stale).
public struct PendingLook: Codable, Sendable, Equatable {
    /// The Watch gives up after 10 s (spec 16.5) but still shows a late answer; past this the tap only opens the app.
    public static let lifetime: TimeInterval = 120
    public static let awaitingTapError = "awaiting_tap"
    public static let watchHint = "Tap notification on phone to let Amika look"
    public static let notificationTitle = "Amika wants to look"
    public static let notificationBody = "Tap to let her see"
    public static let notificationIdentifierPrefix = "amika-look-"

    public var id: String
    public var camera: String
    public var requestedAt: TimeInterval

    public init(id: String, camera: CameraSide, requestedAt: TimeInterval) {
        self.id = id
        self.camera = camera.rawValue
        self.requestedAt = requestedAt
    }

    public var side: CameraSide { CameraSide(rawValue: camera) ?? .back }
    public var notificationIdentifier: String { Self.notificationIdentifierPrefix + id }

    public func isFresh(at now: TimeInterval) -> Bool { now - requestedAt >= 0 && now - requestedAt <= Self.lifetime }

    /// The look to answer now: the tapped one if it is still fresh, else nil (the app just opens).
    public static func take(_ pending: PendingLook?, tappedId: String?, now: TimeInterval) -> PendingLook? {
        guard let pending, pending.isFresh(at: now) else { return nil }
        if let tappedId, tappedId != pending.id { return nil }
        return pending
    }

    /// What the Watch shows for a look reply: the waiting hint keeps it asking (with its 10 s timeout running).
    public static func isWaitingForTap(_ answer: LookAnswer) -> Bool { answer.error == awaitingTapError }
}

// MARK: - Posting a fetched alert late (lead review of heart, 2026-12-02)

/// The iPhone may fetch an alert long after the Bridge made it (the app was closed, the hourly wake was skipped). An
/// expired one, or one later than `lateAfter` while the Bridge says quiet hours are on, is posted passive
/// (no sound, no banner), never dropped: heart's 23:00 "quiet hours are starting" fetched at 01:40 must not sound. Bark already
/// delivered it on time where it is set up.
public enum AlertPostingPolicy {
    /// The Bridge's windows (bridge/alerts.py EXPIRES_AFTER), used when `expires_at` is missing.
    public static let expiresAfter: [AlertKind: TimeInterval] = [.call: 30 * 60, .notify: 6 * 3600, .passive: 24 * 3600]
    public static let lateAfter: TimeInterval = 10 * 60

    /// The kind to post with. Lead decision (review of v15-alerts): never dropped; past its expiry, or late inside
    /// quiet hours, it is posted `.passive` (in Notification Center, no sound, no banner). Optional for the callers
    /// written when an expired alert was dropped; it is never nil now.
    public static func kind(for alert: BridgeAlert, now: Date, quietHours: Bool) -> AlertKind? {
        guard let created = parse(alert.createdAt) else { return alert.kind }  // unreadable time: post as it came
        let window = expiresAfter[alert.requestedKind] ?? 6 * 3600  // from the kind before any downgrade
        let expires = alert.expiresAt.flatMap(parse) ?? created.addingTimeInterval(window)
        if now >= expires { return .passive }
        if quietHours, now.timeIntervalSince(created) > lateAfter { return .passive }
        return alert.kind
    }

    /// The Bridge's stamps: `2026-12-02T04:00:00.000001+00:00` (fraction optional).
    public static func parse(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
        let parts = text.split(separator: ".", maxSplits: 1)
        guard parts.count == 2 else { return formatter.date(from: text) }
        let fractionDigits = parts[1].prefix { $0.isNumber }
        let zone = parts[1].dropFirst(fractionDigits.count)
        guard let whole = formatter.date(from: String(parts[0]) + zone) else { return nil }
        let fraction = Double("0." + fractionDigits) ?? 0
        return whole.addingTimeInterval(fraction)
    }
}

// MARK: - Deep links (lead decision, review of v15-alerts)

/// The iPhone's tabs, in PhoneRootView's order.
public enum PhoneTab: String, CaseIterable, Sendable, Hashable {
    case amika, chat, digest, camera, settings
}

/// The tab bar (docs/briefs/app-pro.md step 2): Amika, Chat and Settings, always. Nothing dead on it: Digest is a tab
/// only while there is mail behind it (a Mac set up, a real digest) or in Demo Mode, whose banner says the people are
/// made up; on a phone with no Mac it is absent, not a list of made-up people. Camera is no tab: Look is on Home,
/// and what the Camera tab held (what she last saw, the switches, iOS's permission, the log that no photo is kept)
/// is Settings > Camera & Eyes. `PhoneTab` keeps all five cases: a link still names where it meant to go.
public enum PhoneTabs {
    public static func showsDigest(macSetUp: Bool, demoMode: Bool, hasRealDigest: Bool) -> Bool {
        macSetUp || demoMode || hasRealDigest
    }

    public static func shown(digest: Bool) -> [PhoneTab] {
        digest ? [.amika, .chat, .digest, .settings] : [.amika, .chat, .settings]
    }

    /// Where a wanted tab (a link's, a notification's) lands: itself when it is on the bar; Camera on Settings with
    /// its Eyes screen pushed; a Digest that is not on the bar on Amika (Home), never a blank tab.
    public static func landing(_ wanted: PhoneTab, digest: Bool) -> (tab: PhoneTab, eyes: Bool) {
        switch wanted {
        case .camera: (.settings, true)
        case .digest: (digest ? .digest : .amika, false)
        case .amika, .chat, .settings: (wanted, false)
        }
    }
}

/// `amika://<host>/...` from an alert, Bark's `url` or a notification's Open, as the tab to select. Approvals, jobs,
/// ideas, moments and the journal live on the Amika tab (Sparks opens from its helpers row). `amika://pair` only
/// selects Settings: a link never pairs by itself (pairing stays the scanner's, with its own checks).
public enum DeepLink {
    public static let scheme = "amika"

    /// The tab AmikaLink (the one link type, AmikaLink.swift) gives: home, talk, sparks, approvals, ideas, moment,
    /// journal, a reminder and any unknown host open the Amika tab.
    public static func tab(for url: URL) -> PhoneTab? {
        AmikaLink(url: url)?.tab
    }

    public static func tab(for link: String) -> PhoneTab? {
        URL(string: link).flatMap(tab(for:))
    }
}
