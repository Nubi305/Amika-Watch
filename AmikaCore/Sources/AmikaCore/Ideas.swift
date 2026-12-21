import Foundation

// Quick Idea (steal list #17) and Send to Phone (#35). docs/V15_DESIGN.md section 7.
//
// An idea goes Watch -> iPhone (WC `quick_idea`) -> Bridge (`POST /ideas`). Each hop keeps it in an IdeaOutbox until
// the next hop confirms it (the iPhone's `quick_idea_ack`, the Bridge's 200/201), so an idea dictated with the iPhone
// away, or the PC off, is sent later and never lost to a full queue of other requests. The idea's id travels with it,
// so a resend is harmless: the iPhone and the Bridge both drop duplicates.

public struct QuickIdea: Codable, Sendable, Equatable, Identifiable {
    public static let maxLength = 1000

    public var id: String
    public var text: String
    public var createdAt: Date

    public init(id: String = UUID().uuidString, text: String, createdAt: Date) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
    }

    /// Dictated text made ready to send: trimmed, cut to 1000 Unicode code points (what the Bridge counts: Python
    /// `len`), never splitting a character. nil when nothing is left.
    public static func make(_ text: String, at date: Date, id: String = UUID().uuidString) -> QuickIdea? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return QuickIdea(id: id, text: trimmed.prefix(units: maxLength, \.unicodeScalars.count), createdAt: date)
    }
}

extension String {
    /// The longest run of whole characters from the start whose `measure` stays within `units`.
    func prefix(units: Int, _ measure: (Substring) -> Int) -> String {
        var used = 0
        var end = startIndex
        for index in indices {
            let size = measure(self[index...index])
            if used + size > units { break }
            used += size
            end = self.index(after: index)
        }
        return String(self[..<end])
    }
}

/// What a hop does with an idea the next hop refused.
public enum IdeaDelivery {
    /// True when sending it again cannot work (the Bridge refused the idea itself: 400, 413, 422), so the relay drops
    /// it and moves on instead of blocking every newer idea. Auth, rate limits, timeouts and outages are retried.
    public static func isPermanentRejection(_ error: Error) -> Bool {
        if heldForCare(error) { return true }  // idea-care: held for care is a 422 too
        guard case BridgeError.badStatus(let code) = error else { return false }
        return (400..<500).contains(code) && ![401, 403, 408, 429].contains(code)
    }
}

/// Ideas waiting for the next hop. Kept on disk by the app (Codable). Oldest first.
public struct IdeaOutbox: Codable, Sendable, Equatable {
    /// Far above a day of ideas; past it the oldest is dropped (and the app says so) rather than growing forever.
    public static let capacity = 200

    public private(set) var pending: [QuickIdea] = []

    public init() {}

    /// Adds an idea; a second copy of the same id is ignored. Returns the idea dropped to make room, if any.
    @discardableResult
    public mutating func add(_ idea: QuickIdea) -> QuickIdea? {
        guard !pending.contains(where: { $0.id == idea.id }) else { return nil }
        pending.append(idea)
        return pending.count > Self.capacity ? pending.removeFirst() : nil
    }

    /// The next hop has it: forget it here.
    public mutating func acknowledge(_ id: String) {
        pending.removeAll { $0.id == id }
    }

    public var isEmpty: Bool { pending.isEmpty }
    public var count: Int { pending.count }

    /// "1 idea waiting for iPhone" / "3 ideas waiting for iPhone"; nil when none wait.
    public func waitingLine(for hop: String) -> String? {
        switch pending.count {
        case 0: nil
        case 1: "1 idea waiting for \(hop)"
        default: "\(pending.count) ideas waiting for \(hop)"
        }
    }
}

// MARK: - Bridge models (amika-watch-bridge/bridge/ideas.py)

public struct IdeaRequest: Codable, Sendable, Equatable {
    public var id: String
    public var text: String
    public var createdAt: String
    public var source: String

    enum CodingKeys: String, CodingKey {
        case id, text, source, createdAt = "created_at"
    }

    public init(id: String, text: String, createdAt: String, source: String = "watch") {
        self.id = id
        self.text = text
        self.createdAt = createdAt
        self.source = source
    }

    public init(_ idea: QuickIdea, source: String = "watch", timeZone: TimeZone = .current) {
        self.init(id: idea.id, text: idea.text, createdAt: ISO8601.string(idea.createdAt, timeZone: timeZone), source: source)
    }
}

public struct IdeaRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var text: String
    public var source: String
    public var createdAt: String
    public var receivedAt: String

    enum CodingKeys: String, CodingKey {
        case id, text, source, createdAt = "created_at", receivedAt = "received_at"
    }
}

public struct IdeaResponse: Codable, Sendable, Equatable {
    public var idea: IdeaRecord
    public var duplicate: Bool
}

public struct IdeasList: Codable, Sendable, Equatable {
    public var ideas: [IdeaRecord]
}

// MARK: - Send to Phone (#35)

/// An answer the user sends from the Watch to the iPhone: it lands in Chat, on the clipboard, and as a notification.
public struct PhoneHandoff: Sendable, Equatable {
    /// In UTF-16 code units, which is how a binary plist stores non-ASCII text (2 bytes each): at most about 8 KB of
    /// text, so the WC message stays under the 10 KB sendMessage limit (spec 22.2) for any script or emoji.
    public static let maxLength = 4000

    public var id: String
    public var text: String
    public var timestamp: TimeInterval

    public init(id: String = UUID().uuidString, text: String, timestamp: TimeInterval) {
        self.id = id
        self.text = text.prefix(units: Self.maxLength, \.utf16.count)
        self.timestamp = timestamp
    }

    /// The local notification's body: the first 120 characters.
    public var notificationBody: String {
        text.count > 120 ? String(text.prefix(119)) + "…" : text
    }
}

/// Query-string value encoding that keeps "+" in a time offset from turning into a space.
enum QueryValue {
    static func encode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~:")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
