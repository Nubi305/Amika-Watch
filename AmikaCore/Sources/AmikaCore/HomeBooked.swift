import Foundation

/// app-pro (the lead's order of 2026-12-24, from the person's phone: they asked her for an alarm, she confirmed it, and
/// no screen listed it, so they took it she had not done it): what she has set for them, on Home, always. Each alarm,
/// timer and reminder that has not rung, with its time, read from her hands' own ledger (HandsLedger: the one list her
/// words book into and cancel from), and words for when nothing is set. The rules here; the view is
/// AmikaPhone/Views/HomeBookedViews.swift.
public enum HomeBooked {
    public struct Row: Equatable, Sendable, Identifiable {
        public let id: String
        public let kind: HandsBooking.Kind
        /// "Alarm", "Gym alarm", "Pasta timer", "Water the ferns".
        public let title: String
        /// "Today at 4pm", "Tomorrow at 9:30am", "Thursday at 7am": the time in the words she says it in.
        public let when: String
        public var symbol: String {
            switch kind {
            case .alarm: return "alarm"
            case .timer: return "timer"
            case .reminder: return "bell"
            }
        }
        /// VoiceOver's name for the row's one button.
        public var cancelLabel: String { "Cancel \(title), \(when)" }
    }

    public static let title = "Set for you"
    public static let nothing = "Nothing is set"
    public static let nothingMore = "Ask her for an alarm, a timer or a reminder, and it shows here until it rings."
    /// iOS would not cancel it (an alarm AlarmKit kept): it stays in the list, and the list says so.
    public static let kept = "iOS would not cancel that one. It is still set."
    public static let whereItLives = "These ring from Amika. They are not in the Clock or Reminders apps."

    /// What has not rung, soonest first (the ledger keeps no time of booking, so "next to ring" is the order).
    public static func rows(_ booked: [HandsBooking], clock: HandsClock) -> [Row] {
        booked.filter { $0.fireAt > clock.now.timeIntervalSince1970 }
            .sorted { ($0.fireAt, $0.id) < ($1.fireAt, $1.id) }
            .map { Row(id: $0.id, kind: $0.kind, title: title($0), when: when($0.fireAt, clock: clock)) }
    }

    /// Home's one line: nothing, the one thing, or how many and the next.
    public static func summary(_ rows: [Row]) -> String {
        guard let next = rows.first else { return nothing }
        let first = "\(next.title), \(next.when.prefix(1).lowercased() + next.when.dropFirst())"
        return rows.count == 1 ? first : "\(rows.count) set. Next: \(first)"
    }

    static func title(_ booking: HandsBooking) -> String {
        let name = booking.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        switch booking.kind {
        case .alarm: return name.isEmpty ? "Alarm" : capital(name) + " alarm"
        case .timer: return name.isEmpty ? "Timer" : capital(name) + " timer"
        case .reminder:
            let text = booking.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? "Reminder" : capital(text)
        }
    }

    static func when(_ fireAt: TimeInterval, clock: HandsClock) -> String {
        let said = HandsTimer.spokenWhen(Date(timeIntervalSince1970: fireAt), clock: clock)
        if said.hasPrefix("at ") { return "Today " + said }
        if said.hasPrefix("on ") { return String(said.dropFirst(3)) }
        return capital(said)
    }

    private static func capital(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
