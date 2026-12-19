import Foundation

// The Watch's outbox (research idea #3: reminders that land). What the iPhone has for the wrist while the Watch is out
// of reach waits here instead of being dropped: the newest `maxKept`, each at most `maxAge`, sent in the order they
// were made when the Watch is back in reach. Only what is still true later waits: her needs-you list (the newest
// snapshot replaces an older one) and a reminder set on the wrist (one per reminder).
// A turn's reply parts never wait here: they have their own resend (ReplyLinkMessage).

public struct WatchOutbox: Codable, Sendable, Equatable {
    public static let storageKey = "amika.watch.outbox"
    public static let maxKept = 50
    public static let maxAge: TimeInterval = 24 * 3600

    public struct Entry: Codable, Sendable, Equatable {
        public var key: String
        public var at: TimeInterval
        /// The message's wire dictionary, as a property list.
        public var payload: Data
    }

    public private(set) var entries: [Entry] = []

    public init() {}

    /// What a message waits under, or nil when it does not wait (it is dropped as before).
    public static func key(for message: WCMessage) -> String? {
        switch message {
        case .needsYou(.push): "needs-you"
        case .reminderSet(let push): "reminder:" + push.id
        default: nil
        }
    }

    /// Keeps `payload` under `key`; a newer one under the same key replaces the older. The newest `maxKept` stay.
    public mutating func keep(key: String, payload: Data, now: Date) {
        entries.removeAll { $0.key == key }
        entries.append(Entry(key: key, at: now.timeIntervalSince1970, payload: payload))
        if entries.count > Self.maxKept { entries.removeFirst(entries.count - Self.maxKept) }
    }

    /// The Watch is back in reach: what is to be sent, oldest first, within `maxAge`; the outbox is then empty.
    public mutating func flush(now: Date) -> [Data] {
        let t = now.timeIntervalSince1970
        let due = entries.filter { t - $0.at <= Self.maxAge }.map(\.payload)
        entries = []
        return due
    }

    public var isEmpty: Bool { entries.isEmpty }

    public static func read(_ data: Data?) -> WatchOutbox {
        data.flatMap { try? JSONDecoder().decode(WatchOutbox.self, from: $0) } ?? WatchOutbox()
    }
    public var encoded: Data? { try? JSONEncoder().encode(self) }

    /// A wire dictionary as a property list, and back (WCMessage.dictionary is property-list types only).
    public static func payload(_ message: WCMessage) -> Data? {
        try? PropertyListSerialization.data(fromPropertyList: message.dictionary(), format: .binary, options: 0)
    }
    public static func message(_ payload: Data) -> WCMessage? {
        guard let d = (try? PropertyListSerialization.propertyList(from: payload, format: nil)) as? [String: Any] else { return nil }
        return WCMessage(dictionary: d)
    }
}
