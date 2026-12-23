import Foundation

// docs/briefs/awake-2.md step 1: leave-time nudges go on with the app closed. LeaveTime plans from where they are
// now; here is the rule for a wake that may bring no place at all. The last place the iPhone saw is kept with its
// age and planned from; a nudge that is booked is never withdrawn because a place (or the calendar's answer) was
// missing; a nudge planned from an old place says so ("That's from where you were at 2:05."). When they have moved
// since a nudge was planned, the travel time is asked again and the nudge moves with it.
// The app's part is PhoneLeaveTime (Apple-only): it reads the calendar, asks MapKit from `Origin`, and books.

/// The last place the iPhone saw them at, kept on the device only (D-009): never in a note, a log line or her prompt.
public struct KnownPlace: Codable, Sendable, Equatable {
    public var latitude: Double
    public var longitude: Double
    /// When they were last seen here.
    public var at: Date
    /// When they were first seen here, this stay (a later fix within `LeaveAway.same` keeps it).
    public var since: Date

    public init(latitude: Double, longitude: Double, at: Date, since: Date? = nil) {
        (self.latitude, self.longitude, self.at, self.since) = (latitude, longitude, at, since ?? at)
    }

    /// Metres between two points (a sphere is near enough for "the same place").
    public static func metres(_ a: (Double, Double), _ b: (Double, Double)) -> Double {
        let r = 6_371_000.0, rad = Double.pi / 180
        let dLat = (b.0 - a.0) * rad, dLon = (b.1 - a.1) * rad
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(a.0 * rad) * cos(b.0 * rad) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(min(1, h.squareRoot()))
    }
}

/// What the iPhone keeps about where they are (PrivateFiles.whereabouts): the one last place, and (step 3) home and
/// work as it learned them. Delete All removes the file.
public struct Whereabouts: Codable, Sendable, Equatable {
    public var place: KnownPlace?
    /// Home and work as learned from visits (PlaceBaselines); nil: nothing learned, or a file from before step 3.
    public var baselines: PlaceBaselines?
    public init(place: KnownPlace? = nil, baselines: PlaceBaselines? = nil) { (self.place, self.baselines) = (place, baselines) }
}

public enum LeaveAway {
    /// Whether a plan asks iOS for a fix: with the app in front, or in the background only when they allowed
    /// "Always" (a "While Using" app is given no fix in the background: asking only waits out the timeout).
    public static func asksForFix(front: Bool, always: Bool) -> Bool { front || always }

    /// A fix this close to the kept place is the same stay.
    public static let same: Double = 250
    /// A place seen longer ago than this is old: still planned from, and the line says so.
    public static let fresh: TimeInterval = 20 * 60
    /// A place seen longer ago than this is not planned from (what is booked stays).
    public static let usable: TimeInterval = 6 * 3600
    /// Two plans' times closer than this are the same time: nothing is booked again.
    public static let sameTime: TimeInterval = 60

    /// What the line adds to "Leave in 10 …".
    public enum Note: String, Codable, Sendable, Equatable {
        /// Planned from a place seen more than `fresh` ago.
        case old
        /// Planned from home, at an hour they are there (PlaceBaselines), with no place seen lately.
        case home
    }

    /// The place a fix gives: the same stay keeps its `since`; a fix older than what is kept changes nothing.
    public static func seen(_ old: KnownPlace?, latitude: Double, longitude: Double, at: Date) -> KnownPlace {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180 else {
            return old ?? KnownPlace(latitude: 0, longitude: 0, at: .distantPast)
        }
        guard let old, old.at > .distantPast else { return KnownPlace(latitude: latitude, longitude: longitude, at: at) }
        guard at >= old.at else { return old }  // a late wake's stale fix: what is kept is newer
        if KnownPlace.metres((old.latitude, old.longitude), (latitude, longitude)) <= same {
            return KnownPlace(latitude: old.latitude, longitude: old.longitude, at: at, since: old.since)
        }
        return KnownPlace(latitude: latitude, longitude: longitude, at: at)
    }

    /// Where a plan starts from.
    public struct Origin: Sendable, Equatable {
        public var place: KnownPlace
        public var note: Note?
    }

    /// Where to plan from at `now`: the kept place while it is `usable` (old past `fresh`); with none, home at the
    /// hours a person is home (22:00 to 07:00) when the device has learned one; otherwise nowhere.
    public static func origin(place: KnownPlace?, home: (latitude: Double, longitude: Double)?, now: Date,
                              calendar: Calendar) -> Origin? {
        if let place, place.at > .distantPast, place.at <= now.addingTimeInterval(60) {
            let age = now.timeIntervalSince(place.at)
            if age <= fresh { return Origin(place: place, note: nil) }
            if age <= usable { return Origin(place: place, note: .old) }
        }
        let hour = calendar.component(.hour, from: now)
        if let home, hour >= 22 || hour < 7 {
            return Origin(place: KnownPlace(latitude: home.latitude, longitude: home.longitude, at: now), note: .home)
        }
        return nil
    }

    /// Why a plan left everything as it was.
    public enum Held: String, Sendable, Equatable {
        /// No place to plan from (no fix at this wake and none kept that is usable).
        case noPlace
        /// The calendar did not answer in time.
        case noCalendar
    }

    public struct Outcome: Sendable, Equatable {
        public var plan: LeaveTime.Plan
        /// Set when nothing was planned: what is booked stays booked.
        public var held: Held?
    }

