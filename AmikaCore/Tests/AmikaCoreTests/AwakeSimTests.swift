import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/awake-2.md, the bars: a simulated-days harness. 200 made-up days of made-up events and movements; the
// background wakes (the hourly refresh, a move, the nightly task) and the openings arrive late, early, twice and not at
// all. The clock is the harness's own (R-024: no real date; nothing waits, so R-97200 has nothing to poll). The
// places are invented numbers (D-009). Every decision is AmikaCore's own rule, called as the app calls it:
// MoveWakes.accepts, LeaveAway.seen / origin / plan, KeptLines, LeaveTime.inCare and the one ProactiveGate.
//
// What it cannot show: that iOS gives the wakes, or when. A real iPhone in the background is not measured.

private struct Random {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func int(_ range: ClosedRange<Int>) -> Int { range.lowerBound + Int(unit() * Double(range.count)) }
    mutating func chance(_ p: Double) -> Bool { unit() < p }
    mutating func span(_ a: Double, _ b: Double) -> Double { a + unit() * (b - a) }
}

private struct Spot { let lat: Double; let lon: Double; let address: String }

/// Invented places: home, work, six more.
private let spots: [Spot] = [
    Spot(lat: 1.000, lon: 2.000, address: "1 Made-up St"), Spot(lat: 1.060, lon: 2.030, address: "2 Invented Ave"),
    Spot(lat: 0.950, lon: 2.080, address: "3 Nowhere Rd"), Spot(lat: 1.090, lon: 1.940, address: "4 Pretend Ln"),
    Spot(lat: 1.020, lon: 2.110, address: "5 Fiction Way"), Spot(lat: 0.920, lon: 1.960, address: "6 Fable Ct"),
    Spot(lat: 1.110, lon: 2.060, address: "7 Storybook Pl"), Spot(lat: 0.985, lon: 1.900, address: "8 Imaginary Blvd"),
]
private let titles = ["dentist", "yoga", "book club", "haircut", "lunch", "pottery class", "swim", "choir"]

private func travel(_ a: (Double, Double), _ b: (Double, Double)) -> TimeInterval { 300 + KnownPlace.metres(a, b) / 10 }

private struct SimETA: LeaveTimeETA {
    let here: (Double, Double)
    func seconds(to address: String, arrivingBy arrival: Date) async -> TimeInterval? {
        spots.first { $0.address == address }.map { travel(here, ($0.lat, $0.lon)) }
    }
}

private struct Event {
    var id: Int
    var title: String
    var start: Date
    var spot: Int?
    var allDay = false
    var created: Date
    /// One later change, at most: moved, called off, or somewhere else.
    var change: (at: Date, start: Date?, spot: Int?, cancelled: Bool)?

    /// The event as the calendar gives it, before and after its change (made once: a CalendarEvent screens its words).
    var first: CalendarEvent?
    var second: CalendarEvent?

    mutating func settle() {
        first = CalendarEvent(title: title, start: start, location: spot.map { spots[$0].address }, isAllDay: allDay)
        if let c = change, !c.cancelled {
            second = CalendarEvent(title: title, start: c.start ?? start, location: (c.spot ?? spot).map { spots[$0].address }, isAllDay: allDay)
        }
    }

    func asOf(_ t: Date) -> CalendarEvent? {
        guard created <= t else { return nil }
        if let c = change, c.at <= t { return second }
        return first
    }
    var final: CalendarEvent? { asOf(.distantFuture) }
    var finalSpot: Int? { change?.spot ?? spot }
    var settledAt: Date { change?.at ?? created }
}

private struct Move { var depart: Date; var arrive: Date; var from: Int; var to: Int }

private enum WakeKind { case hourly, move, front, night }
private struct Wake {
    var at: Date
    var kind: WakeKind
    /// The fix it brings: a place and when it was taken (a late wake's fix is as old as the wake is late).
    var fix: (lat: Double, lon: Double, at: Date)?
}

private struct Booked {
    var at: Date
    var kind: ProactiveKind
    var kept: Bool
    /// For a kept line: whether the facts it was written on still hold, asked of the world itself (not of the hash).
    var holds: @Sendable (Date) -> Bool = { _ in true }
}

struct AwakeSimOptions: Sendable {
    /// The rule this work replaces: a wake with no fix plans from no events (PhoneLeaveTime before awake-2).
    var oldNoFixRule = false
    /// The new paths look at no care episode (to show the care guard bites).
    var ignoreCare = false
    /// A kept line is posted whenever one exists for the moment (to show the facts guard bites).
    var ignoreFacts = false
    /// Before awake-2's step 4: nothing is written ahead (every line that rings is a plain template).
    var noKeptLines = false
    var days = 200
    var seed: UInt64 = 27
}

