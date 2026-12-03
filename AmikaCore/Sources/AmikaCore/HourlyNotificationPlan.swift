import Foundation

// The iPhone's hourly local notifications (spec 4.4 step 1, 16.3, 18.6: local, no APNs). UserNotifications lives in
// the app; this decides which hours get one, what it says, and what its actions do.

/// The hourly notification's buttons, in spec 16.3's order.
public enum HourlyNotificationAction: String, Sendable, Codable, CaseIterable {
    case openDigest = "amika.hourly.open_digest"
    case snooze1h = "amika.hourly.snooze_1h"
    case muteToday = "amika.hourly.mute_today"

    public var title: String {
        switch self {
        case .openDigest: "Open Digest"
        case .snooze1h: "Snooze 1h"
        case .muteToday: "Mute Hourly Today"
        }
    }

    /// Open Digest brings the app forward (to DigestView); the other two act in the background.
    public var opensApp: Bool { self == .openDigest }
}

public struct HourlyNotification: Sendable, Equatable {
    /// Spec 16.3: hourly and digest notifications grouped under one "Amika" thread.
    public static let threadIdentifier = "amika-hourly"
    public static let categoryIdentifier = "amika.hourly"

    /// One per top of the hour: scheduling again replaces it, so there is never a second one for that hour.
    public var identifier: String
    public var fireDate: Date
    public var title: String
    public var body: String
    /// false: delivered without sound or haptic (Haptics off in Settings).
    public var playsSound: Bool
    /// The tap it stands for (spec 19.2): notification, or alert when something needs a reply.
    public var haptic: HapticKind?

    public var threadIdentifier: String { Self.threadIdentifier }
    public var categoryIdentifier: String { Self.categoryIdentifier }
    public var actions: [HourlyNotificationAction] { HourlyNotificationAction.allCases }
}

/// The digest an hourly notification may quote. `receivedAt` is the local clock.
public struct HourlyDigestInfo: Sendable, Equatable {
    public var summary: String
    public var needsReplyCount: Int
    public var receivedAt: Date
    /// D-59: NEEDS REPLY from senders the user has written to; the alert haptic follows it. nil (an older Bridge):
    /// the haptic follows `needsReplyCount` as before.
    public var alertCount: Int?
    /// mail-truth: false when the Bridge says no mail account is connected. The hourly text is then the time only.
    public var mailConnected: Bool

    /// What the alert haptic counts.
    public var alertingCount: Int { alertCount ?? needsReplyCount }

    public init(summary: String, needsReplyCount: Int, receivedAt: Date, alertCount: Int? = nil, mailConnected: Bool = true) {
        self.summary = summary
        self.needsReplyCount = needsReplyCount
        self.receivedAt = receivedAt
        self.alertCount = alertCount
        self.mailConnected = mailConnected
    }

    /// From the Watch's copy of the digest.
    public init(push: DigestPush, receivedAt: Date) {
        self.init(summary: push.summary, needsReplyCount: push.needsReplyCount, receivedAt: receivedAt, alertCount: push.alertCount,
                  mailConnected: !push.noMailConnected)
    }

    /// From a digest: the Bridge's spoken line and count. Both leave out SUSPICIOUS messages (D-53), so nothing an
    /// attacker wrote reaches the hourly notification or her voice; the apps build the hourly text only from this.
    public init(digest: DigestResponse, receivedAt: Date) {
        self.init(summary: digest.summary, needsReplyCount: digest.needsReplyCount, receivedAt: receivedAt,
                  alertCount: digest.alertCount, mailConnected: !digest.noMailConnected)
    }
}

/// One top of the hour in the plan: a notification, or silence and why.
public struct HourlySlot: Sendable, Equatable {
    public var date: Date
    public var hourLabel: String
    public var notification: HourlyNotification?
    /// "" when notified; else "hourly off", "snoozed or muted today" or "quiet hours", or "no mail connected" (only the digest was on, and there is no mail to tell).
    public var silentReason: String
}

public enum HourlyNotificationPlan {
    /// iOS keeps only the soonest 64 pending local notifications of an app (Apple's documentation; not checked on a
    /// device), so a plan never holds more.
    public static let maxPending = 64

