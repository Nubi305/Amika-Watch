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
    /// The tap it stands for (spec 19.2): notification, or alert when something needs a reply; click for a light
    /// tap (nothing new).
    public var haptic: HapticKind?
    /// Nothing new this hour (no new NEEDS REPLY since the last top of the hour): no chime, the light tap.
    public var nothingNew: Bool = false
    /// The first hour after quiet hours: it carries the morning greeting, and opening it shows no second sheet.
    public var greeting: Bool = false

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

    public init(summary: String, needsReplyCount: Int, receivedAt: Date, alertCount: Int? = nil, newsAt: Date? = nil,
                mailConnected: Bool = true) {
        self.summary = summary
        self.needsReplyCount = needsReplyCount
        self.receivedAt = receivedAt
        self.alertCount = alertCount
        self.newsAt = newsAt
        self.mailConnected = mailConnected
    }

    /// When the digest last brought news (a changed line with something needing a reply; `newsAt(...)`). nil: not
    /// known (an older caller), so an hour quoting a current digest with a NEEDS REPLY counts as news.
    public var newsAt: Date?

    /// From the Watch's copy of the digest.
    public init(push: DigestPush, receivedAt: Date, newsAt: Date? = nil) {
        self.init(summary: push.summary, needsReplyCount: push.needsReplyCount, receivedAt: receivedAt, alertCount: push.alertCount,
                  newsAt: newsAt, mailConnected: !push.noMailConnected)
    }

    /// The news time after a digest arrives: now when its line changed and something needs a reply, else the old one.
    /// A digest that only drops a thread (the user replied) is not news.
    public static func newsAt(previousSummary: String?, summary: String, needsReplyCount: Int, previousNewsAt: Date?,
                              now: Date) -> Date? {
        needsReplyCount > 0 && previousSummary != summary ? now : previousNewsAt
    }

    /// From a digest: the Bridge's spoken line and count. Both leave out SUSPICIOUS messages (D-53), so nothing an
    /// attacker wrote reaches the hourly notification or her voice; the apps build the hourly text only from this.
    public init(digest: DigestResponse, receivedAt: Date, newsAt: Date? = nil) {
        self.init(summary: digest.summary, needsReplyCount: digest.needsReplyCount, receivedAt: receivedAt,
                  alertCount: digest.alertCount, newsAt: newsAt, mailConnected: !digest.noMailConnected)
    }
}

/// One top of the hour in the plan: a notification, or silence and why.
public struct HourlySlot: Sendable, Equatable {
    public var date: Date
    public var hourLabel: String
    public var notification: HourlyNotification?
    /// "" when notified; else "hourly off", "snoozed or muted today", "quiet hours", "nothing new", or "no mail
    /// connected" (only the digest was on, and there is no mail to tell).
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
    /// `bridge` false: no Bridge is set up (the iPhone alone), so there is no digest to promise: the text never says
    /// "digest" (speaks-first fault 2), and with only Hourly Digest on there is nothing to tell.
    public static func plan(after now: Date, hours: Int = 24, calendar: Calendar, clock: HourClock, settings: AmikaSettings,
                            mute: HourlyMute?, digest: HourlyDigestInfo?, bridge: Bool = true) -> [HourlySlot] {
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
            let greeting = isGreetingHour(date, settings: settings, calendar: calendar)
            let news = greeting || hasNews(at: date, digest: current ? digest : nil, settings: settings)
            if !news && settings.nothingNewHour == .skip { return silent("nothing new") }
            // An old digest's count is not news: the alert haptic is for a current NEEDS REPLY (spec 19.2), and only
            // from a sender the user has written to (D-59: `alertingCount`).
            let needsReply = current ? digest?.alertingCount ?? 0 : 0
            let action = HourlyPolicy.decide(at: date, calendar: calendar, settings: settings, mute: mute,
                                             conditions: DeviceConditions(), needsReply: needsReply)
            // mail-truth: with no mail connected the hourly text is the time only (no digest line, no "tap for it").
            let noMail = !bridge || (digest.map { !$0.mailConnected } ?? false)
            let summary = settings.hourlyDigest && current && !noMail ? digest.flatMap { $0.summary.isEmpty ? nil : $0.summary } : nil
            var body = TimeText.hourlyAnnouncement(at: date, calendar: calendar, clock: clock,
                                                   includeTime: settings.hourlyTimeVoice, digestSummary: summary,
                                                   greeting: greeting)
            if noMail && body.isEmpty { return silent(bridge ? "no mail connected" : "no Bridge") }
            if settings.hourlyDigest && summary == nil && !noMail {
                body += body.isEmpty ? "Your \(label) digest - tap to open." : " Tap for your digest."
            }
            var note = HourlyNotification(identifier: identifier(for: date), fireDate: date, title: "Amika", body: body,
                                          playsSound: !action.haptics.isEmpty, haptic: action.haptics.first)
            note.greeting = greeting
            if !news {
                // The light tap: the time is there to read (and she says it on a tap), but no chime. Her own voice
                // clip on the iPhone still plays (HourlyRuntime.sound): that is her saying the hour, not a chime.
                note.nothingNew = true
                note.haptic = action.haptics.isEmpty ? nil : .click
            }
            return HourlySlot(date: date, hourLabel: label, notification: note, silentReason: "")
        }
    }

    /// The first hour after quiet hours: the hour before it was quiet and it is not.
    public static func isGreetingHour(_ date: Date, settings: AmikaSettings, calendar: Calendar) -> Bool {
        let quiet = settings.quietHours
        return quiet.enabled && !quiet.contains(date, calendar: calendar)
            && quiet.contains(date.addingTimeInterval(-3600), calendar: calendar)
    }

    /// Does this hour bring something new? A current digest whose news came after the previous top of the hour (so
    /// the first hourly after it carries it, and the next ones are light). Without a news time, a current digest with a
    /// NEEDS REPLY counts as news, as before. No digest, or Hourly Digest off: nothing new.
    public static func hasNews(at date: Date, digest: HourlyDigestInfo?, settings: AmikaSettings) -> Bool {
        guard settings.hourlyDigest, let digest else { return false }
        guard let newsAt = digest.newsAt else { return digest.needsReplyCount > 0 }
        return newsAt > date.addingTimeInterval(-3600) && newsAt <= date
    }

    /// Just the notifications to schedule (silent hours left out).
    public static func notifications(after now: Date, hours: Int = 24, calendar: Calendar, clock: HourClock,
                                     settings: AmikaSettings, mute: HourlyMute?, digest: HourlyDigestInfo?,
                                     bridge: Bool = true) -> [HourlyNotification] {
        plan(after: now, hours: hours, calendar: calendar, clock: clock, settings: settings, mute: mute, digest: digest, bridge: bridge)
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

/// The first hourly after quiet hours carries "Good morning." (docs/briefs/wrist.md part 1). Opening it is the
/// morning: the morning moment's sheet is not laid on top of it the same day (the 07:00 tap used to bring both).
public enum HourlyGreeting {
    /// Key under which the Watch keeps when the greeting hourly was last opened.
    public static let openedKey = "amika.hourly.greetingOpenedAt"

    public static func suppressesMorningSheet(openedAt: Date?, now: Date, calendar: Calendar) -> Bool {
        guard let openedAt, openedAt <= now else { return false }
        return HourlyMute.dayKey(openedAt, calendar: calendar) == HourlyMute.dayKey(now, calendar: calendar)
    }
}
