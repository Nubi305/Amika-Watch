import Foundation

// Spoken and shown time (spec 4.1, 4.4, 16.7). Always from the system calendar and time zone, never a fixed offset.

public enum HourClock: Sendable, Equatable {
    case twelve, twentyFour

    /// The user's 12h/24h setting, read from the locale's "j" (preferred hour) pattern.
    public static func preferred(locale: Locale = .current) -> HourClock {
        let pattern = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale) ?? "h a"
        // Quoted text is literal ("HH 'Uhr'" in German): its letters are not pattern symbols.
        let symbols = pattern.split(separator: "'", omittingEmptySubsequences: false).enumerated()
            .filter { $0.offset % 2 == 0 }.map(\.element).joined()
        return symbols.contains("a") || symbols.contains("h") || symbols.contains("K") ? .twelve : .twentyFour
    }
}

public enum TimeText {
    /// "3pm", "3:15pm", "12am" in 12h; "15:00", "03:15" in 24h. Spec 16.7: "If system is 12h, say 3pm, not 15:00."
    public static func spoken(_ date: Date, calendar: Calendar, clock: HourClock) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0
        let minute = parts.minute ?? 0
        switch clock {
        case .twelve:
            let h12 = hour % 12 == 0 ? 12 : hour % 12
            let suffix = hour < 12 ? "am" : "pm"
            return minute == 0 ? "\(h12)\(suffix)" : "\(h12):\(twoDigits(minute))\(suffix)"
        case .twentyFour:
            return "\(twoDigits(hour)):\(twoDigits(minute))"
        }
    }

    /// What she says at the top of the hour (spec 4.4 step 6): "It's 3pm. You have 2 that need you: …".
    /// `digestSummary` is nil when Hourly Digest is off; `includeTime` false when Hourly Time Voice is off.
    /// `greeting`: the first hour after quiet hours opens with "Good morning." (docs/briefs/wrist.md part 1).
    public static func hourlyAnnouncement(at date: Date, calendar: Calendar, clock: HourClock,
                                          includeTime: Bool, digestSummary: String?, greeting: Bool = false) -> String {
        var parts: [String] = greeting ? [greetingLine] : []
        if includeTime { parts.append("It's \(spoken(date, calendar: calendar, clock: clock)).") }
        if let digestSummary, !digestSummary.isEmpty { parts.append(digestSummary) }
        return parts.joined(separator: " ")
    }

    public static let greetingLine = "Good morning."

    /// Digest header (spec 4.1 screen 2): "2pm Digest - 2 need you" / "2pm Digest - All caught up".
    public static func digestHeader(at date: Date, needsReply: Int, calendar: Calendar, clock: HourClock) -> String {
        var hourOnly = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        hourOnly.minute = 0
        let top = calendar.date(from: hourOnly) ?? date
        let tail = needsReply == 0 ? "All caught up" : "\(needsReply) need\(needsReply == 1 ? "s" : "") you"
        return "\(spoken(top, calendar: calendar, clock: clock)) Digest - \(tail)"
    }

    /// Date line on the Watch home (spec 4.1): "Tue, Dec 1" in en-US, the locale's own order elsewhere.
    public static func shortDate(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return formatter.string(from: date)
    }

    /// "now", "5m", "2h", "3d" (digest rows, spec 4.1).
    public static func ago(_ then: Date, now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(then))
        switch seconds {
        case ..<60: return "now"
        case ..<3600: return "\(Int(seconds / 60))m"
        case ..<86_400: return "\(Int(seconds / 3600))h"
        default: return "\(Int(seconds / 86_400))d"
        }
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}

/// The 24 top-of-hour moments ahead (spec 4.3, 17.7), DST-safe (spec 16.7: "not skip/duplicate"):
/// - spring forward: the hour that does not exist (2am) is not announced;
/// - fall back: the clock shows 1am twice; it is announced once, at the first.
/// The zone is whatever the calendar says now, so after travel the hours follow the new zone.
public enum HourlySchedule {
    public static func nextHours(after date: Date, count: Int = 24, calendar: Calendar) -> [Date] {
        var out: [Date] = []
        var cursor = date
        var lastLabel: DateComponents?
        while out.count < count {
            guard let next = calendar.nextDate(after: cursor, matching: DateComponents(minute: 0, second: 0),
                                               matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward)
            else { break }
            cursor = next
            let label = calendar.dateComponents([.year, .month, .day, .hour], from: next)
            if label == lastLabel { continue }  // the repeated clock hour of a fall-back night
            lastLabel = label
            out.append(next)
        }
        return out
    }
}
