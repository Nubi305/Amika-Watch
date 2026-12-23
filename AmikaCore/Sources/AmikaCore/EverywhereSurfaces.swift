import Foundation

// Everywhere steps 2 and 4: what her Lock Screen, StandBy and Watch-face surfaces show, entry by entry. The app leaves
// a SurfaceSnapshot in the App Group (her mood, the next things of their day, whether a care episode is on, whether
// they turned on "Show previews"); the widget and complication extensions hand WidgetKit `SurfaceTimeline.build`.
// Without the App Group they read nothing and show her glow (D-606). Glances, not interruptions: nothing here
// spends the D-66001 budget.

/// One thing of their day a surface may point at.
public enum SurfaceThingKind: String, Codable, Sendable, Equatable {
    case event, reminder, habit

    /// What a surface says in place of their words while "Show previews" is off.
    public var hiddenTitle: String {
        switch self {
        case .event: "An event"
        case .reminder: "A reminder"
        case .habit: "A habit check-in"
        }
    }
    /// Done is offered on their reminders and habits, never on a calendar event.
    public var canBeDone: Bool { self != .event }
}

public struct SurfaceThing: Codable, Sendable, Equatable {
    public var id: String
    public var kind: SurfaceThingKind
    /// Their words (an event's title, a reminder's text, a habit's name): shown only with "Show previews" on.
    public var title: String
    public var at: Date
    /// An event's end; nil for a reminder or a habit (they stay "due" for `SurfaceTimeline.dueFor` after `at`).
    public var ends: Date?

    public init(id: String, kind: SurfaceThingKind, title: String, at: Date, ends: Date? = nil) {
        (self.id, self.kind, self.title, self.at, self.ends) = (id, kind, title, at, ends)
    }

    /// Until when it is still the next thing.
    public var over: Date { ends ?? at.addingTimeInterval(SurfaceTimeline.dueFor) }
}

/// What the app leaves for the surfaces. No word of hers, no turn's words: their own things' titles only, and those
/// only drawn when `showPreviews` is on. Cleared by Delete All with the rest of the App Group's keys.
public struct SurfaceSnapshot: Codable, Sendable, Equatable {
    public static let key = "amika.surfaces"
    /// The phone-local switch "Show previews on her widgets and Watch face" (off by default).
    public static let previewsKey = "amika.surfaces.showPreviews"

    public var mood: PetState
    public var things: [SurfaceThing]
    /// A care episode (a flag that starts one: CareNotice.startsEpisode, D-27830) runs until this: nothing of theirs or
    /// hers shows, only her calm face.
    public var careUntil: Date?
    /// Care holds what she starts on her own (any flag's: SpeaksFirstLedger.careEpisode): her face is the calm one, as
    /// on Home, and their day still shows. nil: no (and in a snapshot kept by an older build).
    public var calm: Bool?
    public var showPreviews: Bool
    /// A reply of hers waits unread (the Watch's Smart Stack rises for it, step 4).
    public var replyWaiting: Bool
    public var updatedAt: Date

    public init(mood: PetState, things: [SurfaceThing], careUntil: Date? = nil, calm: Bool = false, showPreviews: Bool = false,
                replyWaiting: Bool = false, updatedAt: Date) {
        self.calm = calm ? true : nil
        self.mood = mood.lasting
        self.things = things.sorted { ($0.at, $0.id) < ($1.at, $1.id) }
        (self.careUntil, self.showPreviews, self.replyWaiting, self.updatedAt) = (careUntil, showPreviews, replyWaiting, updatedAt)
    }

    public func encoded() -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)) ?? Data()
    }

    /// True when the two show the same thing: everything but `updatedAt`, which every refresh stamps anew
    /// (review-57 round 5: the "unchanged" write guard compared it too, so it never held).
    public func showsTheSame(as other: SurfaceSnapshot) -> Bool {
        var a = self, b = other
        (a.updatedAt, b.updatedAt) = (.distantPast, .distantPast)
        return a == b
    }

    public static func decode(_ data: Data?) -> SurfaceSnapshot? {
        guard let data else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(SurfaceSnapshot.self, from: data)
    }

    /// The thing they tapped Done on goes at once (the app finishes it when it next runs, `SurfaceDoneQueue`).
    public func without(_ id: String) -> SurfaceSnapshot {
        var copy = self
        copy.things.removeAll { $0.id == id }
        return copy
    }
}

/// Her face on a surface, by the time of their day.
public enum SurfaceFace: String, Codable, Sendable, Equatable {
    /// The first hours after their quiet hours end: her morning greeting face.
    case morning
    /// Something of theirs starts within `SurfaceTimeline.soon`, or a reminder or habit is due.
    case nextUp
    /// Any other time.
    case resting
    /// Their quiet hours: asleep, nothing else shown.
    case quiet

    /// The pet state the face is drawn with.
    public var pet: PetState {
        switch self {
        case .morning: .happy
        case .nextUp: .waitingForYou
        case .resting: .idle
        case .quiet: .sleeping
        }
    }
}

