import Foundation

// docs/briefs/awake-2.md step 2: wakes when they move. iOS's significant-change service and its visits wake the app
// in the background when the person has gone somewhere new; each wake keeps the place (LeaveAway.seen) and plans the
// leave-time nudges and place reminders again. Never continuous location: the app starts no location updates, holds
// no background location session and has no `location` background mode (MoveWakeSourceTests pins all three).
//
// Off by default, one switch the person controls (R-016), asked for in one plain sentence; it needs iOS's "Always"
// for Location, which the switch asks for when they turn it on, never before.
//
// Apple's documentation, read 2026-12-23 (developer.apple.com/documentation/corelocation):
// - startMonitoringSignificantLocationChanges(): "Apps can expect a notification as soon as the device moves 500
//   meters or more from its previous notification. It should not expect notifications more frequently than once every
//   five minutes." A terminated app is relaunched into the background for a new event; the first event after starting
//   is usually the cached location, so the timestamp is checked (`accepts`).
// - startMonitoringVisits(): a terminated app is relaunched when visit events are ready; without Precise Location the
//   visits are of reduced accuracy.
// - requestAlwaysAuthorization(): When In Use first, then Always; iOS may show the Always prompt later, by itself.
// Not verified against Apple's docs: that these two services need no `location` background mode on iOS 27 (the pages
// read do not say; older Apple guides did), and that requestLocation() answers in the background under "Always".
// Not measured: any of it on a real iPhone.

/// A place a wake brought.
public struct MoveFix: Sendable, Equatable {
    public var latitude: Double
    public var longitude: Double
    public var at: Date
    /// iOS's horizontal accuracy in metres (negative: not a place).
    public var accuracy: Double

    public init(latitude: Double, longitude: Double, at: Date, accuracy: Double) {
        (self.latitude, self.longitude, self.at, self.accuracy) = (latitude, longitude, at, accuracy)
    }
}

public enum MoveWakes {
    /// The switch (UserDefaults; Delete All's sweep of "amika." keys clears it): off until they turn it on.
    public static let switchKey = "amika.awake.moveWakes"
    public static func enabled(_ stored: Bool?) -> Bool { stored ?? false }

    public static let title = "Keep up when I move"
    /// The one sentence under the switch: what it is for.
    public static let purpose = "When you have gone somewhere new, iOS wakes Amika for a moment so your leave-time nudges and place reminders are planned from where you are, with the app closed."
    /// What is kept, under it.
    public static let keeps = "She keeps the last place she saw you at and, in time, where home and work are, on this iPhone only. Never a trail of where you go."
    /// The sentence iOS shows when she asks for "Always" (NSLocationAlwaysAndWhenInUseUsageDescription).
    public static let whyAlways = "Amika watches the places you ask her to remind you at, so she can remind you when you arrive or leave. With \"Keep up when I move\" on in her Settings, iOS also wakes her when you have gone somewhere new, so your leave-time nudges stay right. She keeps no trail of where you go."

    public enum Service: String, Sendable, CaseIterable { case significantChanges, visits }

    /// What the app asks iOS to run: both services when the switch is on and iOS allows "Always"; otherwise none
    /// (and any it started is stopped).
    public static func services(on: Bool, always: Bool) -> Set<Service> {
        on && always ? Set(Service.allCases) : []
    }

    /// Settings' line under the switch.
    public static func status(on: Bool, always: Bool, denied: Bool) -> String? {
        guard on else { return nil }
        if always { return "On. iOS decides when to wake her: usually after about 500 metres, not more often than every five minutes." }
        if denied { return "Location is off for Amika. Turn it on in the Settings app, and choose Always, for this to work." }
        return "This needs Always for Location. In the Settings app, open Amika, then Location, and choose Always."
    }

    /// A fix she plans from must be a place, near enough, and not older than `LeaveAway.usable`; a place more than a
    /// minute in the future is a wrong clock.
    /// Wide on purpose: Precise Location is off for Amika unless they turned it on, and iOS then gives places rounded
    /// to a few kilometres, which the planner in front has always used.
    public static let nearEnough: Double = 20_000
    public static func accepts(_ fix: MoveFix, now: Date) -> Bool {
        fix.latitude.isFinite && fix.longitude.isFinite && abs(fix.latitude) <= 90 && abs(fix.longitude) <= 180
            && fix.accuracy >= 0 && fix.accuracy <= nearEnough
            && fix.at <= now.addingTimeInterval(60) && now.timeIntervalSince(fix.at) <= LeaveAway.usable
    }

    /// iOS often gives a wake twice (a cached place, then a newer one; a visit and a significant change for one
    /// arrival). A plan runs when the place is a new stay, or when none ran in the last `settle`.
    public static let settle: TimeInterval = 5 * 60
    public static func plans(before: KnownPlace?, after: KnownPlace, lastPlan: Date?, now: Date) -> Bool {
        guard let before, let lastPlan else { return true }
        if after.since != before.since { return true }
        return now.timeIntervalSince(lastPlan) >= settle || now < lastPlan
    }
}