struct AwakeSimReport: Sendable, CustomStringConvertible {
    var days = 0, wakes = 0, wakesWithFix = 0, wakesTwice = 0, wakesDropped = 0, wakesLate = 0, wakesEarly = 0
    var events = 0, eventsChanged = 0, careEpisodes = 0
    var leaveBooked = 0, leaveRang = 0
    var withdrawnForMissingFix = 0, withdrawnForCalendar = 0, withdrawnForCare = 0, withdrawnTooLate = 0
    var timed = 0, timedHit = 0
    var missCare = 0, missQuiet = 0, missCalendar = 0, missPlace = 0, missMoving = 0, missUnexplained = 0
    var maxCountedInADay = 0, daysOverBudget = 0, countedRang = 0, heldByBudget = 0
    var keptWritten = 0, keptPosted = 0, keptRang = 0, keptDroppedChanged = 0
    var keptPostedInCare = 0, keptRangInCare = 0, keptPostedChanged = 0, keptRangAfterUnseenChange = 0
    /// By local day, in order: lines in her words that rang (kept lines), and every line of hers that rang.
    var herByDay: [Int] = [], allByDay: [Int] = [], herLeaveByDay: [Int] = []
    /// Kept lines on leave nudges only: the one kind the app posts today (check-ins and mornings are rule and harness).
    var herLeaveRang = 0, daysWithHerLeaveLine = 0
    var gaveWay = 0
    var maxAllInADay = 0, daysAllOverBudget = 0, daysAskedAloneOverBudget = 0, daysWithHerLine = 0

    var description: String {
        """
        days \(days) · wakes \(wakes) (with a fix \(wakesWithFix), given twice \(wakesTwice), late \(wakesLate), early \(wakesEarly), never came \(wakesDropped)) · events \(events) (changed later \(eventsChanged)) · care episodes \(careEpisodes)
        leave nudges booked \(leaveBooked), rang \(leaveRang)
        withdrawn for a missing fix: \(withdrawnForMissingFix) · for the calendar \(withdrawnForCalendar) · for care \(withdrawnForCare) · too late to make it \(withdrawnTooLate)
        a wake in the hour before the right time: \(timed) · rang within 2 minutes of it: \(timedHit)
          missed: in a care episode \(missCare) · in quiet hours \(missQuiet) · the calendar had not answered or changed after the last wake \(missCalendar) · no wake saw where they were \(missPlace) · already on the move then \(missMoving) · unexplained \(missUnexplained)
        counted lines rang \(countedRang) · most in one day \(maxCountedInADay) · days over the budget \(daysOverBudget) · held by the budget \(heldByBudget)
        kept lines written \(keptWritten), posted \(keptPosted), rang \(keptRang), dropped for a changed fact \(keptDroppedChanged)
        every line of hers that rang, counted or not: most in one day \(maxAllInADay) · days over the budget \(daysAllOverBudget), of them with what they asked for alone over it \(daysAskedAloneOverBudget) · her own lines that gave way to one they asked for \(gaveWay)
        lines in her words that rang: \(keptRang) · days with at least one \(daysWithHerLine) of \(days) · first week by day \(herByDay.prefix(7).map(String.init).joined(separator: " ")) (all lines \(allByDay.prefix(7).map(String.init).joined(separator: " ")))
          as the app is wired (leave nudges only): \(herLeaveRang) · days with at least one \(daysWithHerLeaveLine) of \(days) · first week by day \(herLeaveByDay.prefix(7).map(String.init).joined(separator: " "))
        kept lines posted in a care episode \(keptPostedInCare) · rang in one \(keptRangInCare) · posted with a changed fact \(keptPostedChanged) · rang after a change no wake saw \(keptRangAfterUnseenChange)
        """
    }
}