public struct SurfaceEntry: Sendable, Equatable {
    public var date: Date
    public var face: SurfaceFace
    /// The next thing: "3pm · Lunch with Sam", or "3pm · An event" with previews off; nil: nothing to show.
    public var line: String?
    /// The inline family's few words: "Next 3pm".
    public var short: String?
    /// The thing a Done button finishes: a reminder or a habit that is due (it has rung), never an event.
    public var doneId: String?
    /// Smart Stack relevance, 0...1 (step 4).
    public var relevance: Double
    /// Her calm picture, whatever the face says (AmikaStill(care:)): a care episode, or care holds.
    public var care: Bool = false
    /// No snapshot to read (no App Group, or nothing written yet): nothing of theirs to show, said honestly.
    public var standIn: Bool
    /// VoiceOver.
    public var spoken: String
    /// StandBy at night: her slow breath, in or out, changing at each quarter hour (WidgetKit animates between two
    /// entries; it can't run a continuous animation).
    public var breathIn: Bool = true
}

public enum SurfaceTimeline {
    /// "What's next" counts as now this long before it starts.
    public static let soon: TimeInterval = 30 * 60
    /// A reminder or habit stays the next thing this long after it is due (unless done).
    public static let dueFor: TimeInterval = 30 * 60
    /// Her morning face lasts this long after their quiet hours end.
    public static let morningLasts: TimeInterval = 2 * 3600
    /// How far ahead a timeline reaches; WidgetKit asks again after its first hour.
    public static let horizon: TimeInterval = 24 * 3600
    /// At most this many entries: WidgetKit keeps a timeline small.
    public static let maxEntries = 100
    /// StandBy's breath at night: one entry each this often inside their quiet hours (the next 12 hours of them).
    public static let breathEvery: TimeInterval = 15 * 60
    public static let standInLine = "Open Amika"

    /// `breathing`: StandBy's widget (her slow breath at night); the Lock Screen and the Watch face don't need it.
    public static func build(now: Date, snapshot: SurfaceSnapshot?, quiet: QuietHours, calendar: Calendar,
                             clock: HourClock, breathing: Bool = false) -> (entries: [SurfaceEntry], reloadAfter: Date) {
        let end = now.addingTimeInterval(horizon)
        var dates: Set<Date> = [now]
        func add(_ d: Date?) { if let d, d > now, d < end { dates.insert(d) } }
        for hour in HourlySchedule.hoursAhead(after: now, count: 24, calendar: calendar) { add(hour) }
        if let snapshot {
            add(snapshot.careUntil)
            for thing in snapshot.things {
                add(thing.at.addingTimeInterval(-soon)); add(thing.at); add(thing.over)
            }
        }
        for boundary in quietBoundaries(after: now, until: end, quiet: quiet, calendar: calendar) {
            add(boundary); add(boundary.addingTimeInterval(morningLasts))
        }
        if breathing {
            var t = calendar.dateInterval(of: .hour, for: now)?.start ?? now
            while t < now.addingTimeInterval(12 * 3600) {
                if quiet.contains(t, calendar: calendar) { add(t) }
                t = t.addingTimeInterval(breathEvery)
            }
        }
        let sorted = Array(dates.sorted().prefix(maxEntries))
        let entries = sorted.map { entry(at: $0, snapshot: snapshot, quiet: quiet, calendar: calendar, clock: clock) }
        let reload = HourlySchedule.hoursAhead(after: now, count: 1, calendar: calendar).first ?? now.addingTimeInterval(3600)
        return (entries, reload)
    }

    public static func entry(at date: Date, snapshot: SurfaceSnapshot?, quiet: QuietHours, calendar: Calendar,
                             clock: HourClock) -> SurfaceEntry {
        var made = entryWithoutBreath(at: date, snapshot: snapshot, quiet: quiet, calendar: calendar, clock: clock)
        made.breathIn = Int(date.timeIntervalSince1970 / breathEvery) % 2 == 0
        return made
    }

    static func entryWithoutBreath(at date: Date, snapshot: SurfaceSnapshot?, quiet: QuietHours, calendar: Calendar,
                                   clock: HourClock) -> SurfaceEntry {
        let asleep = quiet.contains(date, calendar: calendar)
        guard let snapshot else {
            return SurfaceEntry(date: date, face: asleep ? .quiet : .resting, line: nil, short: nil, doneId: nil,
                                relevance: 0, standIn: true, spoken: "Amika")
        }
        // A care episode or the check-in window: her face at rest and nothing else, on every surface (R-2200).
        if let care = snapshot.careUntil, date < care {
            return SurfaceEntry(date: date, face: asleep ? .quiet : .resting, line: nil, short: nil, doneId: nil,
                                relevance: 0, care: true, standIn: false, spoken: "Amika")
        }
        let calm = snapshot.calm ?? false
        if asleep {
            return SurfaceEntry(date: date, face: .quiet, line: nil, short: nil, doneId: nil, relevance: 0,
                                care: calm, standIn: false, spoken: "Amika is asleep")
        }
        let next = snapshot.things.first { $0.over > date && $0.at < date.addingTimeInterval(horizon) }
        let isSoon = next.map { $0.at.timeIntervalSince(date) <= soon } ?? false
        let face: SurfaceFace = isSoon ? .nextUp : (!calm && inMorning(date, quiet: quiet, calendar: calendar) ? .morning : .resting)
        var line: String?, short: String?, spoken = "Amika"
        if let next {
            let time = TimeText.spoken(next.at, calendar: calendar, clock: clock)
            let words = snapshot.showPreviews ? next.title : next.kind.hiddenTitle
            line = "\(time) · \(words)"
            short = "Next \(time)"
            spoken = "Amika. Next, at \(time): \(words)"
        }
        var relevance = 0.1
        if isSoon { relevance = 1 } else if snapshot.replyWaiting { relevance = 0.8 }
        return SurfaceEntry(date: date, face: face, line: line, short: short,
                            doneId: next.flatMap { $0.kind.canBeDone && $0.at <= date ? $0.id : nil },
                            relevance: relevance, care: calm, standIn: false, spoken: spoken)
    }

