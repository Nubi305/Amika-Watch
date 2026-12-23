import Foundation

// routines (docs/briefs/routines.md, step 1; the user's ask R-27804): she knows their routines, what comes next in one,
// and later sets its alarms herself. This file is the model and its store, tested on Linux (RoutineTests).
//
// A routine is a name, the days it runs, and ordered steps: each step a label, a clock time or an offset after the
// step before, and a rough duration. Its source is what they told her or what she suggested from signals; it is
// confirmed or not (she acts on none that is not). Each one carries the turn it was told in: a late crisis flag on
// that turn drops it (D-67001, as habits do). The book lives in one file in her private folder (PrivateFiles.routines):
// out of backups, readable only after the first unlock, gone with the folder at Delete All, never sent to a cloud.
// "Keep her memory" carries it inside the sealed file (MemoryStore.exportMemory's `files`). Every example here and in
// the tests is made up.

/// One step of a routine ("shower", "run").
public struct RoutineStep: Sendable, Equatable, Codable, Identifiable {
    public var id: String
    /// Their words for it, cut to `Routines.labelLimit`.
    public var label: String
    /// A clock time of its own ("gym at 6pm"), or nil.
    public var hour: Int?
    public var minute: Int?
    /// Minutes after the step before starts ("20 minutes later"), when it has no clock time.
    public var offset: Int?
    /// Rough minutes it takes ("a 30 minute run"), when said.
    public var duration: Int?
    /// A habit of theirs this step is (remind-me's habits stay theirs: the step only points at one).
    public var habitId: String?
    /// Whether it is of a kind she knows (RoutineKind), read from their own words as they told it; nil when it was typed or
    /// kept by an older build, and then its label is read. It says how the step was read, so two steps are the same without it.
    var known: Bool?

    public static func == (a: RoutineStep, b: RoutineStep) -> Bool {
        (a.id, a.label, a.hour, a.minute, a.offset, a.duration) == (b.id, b.label, b.hour, b.minute, b.offset, b.duration) && a.habitId == b.habitId
    }

    public init(id: String, label: String, hour: Int? = nil, minute: Int? = nil, offset: Int? = nil,
                duration: Int? = nil, habitId: String? = nil) {
        (self.id, self.label, self.hour, self.minute, self.offset, self.duration) = (id, label, hour, minute, offset, duration)
        self.habitId = habitId
    }

    public var timed: Bool { hour != nil }

    /// Their words as she says them back: "call my mum" is "call your mum".
    public var spoken: String { Routines.yours(label) }
}

public enum RoutineSource: String, Sendable, Equatable, Codable {
    /// They told her ("weekdays I'm up at 7:15, shower, then run").
    case told
    /// She saw it in signals she has (when they talk to her, sleep, calendar) and asked; kept only once confirmed.
    case suggested
}

public struct Routine: Sendable, Equatable, Codable, Identifiable {
    public var id: String
    /// "Morning routine", or their own name for it.
    public var name: String
    /// Calendar weekdays it runs on (1 Sunday ... 7 Saturday), sorted, never empty.
    public var days: [Int]
    public var steps: [RoutineStep]
    public var source: RoutineSource
    /// She acts on it (an alarm offer, what's next, a nudge) only once it is confirmed.
    public var confirmed: Bool
    /// Paused on the memory screen: kept, but she says and books nothing from it.
    public var paused: Bool
    public var createdAt: Date
    /// The turn it was told or confirmed in: a late crisis flag on that turn drops it (D-67001).
    public var turnId: String?
    /// review-66 MUST 1: every turn that told and confirmed it as it is now; a late crisis flag on any of them drops it, or
    /// takes the change back when it was one (`before`).
    /// nil in a book written before this field.
    public var turns: [String]?
    /// The routine as it was before the last change, with its own turns and alarm (review-66's re-check, SHOULD 2): a late
    /// flag on the turn that changed it brings this back. An array because a struct cannot hold itself: one at most.
    public internal(set) var before: [Routine]?
    /// The alarm they approved for it (step 3), or nil: she never books one they did not say yes to.
    public var alarm: RoutineAlarm?
    /// She asked once whether to set its alarm; she does not ask again.
    public var alarmOffered: Bool = false

