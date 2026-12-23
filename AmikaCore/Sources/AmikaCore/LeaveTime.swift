import Foundation

// docs/briefs/remind-me.md item 3: leave-time nudges. For a calendar event with an address, when places and location
// are on: one notification at travel time plus 10 minutes ("Leave in 10 to be at 'Dentist' by 3."), from MapKit's
// ETA when the event is within 3 hours; re-checked once, 30 minutes before it is due. The ETA comes through
// `LeaveTimeETA` (MapKit in the app, a fake in tests). The plan is made while the app is in front: nothing runs in
// the background that iOS would kill, so the re-check happens only if the app is opened in that half hour.

/// How long it takes to get to `address`, arriving by `arrival`, in seconds; nil when it cannot be told.
public protocol LeaveTimeETA: Sendable {
    func seconds(to address: String, arrivingBy arrival: Date) async -> TimeInterval?
}

/// One leave-time nudge as booked.
public struct LeaveNudge: Codable, Sendable, Equatable {
    /// The event's key: its start and a hash of its title (never its words).
    public var key: String
    public var title: String
    public var address: String
    public var start: Date
    public var fireAt: Date
    public var rechecked: Bool
    /// awake-2 (LeaveAway): when the place it was planned from was last seen; nil: planned by an older build.
    public var fromAt: Date? = nil
    /// awake-2: what the line says about that place (an old one, home by the hour) or the time left; nil: nothing.
    public var note: LeaveAway.Note? = nil
    /// awake-2 step 5 (LeaveAnswers): what they answered on the nudge; nil: nothing yet.
    public var answer: LeaveAnswer? = nil

    /// The notification's id, under ReminderPlan's prefix so Delete All (ReminderBooking.wipe) removes it.
    public var identifier: String { ReminderPlan.prefix + "leave-" + key }
}

public enum LeaveTime {
    /// The nudge comes this long before they must leave.
    public static let lead: TimeInterval = 10 * 60
    /// Only events starting within this long are planned.
    public static let window: TimeInterval = 3 * 3600
    /// The one re-check, this long before the nudge is due.
    public static let recheckBefore: TimeInterval = 30 * 60

    static func hash(_ s: String) -> String {
        var h: UInt32 = 2_166_136_261
        for b in s.utf8 { h = (h ^ UInt32(b)) &* 16_777_619 }
        return String(h, radix: 16)
    }

    public static func key(_ e: CalendarEvent) -> String { "\(Int(e.start.timeIntervalSince1970))-\(hash(e.title))" }

    /// The events that may get a nudge: timed, with an address, starting after `now` and within the window.
    public static func candidates(_ events: [CalendarEvent], now: Date) -> [CalendarEvent] {
        events.filter { e in
            let address = (e.location ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return !e.isAllDay && !address.isEmpty && e.start > now && e.start.timeIntervalSince(now) <= window
        }
    }

    /// The nudge for `event` with this travel time, or nil when it would already be due (they must leave now or have
    /// left: a nudge then only nags) or the travel time is not a time.
    public static func nudge(_ event: CalendarEvent, eta: TimeInterval, now: Date, rechecked: Bool = false) -> LeaveNudge? {
        guard eta.isFinite, eta >= 0, let address = event.location?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty else { return nil }
        let fire = event.start.addingTimeInterval(-eta - lead)
        guard fire > now else { return nil }
        return LeaveNudge(key: key(event), title: event.title, address: address, start: event.start, fireAt: fire, rechecked: rechecked)
    }

    /// "Leave in 10 to be at 'Dentist' by 3." `hideWords`, or a title that is no everyday plan: "Leave in 10 to be there by 3."
    /// The title is outside text (OutsideWords); the address is only asked of Maps, never said.
    public static func line(_ n: LeaveNudge, timeZone: TimeZone, hideWords: Bool = false, care: CareSubjects = .none) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let by = MorningDay.time(n.start, cal)
        guard !hideWords, let title = OutsideWords.plan(n.title, care: care) else { return "Leave in 10 to be there by \(by)." }
        return "Leave in 10 to be at \(title) by \(by)."
    }

