import Foundation

// The complication and Smart Stack timeline (spec 2.4, 2.5, 4.3, 17.7). WidgetKit itself lives in the Watch target;
// this builds what its entries show, so the hour arithmetic (DST, travel), the privacy rule and the reload budget are
// tested here.

public enum ComplicationFamily: String, Sendable, Codable, CaseIterable {
    case circular, rectangular, corner, inline
}

/// What a timeline entry may know about a digest: the NEEDS REPLY count and at most two first names.
/// Never subjects, snippets, emails or last names: WidgetKit keeps timeline entries on disk (spec 4.3, 17.7).
public struct ComplicationDigest: Sendable, Equatable, Codable {
    public var digestId: String
    public var needsReplyCount: Int
    public private(set) var firstNames: [String]
    /// When this device received it, on the local clock (the PC's clock may be off, spec 18.7).
    public var receivedAt: Date

    public init(digestId: String, needsReplyCount: Int, names: [String], receivedAt: Date) {
        self.digestId = digestId
        self.needsReplyCount = max(0, needsReplyCount)
        self.firstNames = Self.firstNames(names)
        self.receivedAt = receivedAt
    }

    public init(digest: DigestResponse, receivedAt: Date) {
        self.init(digestId: digest.digestId, needsReplyCount: digest.needsReplyCount,
                  names: ComplicationText.names(from: digest.items), receivedAt: receivedAt)
    }

    public init(push: DigestPush, receivedAt: Date) {
        self.init(digestId: push.digestId, needsReplyCount: push.needsReplyCount,
                  names: ComplicationText.names(from: push.items), receivedAt: receivedAt)
    }

    /// "Sarah Lee" -> "Sarah"; "Chen, Mike" (Outlook's "Last, First") -> "Mike"; "mike@example.org" -> "mike";
    /// "sarah.lee@corp.com" -> "sarah"; the same person once; at most two.
    static func firstNames(_ names: [String]) -> [String] {
        var out: [String] = []
        for name in names {
            let given = name.split(separator: ",", maxSplits: 1).dropFirst().first.map(String.init) ?? name
            guard let word = given.split(whereSeparator: \.isWhitespace).first ?? name.split(whereSeparator: \.isWhitespace).first
            else { continue }
            var first = String(word)
            if let at = first.firstIndex(of: "@") {
                first = String(first[..<at]).split(whereSeparator: { ".-_+".contains($0) }).first.map(String.init) ?? ""
            }
            first = first.trimmingCharacters(in: CharacterSet(charactersIn: ",;\"'<>()[]"))
            if !first.isEmpty, !out.contains(first) { out.append(first) }
            if out.count == 2 { break }
        }
        return out
    }
}

public struct ComplicationEntry: Sendable, Equatable, Codable {
    /// WidgetKit shows this entry from this moment on.
    public var date: Date
    /// The hour this entry stands for: "3pm" or "15:00", in the calendar's zone (spec 16.7).
    public var hourLabel: String
    /// nil until a digest has arrived: the face then says so instead of claiming "all caught up".
    public var needsReplyCount: Int?
    public var firstNames: [String]
    public var digestId: String?
    /// "2h ago" once the digest is older than one hourly cycle at this entry's time; nil while current (spec 4.4:
    /// never show stale as fresh).
    public var staleLabel: String?
    /// Placeholder / snapshot sample data, not the user's digest.
    public var isSample: Bool

    public init(date: Date, hourLabel: String, needsReplyCount: Int?, firstNames: [String], digestId: String?,
                staleLabel: String?, isSample: Bool) {
        self.date = date
        self.hourLabel = hourLabel
        self.needsReplyCount = needsReplyCount
        self.firstNames = firstNames
        self.digestId = digestId
        self.staleLabel = staleLabel
        self.isSample = isSample
    }

    /// The text for one family (spec 4.3).
    public func text(_ family: ComplicationFamily) -> String {
        let stale = staleLabel.map { " · \($0)" } ?? ""
        switch family {
        case .circular:
            return needsReplyCount.map { ComplicationText.circular(needsReply: $0) } ?? "–"
        case .rectangular:
            guard let count = needsReplyCount else { return "\(hourLabel) - Amika: no digest yet" }
            return ComplicationText.rectangular(hourLabel: hourLabel, needsReply: count, names: firstNames) + stale
        case .corner:
            return hourLabel
        case .inline:
            guard let count = needsReplyCount else { return "Amika" }
            return ComplicationText.inline(needsReply: count) + stale
        }
    }

    /// Corner family: the dot when something needs a reply (spec 4.3).
    public var showsDot: Bool { (needsReplyCount ?? 0) > 0 }
}

