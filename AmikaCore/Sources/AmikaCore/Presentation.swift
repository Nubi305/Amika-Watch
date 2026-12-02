import Foundation

// What the screens and the complication show (spec 4.1, 4.3, 16.10, 19.4). No UI framework here: plain values.

public enum DigestFilter: String, Sendable, CaseIterable {
    case all, needsReply, waiting

    public func apply(_ items: [DigestItem]) -> [DigestItem] {
        switch self {
        case .all: items
        case .needsReply: items.filter { $0.urgency == .needsReply }
        case .waiting: items.filter { $0.urgency == .waiting }
        }
    }
}

public enum DigestText {
    public static let allCaughtUp = "All caught up. Nothing needs you."

    /// Phone search (spec 16.6, 19.3): name, subject or snippet, any case.
    public static func search(_ items: [DigestItem], query: String) -> [DigestItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return items }
        return items.filter {
            $0.senderName.localizedCaseInsensitiveContains(q) || $0.subject.localizedCaseInsensitiveContains(q)
                || $0.snippet.localizedCaseInsensitiveContains(q)
        }
    }

    /// The status pill: color + word + icon, never color alone (spec 16.9, 19.1).
    public static func pill(_ urgency: Urgency) -> (label: String, symbol: String, colorHex: String) {
        switch urgency {
        case .needsReply: ("NEEDS REPLY", "exclamationmark.circle.fill", "#FF453A")
        case .waiting: ("WAITING", "clock.fill", "#FFD60A")
        case .done: ("DONE", "checkmark.circle.fill", "#8E8E93")
        case .suspicious: ("SUSPICIOUS", "exclamationmark.shield.fill", "#FF9F0A")
        }
    }

    /// "+5 more on iPhone" (spec 8.3), or nil.
    public static func moreLine(_ count: Int) -> String? {
        count > 0 ? "+\(count) more on iPhone" : nil
    }

    /// Spec 4.4: a stale digest is never shown as fresh. nil while fresh (< 15 min), else "Updated 1h ago".
    public static func freshness(updatedAt: Date, now: Date) -> String? {
        let age = now.timeIntervalSince(updatedAt)
        guard age >= 15 * 60 else { return nil }
        return "Updated \(TimeText.ago(updatedAt, now: now)) ago"
    }
}

/// Complication / Smart Stack text (spec 4.3). Count and first names only, never message bodies (spec 17.7).
public enum ComplicationText {
    public static func circular(needsReply: Int) -> String { needsReply > 99 ? "99+" : "\(needsReply)" }

    public static func rectangular(hourLabel: String, needsReply: Int, names: [String]) -> String {
        guard needsReply > 0 else { return "\(hourLabel) - Amika: all caught up" }
        let first = names.prefix(2).map { $0.split(separator: " ").first.map(String.init) ?? $0 }
        let who = first.isEmpty ? "" : " - " + first.joined(separator: ", ")
        return "\(hourLabel) - Amika: \(needsReply) need\(needsReply == 1 ? "s" : "") you\(who)"
    }

    public static func inline(needsReply: Int) -> String {
        needsReply == 0 ? "Amika • all caught up" : "Amika • \(needsReply) need reply"
    }

    /// Corner: time plus a dot when something needs a reply.
    public static func cornerShowsDot(needsReply: Int) -> Bool { needsReply > 0 }

    /// First names of NEEDS_REPLY senders, newest first (the digest is already sorted).
    public static func names(from items: [DigestItem]) -> [String] {
        items.filter { $0.urgency == .needsReply }.map(\.senderName)
    }
}

// MARK: - avatar (spec 4.5)

public enum AvatarState: String, Sendable, CaseIterable {
    case idle, listening, thinking, talking, happy, sad, alert, surprised

    /// Unknown values from the Bridge or OpenAmika fall back to idle.
    public init(bridge value: String) {
        self = AvatarState(rawValue: value.lowercased()) ?? .idle
    }

    /// The Watch has 6 PNGs (amika_idle ... amika_alert). States without their own art borrow the closest one.
    public var assetName: String {
        switch self {
        case .idle, .sad: "amika_idle"
        case .listening: "amika_listening"
        case .thinking: "amika_thinking"
        case .talking: "amika_talking"
        case .happy: "amika_happy"
        case .alert, .surprised: "amika_alert"
        }
    }

    /// The frame to show at `elapsed` seconds: talking flaps the mouth every 0.3 s (talking/idle); with Reduce Motion
    /// the image stays still (spec 16.9, 19.1).
    public func frame(elapsed: TimeInterval, reduceMotion: Bool) -> String {
        guard self == .talking, !reduceMotion else { return assetName }
        return Int(elapsed / 0.3) % 2 == 0 ? "amika_talking" : "amika_idle"
    }
}

// MARK: - queue (spec 17.6)

/// Requests waiting for the iPhone to come back: at most 5, the oldest dropped.
public struct OfflineQueue<Element: Sendable>: Sendable {
    public private(set) var items: [Element] = []
    public let capacity: Int

    public init(capacity: Int = 5) {
        self.capacity = capacity
    }

    /// Adds one; returns the item dropped to make room, if any.
    @discardableResult
    public mutating func enqueue(_ item: Element) -> Element? {
        items.append(item)
        return items.count > capacity ? items.removeFirst() : nil
    }

    public mutating func drain() -> [Element] {
        defer { items.removeAll() }
        return items
    }

    public var isEmpty: Bool { items.isEmpty }
}

// MARK: - look phrases (spec 4.7, 16.5)

public enum LookIntent {
    /// What the user said, if it asks Amika to look. Front camera only for "look at me" / "look at my face" / "selfie".
    public static func camera(for utterance: String) -> CameraSide? {
        let text = utterance.lowercased()
        let front = ["look at me", "look at my face", "selfie"]
        if front.contains(where: text.contains) { return .front }
        let back = ["amika, look", "amika look", "what do you see", "take a look", "look at this", "look around"]
        if back.contains(where: text.contains) { return .back }
        return nil
    }
}