    public init(id: String, name: String, days: [Int], steps: [RoutineStep], source: RoutineSource,
                confirmed: Bool = false, paused: Bool = false, createdAt: Date, turnId: String? = nil) {
        (self.id, self.name, self.source, self.confirmed, self.paused) = (id, name, source, confirmed, paused)
        self.days = Routines.cleanDays(days)
        (self.steps, self.createdAt, self.turnId) = (steps, createdAt, turnId)
    }

    /// The week-sim round: one thing with its days and time ("gym on Mon, Wed and Fri at 6:30"), not a list of steps.
    public var single: Bool { steps.count == 1 && !name.lowercased().hasSuffix("routine") }
    /// How she names it in a line: "your morning routine", or "gym" for one thing.
    public var spoken: String { single ? Routines.yours(name).lowercased() : "your " + name.lowercased() }

    /// How she names a step of it: one thing goes by its name ("vitamins", not "take your vitamins").
    func spoken(_ s: RoutineStep) -> String { single ? spoken : s.spoken }
    /// "Okay, no gym today.", and "Okay, I'll skip "call your mum" on Sunday." for one that starts with a verb.
    func without(_ s: RoutineStep, _ day: String) -> String {
        let what = spoken(s)
        return what.contains(" ") && RoutineClause.doable(what) ? "Okay, I'll skip \"\(what)\" \(day)." : "Okay, no \(what) \(day)."
    }

    /// Whether it runs on the local day of `date`.
    public func runs(on date: Date, calendar cal: Calendar) -> Bool { days.contains(cal.component(.weekday, from: date)) }

    /// Whether she may act on it: confirmed and not paused.
    public var active: Bool { confirmed && !paused }

    /// When each step starts on the local day of `day`: a step's own time, else `offset` minutes after the step before
    /// starts, else when the step before ends (its duration, or `Routines.defaultMinutes`). A first step with no time
    /// has none, and nor do the steps that hang on it. Empty on a day it does not run.
    public func schedule(on day: Date, calendar cal: Calendar) -> [(step: RoutineStep, at: Date)] {
        guard runs(on: day, calendar: cal) else { return [] }
        var out: [(step: RoutineStep, at: Date)] = []
        var last: (at: Date, step: RoutineStep)?
        for step in steps {
            var at: Date?
            if let h = step.hour {
                at = cal.date(bySettingHour: h, minute: step.minute ?? 0, second: 0, of: day)
            } else if let prev = last {
                let gap = step.offset ?? prev.step.duration ?? Routines.defaultMinutes
                at = prev.at.addingTimeInterval(TimeInterval(gap * 60))
            }
            guard let at else { break }
            out.append((step, at))
            last = (at, step)
        }
        return out
    }

    /// The first step with a clock time: the routine's start (what an alarm is offered for).
    public var start: (hour: Int, minute: Int)? {
        steps.first(where: \.timed).map { ($0.hour ?? 0, $0.minute ?? 0) }
    }
}

public enum Routines {
    public static let maxRoutines = 12
    public static let maxSteps = 12
    public static let labelLimit = 40
    public static let nameLimit = 40
    /// A step with no duration said is taken to last this long, for when the next one starts.
    public static let defaultMinutes = 15

    public static let weekdays = [2, 3, 4, 5, 6]
    public static let weekend = [1, 7]
    public static let everyDay = [1, 2, 3, 4, 5, 6, 7]