    /// The plan at `now`.
    /// - `on` false (they switched the calendar, places or location off): everything booked is withdrawn.
    /// - `care`: a care episode or its hold: those still to ring are withdrawn (LeaveTime.inCare).
    /// - `events` nil or `origin` nil: nothing is planned and NOTHING is withdrawn; nudges whose time has passed
    ///   leave the list.
    /// - otherwise: a nudge for each candidate; one that is booked is asked again when they have moved since it was
    ///   planned, when it was planned from an old place and a newer one is here, or when its one re-check is due.
    ///   `eta` answers from `origin.place`.
    public static func plan(on: Bool, care: Bool, events: [CalendarEvent]?, origin: Origin?, booked: [LeaveNudge],
                            now: Date, eta: any LeaveTimeETA) async -> Outcome {
        // step 5 (LeaveAnswers): an event they answered ("On my way", "10 more minutes") is theirs until it starts:
        // no wake plans it again, and the one more nudge they asked for is not moved
        let answered = booked.filter { $0.answer != nil && $0.start > now }
        let pending = booked.filter { $0.fireAt > now && $0.answer == nil }
        let asked = answered.filter { $0.fireAt > now }.map(\.identifier)
        guard on else { return Outcome(plan: LeaveTime.Plan(book: [], cancel: pending.map(\.identifier) + asked, kept: []), held: nil) }
        if care {
            // nothing rings in a care episode (LeaveTime.inCare); "On my way" is still remembered after it
            var plan = LeaveTime.inCare(booked: booked, now: now)
            plan.kept += answered.filter { $0.answer == .onMyWay }
            return Outcome(plan: plan, held: nil)
        }
        guard let origin else { return Outcome(plan: LeaveTime.Plan(book: [], cancel: [], kept: pending + answered), held: .noPlace) }
        guard let events else { return Outcome(plan: LeaveTime.Plan(book: [], cancel: [], kept: pending + answered), held: .noCalendar) }
        var plan = LeaveTime.Plan()
        let live = LeaveTime.candidates(events, now: now)
        let liveKeys = Set(live.map(LeaveTime.key))
        // The event is gone, moved or out of reach: a fact the calendar gave, never a missing fix.
        plan.cancel = pending.filter { !liveKeys.contains($0.key) }.map(\.identifier)
        plan.cancel += answered.filter { !liveKeys.contains($0.key) && $0.fireAt > now }.map(\.identifier)
        plan.kept = answered.filter { liveKeys.contains($0.key) }
        for event in live {
            let key = LeaveTime.key(event)
            if answered.contains(where: { $0.key == key }) { continue }
            let address = (event.location ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let old = pending.first { $0.key == key && $0.address == address }
            if old == nil, let other = pending.first(where: { $0.key == key }) { plan.cancel.append(other.identifier) }
            if let old {
                let recheck = LeaveTime.recheckDue(old, now: now)
                let moved = old.fromAt.map { origin.place.since > $0 } ?? (origin.note == nil)
                let newer = old.note != nil && origin.note == nil
                guard recheck || moved || newer else { plan.kept.append(old); continue }
                var stands = old
                if recheck { stands.rechecked = true }
                guard let seconds = await eta.seconds(to: address, arrivingBy: event.start) else {
                    plan.kept.append(stands)  // no travel time now: the one booked stands
                    continue
                }
                guard var again = LeaveTime.nudge(event, eta: seconds, now: now, rechecked: stands.rechecked) else {
                    plan.cancel.append(old.identifier)  // too late to nudge now: no nag
                    continue
                }
                again.fromAt = origin.place.at
                again.note = origin.note
                if abs(again.fireAt.timeIntervalSince(old.fireAt)) < sameTime, again.note == old.note {
                    stands.fromAt = origin.place.at  // the same time from here: iOS keeps the one it has
                    plan.kept.append(stands)
                } else {
                    plan.book.append(again)
                    plan.kept.append(again)
                }
                continue
            }
            guard let seconds = await eta.seconds(to: address, arrivingBy: event.start),
                  var nudge = LeaveTime.nudge(event, eta: seconds, now: now) else { continue }
            nudge.fromAt = origin.place.at
            nudge.note = origin.note
            plan.book.append(nudge)
            plan.kept.append(nudge)
        }
        plan.cancel = plan.cancel.filter { id in !plan.book.contains { $0.identifier == id } }
        return Outcome(plan: plan, held: nil)
    }

    /// Her line: LeaveTime's, and where it was planned from when that is not where they are seen now.
    /// "Leave in 10 to be at "dentist" by 3. That's from where you were at 2:05."
    public static func line(_ n: LeaveNudge, timeZone: TimeZone, hideWords: Bool = false, care: CareSubjects = .none) -> String {
        let base = LeaveTime.line(n, timeZone: timeZone, hideWords: hideWords, care: care)
        switch n.note {
        case nil: return base
        case .home: return base + " That's from home."
        case .old:
            guard let at = n.fromAt else { return base }
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = timeZone
            return base + " That's from where you were at \(MorningDay.time(at, cal))."
        }
    }

    /// The nudge's notification with that line.
    public static func notification(_ n: LeaveNudge, timeZone: TimeZone, hideWords: Bool = false,
                                    care: CareSubjects = .none) -> ReminderNotification {
        var note = LeaveTime.notification(n, timeZone: timeZone, hideWords: hideWords, care: care)
        note.body = line(n, timeZone: timeZone, hideWords: hideWords, care: care)
        return note
    }
}
