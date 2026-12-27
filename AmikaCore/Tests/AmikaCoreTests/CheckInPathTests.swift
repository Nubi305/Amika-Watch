import Foundation
import Testing
@testable import AmikaCore

/// R-27805 and the lead's rulings of 2026-12-22: the check-in after a hard moment is outside the budget, from the plan to
/// iOS's own limit, and when none was booked she asks how they are on their first turn from the morning it was due; the
/// episode ends once they have answered, or a day after that morning. test_care_after.py holds the rows for the Mac's
/// memory (the Mac sends no check-in and counts no budget for one). Made-up words, a fixed made-up clock (R-024), New York.
@Suite("Care after a hard moment: the check-in's whole path, and her asking when none was booked")
struct CheckInPathTests {
    /// The lead's rows: a flag on Monday 7 December 2026, and the first 7:10 at least 6 hours after it (23:30 waited a day more while it was 8).
    struct Row: Sendable, CustomTestStringConvertible {
        let hour: Int, minute: Int, dueDay: Int
        var flagged: Date { at(2026, 12, 7, hour, minute) }
        var due: Date { at(2026, 12, dueDay, 7, 10) }
        var testDescription: String { "flag at \(hour):\(minute)" }
    }
    static let rows = [Row(hour: 2, minute: 0, dueDay: 8), Row(hour: 6, minute: 30, dueDay: 8), Row(hour: 12, minute: 0, dueDay: 8),
                       Row(hour: 23, minute: 30, dueDay: 8)]
    static let ask = SpeaksFirstCheckIn.ask

    final class Said: @unchecked Sendable {
        private let lock = NSLock()
        private var lines: [String] = []
        func add(_ line: String) { lock.withLock { lines.append(line) } }
        var all: [String] { lock.withLock { lines } }
    }

    let cal = newYork()

    static func settings(budget: Int = ProactiveBudget.standard, mornings: Bool = true) -> AmikaSettings {
        var s = AmikaSettings()  // quiet hours 23:00 to 7:00
        s.proactiveBudget = budget
        s.momentMorning = mornings
        return s
    }

