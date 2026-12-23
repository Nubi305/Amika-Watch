import Foundation

/// Home's Morning card (docs/briefs/ship-fix.md 10). It is a morning card: there in the morning window (the hours
/// after quiet hours end) or while her line for the day waits, and never from noon on. The app asks again each
/// half minute with the clock's own time: before this the card's words were made when Home was last drawn and
/// stayed ("Good morning. It's 8am." at ten past eleven).
public enum MorningCard {
    /// The first hour the card is no longer shown.
    public static let endsAtHour = 12
    /// How often Home asks again (seconds): the card's time is never more than this behind the clock.
    public static let asksEvery: TimeInterval = 30

    public static func shows(now: Date, calendar: Calendar, settings: AmikaSettings, hasHerLine: Bool) -> Bool {
        guard calendar.component(.hour, from: now) < endsAtHour else { return false }
        return hasHerLine || MomentPolicy.inMorningWindow(MomentConditions(now: now, calendar: calendar, settings: settings))
    }
}