public struct ComplicationTimeline: Sendable, Equatable {
    /// An entry for now, then one at each of the next 24 tops of the hour (spec 4.3, 17.7), plus one at the moment
    /// the digest goes stale when that falls between them.
    public var entries: [ComplicationEntry]
    /// For WidgetKit's `.after(reloadAfter)` policy (spec 17.7: not `.never`, not `.atEnd`): the next top of the hour.
    public var reloadAfter: Date

    public static let hoursAhead = 24
    /// One hourly cycle plus the 15-minute digest cache (spec 16.11). An entry further than this from the digest it
    /// shows carries a stale label.
    public static let staleAfter: TimeInterval = 75 * 60

    /// The timeline to hand WidgetKit. The first entry is dated `now` (current hour's label), so the face never
    /// depends on what WidgetKit shows before a timeline's first entry (not checked on a device).
    public static func build(now: Date, digest: ComplicationDigest?, calendar: Calendar, clock: HourClock) -> ComplicationTimeline {
        let hours = HourlySchedule.hoursAhead(after: now, count: hoursAhead, calendar: calendar)
        var dates = [now] + hours
        // The digest turns stale between two tops of the hour: an entry at that moment, so the age shows on time.
        if let digest, let last = hours.last {
            let staleAt = digest.receivedAt.addingTimeInterval(staleAfter)
            if staleAt > now, staleAt < last, !dates.contains(staleAt) { dates.append(staleAt) }
        }
        let entries = dates.sorted().map { entry(at: $0, digest: digest, calendar: calendar, clock: clock) }
        return ComplicationTimeline(entries: entries, reloadAfter: hours.first ?? now.addingTimeInterval(3600))
    }

    /// `placeholder(in:)`: the widget gallery's sample (spec 17.7: Amika + "2 need you", never empty).
    public static func placeholder(now: Date, calendar: Calendar, clock: HourClock) -> ComplicationEntry {
        ComplicationEntry(date: now, hourLabel: hourLabel(now, calendar: calendar, clock: clock), needsReplyCount: 2,
                          firstNames: ["Sarah", "Mike"], digestId: nil, staleLabel: nil, isSample: true)
    }

    /// `getSnapshot`: the sample in the gallery preview or before any digest; the user's current entry otherwise.
    public static func snapshot(now: Date, digest: ComplicationDigest?, isPreview: Bool, calendar: Calendar,
                                clock: HourClock) -> ComplicationEntry {
        guard !isPreview, let digest else { return placeholder(now: now, calendar: calendar, clock: clock) }
        return entry(at: now, digest: digest, calendar: calendar, clock: clock)
    }

    /// "3pm" for any moment between 3:00 and 3:59 local time.
    public static func hourLabel(_ date: Date, calendar: Calendar, clock: HourClock) -> String {
        let top = calendar.dateInterval(of: .hour, for: date)?.start ?? date
        return TimeText.spoken(top, calendar: calendar, clock: clock)
    }

    static func entry(at date: Date, digest: ComplicationDigest?, calendar: Calendar, clock: HourClock) -> ComplicationEntry {
        var stale: String?
        if let digest, date.timeIntervalSince(digest.receivedAt) >= staleAfter {
            stale = "\(TimeText.ago(digest.receivedAt, now: date)) ago"
        }
        return ComplicationEntry(date: date, hourLabel: hourLabel(date, calendar: calendar, clock: clock),
                                 needsReplyCount: digest?.needsReplyCount, firstNames: digest?.firstNames ?? [],
                                 digestId: digest?.digestId, staleLabel: stale, isSample: false)
    }
}

/// Spec 17.7: call `reloadAllTimelines()` at most 4 times an hour, and only when there is something new.
/// "New" is a digest_id not yet shown, or a new time zone or 12/24h clock (the entries' hour labels depend on them,
/// spec 16.7 travel). A refused reload is not forgotten: the same key is allowed once the budget frees up.
/// Codable so the app can keep it between launches.
public struct ComplicationReloadGuard: Sendable, Equatable, Codable {
    public static let maxPerHour = 4
    public private(set) var lastReloadKey: String?
    public private(set) var recentReloads: [Date] = []

    public init() {}

    /// True when the caller should reload now; the reload is then counted.
    public mutating func shouldReload(digestId: String, timeZone: TimeZone, clock: HourClock, now: Date) -> Bool {
        let key = "\(digestId)|\(timeZone.identifier)|\(clock == .twelve ? "12h" : "24h")"
        recentReloads = recentReloads.filter { $0 <= now && now.timeIntervalSince($0) < 3600 }
        guard key != lastReloadKey, recentReloads.count < Self.maxPerHour else { return false }
        lastReloadKey = key
        recentReloads.append(now)
        return true
    }
}
