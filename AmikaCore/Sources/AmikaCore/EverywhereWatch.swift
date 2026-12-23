import Foundation

// everywhere step 4: her on the Watch. The iPhone sends its surface snapshot (SurfaceSnapshot: their day as the
// phone has it, her care hold, the previews switch) and the Always-On switch with `surface_push`; the Watch keeps the
// newest in its App Group for its face (complications, Smart Stack) and its own screens. The wrist-raise greeting
// (once per wake, by the hour and what's next, never spoken unless asked), and the quick replies on her nudges.

/// iPhone -> Watch: the phone's surface snapshot, and the Always-On switch (R-016). `snapshot` nil: forget it (the
/// phone has nothing to show, or Delete All). The newest wins; one made before the Watch's last Delete All is dropped.
public struct SurfacePush: Sendable, Equatable {
    public static let type = "surface_push"
    public var id: String
    public var timestamp: TimeInterval
    public var snapshot: SurfaceSnapshot?
    /// Her dimmed face and next thing on the Watch's Always On display (the Watch app in front when the wrist drops).
    public var alwaysOn: Bool

    public init(id: String, timestamp: TimeInterval, snapshot: SurfaceSnapshot?, alwaysOn: Bool) {
        (self.id, self.timestamp, self.snapshot, self.alwaysOn) = (id, timestamp, snapshot, alwaysOn)
    }

    /// As CalendarPush.isAccepted: the newest wins, and one from before the Watch's last Delete All is dropped.
    public func isAccepted(storedAt: TimeInterval, wipedAt: TimeInterval?) -> Bool {
        timestamp >= storedAt && !DeleteAll.isFromBeforeWipe(timestamp, wipedAt: wipedAt)
    }

    var fields: [String: Any] {
        var d: [String: Any] = ["id": id, "timestamp": timestamp, "always_on": alwaysOn]
        if let snapshot { d["snapshot"] = snapshot.encoded() }
        return d
    }

    init?(_ d: [String: Any]) {
        let r = Reader(d)
        guard let id = r.string("id"), !id.isEmpty, let timestamp = r.double("timestamp") else { return nil }
        // A snapshot that is there and does not decode is a broken message, not "forget it".
        var snapshot: SurfaceSnapshot?
        if let data = d["snapshot"] {
            guard let data = data as? Data, let decoded = SurfaceSnapshot.decode(data) else { return nil }
            snapshot = decoded
        }
        self.init(id: id, timestamp: timestamp, snapshot: snapshot, alwaysOn: r.bool("always_on") ?? SurfaceAlwaysOn.defaultOn)
    }
}

/// The Always-On switch (R-016: theirs to turn off). On: the Watch app's Always On view keeps her dimmed face and the
/// next thing. Off: only her name, no face, nothing of their day.
public enum SurfaceAlwaysOn {
    /// review-57 SHOULD 1: while the screen is dimmed her face takes Home's place, except while care is here: then
    /// Home stays, so the crisis card's helplines stay in sight.
    public static func coversHome(dimmed: Bool, care: Bool) -> Bool { dimmed && !care }

    /// iPhone Settings > Where she shows up, and the Watch's copy of it.
    public static let key = "amika.surfaces.alwaysOn"
    public static let pushedAtKey = "amika.surfaces.pushedAt"
    public static let defaultOn = true

    public enum Show: Equatable, Sendable {
        /// Her face, dimmed, and the short next thing ("Next 3:00 PM"), never their words.
        /// `care`: her calm picture.
        case face(PetState, next: String?, care: Bool = false)
        case nameOnly
    }

    /// What the Watch app shows while the screen is dimmed (isLuminanceReduced).
    public static func show(on: Bool, entry: SurfaceEntry) -> Show {
        guard on, !entry.standIn else { return .nameOnly }
        return .face(entry.face.pet, next: entry.short, care: entry.care)
    }
}

/// The wrist-raise greeting: once per wake (each time the Watch app comes to the front), by the hour and what's next.
/// Shown, never spoken unless they ask. Nothing in a care episode (R-2200: she raises nothing on her own) or in quiet
/// hours; a glance, so it spends none of the day's two unprompted lines (D-66001).
public struct WristGreeting: Sendable, Equatable {
    public var lastWake: String?

    public init(lastWake: String? = nil) { self.lastWake = lastWake }

    public static func hello(hour: Int) -> String {
        switch hour {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        case 17..<22: "Good evening"
        default: "Hi"
        }
    }

    /// The line for this wake, or nil: already greeted this wake, a care episode (the phone's hold, in the snapshot),
    /// `careHere`, or quiet hours. With no snapshot (no App Group, nothing from the phone yet) only the hello, nothing of their day.
    /// The next thing comes from the surface entry, which keeps their words off unless previews are on.
    public mutating func greet(wake: String, snapshot: SurfaceSnapshot?, quiet: QuietHours, now: Date, calendar: Calendar,
                               clock: HourClock, careHere: Bool = false) -> String? {
        guard wake != lastWake else { return nil }
        lastWake = wake
        // `careHere`: the Watch's own reading (its last reply was flagged), for when the phone's snapshot is late.
        if careHere { return nil }
        // Any flag holds what she starts on her own (D-27830), a model-only one too: no hello of hers.
        if snapshot?.calm ?? false { return nil }
        if let until = snapshot?.careUntil, now < until { return nil }
        if quiet.contains(now, calendar: calendar) { return nil }
        let hello = Self.hello(hour: calendar.component(.hour, from: now))
        let entry = SurfaceTimeline.entry(at: now, snapshot: snapshot, quiet: quiet, calendar: calendar, clock: clock)
        guard !entry.standIn, let line = entry.line else { return hello }
        return "\(hello) · \(line)"
    }
}

/// The quick replies on her nudges on the Watch: Yes, Later, Done. Later and Done answer the item as the iPhone's
/// notification buttons do (needs-you); Yes is their turn, through the door like any other.
public enum WatchQuickReply: String, CaseIterable, Sendable {
    case yes, later, done

    /// Her nudges on the Watch: Yes and Later. A reminder booked on the Watch: Done and Later.
    public static let category = "amika.nudge"
    public static let reminderCategory = "amika.nudge.reminder"
    /// Later books it again this long after.
    public static let laterBy: TimeInterval = 60 * 60
    /// A Watch reminder's own text, in its notification's user info, for Later.
    public static let textKey = "amika.reminder.text"
    public var identifier: String { "amika.nudge.\(rawValue)" }
    public var title: String {
        switch self {
        case .yes: "Yes"
        case .later: "Later"
        case .done: "Done"
        }
    }

    public init?(identifier: String) {
        guard let found = Self.allCases.first(where: { $0.identifier == identifier }) else { return nil }
        self = found
    }

    /// Which replies a nudge offers: a reminder or habit check-in, Done and Later; anything else of hers, Yes and Later.
    public static func offered(for kind: SurfaceThingKind?) -> [WatchQuickReply] {
        switch kind {
        case .reminder?, .habit?: [.done, .later]
        default: [.yes, .later]
        }
    }

    /// What Yes says, as their turn.
    public static let yesWords = "Yes"
}
