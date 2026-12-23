import Foundation

// docs/briefs/awake-2.md step 4: lines written ahead. While the app is in front, or in the nightly task, her line for
// a moment that is coming (a leave-time nudge, a habit's check-in, a morning) is written in her voice and kept with a
// hash of the facts it rests on. A background wake, which never loads her mind, posts the kept line when those facts
// still hold; when one changed (the event moved or was called off, the address or the place changed, the streak
// broke) the kept line is dropped and the plain template is used. In a care episode no kept line is posted, and the
// ones kept are dropped when it begins: care's own check-in is the only line then (R-27805, D-27830).
//
// Her voice here is a fixed form the code picks by the day (as her first words are since round 3: no model text is
// posted unread), holding the template's facts and no other number or name. The words rest on the calendar's title
// only as OutsideWords lets it stand; nothing here reads what the person said to her, so no new path needs the crisis
// screen (R-022).
// Kept in PrivateFiles.keptLines (her words and a hash of the facts; never the address).

public struct KeptLine: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable, CaseIterable { case leave, checkIn, morning }
    public var kind: Kind
    /// What it is for: a leave nudge's key, a habit's id and day, a morning's day.
    public var key: String
    public var text: String
    /// A hash of the facts the words rest on.
    public var facts: String
    public var writtenAt: Date
}

public struct KeptLines: Codable, Sendable, Equatable {
    public var lines: [KeptLine] = []
    public init() {}

    /// A kept line older than this is not posted (the day it was written for has gone by).
    public static let lasts: TimeInterval = 48 * 3600
    public static let limit = 60

    /// The hash of the facts (FNV-1a over the parts in order): equal facts, equal hash, on every device and launch.
    public static func facts(_ parts: [String]) -> String { LeaveTime.hash(parts.joined(separator: "\u{1F}")) }

    /// Keeps `line` in place of any for the same moment; old ones go.
    public mutating func keep(_ line: KeptLine, now: Date) {
        lines.removeAll { ($0.kind == line.kind && $0.key == line.key) || now.timeIntervalSince($0.writtenAt) > Self.lasts }
        lines.append(line)
        if lines.count > Self.limit { lines.removeFirst(lines.count - Self.limit) }
    }

    public func line(_ kind: KeptLine.Kind, _ key: String) -> KeptLine? { lines.first { $0.kind == kind && $0.key == key } }

    /// A care episode began: nothing written before it is said after it.
    public mutating func careBegan() { lines = [] }

    public enum Why: String, Sendable, Equatable {
        /// None was written for this moment.
        case none
        /// A fact it rests on changed, or its words no longer hold what must be said: dropped.
        case changed
        /// Written too long ago: dropped.
        case old
        /// Their settings keep words off the Lock Screen, or the title may not stand now: the kept line stays.
        case hidden
    }

    public enum Choice: Sendable, Equatable {
        /// Her kept words, to post as they are.
        case kept(String)
        /// The plain template is used.
        case template(Why)
        /// A care episode: nothing of hers is posted.
        case nothing
    }

    /// What a wake posts for the moment `key`: `facts` as they are now, and the words the line must still hold
    /// (`mustSay`: the time, the title as it may stand). A kept line that fails either is dropped.
    public mutating func choose(_ kind: KeptLine.Kind, key: String, facts: String, mustSay: [String], care: Bool,
                                now: Date) -> Choice {
        if care { return .nothing }
        guard let i = lines.firstIndex(where: { $0.kind == kind && $0.key == key }) else { return .template(.none) }
        let line = lines[i]
        if now.timeIntervalSince(line.writtenAt) > Self.lasts || line.writtenAt > now.addingTimeInterval(60) {
            lines.remove(at: i)
            return .template(.old)
        }
        if line.facts != facts || !mustSay.allSatisfy({ line.text.contains($0) }) {
            lines.remove(at: i)
            return .template(.changed)
        }
        return .kept(line.text)
    }

    // MARK: - leave-time

    /// Her forms for a leave nudge: each says the ten minutes, the place and the time, and no other number.
    static let leaveForms = [
        "Almost time: leave in 10 to be at %@ by %@.",
        "Leave in 10 to be at %@ by %@. Go easy getting there.",
        "Ten minutes, then out the door: leave in 10 to be at %@ by %@.",
        "Leave in 10 to be at %@ by %@. You've got this.",
    ]

    static func by(_ start: Date, _ timeZone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return MorningDay.time(start, cal)
    }

