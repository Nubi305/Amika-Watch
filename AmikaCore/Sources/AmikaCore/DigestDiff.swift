import Foundation

// What changed between two digests (spec 19.2: a NEW needs-reply gets the alert haptic) and what the digest banner
// says when the digest is old or the link is down (spec 4.4, 16.3, 16.10: never show stale as fresh).

public enum DigestDiff {
    /// NEEDS_REPLY items in `current` that were not NEEDS_REPLY in `previous` (matched by id): new threads, and
    /// threads that moved back to NEEDS_REPLY (they wrote again). With no previous digest there is nothing to compare
    /// against, so nothing counts as new (no buzz on the first sync or after Delete All).
    public static func newNeedsReply(previous: [DigestItem]?, current: [DigestItem]) -> [DigestItem] {
        guard let previous else { return [] }
        let before = Set(previous.filter { $0.urgency == .needsReply }.map(\.id))
        return current.filter { $0.urgency == .needsReply && !before.contains($0.id) }
    }

    /// The alert haptic for new NEEDS_REPLY (spec 19.2), or nil: nothing new, Haptics off, quiet hours, Focus or
    /// Theater Mode (spec 16.3: no haptic then). At the top of the hour HourlyPolicy's tap already says it.
    public static func alertHaptic(newItems: [DigestItem], at date: Date, calendar: Calendar, settings: AmikaSettings,
                                   conditions: DeviceConditions) -> HapticKind? {
        guard !newItems.isEmpty, settings.haptics else { return nil }
        if settings.quietHours.contains(date, calendar: calendar) || conditions.focusActive || conditions.theaterMode {
            return nil
        }
        return .alert
    }
}

/// The Watch keeps only the last 10 items, so a thread can drop off the list and come back (a snooze ending, the
/// 11th item rising). This remembers NEEDS_REPLY thread ids for a day, so only a really new one buzzes; a thread
/// seen as WAITING or DONE is forgotten, so it buzzes again when it needs a reply again. Codable for the Watch's
/// storage; it holds ids only, no message text (spec 2.7).
public struct NeedsReplyTracker: Sendable, Equatable, Codable {
    /// The Bridge keeps a digest at most 24 h (spec 16.8).
    public static let memory: TimeInterval = 24 * 3600

    public private(set) var lastSeen: [String: Date] = [:]
    public private(set) var hasBaseline = false

    public init() {}

    /// Takes a new digest; returns its NEEDS_REPLY items not seen before. The first digest is the baseline: nothing new.
    public mutating func update(with items: [DigestItem], now: Date) -> [DigestItem] {
        lastSeen = lastSeen.filter { now.timeIntervalSince($0.value) < Self.memory }
        var new: [DigestItem] = []
        for item in items {
            if item.urgency == .needsReply {
                if hasBaseline, lastSeen[item.id] == nil, !new.contains(where: { $0.id == item.id }) { new.append(item) }
                lastSeen[item.id] = now
            } else {
                lastSeen[item.id] = nil
            }
        }
        hasBaseline = true
        return new
    }

    /// Delete All My Amika Data (spec 16.8).
    public mutating func reset() {
        self = NeedsReplyTracker()
    }
}

/// How the iPhone / Bridge link looks from the screen showing the digest.
public enum DigestLink: Sendable, Equatable {
    case ok
    case failed(AmikaFailure)
    /// Spec 16.3: "Airplane Mode - Amika offline" + last digest, no retry loop.
    case airplane
}

public struct DigestBanner: Sendable, Equatable {
    public static let airplane = "Airplane Mode - Amika offline"

    /// What is wrong ("Bridge offline"); nil when only the digest is old.
    public var title: String?
    /// "Updated 1h ago - Tap to retry".
    public var detail: String
    public var tapToRetry: Bool

    /// The banner over the digest, or nil when the digest is current and the link is fine.
    /// `updatedAt`: when this device received the digest (local clock); nil if there is none.
    /// Rules: an age is shown whenever the digest is 15 minutes old or more, whatever the link (spec 4.4, 16.11);
    /// a failed link always shows its error and the age; Airplane Mode never offers a retry.
    public static func make(updatedAt: Date?, now: Date, link: DigestLink) -> DigestBanner? {
        let age = updatedAt.map { DigestText.freshness(updatedAt: $0, now: now) ?? updatedLine($0, now: now) }
        switch link {
        case .ok:
            guard let updatedAt, let stale = DigestText.freshness(updatedAt: updatedAt, now: now) else { return nil }
            return DigestBanner(title: nil, detail: "\(stale) - Tap to refresh", tapToRetry: true)
        case .airplane:
            return DigestBanner(title: airplane, detail: age ?? "No digest yet", tapToRetry: false)
        case .failed(let failure):
            let row = ErrorMatrix.row(failure)
            let retry = row.retry.allowsManualRetry
            let base = age ?? "No digest yet"
            return DigestBanner(title: row.watchText, detail: retry ? "\(base) - Tap to retry" : base, tapToRetry: retry)
        }
    }

    private static func updatedLine(_ updatedAt: Date, now: Date) -> String {
        let ago = TimeText.ago(updatedAt, now: now)
        return ago == "now" ? "Updated just now" : "Updated \(ago) ago"
    }
}
