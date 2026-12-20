import Foundation

// Done and Snooze on the Lock Screen countdown (research idea #3), as interactive App Intents. A tap is saved here,
// in the App Group, before anything else is done with it: the intent may run before the app is up, and what the person
// tapped must not be lost or undone. The app drains the taps (PhoneReminderCountdown) and answers each through her
// needs-you list. A Done is never rolled back: a reminder marked done before it was due stays done when it comes due.

public struct ReminderTap: Codable, Sendable, Equatable {
    public enum Action: String, Codable, Sendable { case done, snooze }
    public var bookingId: String
    public var action: Action
    public var at: TimeInterval

    public init(bookingId: String, action: Action, at: Date) {
        self.bookingId = bookingId
        self.action = action
        self.at = at.timeIntervalSince1970
    }
}

public struct ReminderTapLog: Codable, Sendable, Equatable {
    public static let storageKey = "amika.reminder.taps"
    /// Taps not yet answered by the app, oldest first; at most this many (the newest kept).
    public static let maxWaiting = 50
    /// A Done is remembered this long, so a reminder done early is closed when it comes due.
    public static let doneKept: TimeInterval = 8 * 86_400

    public private(set) var waiting: [ReminderTap] = []
    public private(set) var done: [String: TimeInterval] = [:]

    public init() {}

    /// Saves the tap. A second tap on the same reminder with the same action is the same tap.
    public mutating func record(_ tap: ReminderTap) {
        if tap.action == .done { done[tap.bookingId] = tap.at }
        guard !waiting.contains(where: { $0.bookingId == tap.bookingId && $0.action == tap.action }) else { return }
        waiting.append(tap)
        if waiting.count > Self.maxWaiting { waiting.removeFirst(waiting.count - Self.maxWaiting) }
    }

    /// The taps to answer now, and the log without them. A Snooze after a Done on the same reminder is dropped:
    /// Done stands.
    public mutating func drain(now: Date) -> [ReminderTap] {
        let taps = waiting.filter { $0.action == .done || done[$0.bookingId] == nil }
        waiting = []
        let t = now.timeIntervalSince1970
        done = done.filter { t - $0.value < Self.doneKept }
        return taps
    }

    /// Whether the reminder `bookingId` was marked done from the Lock Screen (within `doneKept`).
    public func isDone(_ bookingId: String) -> Bool { done[bookingId] != nil }

    public static func read(_ data: Data?) -> ReminderTapLog {
        data.flatMap { try? JSONDecoder().decode(ReminderTapLog.self, from: $0) } ?? ReminderTapLog()
    }
    public var encoded: Data? { try? JSONEncoder().encode(self) }
}