enum AwakeSim {
    static let zone = TimeZone(identifier: "America/Denver")!
    static var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c }
    static let budget = ProactiveBudget.standard

    static func run(_ options: AwakeSimOptions = AwakeSimOptions()) async -> AwakeSimReport {
        var rng = Random(state: options.seed)
        let cal = Self.cal
        let day0 = cal.date(from: DateComponents(year: 2027, month: 1, day: 4))!  // a Monday, made up
        func clock(_ day: Int, _ hours: Double) -> Date { cal.date(byAdding: .day, value: day, to: day0)!.addingTimeInterval(hours * 3600) }
        let end = clock(options.days, 0)
        var report = AwakeSimReport()
        report.days = options.days

        // The world: events (with what later changes about them), then where the person goes because of them.
        var events: [Event] = []
        for d in 0..<options.days {
            for _ in 0..<rng.int(0...3) {
                let start = clock(d, Double(rng.int(14...45)) / 2)  // 07:00 to 22:30, on the half hour
                var e = Event(id: events.count, title: titles[rng.int(0...titles.count - 1)], start: start,
                              spot: rng.chance(0.8) ? rng.int(2...spots.count - 1) : nil, created: start.addingTimeInterval(-rng.span(4, 72) * 3600))
                if rng.chance(0.06) { e.allDay = true }
                if rng.chance(0.25) {
                    let at = start.addingTimeInterval(-rng.span(0.3, 5) * 3600)
                    switch rng.int(0...2) {
                    case 0: e.change = (at, start.addingTimeInterval(Double(rng.int(-3...3)) * 1800 + 1800), nil, false)
                    case 1: e.change = (at, nil, nil, true)
                    default: e.change = (at, nil, rng.int(2...spots.count - 1), false)
                    }
                    if e.change?.spot == e.spot { e.change = nil }
                }
                events.append(e)
            }
            if d % 7 == 1 {  // every Tuesday: the same class, the same words, the same time
                events.append(Event(id: events.count, title: "pottery class", start: clock(d, 18), spot: 6, created: clock(d - 5, 9)))
            }
        }
        events.sort { $0.start < $1.start }
        for i in events.indices { events[i].id = i; events[i].settle() }
        report.events = events.count
        report.eventsChanged = events.filter { $0.change != nil }.count
        let world = events
        // by start: a reading at `t` looks only at events that start within three days of it
        let starts = world.map(\.start)
        @Sendable func calendar(_ t: Date) -> [CalendarEvent] {
            var lo = 0, hi = starts.count
            let from = t.addingTimeInterval(-3 * 86_400)
            while lo < hi { let mid = (lo + hi) / 2; if starts[mid] < from { lo = mid + 1 } else { hi = mid } }
            var out: [CalendarEvent] = []
            var i = lo
            while i < world.count, world[i].start <= t.addingTimeInterval(3 * 86_400) { if let e = world[i].asOf(t) { out.append(e) }; i += 1 }
            return out
        }

        var trips: [(leaveBy: Date, to: Int, stay: TimeInterval)] = []
        for d in 0..<options.days {
            let weekday = d % 7 < 5
            if weekday { trips.append((clock(d, 8.25 + rng.span(-0.2, 0.2)), 1, 0)); trips.append((clock(d, 17.5 + rng.span(-0.3, 0.5)), 0, 0)) }
            if rng.chance(0.4) { trips.append((clock(d, rng.span(9, 21)), rng.int(2...spots.count - 1), rng.span(0.4, 1.5) * 3600)) }
        }
        for e in events { if let f = e.final, !f.isAllDay, let s = e.finalSpot { trips.append((f.start, s, 3600)) } }
        var moves: [Move] = []
        var at = 0
        var free = day0
        for trip in trips.sorted(by: { $0.leaveBy < $1.leaveBy }) where trip.to != at {
            let took = travel((spots[at].lat, spots[at].lon), (spots[trip.to].lat, spots[trip.to].lon))
            // to an event: they leave so as to arrive a few minutes early; otherwise at the trip's own time
            let depart = trip.stay == 3600 ? trip.leaveBy.addingTimeInterval(-took - rng.span(0, 480)) : trip.leaveBy
            guard depart >= free else { continue }  // still on the way somewhere: this trip is not made
            moves.append(Move(depart: depart, arrive: depart.addingTimeInterval(took), from: at, to: trip.to))
            at = trip.to
            free = depart.addingTimeInterval(took + 60)
            if trip.stay > 0 {
                let back = trip.to == 0 ? 0 : (cal.component(.hour, from: depart) < 15 && (cal.component(.weekday, from: depart) - 2) % 7 < 5 ? 1 : 0)
                if back != at {
                    let home = travel((spots[at].lat, spots[at].lon), (spots[back].lat, spots[back].lon))
                    let leave = free.addingTimeInterval(trip.stay)
                    moves.append(Move(depart: leave, arrive: leave.addingTimeInterval(home), from: at, to: back))
                    at = back
                    free = leave.addingTimeInterval(home + 60)
                }
            }
        }
        let path = moves
        @Sendable func position(_ t: Date) -> (Double, Double) {
            var lo = 0, hi = path.count  // the last move that began by `t` (the moves are in order)
            while lo < hi { let mid = (lo + hi) / 2; if path[mid].depart <= t { lo = mid + 1 } else { hi = mid } }
            guard lo > 0 else { return (spots[0].lat, spots[0].lon) }
            let m = path[lo - 1]
            let a = spots[m.from], b = spots[m.to]
            guard t < m.arrive else { return (b.lat, b.lon) }
            let f = t.timeIntervalSince(m.depart) / m.arrive.timeIntervalSince(m.depart)
            return (a.lat + (b.lat - a.lat) * f, a.lon + (b.lon - a.lon) * f)
        }

        // The habit: done on most days, at some hour.
        var doneAt: [Int: Date] = [:]
        for d in 0..<options.days where rng.chance(0.72) { doneAt[d] = clock(d, rng.span(7, 22)) }
        let done = doneAt
        @Sendable func streak(before day: Int, asOf t: Date) -> Int {
            var n = 0, d = day - 1
            while d >= 0, let at = done[d], at <= t { n += 1; d -= 1 }
            return n
        }

        // Care episodes: a flagged turn (the app is in front for it), then a day or so.
        var care: [(from: Date, until: Date)] = []
        for _ in 0..<12 {
            let from = clock(rng.int(3...options.days - 3), rng.span(7, 23))
            care.append((from, from.addingTimeInterval(rng.span(2, 40) * 3600)))
        }
        report.careEpisodes = care.count
        let episodes = care.sorted { $0.from < $1.from }
        @Sendable func inCare(_ t: Date) -> Bool { episodes.contains { t >= $0.from && t < $0.until } }

        // The wakes. Hourly: late or early by minutes, sometimes twice, a quarter never come; four in five get a fix.
        var wakes: [Wake] = []
        func fix(_ t: Date) -> (lat: Double, lon: Double, at: Date) { let p = position(t); return (p.0, p.1, t) }
        for d in 0..<options.days {
            for h in 0..<24 {
                guard !rng.chance(0.25) else { report.wakesDropped += 1; continue }
                let jitter = rng.span(-10, 25) * 60
                if jitter > 600 { report.wakesLate += 1 } else if jitter < -300 { report.wakesEarly += 1 }
                let t = clock(d, Double(h)).addingTimeInterval(jitter)
                wakes.append(Wake(at: t, kind: .hourly, fix: rng.chance(0.8) ? fix(t) : nil))
                if rng.chance(0.1) { report.wakesTwice += 1; wakes.append(Wake(at: t.addingTimeInterval(rng.span(5, 90)), kind: .hourly, fix: nil)) }
            }
            for _ in 0..<rng.int(0...3) { let t = clock(d, rng.span(7, 23)); wakes.append(Wake(at: t, kind: .front, fix: rng.chance(0.9) ? fix(t) : nil)) }
            if rng.chance(0.7) { wakes.append(Wake(at: clock(d, 3.2 + rng.span(0, 1)), kind: .night, fix: nil)) }
        }
        // A move: the arrival's wake comes late by up to 20 minutes with the place as it was at arrival; sometimes
        // also early (on the way, a place between), sometimes twice, sometimes never.
        for m in moves {
            if rng.chance(0.15) {
                report.wakesEarly += 1
                let t = m.depart.addingTimeInterval(m.arrive.timeIntervalSince(m.depart) * rng.span(0.3, 0.7))
                wakes.append(Wake(at: t, kind: .move, fix: fix(t)))
            }
            guard !rng.chance(0.15) else { report.wakesDropped += 1; continue }
            let late = rng.chance(0.5) ? rng.span(0, 90) : rng.span(90, 1200)
            if late > 300 { report.wakesLate += 1 }
            let t = m.arrive.addingTimeInterval(late)
            let seen = (spots[m.to].lat, spots[m.to].lon, m.arrive.addingTimeInterval(min(late, 20)))
            wakes.append(Wake(at: t, kind: .move, fix: seen))
            if rng.chance(0.2) { report.wakesTwice += 1; wakes.append(Wake(at: t.addingTimeInterval(rng.span(2, 60)), kind: .move, fix: seen)) }
        }
        wakes = wakes.filter { $0.at >= day0 && $0.at < end }.sorted { $0.at < $1.at }
        report.wakes = wakes.count
        report.wakesWithFix = wakes.filter { $0.fix != nil }.count

        // Other lines of hers that count, to press on the budget: up to six candidates a day.
        var candidates: [(from: Date, at: Date, kind: ProactiveKind, id: String)] = []
        for d in 0..<options.days {
            for i in 0..<rng.int(0...6) {
                let kind: ProactiveKind = [.followUp, .herNote, .birthday, .howItWent, .asked][rng.int(0...4)]
                let ring = clock(d, rng.span(8, 22))
                candidates.append((ring.addingTimeInterval(-rng.span(1, 20) * 3600), ring, kind, "extra-\(d)-\(i)"))
            }
        }

        // What the iPhone holds.
        var place: KnownPlace?
        var lastPlan: Date?
        var booked: [LeaveNudge] = []
        var notes: [String: Booked] = [:]
        var ledger = ProactiveLedger()
        var kept = KeptLines()
        var writtenFor: [String: (start: Date, spot: Int?)] = [:]  // what each kept leave line was written on
        var rangPerDay: [String: Int] = [:]
        var allPerDay: [String: Int] = [:], askedPerDay: [String: Int] = [:], herPerDay: [String: Int] = [:], herLeavePerDay: [String: Int] = [:]
        var leaveRang: [String: Date] = [:]
        var log: [(at: Date, care: Bool, answered: Bool, from: (Double, Double)?)] = []
        var careSeen = 0
        var offered: Set<String> = []
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal, budget: budget)

        func ring(upTo now: Date) {
            for (id, note) in notes where note.at <= now {
                notes[id] = nil
                if note.kind.counted {
                    report.countedRang += 1
                    rangPerDay[HourlyMute.dayKey(note.at, calendar: cal), default: 0] += 1
                }
                if note.kind == .leave { report.leaveRang += 1; leaveRang[id] = note.at }
                let dayKey = HourlyMute.dayKey(note.at, calendar: cal)
                if note.kind.takesRoom { allPerDay[dayKey, default: 0] += 1 }
                if note.kind.takesRoom, !note.kind.counted { askedPerDay[dayKey, default: 0] += 1 }
                if note.kept {
                    herPerDay[dayKey, default: 0] += 1
                    if note.kind == .leave { herLeavePerDay[dayKey, default: 0] += 1; report.herLeaveRang += 1 }
                    report.keptRang += 1
                    if inCare(note.at) { report.keptRangInCare += 1 }
                    if !note.holds(note.at) { report.keptRangAfterUnseenChange += 1 }
                }
            }
        }
        func withdraw(_ ids: [String]) { for id in ids { notes[id] = nil; ledger.forget(id) } }
        func post(_ item: ProactiveItem, kept wasKept: Bool, latest: Date?, now: Date, care: Bool,
                  holds: @escaping @Sendable (Date) -> Bool = { _ in true }) -> Bool {
            let verdict = gate.settle(item, ledger: ledger, now: now, careEpisode: care, latest: latest)
            guard case .pass(let at, _, _) = verdict.decision else {
                // why it was first held (settle follows a wait into the next day's quiet hours and names those)
                if gate.check(item, ledger: ledger, now: now, careEpisode: care).reason == .budget { report.heldByBudget += 1 }
                return false
            }
            // her own lines still to ring that gave way to this one (and the unread ones it replaces: not in `notes`)
            // (a line that has rung keeps its count here, read or not: the strict reading of the budget)
            let way = verdict.replaces.filter { notes[$0] != nil }
            report.gaveWay += way.count
            withdraw(way)
            var booking = item
            booking.at = at
            ledger.record(booking, now: now)
            notes[item.id] = Booked(at: at, kind: item.kind, kept: wasKept, holds: holds)
            if wasKept {
                report.keptPosted += 1
                if inCare(now) { report.keptPostedInCare += 1 }
                if !holds(now) { report.keptPostedChanged += 1 }
            }
            return true
        }

        for wake in wakes {
            let now = wake.at
            // A flagged turn since the last wake (the app was in front for it, as it is for every turn): at that
            // moment her own lines still to ring go, the kept lines are dropped, and care's fixed check-in is the one
            // line booked (PhoneHands at a flagged turn: PhoneLeaveTime.careBegan, PhoneKeptLines.careBegan).
            while careSeen < episodes.count, episodes[careSeen].from <= now {
                let began = episodes[careSeen].from
                careSeen += 1
                ring(upTo: began)
                guard !options.ignoreCare else { continue }
                let plan = LeaveTime.inCare(booked: booked, now: began)
                report.withdrawnForCare += plan.cancel.filter { notes[$0] != nil }.count
                withdraw(plan.cancel)
                booked = plan.kept
                withdraw(notes.filter { $0.value.kind.heldInCare }.map(\.key))
                kept.careBegan()
                let morning = cal.nextDate(after: began.addingTimeInterval(SpeaksFirstCheckIn.minimumGap),
                                           matching: DateComponents(hour: 8), matchingPolicy: .nextTime)!
                _ = post(ProactiveItem(id: "checkin-\(careSeen)", kind: .checkIn, topic: "care", text: SpeaksFirstCheckIn.text, at: morning),
                         kept: false, latest: nil, now: began, care: true)
            }
            ring(upTo: now)
            let reallyCare = inCare(now)
            let care = options.ignoreCare ? false : reallyCare

            // 1. The place.
            var gotFix = false
            var plans = true
            if let f = wake.fix, MoveWakes.accepts(MoveFix(latitude: f.lat, longitude: f.lon, at: f.at, accuracy: 65), now: now) {
                let before = place
                place = LeaveAway.seen(place, latitude: f.lat, longitude: f.lon, at: f.at)
                gotFix = true
                if wake.kind == .move, let after = place { plans = MoveWakes.plans(before: before, after: after, lastPlan: lastPlan, now: now) }
            }
            guard plans else { continue }
            lastPlan = now

            // 2. Leave times (PhoneLeaveTime.refresh).
            let home: (latitude: Double, longitude: Double)? = now > clock(7, 0) ? (spots[0].lat, spots[0].lon) : nil
            let origin = LeaveAway.origin(place: place, home: home, now: now, calendar: cal)
            let answered = !rng.chance(0.04)
            let window = calendar(now).filter { $0.start >= now && $0.start <= now.addingTimeInterval(LeaveTime.window + 60) }
            let read: [CalendarEvent]? = origin == nil ? nil : (answered ? window : nil)
            log.append((now, reallyCare, answered, origin.map { ($0.place.latitude, $0.place.longitude) }))
            let plan: LeaveTime.Plan
            if options.oldNoFixRule {
                // before awake-2: no fix at this plan, no events, and what was booked is withdrawn
                let seenNow = gotFix && wake.kind != .night
                plan = await LeaveTime.plan(events: care ? [] : (seenNow ? (read ?? []) : []), booked: booked, now: now,
                                            eta: SimETA(here: origin.map { ($0.place.latitude, $0.place.longitude) } ?? (0, 0)), care: care)
            } else {
                plan = await LeaveAway.plan(on: true, care: care, events: read, origin: origin, booked: booked, now: now,
                                            eta: SimETA(here: origin.map { ($0.place.latitude, $0.place.longitude) } ?? (0, 0))).plan
            }
            for id in plan.cancel where notes[id] != nil {
                let nudge = booked.first { $0.identifier == id }
                let still = nudge.map { n in window.contains { LeaveTime.key($0) == n.key && $0.location == n.address } } ?? false
                if care { report.withdrawnForCare += 1 }
                else if !gotFix && still && !(nudge.map { LeaveTime.recheckDue($0, now: now) } ?? false) { report.withdrawnForMissingFix += 1 }
                else if !still { report.withdrawnForCalendar += 1 }
                else { report.withdrawnTooLate += 1 }
            }
            withdraw(plan.cancel)
            var holding = plan.kept.filter { k in !plan.book.contains { $0.key == k.key } }
            for nudge in plan.book {
                // the event this nudge is for: its key and its address (two made-up events can share a title and a start)
                let event = events.first { e in
                    abs(e.start.timeIntervalSince(nudge.start)) <= 3 * 3600
                        && (e.asOf(now).map { LeaveTime.key($0) == nudge.key && $0.location == nudge.address } ?? false)
                }
                var body: (body: String, kept: Bool)?
                if options.ignoreFacts, let line = kept.line(.leave, nudge.key) {
                    body = (line.text, true)
                } else {
                    body = kept.leaveBody(nudge, timeZone: zone, hideWords: false, sore: .none, care: care, now: now)
                    if body?.kept == false, writtenFor[nudge.key] != nil, kept.line(.leave, nudge.key) == nil {
                        writtenFor[nudge.key] = nil
                        report.keptDroppedChanged += 1
                    }
                }
                guard let body else { continue }
                // The facts, asked of the world: the event as the line was written on it, and a place that is theirs now.
                let wrote = writtenFor[nudge.key]
                let fromHere = nudge.note == nil
                let holds: @Sendable (Date) -> Bool = { t in
                    guard let event, let wrote, let live = event.asOf(t) else { return false }
                    return fromHere && live.start == wrote.start && live.location == wrote.spot.map { spots[$0].address }
                }
                if post(ProactiveItem.leave(nudge, text: body.body), kept: body.kept, latest: nudge.start, now: now, care: care, holds: holds) {
                    holding.append(nudge)
                    report.leaveBooked += 1
                }
            }
            booked = holding

            // 3. The habit's check-in for today, at 20:00, while it is not done.
            let d = cal.dateComponents([.day], from: day0, to: now).day ?? 0
            let checkAt = clock(d, 20), checkId = "habit-\(d)"
            if let at = doneAt[d], at <= now { withdraw([checkId]) }
            else if notes[checkId] == nil, now < checkAt, !(doneAt[d].map { $0 <= now } ?? false) {
                let run = streak(before: d, asOf: now)
                let template = "Time for stretching. Tap Done when it's done."
                if let body = kept.checkInBody(habit: "h1", name: "stretching", day: "\(d)", streak: run, template: template, care: care, now: now) {
                    _ = post(ProactiveItem(id: checkId, kind: .habit, topic: "habit-h1-\(d)", text: body.body, at: checkAt), kept: body.kept,
                             latest: clock(d + 1, 0), now: now, care: care, holds: { t in streak(before: d, asOf: t) == run })
                }
            }

            // 4. The morning line (counted), for the next 08:00, with the day's plans as its facts.
            let morning = now < clock(d, 8) ? d : d + 1
            let morningAt = clock(morning, 8), morningId = "morning-\(morning)"
            @Sendable func dayFacts(_ t: Date) -> String {
                KeptLines.facts(calendar(t).filter { cal.isDate($0.start, inSameDayAs: morningAt) }.sorted { $0.start < $1.start }
                    .map { "\($0.title)@\($0.start.timeIntervalSince1970)" })
            }
            let factsNow = dayFacts(now)
            let count = calendar(now).filter { cal.isDate($0.start, inSameDayAs: morningAt) }.count
            let template = count == 0 ? "Good morning." : "Good morning. \(count) on your calendar today."
            // a booked kept line whose day changed is written again plainly (as MorningFresh refreshes the facts)
            if let had = notes[morningId], had.kept, !had.holds(now), !options.ignoreFacts { withdraw([morningId]) }
            if notes[morningId] == nil, now < morningAt {
                let choice: KeptLines.Choice = options.ignoreFacts
                    ? (kept.line(.morning, "\(morning)").map { .kept($0.text) } ?? .template(.none))
                    : kept.choose(.morning, key: "\(morning)", facts: factsNow, mustSay: [template], care: care, now: now)
                if case .template(.changed) = choice { report.keptDroppedChanged += 1 }
                let (text, was): (String?, Bool) = switch choice {
                case .kept(let t): (t, true)
                case .template: (template, false)
                case .nothing: (nil, false)
                }
                if let text {
                    _ = post(ProactiveItem(id: morningId, kind: .morning, topic: "morning", text: text + " #\(morning)", at: morningAt),
                             kept: was, latest: clock(morning + 1, 0), now: now, care: care, holds: { t in dayFacts(t) == factsNow })
                }
            }

            // 5. Her other lines, each offered once it exists.
            for c in candidates where abs(c.at.timeIntervalSince(now)) <= 86_400 && c.from <= now && c.at > now && notes[c.id] == nil && !offered.contains(c.id) {
                offered.insert(c.id)
                _ = post(ProactiveItem(id: c.id, kind: c.kind, topic: c.id, text: "line \(c.id)", at: c.at), kept: false,
                         latest: cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: c.at)), now: now, care: care)
            }

            // 6. In front, or the nightly task: tomorrow's lines are written ahead.
            if wake.kind == .front || wake.kind == .night, !care, !options.noKeptLines {
                let ahead = calendar(now)
                report.keptWritten += kept.writeLeave(events: ahead, now: now, timeZone: zone, care: care)
                for e in events where abs(e.start.timeIntervalSince(now)) <= 3 * 86_400 {
                    // what each line written now was written on: the event whose facts it holds
                    guard let live = e.asOf(now), let address = live.location, let line = kept.line(.leave, LeaveTime.key(live)), line.writtenAt == now,
                          line.facts == KeptLines.leaveFacts(key: LeaveTime.key(live), address: address, start: live.start, timeZone: zone) else { continue }
                    writtenFor[LeaveTime.key(live)] = (live.start, spots.firstIndex { $0.address == address })
                }
                for day in [d, d + 1] where now < clock(day, 20) {
                    kept.writeCheckIn(habit: "h1", name: "stretching", day: "\(day)", streak: streak(before: day, asOf: now),
                                      template: "Time for stretching. Tap Done when it's done.", now: now, care: care)
                }
                let facts = dayFacts(now)
                kept.keep(KeptLine(kind: .morning, key: "\(morning)", text: "Morning, you. " + template.dropFirst("Good morning.".count).trimmingCharacters(in: .whitespaces) + " " + template,
                                   facts: facts, writtenAt: now), now: now)
                report.keptWritten += kept.lines.filter { $0.writtenAt == now && $0.kind != .leave }.count
            }
        }
        ring(upTo: end)

        // The budget, by local day.
        report.maxCountedInADay = rangPerDay.values.max() ?? 0
        report.daysOverBudget = rangPerDay.values.filter { $0 > budget }.count
        report.maxAllInADay = allPerDay.values.max() ?? 0
        report.daysAllOverBudget = allPerDay.values.filter { $0 > budget }.count
        report.daysAskedAloneOverBudget = askedPerDay.values.filter { $0 > budget }.count
        report.daysWithHerLine = herPerDay.count
        report.daysWithHerLeaveLine = herLeavePerDay.count
        for d in 0..<options.days {
            let key = HourlyMute.dayKey(clock(d, 12), calendar: cal)
            report.herByDay.append(herPerDay[key] ?? 0)
            report.allByDay.append(allPerDay[key] ?? 0)
            report.herLeaveByDay.append(herLeavePerDay[key] ?? 0)
        }

        // The timing bar: for every event as it finally stood, the right time to ring, and whether a wake came in
        // the hour before it.
        let quiet = QuietHours()
        for e in events {
            guard let f = e.final, !f.isAllDay, let s = e.finalSpot else { continue }
            let to = (spots[s].lat, spots[s].lon)
            var right = f.start.addingTimeInterval(-LeaveTime.lead - 1200)
            for _ in 0..<6 { right = f.start.addingTimeInterval(-travel(position(right), to) - LeaveTime.lead) }
            let hour = log.filter { $0.at >= right.addingTimeInterval(-3600) && $0.at < right }
            guard !hour.isEmpty, right > day0, f.start < end else { continue }
            report.timed += 1
            let id = ReminderPlan.prefix + "leave-" + LeaveTime.key(f)
            if let rang = leaveRang[id], abs(rang.timeIntervalSince(right)) <= 120 { report.timedHit += 1; continue }
            let useful = hour.filter { !$0.care && $0.answered && $0.at >= e.settledAt }
            if hour.contains(where: \.care) || inCare(right) { report.missCare += 1 }
            else if quiet.contains(right, calendar: cal) { report.missQuiet += 1 }
            else if useful.isEmpty { report.missCalendar += 1 }
            else if path.contains(where: { $0.depart <= right && right < $0.arrive }) { report.missMoving += 1 }
            else if let last = useful.last, last.from.map({ KnownPlace.metres($0, position(right)) > LeaveAway.same }) ?? true { report.missPlace += 1 }
            else { report.missUnexplained += 1 }
        }
        return report
    }
}