    /// The facts a leave line rests on: the event (its start and its title's hash are its key), where it is, and the
    /// time as she says it.
    public static func leaveFacts(key: String, address: String, start: Date, timeZone: TimeZone) -> String {
        facts([key, address.trimmingCharacters(in: .whitespacesAndNewlines), by(start, timeZone)])
    }

    /// Written ahead (the app in front, or the nightly task): a line for each timed event with an address starting
    /// within `ahead` whose title may stand in her words. Returns how many were written. Nothing in a care episode.
    public static let ahead: TimeInterval = 36 * 3600
    @discardableResult
    public mutating func writeLeave(events: [CalendarEvent], now: Date, timeZone: TimeZone, care: Bool,
                                    sore: CareSubjects = .none) -> Int {
        guard !care else { return 0 }
        var written = 0
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        for e in events where !e.isAllDay && e.start > now && e.start.timeIntervalSince(now) <= Self.ahead {
            let address = (e.location ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !address.isEmpty, let title = OutsideWords.plan(e.title, care: sore) else { continue }
            let key = LeaveTime.key(e)
            let facts = Self.leaveFacts(key: key, address: address, start: e.start, timeZone: timeZone)
            if let had = line(.leave, key), had.facts == facts, now.timeIntervalSince(had.writtenAt) < Self.lasts / 2 { continue }
            let day = cal.ordinality(of: .day, in: .era, for: e.start) ?? 0
            let form = Self.leaveForms[(day + Int(e.start.timeIntervalSince1970 / 60)) % Self.leaveForms.count]
            keep(KeptLine(kind: .leave, key: key, text: String(format: form, title, Self.by(e.start, timeZone)), facts: facts,
                          writtenAt: now), now: now)
            written += 1
        }
        return written
    }

    /// The body a wake books for `nudge`: nil in a care episode; her kept line when its facts hold, the place it was
    /// planned from is where they are seen now, and the words may show; LeaveAway's line otherwise. The place being
    /// old or stood in by home is a changed fact: the kept line is dropped and the template says where it is from.
    public mutating func leaveBody(_ nudge: LeaveNudge, timeZone: TimeZone, hideWords: Bool, sore: CareSubjects,
                                   care: Bool, now: Date) -> (body: String, kept: Bool)? {
        if care { return nil }
        let template = LeaveAway.line(nudge, timeZone: timeZone, hideWords: hideWords, care: sore)
        guard nudge.note == nil else {
            lines.removeAll { $0.kind == .leave && $0.key == nudge.key }
            return (template, false)
        }
        guard !hideWords, let title = OutsideWords.plan(nudge.title, care: sore) else { return (template, false) }
        let facts = Self.leaveFacts(key: nudge.key, address: nudge.address, start: nudge.start, timeZone: timeZone)
        let choice = choose(.leave, key: nudge.key, facts: facts,
                            mustSay: [title, "by \(Self.by(nudge.start, timeZone))", "eave in 10"], care: care, now: now)
        if case .kept(let text) = choice { return (text, true) }
        return (template, false)
    }

    // MARK: - a habit's check-in

    /// Her forms for a check-in on a run of days: the habit's own words, then the run.
    static let checkInForms = ["%@ That would make %d days in a row.", "%@ %d days running if you do."]

    public static func checkInFacts(habit: String, name: String, day: String, streak: Int) -> String {
        facts([habit, name, day, String(streak)])
    }

    /// Written ahead for `day` when the run before it is at least 2 days: the fixed check-in and what today would make
    /// it. `streak`: the days in a row up to the day before.
    public mutating func writeCheckIn(habit: String, name: String, day: String, streak: Int, template: String, now: Date,
                                      care: Bool) {
        guard !care, streak >= 2, streak < 1000 else { return }
        let seed = day.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        keep(KeptLine(kind: .checkIn, key: habit + "-" + day,
                      text: String(format: Self.checkInForms[seed % Self.checkInForms.count], template, streak + 1),
                      facts: Self.checkInFacts(habit: habit, name: name, day: day, streak: streak), writtenAt: now), now: now)
    }

    /// The body a wake books for a check-in: nil in a care episode; her kept line while the run it counts still stands.
    public mutating func checkInBody(habit: String, name: String, day: String, streak: Int, template: String, care: Bool,
                                     now: Date) -> (body: String, kept: Bool)? {
        if care { return nil }
        let choice = choose(.checkIn, key: habit + "-" + day,
                            facts: Self.checkInFacts(habit: habit, name: name, day: day, streak: streak),
                            mustSay: [template, "\(streak + 1) days"], care: care, now: now)
        if case .kept(let text) = choice { return (text, true) }
        return (template, false)
    }
}