    /// "my" and "our" said back to them.
    static func yours(_ words: String) -> String { PyRe(#"\b(?:my|our)\b"#, [.i]).sub(words, "your") }

    static func cleanDays(_ days: [Int]) -> [Int] {
        let kept = Array(Set(days.filter { (1...7).contains($0) })).sorted()
        return kept.isEmpty ? everyDay : kept
    }

    /// "weekdays", "weekends", "every day", "Mondays", "Mon, Wed and Fri".
    public static func daysText(_ days: [Int]) -> String {
        let d = cleanDays(days)
        if d == everyDay { return "every day" }
        if d == weekdays { return "weekdays" }
        if d == weekend { return "weekends" }
        let names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        if d.count == 1 { return ["Sundays", "Mondays", "Tuesdays", "Wednesdays", "Thursdays", "Fridays", "Saturdays"][d[0] - 1] }
        let words = d.map { names[$0 - 1] }
        return words.dropLast().joined(separator: ", ") + " and " + (words.last ?? "")
    }

    /// The name a routine gets from when it starts: before noon "Morning routine", before 5pm "Afternoon routine",
    /// else "Evening routine".
    public static func name(startHour: Int?) -> String {
        guard let h = startHour else { return "Routine" }
        return h < 12 ? "Morning routine" : h < 17 ? "Afternoon routine" : "Evening routine"
    }
}

/// One thing they let go, and the yes it went on.
struct RoutineLetGo: Sendable, Equatable, Codable {
    var routine: Routine
    var turnId: String
    var at: Date?
}

extension Routine {
    func isFrom(_ turn: String) -> Bool { turnId == turn || (turns ?? []).contains(turn) }

    /// This one as kept for a change to go back to: what it was before that is folded into its own turns, so a flag on an
    /// older turn still drops it whole.
    var remembered: Routine {
        var r = self
        for old in before ?? [] {
            for t in old.allTurns { r.turns = RoutineBook.adding(t, to: r.turns) }
        }
        r.before = nil
        return r
    }

    var allTurns: [String] { (turnId.map { [$0] } ?? []) + (turns ?? []) + (before ?? []).flatMap(\.allTurns) }

    /// What is left of it after a crisis flag on `turn`: as it was before the change made on it, or nil when it was told on it.
    func without(turn: String) -> Routine? {
        let old = before?.first
        if let old, old.isFrom(turn) { return nil }  // told on it: the change to it goes with it
        if isFrom(turn) {
            guard var back = old else { return nil }
            back.paused = paused
            if back.alarm?.turnId == turn { back.alarm = nil }
            return back
        }
        var r = self
        if r.alarm?.turnId == turn { r.alarm = nil }  // an alarm approved on it: the routine stays
        if var back = old, back.alarm?.turnId == turn {
            back.alarm = nil
            r.before = [back]
        }
        return r
    }
}

/// Their routines on this phone, and the one she has drafted and waits for their yes on.
public struct RoutineBook: Sendable, Equatable, Codable {
    public internal(set) var routines: [Routine] = []
    /// A routine she read back and waits on: kept only on their yes (`confirm`), dropped on anything else.
    public private(set) var draft: Routine?
    /// When she read it back: a yes after RoutineAlarms.answerWindow gets it read back again (SHOULD 4).
    public internal(set) var draftAt: Date?
    /// She asked which routine changed, waiting one turn on their answer (review-66's re-check, MUST B).
    public internal(set) var which: RoutineWhich?
    /// The one thing they let go (RoutineAdapt), kept until the next pass of a later day: a late flag on that yes brings it back.
    var letGo: RoutineLetGo?
    /// Alarms no longer wanted that the phone has not yet let go of (review-66's re-check, MUST A): each pass asks again,
    /// and one leaves here only once it is gone. Optional, so a book written before it still reads.
    private var leavingAlarms: [RoutineAlarmBooked]?
    public internal(set) var leaving: [RoutineAlarmBooked] {
        get { leavingAlarms ?? [] }
        set { leavingAlarms = newValue.isEmpty ? nil : newValue }
    }
    /// The routine whose alarm she just offered, waiting on their yes for one turn (step 3).
    public internal(set) var alarmOffer: String?
    /// When she offered it (review-66 SHOULD 2: a late "sure" keeps nothing).
    public internal(set) var alarmOfferedAt: Date?
    /// review-66 MUST 3: routines whose alarm the phone refused on a later pass; the routine row says so.
    public internal(set) var alarmTrouble: [String] = []
    /// The routine alarms booked through her hands (step 3), to withdraw when they are no longer planned.
    public internal(set) var alarmsBooked: [RoutineAlarmBooked] = []
    /// The nudges booked through the gate (step 4), by identifier, with when they ring.
    public internal(set) var nudgesBooked: [String: Date] = [:]
    /// Steps they skipped (step 6), within RoutineAdapt.window days.
    public internal(set) var skips: [RoutineSkip] = []
    /// The week-sim round: a step off on one day ("Tuesday's gym is off this week"): no what's-next, nudge or alarm for it
    /// that day.
    public internal(set) var off: [RoutineOff] {
        get { offDays ?? [] }
        set { offDays = newValue.isEmpty ? nil : newValue }
    }
    /// Optional, so a book written before it still reads.
    private var offDays: [RoutineOff]?
    /// Her question after a third skip, waiting one turn on their answer.
    public internal(set) var adaptAsk: RoutineAdaptAsk?
    /// Step 5: she asked once whether to keep the morning routine she saw; never again.
    public internal(set) var suggestedWake = false
    /// Step 5: her suggestion, waiting on their answer.
    public internal(set) var suggestion: RoutineSuggestion?

    public init() {}

    public enum Kept: Sendable, Equatable {
        /// Kept (new, or in place of one with the same name).
        case kept(Routine)
        case full
        /// Nothing waits to be confirmed.
        case nothing
    }

    /// She read `routine` back and waits on their yes. One draft at a time: a new one replaces the last.
    public mutating func propose(_ routine: Routine, now: Date? = nil) {
        var r = routine
        r.confirmed = false
        r.turns = Self.adding(r.turnId, to: r.turns)
        (draft, draftAt) = (r, now)
    }

    /// Whether her read-back waited longer than an answer to it can (SHOULD 4).
    func draftIsOld(_ now: Date) -> Bool { draftAt.map { now.timeIntervalSince($0) > RoutineAlarms.answerWindow } ?? false }
    mutating func askedAgain(_ now: Date) { draftAt = now }

    /// Their yes to the draft: kept, confirmed, as turn `turnId`'s (the yes turn: a late flag on it, or on the turn
    /// that told it, drops it). A routine of the same name is replaced, so telling one again changes it.
    public mutating func confirm(turnId: String?) -> Kept {
        guard var r = draft else { return .nothing }
        draft = nil
        r.confirmed = true
        if let turnId { r.turnId = turnId }
        r.turns = Self.adding(turnId, to: r.turns)  // the told turn stays in it (review-66 MUST 1)
        if let i = replacing(r) {
            r.id = routines[i].id
            r.before = [routines[i].remembered]
            routines[i] = r
            return .kept(r)
        }
        guard routines.count < Routines.maxRoutines else { return .full }
        routines.append(r)
        return .kept(r)
    }

    /// The kept routine a draft takes the place of: the one it changes, else the one of the same name.
    func replacing(_ draft: Routine) -> Int? {
        routines.firstIndex { $0.id == draft.id } ?? routines.firstIndex { $0.name.lowercased() == draft.name.lowercased() }
    }

    /// Their no, or a turn that is not an answer: the draft goes, nothing is kept.
    public mutating func dropDraft() { draft = nil }

    /// Kept straight away (the memory screen's edit, a test's setup): confirmed as it comes.
    @discardableResult
    public mutating func put(_ routine: Routine) -> Kept {
        if let i = routines.firstIndex(where: { $0.id == routine.id }) {
            routines[i] = routine
            return .kept(routine)
        }
        guard routines.count < Routines.maxRoutines else { return .full }
        routines.append(routine)
        return .kept(routine)
    }

    /// Forget (the memory screen): it goes. Returns whether one went.
    @discardableResult
    public mutating func remove(_ id: String) -> Bool {
        let before = routines.count
        routines.removeAll { $0.id == id }
        return routines.count != before
    }

    /// Pause or resume (the memory screen).
    public mutating func pause(_ id: String, _ paused: Bool) {
        guard let i = routines.firstIndex(where: { $0.id == id }) else { return }
        routines[i].paused = paused
    }

    /// A late crisis flag on turn `turnId` (D-67001): a routine told or first confirmed on it goes; a change made on it
    /// goes and the routine is as it was before (review-66's re-check, SHOULD 2); a draft from it goes. Returns the ids of
    /// those that went whole. The next pass takes their alarms back, and books again those of a routine that came back.
    public mutating func dropTurn(_ turnId: String) -> [String] {
        if let d = draft, d.isFrom(turnId) { draft = nil }
        off.removeAll { $0.turnId == turnId }  // a day off said on that turn: the step and its alarm are back
        if let l = letGo, l.turnId == turnId, routine(l.routine.id) == nil, routines.count < Routines.maxRoutines {
            routines.append(l.routine)
            letGo = nil
        }
        var gone: [String] = []
        routines = routines.compactMap { r in
            guard let kept = r.without(turn: turnId) else { gone.append(r.id); return nil }
            return kept
        }
        if let offer = alarmOffer, gone.contains(offer) { alarmOffer = nil }
        return gone
    }

    public func routine(_ id: String) -> Routine? { routines.first { $0.id == id } }

    /// `turns` with `turn` added once.
    static func adding(_ turn: String?, to turns: [String]?) -> [String]? {
        guard let turn else { return turns }
        var all = turns ?? []
        if !all.contains(turn) { all.append(turn) }
        return all
    }

    /// A turn that changed a kept routine (their yes to taking a step out): a late flag on it puts it back as it was.
    mutating func touched(_ id: String, turn: String?, was: Routine) {
        guard let turn, let i = routines.firstIndex(where: { $0.id == id }) else { return }
        (routines[i].turnId, routines[i].turns, routines[i].before) = (turn, [turn], [was.remembered])
    }
}

/// The book's file in her private folder.
public struct RoutineStore: Sendable {
    public let file: PrivateFile

    public init(folder: URL) { file = PrivateFile(folder: folder, name: PrivateFiles.routines) }

    /// The book, or an empty one (no file yet, or one this build cannot read).
    public func load() -> RoutineBook {
        file.read().flatMap { try? JSONDecoder().decode(RoutineBook.self, from: $0) } ?? RoutineBook()
    }

    public func save(_ book: RoutineBook, files: ProtectedFolders) {
        file.write(try? JSONEncoder().encode(book), files: files)
    }
}

/// routines step 7: the memory screen's Edit, made safe before it is kept: each step's words trimmed and cut, a step
/// left with no words taken out (one is always kept), times in range, the name never empty, the days cleaned. An alarm
/// they approved keeps its own time: an edit never moves what rings without their say.
/// `was`: the routine before the edit. A step whose words changed is read again by its label (RoutineKind), and a routine
/// with a step she cannot place gets no alarm here; one they approved before stays only while they leave it all alone.
public enum RoutineEdit {
    /// Whether the memory screen may set its alarm, as edited so far.
    public static func mayRing(_ r: Routine, was: Routine) -> Bool { cleaned(r, was: was).known }

    public static func cleaned(_ r: Routine, was: Routine? = nil) -> Routine {
        var out = r
        let ws = CharacterSet.whitespacesAndNewlines
        let name = r.name.trimmingCharacters(in: ws)
        out.name = String((name.isEmpty ? Routines.name(startHour: r.start?.hour) : name).prefix(Routines.nameLimit))
        out.days = Routines.cleanDays(r.days)
        var steps = r.steps.map { s -> RoutineStep in
            var s = s
            if was?.steps.first(where: { $0.id == s.id })?.label != s.label { s.known = nil }
            s.label = String(s.label.trimmingCharacters(in: ws).prefix(Routines.labelLimit))
            if let h = s.hour, !(0...23).contains(h) { s.hour = nil; s.minute = nil }
            if let m = s.minute, !(0...59).contains(m) { s.minute = 0 }
            if s.hour == nil { s.minute = nil }
            return s
        }.filter { !$0.label.isEmpty }
        if steps.isEmpty { steps = Array(r.steps.prefix(1)) }
        out.steps = Array(steps.prefix(Routines.maxSteps))
        if !out.known, was.map({ $0.alarm != out.alarm || $0.steps != out.steps || $0.name != out.name }) ?? true { out.alarm = nil }
        return out
    }
}