    static func inMorning(_ date: Date, quiet: QuietHours, calendar: Calendar) -> Bool {
        guard quiet.enabled else { return false }
        let probe = date.addingTimeInterval(-morningLasts)
        // Morning: some moment in the last `morningLasts` was inside the quiet hours.
        return stride(from: 0.0, through: morningLasts, by: 15 * 60).contains { offset in
            quiet.contains(probe.addingTimeInterval(offset), calendar: calendar)
        }
    }

    /// The quiet hours' starts and ends between the two moments (each one's next occurrence on the wall clock).
    static func quietBoundaries(after now: Date, until end: Date, quiet: QuietHours, calendar: Calendar) -> [Date] {
        guard quiet.enabled else { return [] }
        var out: [Date] = []
        for time in [quiet.start, quiet.end] {
            var from = now
            while let next = calendar.nextDate(after: from, matching: DateComponents(hour: time.hour, minute: time.minute, second: 0),
                                               matchingPolicy: .nextTime), next < end {
                out.append(next)
                from = next
            }
        }
        return out.sorted()
    }
}

/// Done from a widget: the widget can't reach the app's private files, so it leaves the id here, in the App Group,
/// takes the thing off its own snapshot at once, and the app finishes it (as the notification's Done does) when it
/// next runs. Without the App Group there are no Done buttons.
public struct SurfaceDoneQueue: Codable, Sendable, Equatable {
    public static let key = "amika.surfaces.done"
    public var ids: [String] = []
    public init(ids: [String] = []) { self.ids = ids }

    public mutating func add(_ id: String) { if !ids.contains(id) { ids.append(id) } }
    /// What the app takes to finish, emptying the queue.
    public mutating func drain() -> [String] { defer { ids = [] }; return ids }
}

extension SurfaceSnapshot {
    /// While a care episode is on, the surfaces stay blank until the app writes them again, at most this long.
    public static let careHolds: TimeInterval = 7 * 86400
    /// At most this many things are kept (the next day's worth).
    public static let thingsKept = 12

    /// The snapshot the app leaves: the next day's events and her reminders (pending, or fired within
    /// `SurfaceTimeline.dueFor` and not done). Timers and alarms are theirs and iOS shows them already. In a care
    /// episode it keeps no things at all and holds the surfaces blank until written again. `calm`: see `calm` above.
    public static func make(mood: PetState, events: [CalendarEvent], reminders: [HandsBooking], done: Set<String>,
                            careEpisode: Bool, calm: Bool = false, showPreviews: Bool, replyWaiting: Bool, now: Date) -> SurfaceSnapshot {
        if careEpisode {
            return SurfaceSnapshot(mood: .idle, things: [], careUntil: now.addingTimeInterval(careHolds), calm: true,
                                   showPreviews: false, replyWaiting: false, updatedAt: now)
        }
        let end = now.addingTimeInterval(SurfaceTimeline.horizon)
        var things: [SurfaceThing] = events.filter { !$0.isAllDay && ($0.end ?? $0.start) > now && $0.start < end }.map {
            SurfaceThing(id: "event:\(Int($0.start.timeIntervalSince1970)):\(ProactiveGate.fingerprint($0.title))",
                         kind: .event, title: $0.title, at: $0.start, ends: $0.end ?? $0.start.addingTimeInterval(SurfaceTimeline.dueFor))
        }
        for r in reminders where r.kind == .reminder && !done.contains(r.id) {
            let at = Date(timeIntervalSince1970: r.fireAt)
            guard at.addingTimeInterval(SurfaceTimeline.dueFor) > now, at < end else { continue }
            things.append(SurfaceThing(id: r.id, kind: .reminder, title: r.name ?? r.text, at: at))
        }
        things.sort { ($0.at, $0.id) < ($1.at, $1.id) }
        return SurfaceSnapshot(mood: mood, things: Array(things.prefix(thingsKept)), calm: calm, showPreviews: showPreviews,
                               replyWaiting: replyWaiting, updatedAt: now)
    }
}