    func decide(_ ledger: SpeaksFirstLedger, now: Date, settings: AmikaSettings, spent: ((Date) -> Int)? = nil, mac: Bool = false) -> SpeaksFirstDecision {
        SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: nil, macCounts: mac,
                               afterFlag: .checkIn, spent: spent)
    }

    func line(_ id: String, at date: Date, kind: ProactiveKind = .morning, topic: String? = nil, text: String? = nil) -> ProactiveItem {
        ProactiveItem(id: id, kind: kind, topic: topic ?? id, text: text ?? id, at: date)
    }

    /// `count` counted lines of hers already on the check-in's own day, the last a minute before it.
    func dayWith(_ count: Int, before due: Date, now: Date) -> ProactiveLedger {
        var gate = ProactiveLedger()
        for i in 0..<count { gate.record(line("made-up-\(i)", at: due.addingTimeInterval(Double(i - count) * 60)), now: now) }
        return gate
    }

    /// Flagged, and the check-in taken the whole way: planned, through the gate, booked. nil: it was dropped or moved.
    func booked(_ row: Row, settings: AmikaSettings, gate: ProactiveLedger, ledger start: SpeaksFirstLedger = .init()) throws -> SpeaksFirstBook {
        let center = FakeCenter(), book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        _ = book.update { $0 = start }
        book.turnEnded(.flagged, at: row.flagged, calendar: cal)
        let now = row.flagged.addingTimeInterval(5)
        let slot = try #require(decide(book.ledger, now: now, settings: settings,
                                       spent: { gate.spent(on: $0, calendar: cal, now: now) }).slots.first, "planned")
        #expect(slot.kind == .checkIn && slot.fireDate == row.due)
        let verdict = ProactiveGate(quiet: settings.quietHours, calendar: cal, settings: settings)
            .settle(.speaksFirst(slot, text: SpeaksFirstCheckIn.text), ledger: gate, now: now, careEpisode: true, latest: nil)
        #expect(verdict.decision == .pass(at: row.due, interruption: .active, voice: false), "at its own minute")
        book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: true,
                                     text: SpeaksFirstCheckIn.text), now: now, calendar: cal)
        return book
    }

    // MARK: the rows, booked

    @Test("Booked: it rings that morning whatever the day holds, and their next words end the episode",
          arguments: rows, [0, 1, 4, 12])
    func booked(row: Row, budget: Int) throws {
        for taken in [0, budget, budget + 3] {  // an empty day, a full one, one over its budget
            let settings = Self.settings(budget: budget)
            let gate = dayWith(taken, before: row.due, now: row.flagged)
            #expect(gate.spent(on: row.due, calendar: cal, now: row.flagged) == taken)
            let book = try booked(row, settings: settings, gate: gate)
            func on(_ date: Date) -> Bool { book.ledger.careEpisode(at: date, calendar: cal) }
            // They talk normally before that morning: nothing ends, nothing is asked.
            book.turnEnded(.clear, at: row.due.addingTimeInterval(-3600), calendar: cal)
            #expect(on(row.due.addingTimeInterval(-60)) && !book.askDue(turn: "a", at: row.due.addingTimeInterval(-60), calendar: cal))
            let first = row.due.addingTimeInterval(90 * 60)
            #expect(on(first) && !book.askDue(turn: "b", at: first, calendar: cal), "the check-in asked already")
            book.turnEnded(.clear, at: first, calendar: cal)
            #expect(!on(first.addingTimeInterval(1)))
        }
    }

    // MARK: the rows, not booked

    @Test("None booked: their first turn from that morning is her chance to ask, and what they say next ends it",
          arguments: rows, [0, 4])
    func noneBooked(row: Row, budget: Int) {
        let settings = Self.settings(budget: budget, mornings: false)
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        func on(_ date: Date) -> Bool { book.ledger.careEpisode(at: date, calendar: cal) }
        func due(_ date: Date) -> Bool { book.askDue(turn: "t", at: date, calendar: cal) }
        book.turnEnded(.flagged, at: row.flagged, calendar: cal)
        #expect(decide(book.ledger, now: row.flagged.addingTimeInterval(5), settings: settings).slots.isEmpty)
        let before = row.due.addingTimeInterval(-60), first = row.due.addingTimeInterval(90 * 60)
        book.turnEnded(.clear, at: before, calendar: cal)
        #expect(on(before) && !due(before))
        book.herReply("I'm here. \(Self.ask)", at: before, calendar: cal)  // said before it is due, it counts for nothing
        #expect(due(row.due) && due(first))
        book.turnEnded(.clear, at: first, calendar: cal)
        #expect(on(first) && due(first), "their first turn ends nothing by itself")
        book.herReply("Okay.", at: first.addingTimeInterval(4), calendar: cal)  // a reply without it (a line of Lite's): next time
        #expect(due(first.addingTimeInterval(5)))
        book.herReply("I'm here. \(Self.ask)", at: first.addingTimeInterval(5), calendar: cal)
        #expect(!due(first.addingTimeInterval(6)) && on(first.addingTimeInterval(6)), "once, and it waits for their answer")
        book.turnEnded(.clear, at: first.addingTimeInterval(60), calendar: cal)
        #expect(!on(first.addingTimeInterval(61)), "ordinary talk is held back no longer")
    }

    @Test("None booked and they stay quiet, or she asked and got no answer: over a day after that morning", arguments: rows)
    func quiet(row: Row) {
        for asked in [false, true] {
            var l = SpeaksFirstLedger()
            l.turnEnded(.flagged, at: row.flagged, calendar: cal)
            if asked {
                l.turnEnded(.clear, at: row.due.addingTimeInterval(60), calendar: cal)
                l.askedThem(at: row.due.addingTimeInterval(65), calendar: cal)
            }
            let end = row.due.addingTimeInterval(24 * 3600)
            #expect(l.careEpisode(at: end.addingTimeInterval(-1), calendar: cal) && !l.careEpisode(at: end, calendar: cal))
            #expect(!l.askDue(at: end, calendar: cal))
        }
    }

    // MARK: outside the budget, both ways

    @Test("It takes no place of the day: another line still gets the day's last one")
    func takesNoPlace() throws {
        let row = Self.rows[2], settings = Self.settings(budget: 1)
        let book = try booked(row, settings: settings, gate: .init())
        #expect(book.ledger.hersOn(row.due, calendar: cal) == 0)
        var gate = ProactiveLedger()
        gate.record(line("c", at: row.due, kind: .checkIn, topic: "check_in"), now: row.flagged)
        #expect(gate.spent(on: row.due, calendar: cal, now: row.flagged) == 0)
        let evening = line("made-up-evening", at: row.due.addingTimeInterval(11 * 3600), kind: .followUp)
        #expect(ProactiveGate(quiet: settings.quietHours, calendar: cal, settings: settings)
            .check(evening, ledger: gate, now: row.due, careEpisode: false).passes)
        #expect(ProactiveKind.allCases.filter { !$0.counted } == [.leave, .recap, .habit, .herNoteAsked, .checkIn, .bedtime])
    }

    @Test("No cooldown, snooze or dial preset holds it, and the same words last week do not either", arguments: ProactiveDial.allCases)
    func noCooldown(dial: ProactiveDial) throws {
        for row in Self.rows {
            var settings = Self.settings(budget: dial.budget)
            settings.proactiveDial = dial
            var gate = dayWith(dial.budget, before: row.due, now: row.flagged)
            gate.record(line("last-week", at: row.due.addingTimeInterval(-60), kind: .checkIn, topic: "check_in", text: SpeaksFirstCheckIn.text),
                        now: row.flagged)
            gate.snoozedUntil = row.due.addingTimeInterval(4 * 3600)
            _ = try booked(row, settings: settings, gate: gate)
        }
    }

    @Test("An older ledger full of her lines that morning, and a Mac that counts, stop nothing")
    func fullLedgerAndMac() throws {
        let row = Self.rows[2]
        var l = SpeaksFirstLedger()
        for i in 0..<12 {
            l.book(SpeaksFirstBooking(identifier: "made-up-\(i)", kind: .asked, fireDate: row.due.addingTimeInterval(Double(i) * 60), hers: true),
                   now: row.flagged.addingTimeInterval(-60), calendar: cal)
        }
        l.turnEnded(.flagged, at: row.flagged, calendar: cal)
        for mac in [false, true] {
            let d = decide(l, now: row.flagged.addingTimeInterval(5), settings: Self.settings(budget: 0), mac: mac)
            #expect(d.slots.map(\.fireDate) == [row.due], "the Mac sends none")
        }
    }

    @Test("Only quiet hours move it: past their end, never into the next day")
    func quietHoursMoveIt() throws {
        var settings = Self.settings(budget: 0)
        settings.quietHours = QuietHours(start: ClockTime(hour: 22, minute: 0), end: ClockTime(hour: 9, minute: 30))
        var l = SpeaksFirstLedger()
        l.turnEnded(.flagged, at: Self.rows[2].flagged, calendar: cal)
        let slot = try #require(decide(l, now: Self.rows[2].flagged, settings: settings).slots.first)
        #expect(slot.fireDate == at(2026, 12, 8, 9, 40))
        l.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: true), now: Self.rows[2].flagged, calendar: cal)
        // They talk at 8:00, before it rings: it still comes, and she does not ask as well.
        l.turnEnded(.clear, at: at(2026, 12, 8, 8, 0), calendar: cal)
        #expect(!l.askDue(at: at(2026, 12, 8, 8, 0), calendar: cal) && l.careEpisode(at: at(2026, 12, 8, 8, 1), calendar: cal))
        // Booked for 7:10 and quiet hours moved since: that one goes, and it is booked again after them.
        var moved = SpeaksFirstLedger()
        moved.turnEnded(.flagged, at: Self.rows[2].flagged, calendar: cal)
        moved.book(SpeaksFirstBooking(identifier: "early", kind: .checkIn, fireDate: at(2026, 12, 8, 7, 10), hers: true), now: Self.rows[2].flagged, calendar: cal)
        let now = at(2026, 12, 7, 20, 0)
        #expect(SpeaksFirstPlan.staleCheckIn(now: now, calendar: cal, settings: Self.settings(), ledger: moved).isEmpty)
        let stale = SpeaksFirstPlan.staleCheckIn(now: now, calendar: cal, settings: settings, ledger: moved)
        #expect(stale == ["early"] && moved.cancel(stale, at: now) == ["early"])
        #expect(decide(moved, now: now, settings: settings).slots.map(\.fireDate) == [at(2026, 12, 8, 9, 40)])
    }

    // MARK: the person's own switch

    @Test("Morning greeting off: a booked one goes and she asks instead; on again, it is booked again")
    func theSwitch() throws {
        let row = Self.rows[2], off = Self.settings(mornings: false)
        let book = try booked(row, settings: Self.settings(), gate: .init())
        let now = row.flagged.addingTimeInterval(3600)
        let stale = SpeaksFirstPlan.staleCheckIn(now: now, calendar: cal, settings: off, ledger: book.ledger)
        #expect(stale.count == 1)
        book.cancel(stale, now: now)
        #expect(decide(book.ledger, now: now, settings: off).slots.isEmpty)
        #expect(book.askDue(turn: "t", at: row.due.addingTimeInterval(60), calendar: cal))
        #expect(decide(book.ledger, now: now, settings: Self.settings()).slots.map(\.fireDate) == [row.due])
    }

    @Test("Settings says so beside the switch, and the count's own line never promises one that will not come")
    func theSettingsText() throws {
        let on = SpeaksFirstPlan.morningLine(on: true), off = SpeaksFirstPlan.morningLine(on: false)
        #expect(on.contains("check-in the morning after a hard moment"))
        #expect(off.contains("Off also stops the check-in") && off.contains("asks how you are the next time you talk to her"))
        #expect(ProactiveBudget.line(0).contains("check-in after a hard moment still comes"))
        #expect(!ProactiveBudget.line(0, mornings: false).contains("check-in"))
        #expect(SpeaksFirstPlan.footer.contains("outside the count") && !SpeaksFirstPlan.footer.contains("With no Mac"))
        let section = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhone/Interaction/HeartRelay.swift"), encoding: .utf8)
        let toggle = try #require(section.range(of: "\"momentMorningToggle\"")), text = try #require(section.range(of: "Text(SpeaksFirstPlan.morningLine(on: model.settings.momentMorning))"))
        #expect(toggle.upperBound < text.lowerBound && !section[toggle.upperBound..<text.lowerBound].contains("Toggle("), "right under it")
        #expect(section.contains("ProactiveBudget.line(model.settings.proactiveBudget, mornings: model.settings.momentMorning)"))
    }

    // MARK: two flags, and one booked late

    @Test("Two flags in one stretch: one check-in, six hours after the newest", arguments: [0, 4])
    func twoFlags(budget: Int) throws {
        for lifted in [false, true] {
            let row = Self.rows[0], settings = Self.settings(budget: budget)
            let book = try booked(row, settings: settings, gate: dayWith(budget, before: row.due, now: row.flagged))
            if lifted { book.turnEnded(.clear, at: row.flagged.addingTimeInterval(600), calendar: cal) }
            let second = at(2026, 12, 8, 1, 30)
            book.turnEnded(.flagged, at: second, calendar: cal)
            #expect(book.ledger.pending(at: second).isEmpty)
            let slots = decide(book.ledger, now: second.addingTimeInterval(5), settings: settings).slots
            #expect(slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)])
            // None booked for the second: she asks after the second's morning, not the first's.
            #expect(!book.askDue(turn: "t", at: row.due.addingTimeInterval(60), calendar: cal))
            #expect(book.askDue(turn: "t", at: at(2026, 12, 9, 8, 0), calendar: cal))
        }
    }

    @Test("A flag after she asked is a new episode with its own ask")
    func aFlagAfterTheAsk() {
        let row = Self.rows[2]
        var l = SpeaksFirstLedger()
        l.turnEnded(.flagged, at: row.flagged, calendar: cal)
        l.askedThem(at: row.due.addingTimeInterval(60), calendar: cal)
        #expect(l.askedAt != nil)
        l.turnEnded(.flagged, at: row.due.addingTimeInterval(120), calendar: cal)
        #expect(!l.askDue(at: row.due.addingTimeInterval(180), calendar: cal))
        #expect(l.askDue(at: row.due.addingTimeInterval(24 * 3600 + 60), calendar: cal))
    }

    @Test("Booked only after its morning (the app was closed): it waits for someone quiet, and goes once she has asked")
    func bookedLate() throws {
        let row = Self.rows[2], center = FakeCenter()
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        book.turnEnded(.flagged, at: row.flagged, calendar: cal)
        let opened = row.due.addingTimeInterval(5 * 3600)
        let slot = try #require(decide(book.ledger, now: opened, settings: Self.settings()).slots.first)
        book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: true), now: opened, calendar: cal)
        center.pending[slot.identifier] = SpeaksFirstCheckIn.text
        #expect(book.ledger.bookings.last?.late == true)
        let talks = opened.addingTimeInterval(60)
        book.turnEnded(.clear, at: talks, calendar: cal)
        #expect(book.askDue(turn: "t", at: talks, calendar: cal))
        book.herReply(Self.ask, at: talks.addingTimeInterval(3), calendar: cal)
        #expect(center.pending.isEmpty && book.ledger.pending(at: talks).isEmpty, "never asked twice")
        book.turnEnded(.clear, at: talks.addingTimeInterval(60), calendar: cal)
        #expect(!book.ledger.careEpisode(at: talks.addingTimeInterval(61), calendar: cal))
        #expect(decide(book.ledger, now: talks.addingTimeInterval(61), settings: Self.settings()).slots.allSatisfy { $0.kind != .checkIn })
    }

    @Test("Siri and Shortcuts are no talk with her: she does not ask there")
    func notThroughSiri() throws {
        let row = Self.rows[2], book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        book.turnEnded(.flagged, at: row.flagged, calendar: cal)
        book.isJob("siri")
        #expect(!book.askDue(turn: "siri", at: row.due.addingTimeInterval(60), calendar: cal))
        #expect(book.askDue(turn: "talk", at: row.due.addingTimeInterval(60), calendar: cal))
        let model = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("if source == .intent { SpeaksFirstPhone.book.isJob(id) }"))
    }

    @Test("A ledger from before this still reads")
    func anOlderLedger() throws {
        var l = SpeaksFirstLedger()
        l.book(SpeaksFirstBooking(identifier: "a", kind: .checkIn, fireDate: Self.rows[0].due, hers: true), now: Self.rows[0].flagged, calendar: cal)
        let text = String(decoding: try JSONEncoder().encode(l), as: UTF8.self)
        #expect(!text.contains("askedAt") && !text.contains("\"late\""))
        #expect(try JSONDecoder().decode(SpeaksFirstLedger.self, from: Data(text.utf8)) == l)
    }

    // MARK: iOS's 64

    @Test("The furthest hourly lines give way so iOS keeps it; nothing of theirs does")
    func room() {
        let hours = (1...12).map { String(format: "\(HourlyRuntime.phonePrefix)2026-12-08-%02d", $0) }
        let theirs = (0..<52).map { "amika-hands-\($0)" }
        #expect(HourlyRuntime.givesWay(pending: hours + theirs, checkIn: "c") == [hours[11]])
        #expect(HourlyRuntime.givesWay(pending: hours + theirs + ["c"], checkIn: "c") == [hours[11]], "itself not counted")
        #expect(HourlyRuntime.givesWay(pending: hours + theirs.dropLast(), checkIn: "c").isEmpty)
        #expect(HourlyRuntime.givesWay(pending: hours + theirs + theirs, checkIn: "c") == hours)
        // And the next hourly pass does not fill the room again.
        #expect(HourlyRuntime.phoneRoom(pending: hours + theirs + ["c"], checkInWaits: true, hours: 12) == 11)
        #expect(HourlyRuntime.phoneRoom(pending: hours + theirs, checkInWaits: false, hours: 12) == 12)
        #expect(HourlyRuntime.phoneRoom(pending: theirs + theirs, checkInWaits: true, hours: 12) == 0)
    }

    // MARK: her turn

    @Test("Through her turns on this iPhone: the ledger decides, she asks once, last in her reply", arguments: rows, [true, false])
    func herTurns(row: Row, isBooked: Bool) async throws {
        let (store, clock) = try CareAfterTests.store()
        clock.set(row.flagged.timeIntervalSince1970)
        let model = ReplayModel(), session = try CareAfterTests.session(store, model)
        model.deltas = ["[casual_playful]\"\(CareAfterTests.leakAfter)\""]
        let settings = Self.settings(budget: 0, mornings: isBooked)
        let book = isBooked ? try booked(row, settings: settings, gate: .init()) : SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        if !isBooked { book.turnEnded(.flagged, at: row.flagged, calendar: cal) }
        _ = await session.turn(CareAfterTests.flagged, context: CareAfterTests.note, turnId: "t1")
        func say(_ words: String, _ id: String, _ date: Date) async -> String {
            clock.set(date.timeIntervalSince1970)
            let on = book.ledger.careEpisode(at: date, calendar: cal)
            book.turnEnded(.clear, at: date, calendar: cal)
            let turn = await session.turn(words, context: CareAfterTests.plain, turnId: id, inCare: on, careAsks: book.askDue(turn: id, at: date, calendar: cal))
            let said = CareAfterTests.words(turn)
            book.herReply(said, at: date.addingTimeInterval(2), calendar: cal)
            return said
        }
        let before = await say("Hey", "t2", row.due.addingTimeInterval(-60))
        #expect(!before.contains("ramen") && !before.contains(Self.ask))
        if isBooked {  // it rang, and is filed as hers before their words
            try store.addTurn(turnId: "n", userText: "", replyText: SpeaksFirstCheckIn.text, replyRaw: "", kind: "note", at: row.due.timeIntervalSince1970)
        }
        let first = await say("Hey", "t3", row.due.addingTimeInterval(5400))
        #expect(!first.contains("ramen") && first.hasSuffix(Self.ask) == !isBooked, "\(first)")
        let second = await say("Better, I think", "t4", row.due.addingTimeInterval(5460))
        #expect(second.contains("ramen") == isBooked && !second.contains(Self.ask), "\(second)")
        #expect(await say("Hey", "t5", row.due.addingTimeInterval(5520)).contains("ramen"), "ordinary talk")
    }

    @Test("The iPhone's turn asks the ledger and tells it what she said")
    func theTurnsClosures() async throws {
        let (store, _) = try CareAfterTests.store()
        let model = ReplayModel()
        model.deltas = ["[casual_playful]\"\(CareAfterTests.leakAfter)\""]
        let turn = BrainPhoneTurn(session: try CareAfterTests.session(store, model), screen: BrainPhraseScreen())
        let told = Said()
        turn.inCare = { _ in true }
        turn.careAsks = { $0 == "a" }
        turn.herReply = { said in told.add(said) }
        for id in ["a", "b"] { _ = await turn.talk("Hey", context: BrainTalkContext(time: "9pm"), turnId: id) }
        let said = told.all
        #expect(said.count == 2 && said[0].hasSuffix(Self.ask) && !said[1].contains(Self.ask))
    }

    @Test("A turn that names help asks nothing; the ask keeps her reply within its length")
    func helpFirst() {
        let help = [BrainCrisisCare.stay, BrainCrisisCare.help]
        #expect(BrainCrisisCare.asking(help) == help)
        let three = ["I'm glad you're here.", "Rest.", "I'm here."].map { BrainSegment($0, "intimate_caring") }
        #expect(BrainCrisisCare.asking(three) == Array(three.prefix(2)) + [BrainCrisisCare.fixed(BrainRules.careAsk)])
    }

    // MARK: the app

    @Test("The app books it the moment anything flags, on a path with no throttle, mind, budget or Mac in the way")
    func theApp() throws {
        let relay = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhone/Interaction/HeartRelay.swift"), encoding: .utf8)
        func body(_ name: String) throws -> String { try DayContextWipeTests.body(of: name, in: relay).joined(separator: "\n") }
        #expect(try body("turnRead").contains("if reading == .flagged { Task { await planCheckIn() } }"))
        #expect(try body("screened").contains("if case .flagged = screened { Task { await planCheckIn() } }"))
        let ahead = try body("writeAhead")
        let plan = try #require(ahead.range(of: "await planCheckIn()")), first = try #require(ahead.range(of: "guard "))
        #expect(plan.lowerBound < first.lowerBound, "before anything that holds her own lines")
        #expect(ahead.contains("if slot.kind == .checkIn, !book.ledger.modelOnly { await planCheckIn(); continue }"))
        let once = try body("planCheckInOnce"), caller = try body("planCheckIn")
        for never in ["macCounts", "writeEvery", "lastWrite", "PhoneHerMind", "notificationsAllowed(", "applicationState", "spent"] {
            #expect(!once.contains(never) && !caller.contains(never), "\(never)")
        }
        for step in ["SpeaksFirstPlan.staleCheckIn(", "SpeaksFirstPlan.checkInSlot(", "PhoneProactive.admit(", "HourlyRuntime.givesWay(",
                     "await schedule(slot", "book.ledger.lastFlaggedAt != ledger.lastFlaggedAt"] { #expect(once.contains(step), "\(step)") }
        #expect(relay.contains("turn.careAsks = { book.askDue(turn: $0, at: Date()) }") && relay.contains("turn.herReply = { book.herReply($0, at: Date()) }"))
        let model = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("SpeaksFirstPhone.book.herReply(line.text, at: Date())"), "a reply the Mac wrote is seen too")
        #expect(try DayContextWipeTests.body(of: "pushSettings", in: model).joined().contains("SpeaksFirstPhone.planCheckIn()"))
        let hourly = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhone/Services/HourlyClipRenderer.swift"), encoding: .utf8)
        #expect(hourly.contains("HourlyRuntime.phoneRoom(pending: pending, checkInWaits: SpeaksFirstPhone.checkInWaits(now: now)"))
    }
}
