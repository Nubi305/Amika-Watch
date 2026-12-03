import Foundation

// M5 message triage: mirrors of amika-watch-bridge/bridge/schemas.py (MuteRequest ... MailSourcesResponse) and the
// badges the Phone and Watch show (spec 16.6). Mute, snooze and done are local to the Bridge: Gmail and Outlook are
// not changed. Each carries the time of the user's action; the newest write wins (spec 16.8).

/// Spec 4.9's high / medium / low. An unknown value reads as low ("If unsure ... urgency=low").
public enum Priority: String, Codable, Sendable, CaseIterable {
    case high, medium, low

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Priority(rawValue: raw) ?? .low
    }
}

public struct MuteRequest: Codable, Sendable, Equatable {
    public var senderEmail: String
    public var muted: Bool
    /// When the user acted, ISO 8601 with offset (`ISO8601.string`). nil: the Bridge's clock.
    public var updatedAt: String?

    enum CodingKeys: String, CodingKey { case senderEmail = "sender_email", muted, updatedAt = "updated_at" }

    public init(senderEmail: String, muted: Bool = true, updatedAt: String? = nil) {
        self.senderEmail = senderEmail
        self.muted = muted
        self.updatedAt = updatedAt
    }
}

public struct SnoozeRequest: Codable, Sendable, Equatable {
    public var threadId: String
    public var source: MessageSource
    /// Spec 16.6 "Snooze 1h". 0 = unsnooze.
    public var minutes: Int
    public var updatedAt: String?

    enum CodingKeys: String, CodingKey { case threadId = "thread_id", source, minutes, updatedAt = "updated_at" }

    public init(threadId: String, source: MessageSource, minutes: Int = 60, updatedAt: String? = nil) {
        self.threadId = threadId
        self.source = source
        self.minutes = minutes
        self.updatedAt = updatedAt
    }
}

public struct DoneRequest: Codable, Sendable, Equatable {
    public var threadId: String
    public var source: MessageSource
    /// false = undo. Local only: Gmail/Outlook are not marked read (spec 16.6).
    public var done: Bool
    public var updatedAt: String?

    enum CodingKeys: String, CodingKey { case threadId = "thread_id", source, done, updatedAt = "updated_at" }

    public init(threadId: String, source: MessageSource, done: Bool = true, updatedAt: String? = nil) {
        self.threadId = threadId
        self.source = source
        self.done = done
        self.updatedAt = updatedAt
    }
}

public struct DisconnectRequest: Codable, Sendable, Equatable {
    public var source: MessageSource

    public init(source: MessageSource) { self.source = source }
}

public struct DigestActionResponse: Codable, Sendable, Equatable {
    public var success: Bool
    /// false: a newer change from another device already won (last write wins). Not an error.
    public var applied: Bool
    public var updatedAt: String
    /// Snooze: when the thread comes back.
    public var until: String?
    public var error: String

    enum CodingKeys: String, CodingKey { case success, applied, updatedAt = "updated_at", until, error }

    public init(success: Bool, applied: Bool = true, updatedAt: String = "", until: String? = nil, error: String = "") {
        self.success = success
        self.applied = applied
        self.updatedAt = updatedAt
        self.until = until
        self.error = error
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        success = try c.decode(Bool.self, forKey: .success)
        applied = try c.decodeIfPresent(Bool.self, forKey: .applied) ?? success
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
        until = try c.decodeIfPresent(String.self, forKey: .until)
        error = try c.decodeIfPresent(String.self, forKey: .error) ?? ""
    }
}

public struct MailSourceStatus: Codable, Sendable, Equatable {
    public var source: MessageSource
    public var status: String
    /// Spec 16.6: "Show account email in Settings".
    public var accountEmail: String?
    public var lastSync: String?
    public var error: String

    enum CodingKeys: String, CodingKey {
        case source, status, accountEmail = "account_email", lastSync = "last_sync", error
    }

    /// What Settings shows next to the account (nil when there is nothing to say).
    public var badge: String? { MailBadge.text(source: source, status: status) }
}

public struct MailSourcesResponse: Codable, Sendable, Equatable {
    /// "none" (no mail connected, the default), "mock" (made-up threads) or "live": the Bridge's DIGEST_MODE.
    public var mode: String
    public var sources: [MailSourceStatus]
    public var mutedSenders: [String]

    enum CodingKeys: String, CodingKey { case mode, sources, mutedSenders = "muted_senders" }
}

/// Spec 16.6: the digest must show "Gmail disconnected" rather than fail silently.
public enum MailBadge {
    public static func text(source: MessageSource, status: String) -> String? {
        let name = source == .gmail ? "Gmail" : "Outlook"
        switch status {
        case "disconnected": return "\(name) disconnected - Reconnect"
        case "throttled": return "\(name) busy - retrying"
        case "error": return "\(name) unreachable - showing the last messages"
        case "syncing": return "Checking \(name)..."
        default: return nil  // connected, not_connected, mock, or a state this app does not know yet
        }
    }
}

extension MailBadge {
    /// Badges for the sources that need the user's eye, Gmail first.
    public static func badges(_ sourceStatus: [String: String]) -> [String] {
        MessageSource.allCases.compactMap { source in
            sourceStatus[source.rawValue].flatMap { text(source: source, status: $0) }
        }
    }

    /// mail-truth: the Bridge says no account is connected (every source "not_connected"). The hourly then says the
    /// time only. An empty status (an older Bridge, or mock mode) is not "no mail": it keeps the digest line.
    public static func noMailConnected(_ sourceStatus: [String: String]) -> Bool {
        !sourceStatus.isEmpty && sourceStatus.values.allSatisfy { $0 == "not_connected" }
    }
}

extension DigestResponse {
    /// Badges for the sources that need the user's eye, Gmail first.
    public var badges: [String] { MailBadge.badges(sourceStatus) }
    public var noMailConnected: Bool { MailBadge.noMailConnected(sourceStatus) }
}

extension DigestPush {
    /// The Watch's "Gmail disconnected - Reconnect" badges (spec 16.6), from the digest the iPhone passed on.
    public var badges: [String] { MailBadge.badges(sourceStatus) }
    public var noMailConnected: Bool { MailBadge.noMailConnected(sourceStatus) }
    /// What an empty Digest screen says instead of "All caught up" when that would not be true (spec 16.10): no mail
    /// connected, or an account that could not be read (its badge says which). nil: "All caught up" is true.
    public var emptyNote: String? {
        if noMailConnected { return MailBadge.noMail }
        return badges.isEmpty ? nil : badges.joined(separator: "\n")
    }
}

extension MailBadge {
    /// The Watch's empty Digest screen when no mail account is connected (mail-truth).
    public static let noMail = "No mail connected - connect Gmail or Outlook on the Mac"
}

/// A small badge on a digest row: a word plus an SF Symbol, never the symbol alone (spec 16.9).
public struct ItemBadge: Sendable, Equatable {
    public let label: String
    public let symbol: String
}

extension DigestText {
    /// Spec 16.6: the paperclip and the calendar invite.
    public static func badges(_ item: DigestItem) -> [ItemBadge] {
        var shown: [ItemBadge] = []
        if item.isInvite { shown.append(ItemBadge(label: "Invite", symbol: "calendar")) }
        if item.hasAttachment { shown.append(ItemBadge(label: "Attachment", symbol: "paperclip")) }
        return shown
    }
}