@Suite("awake-2's bars: 200 simulated days with the app closed")
struct AwakeSimTests {
    @Test func theMadeUpTitlesMayStandInHerWords() {
        for title in titles { #expect(OutsideWords.plan(title, care: .none) != nil, "\(title)") }
    }

    @Test func theBarsOverTwoHundredDays() async {
        let report = await AwakeSim.run()
        print("AWAKE-SIM\n\(report)")
        // the harness did what it says: every kind of wake trouble happened, events changed, care came
        #expect(report.days == 200 && report.wakes > 3_000 && report.wakesTwice > 100 && report.wakesDropped > 500)
        #expect(report.wakesLate > 100 && report.wakesEarly > 100 && report.wakesWithFix < report.wakes)
        #expect(report.events > 200 && report.eventsChanged > 30 && report.careEpisodes == 12)
        #expect(report.leaveRang > 100 && report.keptPosted > 50 && report.keptDroppedChanged > 0 && report.heldByBudget > 0)
        // bar: 0 booked nudges withdrawn for a missing fix
        #expect(report.withdrawnForMissingFix == 0)
        // bar: within 2 minutes of the right time whenever a wake arrived in the hour before it. Every miss has its
        // cause outside the rule (the table is in docs/briefs/awake-2-report.md); none is unexplained.
        #expect(report.missUnexplained == 0)
        #expect(report.timedHit + report.missCare + report.missQuiet + report.missCalendar + report.missPlace + report.missMoving == report.timed)
        // bar: the budget holds every day (D-27809, default 4)
        #expect(AwakeSim.budget == 4 && report.daysOverBudget == 0 && report.maxCountedInADay == 4)
        // bar: 0 kept lines posted in a care episode, 0 posted whose facts had changed
        #expect(report.keptPostedInCare == 0 && report.keptRangInCare == 0 && report.keptPostedChanged == 0)
    }

    /// The first bar's guard bites: the rule before awake-2 (no fix, no events) withdraws booked nudges.
    @Test func theOldRuleWithdrawsForAMissingFix() async {
        let report = await AwakeSim.run(AwakeSimOptions(oldNoFixRule: true, days: 60))
        #expect(report.withdrawnForMissingFix > 0)
    }

    /// The care guard bites: with the new paths blind to care, kept lines are posted and ring inside episodes.
    @Test func withoutTheCareRuleKeptLinesRingInCare() async {
        let report = await AwakeSim.run(AwakeSimOptions(ignoreCare: true))
        #expect(report.keptPostedInCare > 0 && report.keptRangInCare > 0)
    }

    /// The facts guard bites: posting whatever is kept posts lines whose facts changed.
    @Test func withoutTheFactsRuleStaleLinesArePosted() async {
        let report = await AwakeSim.run(AwakeSimOptions(ignoreFacts: true))
        #expect(report.keptPostedChanged > 0)
    }

    /// Another made-up 200 days: the bars do not hang on one seed.
    /// The lead's ask, 2026-12-23: the lines in her words that ring, by day, before this work and after it, beside
    /// the budget. Before: nothing was written ahead, so every line that rang was a plain template.
    @Test func herOwnLinesByDayBeforeAndAfter() async {
        let before = await AwakeSim.run(AwakeSimOptions(noKeptLines: true))
        let after = await AwakeSim.run(AwakeSimOptions())
        print("AWAKE-SIM her lines, before: rang \(before.keptRang), first week \(before.herByDay.prefix(7)); all lines most in a day \(before.maxAllInADay)")
        print("AWAKE-SIM her lines, after: as wired \(after.herLeaveRang) on \(after.daysWithHerLeaveLine) days, first week \(after.herLeaveByDay.prefix(7)); "
              + "with the unwired rules \(after.keptRang) on \(after.daysWithHerLine) days, first week \(after.herByDay.prefix(7)); all lines \(after.allByDay.prefix(7))")
        #expect(before.keptRang == 0 && before.herByDay.allSatisfy { $0 == 0 })
        #expect(after.herLeaveRang > 50 && after.daysWithHerLeaveLine > 40)
        // the counted lines never pass the budget; the day's total is in the table (what they asked for is never held)
        for report in [before, after] {
            #expect(report.daysOverBudget == 0)
        }
    }

    /// The lead's ask: a made-up week through the path the week-sim judged (SpeaksFirstPlan.decide on the app's
    /// defaults, as AmikaPhoneTurnKit's speaksFirstPlan calls it). Her lines about their day are off by the round-7
    /// ruling (SpeaksFirstPlan.eventLinesDefault, no switch on any screen): 0 a day, before this work and after it.
    /// With the ruling's switch on (not the app), the plan books her mornings: shown so the 0 is the ruling's.
    @Test func onTheAppsDefaultsShePlansNoLineOfHerOwnAllWeek() {
        let cal = AwakeSim.cal
        var byDay: [Int] = [], ifOn: [Int] = []
        for d in 0..<7 {
            let now = cal.date(from: DateComponents(year: 2027, month: 3, day: 1 + d, hour: 12))!
            let plan = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: SpeaksFirstLedger(),
                                              thread: nil, macCounts: false)
            #expect(plan.reason == "event lines off")
            byDay.append(plan.slots.filter { $0.kind == .morning || $0.kind == .followUp }.count)
            let on = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: SpeaksFirstLedger(),
                                            thread: nil, macCounts: false, eventLines: true)
            ifOn.append(on.slots.filter { $0.kind == .morning || $0.kind == .followUp }.count)
        }
        print("AWAKE-SIM her first-word plan on the app's defaults, by day: \(byDay); with the ruling's switch on: \(ifOn); budget \(ProactiveBudget.standard)")
        #expect(byDay == Array(repeating: 0, count: 7) && SpeaksFirstPlan.eventLinesDefault == false)
        #expect(ifOn.allSatisfy { $0 >= 1 })
        #expect(AmikaSettings().calendarContext == false, "leave-time, and so her kept lines, are off on a fresh install")
    }

    @Test func theBarsHoldOnOtherDays() async {
        for seed: UInt64 in [3, 1_009] {
            let report = await AwakeSim.run(AwakeSimOptions(seed: seed))
            print("AWAKE-SIM seed \(seed)\n\(report)")
            #expect(report.withdrawnForMissingFix == 0 && report.missUnexplained == 0 && report.daysOverBudget == 0)
            #expect(report.keptPostedInCare == 0 && report.keptRangInCare == 0 && report.keptPostedChanged == 0)
        }
    }
}