    /// The nudge's notification: her name, her line, time-sensitive.
    public static func notification(_ n: LeaveNudge, timeZone: TimeZone, hideWords: Bool = false,
                                    care: CareSubjects = .none) -> ReminderNotification {
        ReminderNotification(identifier: n.identifier, fireDate: n.fireAt, title: HerReminder.title,
                             body: line(n, timeZone: timeZone, hideWords: hideWords, care: care), interruption: .timeSensitive)
    }

    /// Whether the one re-check is due for `n` now.
    public static func recheckDue(_ n: LeaveNudge, now: Date) -> Bool {
        !n.rechecked && now >= n.fireAt.addingTimeInterval(-recheckBefore) && now < n.fireAt
    }

    /// What the app does with what it booked and what the calendar holds now.
    public struct Plan: Sendable, Equatable {
        /// Book (or book again: the same id replaces it).
        public var book: [LeaveNudge] = []
        /// Withdraw: the event is gone, moved out of reach, lost its address, or it is too late now.
        public var cancel: [String] = []
        /// What is kept after this plan (for the next one).
        public var kept: [LeaveNudge] = []
    }

    /// The plan at `now`: a nudge for each candidate not yet booked, and the one re-check of those booked whose time is
    /// near (a new ETA moves it, or withdraws it when it is now too late). Off (places, location or the calendar):
    /// call it with no events, and everything booked is withdrawn.
    /// Review 52, MUST 2 (ruling D-65701): in a care episode (or its hold) the nudges are extras: none is booked, and
    /// those booked that have not rung are withdrawn; Maps is asked nothing. They come back with the next plan after it.
    public static func plan(events: [CalendarEvent], booked: [LeaveNudge], now: Date, eta: any LeaveTimeETA,
                            care: Bool) async -> Plan {
        guard care else { return await plan(events: events, booked: booked, now: now, eta: eta) }
        return inCare(booked: booked, now: now)
    }

    /// What a care episode does to the nudges booked: those still to ring are withdrawn, nothing is kept.
    public static func inCare(booked: [LeaveNudge], now: Date) -> Plan {
        var plan = Plan()
        plan.cancel = booked.filter { $0.fireAt > now }.map(\.identifier)
        return plan
    }

    public static func plan(events: [CalendarEvent], booked: [LeaveNudge], now: Date, eta: any LeaveTimeETA) async -> Plan {
        var plan = Plan()
        let live = candidates(events, now: now)
        let liveKeys = Set(live.map(key))
        for old in booked where !liveKeys.contains(old.key) || old.fireAt <= now {
            if old.fireAt > now { plan.cancel.append(old.identifier) }  // a fired one is left alone
        }
        for event in live {
            let k = key(event)
            if let old = booked.first(where: { $0.key == k && $0.fireAt > now && $0.address == (event.location ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }) {
                guard recheckDue(old, now: now) else { plan.kept.append(old); continue }
                if let s = await eta.seconds(to: old.address, arrivingBy: event.start) {
                    if let again = nudge(event, eta: s, now: now, rechecked: true) {
                        plan.book.append(again)
                        plan.kept.append(again)
                    } else {
                        plan.cancel.append(old.identifier)  // too late to nudge now: no nag
                    }
                } else {
                    plan.kept.append(LeaveNudge(key: old.key, title: old.title, address: old.address, start: old.start,
                                                fireAt: old.fireAt, rechecked: true))  // no ETA now: the first stands
                }
                continue
            }
            if let old = booked.first(where: { $0.key == k && $0.fireAt > now }) { plan.cancel.append(old.identifier) }
            guard let s = await eta.seconds(to: (event.location ?? "").trimmingCharacters(in: .whitespacesAndNewlines), arrivingBy: event.start),
                  let n = nudge(event, eta: s, now: now) else { continue }
            plan.book.append(n)
            plan.kept.append(n)
        }
        plan.cancel = plan.cancel.filter { id in !plan.book.contains { $0.identifier == id } }
        return plan
    }
}