    /// The next `hours` tops of the hour, DST-safe and in the calendar's (current) zone. Inside quiet hours, while
    /// snoozed or muted, or with both hourly toggles off, an hour is silent: no notification at all, so the night does
    /// not pile up in Notification Center; the complication still updates (spec 4.4, 16.7).
    /// Only an hour within one cycle of the digest quotes its summary; later hours say "Tap for your digest" rather
    /// than present an old digest as new (spec 4.4).
    public static func plan(after now: Date, hours: Int = 24, calendar: Calendar, clock: HourClock, settings: AmikaSettings,
                            mute: HourlyMute?, digest: HourlyDigestInfo?) -> [HourlySlot] {
        let count = min(max(hours, 0), maxPending)
        return HourlySchedule.hoursAhead(after: now, count: count, calendar: calendar).map { date in
            let label = TimeText.spoken(date, calendar: calendar, clock: clock)
            func silent(_ reason: String) -> HourlySlot {
                HourlySlot(date: date, hourLabel: label, notification: nil, silentReason: reason)
            }
            if !settings.hourlyTimeVoice && !settings.hourlyDigest { return silent("hourly off") }
            if let mute, mute.isSilenced(at: date, calendar: calendar) { return silent("snoozed or muted today") }
            if settings.quietHours.contains(date, calendar: calendar) { return silent("quiet hours") }

            let current = digest.map { date.timeIntervalSince($0.receivedAt) < ComplicationTimeline.staleAfter } ?? false
            // An old digest's count is not news: the alert haptic is for a current NEEDS REPLY (spec 19.2), and only
            // from a sender the user has written to (D-59: `alertingCount`).
            let needsReply = current ? digest?.alertingCount ?? 0 : 0
            let action = HourlyPolicy.decide(at: date, calendar: calendar, settings: settings, mute: mute,
                                             conditions: DeviceConditions(), needsReply: needsReply)
            // mail-truth: with no mail connected the hourly text is the time only (no digest line, no "tap for it").
            let noMail = digest.map { !$0.mailConnected } ?? false
            let summary = settings.hourlyDigest && current && !noMail ? digest.flatMap { $0.summary.isEmpty ? nil : $0.summary } : nil
            var body = TimeText.hourlyAnnouncement(at: date, calendar: calendar, clock: clock,
                                                   includeTime: settings.hourlyTimeVoice, digestSummary: summary)
            if noMail && body.isEmpty { return silent("no mail connected") }
            if settings.hourlyDigest && summary == nil && !noMail {
                body += body.isEmpty ? "Your \(label) digest - tap to open." : " Tap for your digest."
            }
            let note = HourlyNotification(identifier: identifier(for: date), fireDate: date, title: "Amika", body: body,
                                          playsSound: !action.haptics.isEmpty, haptic: action.haptics.first)
            return HourlySlot(date: date, hourLabel: label, notification: note, silentReason: "")
        }
    }

    /// Just the notifications to schedule (silent hours left out).
    public static func notifications(after now: Date, hours: Int = 24, calendar: Calendar, clock: HourClock,
                                     settings: AmikaSettings, mute: HourlyMute?, digest: HourlyDigestInfo?) -> [HourlyNotification] {
        plan(after: now, hours: hours, calendar: calendar, clock: clock, settings: settings, mute: mute, digest: digest)
            .compactMap(\.notification)
    }

    /// "amika-hourly-2026-12-01T20:00:00Z": the absolute instant, so two zones never share an id.
    public static func identifier(for date: Date) -> String {
        "\(HourlyNotification.threadIdentifier)-\(ISO8601.string(date, timeZone: TimeZone(identifier: "UTC")!))"
    }

    /// What a tapped action does to the snooze / mute state (spec 16.3). The caller saves the result, syncs it
    /// (last write wins, spec 16.8) and plans again.
    /// - Snooze 1h silences the NEXT hourly for sure, not only the next 60 minutes: tapped at 3:00:00 it still covers
    ///   4pm, and on a fall-back night (next hourly 90 minutes away) too.
    /// - Mute Hourly Today silences the rest of today's calendar day.
    public static func apply(_ action: HourlyNotificationAction, now: Date, calendar: Calendar, mute: HourlyMute?) -> HourlyMute? {
        switch action {
        case .openDigest:
            return mute
        case .snooze1h:
            let next = HourlySchedule.hoursAhead(after: now, count: 1, calendar: calendar).first ?? now.addingTimeInterval(3600)
            let until = max(now.addingTimeInterval(3600), next.addingTimeInterval(60))
            return HourlyMute(snoozedUntil: until, mutedDay: mute?.mutedDay, updatedAt: now)
        case .muteToday:
            return HourlyMute(snoozedUntil: mute?.snoozedUntil, mutedDay: HourlyMute.dayKey(now, calendar: calendar), updatedAt: now)
        }
    }
}
