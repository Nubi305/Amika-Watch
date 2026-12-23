// Review 52 (stale morning facts): her morning line can be booked days ahead (SpeaksFirstPlan.eventDays), but the
// day's facts it adds (MorningDay: the weather, the day's events) are only as good as when they were read. So the facts
// go into a line only when it rings within `factsAhead`; a line booked further ahead says only her greeting. While the
// app is next in front, a line coming within `factsAhead` is re-written with the facts read then, and again when those
// are `refreshAfter` old. A line that rang with no fresh facts (nothing re-wrote it) speaks the day read when it is
// opened, never facts from days before.
import Foundation

public enum MorningFresh {
    /// The day's facts go into a morning line only when it rings within this of when they are read.
    public static let factsAhead: TimeInterval = 24 * 3600
    /// Facts this old (before the line rings) are read again.
    public static let refreshAfter: TimeInterval = 6 * 3600

    /// Whether the facts read at `now` may go into a line ringing at `ring`.
    public static func addsFacts(ring: Date, now: Date) -> Bool {
        ring > now && ring.timeIntervalSince(now) <= factsAhead
    }

    /// The pending morning lines to re-write at `now`: inside `factsAhead`, with their greeting kept, and with no facts
    /// yet or facts `olderThan` old (the nightly pass has just read the day: 0). Soonest first.
    public static func due(_ ledger: SpeaksFirstLedger, now: Date, olderThan: TimeInterval = refreshAfter) -> [SpeaksFirstBooking] {
        ledger.bookings.filter { b in
            b.kind == .morning && !b.filed && b.greeting != nil && addsFacts(ring: b.fireDate, now: now)
                && (b.factsAt.map { now.timeIntervalSince($0) >= olderThan } ?? true)
        }.sorted { $0.fireDate < $1.fireDate }
    }

    /// The morning lines that have rung by `now`, not filed yet, whose words carry no facts read within `refreshAfter`
    /// before they rang: opened, they speak the day read then (their greeting and the facts read at the opening).
    public static func staleRung(_ ledger: SpeaksFirstLedger, now: Date) -> [SpeaksFirstBooking] {
        ledger.rung(at: now).filter { b in
            b.kind == .morning && b.greeting != nil
                && (b.factsAt.map { b.fireDate.timeIntervalSince($0) > refreshAfter } ?? true)
        }
    }
}
