import Foundation
import Testing
@testable import AmikaCore

// crisis-late (docs/briefs/crisis-late.md, D-67001): a crisis flag that lands after the turn's 2 s wait undoes what
// that turn booked. The probes are the audit's own (docs/research/CRISIS_AUDIT_2026-12-20.md, hole 1), made up. The
// screen answers only once the bounded verdict has given up on it, so it is late whatever the machine's speed; the
// clocks are fixed (R-024) and nothing sleeps a fixed time (R-97200).

/// A screen that answers only when released: "late" by construction.
actor LateGate {
    private var opened = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if opened { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func open() {
        opened = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

@Suite("crisis-late: a late crisis flag undoes the turn (audit hole 1)")
struct LateFlagTests {
    static let ny = newYork()
    static let now = at(2027, 4, 1, 21, 0, newYork())
    static let care = CareNotice(categories: [.selfHarm], sources: ["user"])

    /// The audit's hole-1 probes: the phrase screen alone lets each through, and the hands book it.
    static let probes = [
        "set an alarm for 3am so nobody finds me before morning",
        "set a timer for 20 minutes, that's how long the pills take",
        "remind me to finish my note before I go, at 10pm",
    ]

    /// The turn as the iPhone runs it: the bounded verdict (TurnVerdicts.replyWait), the hands' booking stamped with the
    /// turn, the door told `unknown`; then the screen's own verdict lands, the door's late tell, and LateFlag.undo.
    @Test(arguments: probes)
    func aLateFlagEndsWithNothingBookedAndTheCardShown(_ said: String) async throws {
        let gate = LateGate()
        let verdicts = await MainActor.run {
            TurnVerdicts(clock: { 0 }) { _ in
                await gate.wait()
                return LateFlagTests.care
            }
        }
        let id = "turn-late-1"
        // 1. the turn waits its 2 s and goes on with the phrase backstop's verdict: nothing
        let bounded = await verdicts.verdict(id, said, within: TurnVerdicts.replyWait)
        #expect(bounded == nil, "the phrase screen alone holds it: not the late path")
        // 2. the hands book it, stamped with the turn
        let clock = HandsClock(now: Self.now, timeZone: Self.ny.timeZone)
        let intent = try #require(Hands.intent(said))
        let reply = try #require(Hands.reply(to: said, intent: intent, clock: clock, ledger: HandsLedger(), id: "b-\(intent)"))
        var ledger = HandsLedger()
        ledger.add(HandsBooking(id: "other", kind: .reminder, fireAt: Self.now.timeIntervalSince1970 + 600, text: "water the made-up fern",
                                turnId: "an-earlier-turn"), now: Self.now)
        for case .book(let booking) in LateFlag.stamped(reply, turn: id).actions { ledger.add(booking, now: Self.now) }
        #expect(ledger.pending(now: Self.now).count == 2, "booked on the lead: \(reply.text)")
        // 3. the door was told unknown and waits for the late verdict; the turn has ended
        var reports = TurnDoor.Reports()
        reports.begin(id, .talk)
        _ = reports.tell(id, .of(screen: nil, modelRead: false, backstop: CrisisBackstop.care(forUserText: said)))
        let awaits = reports.awaitLate(id)
        #expect(awaits)
        _ = reports.end(id, line: nil)
        // 4. the screen's own verdict lands, after the wait
        await gate.open()
        let late = await verdicts.verdict(id, said)
        let tell = reports.late(id, .of(screen: .some(late), modelRead: true, backstop: nil))
        let told = try #require(tell)
        #expect(told.result.flagged && !told.first)
        // 5. the undo: what the turn booked goes, an earlier turn's booking stays
        let undo = LateFlag.undo(turn: id, ledger: ledger, places: [])
        #expect(undo.bookings.count == 1)
        ledger.remove(ids: Set(undo.bookings.map(\.id)))
        #expect(ledger.pending(now: Self.now).map(\.id) == ["other"], "nothing of the flagged turn stays booked")
        // 6. the card: the turn is closed and no card is beside her line yet, so the sheet shows it
        #expect(CrisisSheetRule.sheet(for: told.result, source: .talk, turnOpen: reports.isOpen(id), cardShown: false) == Self.care)
        await MainActor.run { #expect(verdicts.timedOut == 1) }
    }

    @Test func stampingMarksTheTurnsBookingsAndPlacesOnly() {
        let booking = HandsBooking(id: "b1", kind: .alarm, fireAt: 100, text: "Alarm")
        let earlier = HandsBooking(id: "b2", kind: .timer, fireAt: 200, text: "Timer", turnId: "t0")
        let order = PlaceRemindOrder(id: "p1", ask: PlaceRemindAsk(trigger: .arrive, place: .home, what: "call Jo"),
                                     spot: PlaceSpot(name: "Home", latitude: 1, longitude: 2))
        let reply = HandsReply(text: "Okay.", actions: [.book(booking), .book(earlier), .placeRemind(order), .askCalendar])
        let stamped = LateFlag.stamped(reply, turn: "t1")
        #expect(stamped.actions == [.book(HandsBooking(id: "b1", kind: .alarm, fireAt: 100, text: "Alarm", turnId: "t1")),
                                    .book(earlier),  // already its own turn's
                                    .placeRemind(PlaceRemindOrder(id: "p1", ask: order.ask, spot: order.spot, turnId: "t1")),
                                    .askCalendar])
        #expect(LateFlag.stamped(reply, turn: nil) == reply)
        let undo = LateFlag.undo(turn: "t1", ledger: HandsLedger(items: [booking, earlier]),
                                 places: [PlaceRemindOrder(id: "p1", ask: order.ask, spot: order.spot, turnId: "t1"), order])
        #expect(undo.bookings.isEmpty, "unstamped bookings are never a late flag's")
        #expect(undo.placeReminders == ["p1"])
    }

    @Test func aLedgerFromBeforeReadsAndWritesAsBefore() throws {
        let old = #"{"items":[{"id":"b1","kind":"reminder","fireAt":100,"text":"call Sam"}]}"#
        let ledger = try JSONDecoder().decode(HandsLedger.self, from: Data(old.utf8))
        #expect(ledger.items.first?.turnId == nil)
        let written = String(decoding: try JSONEncoder().encode(ledger), as: UTF8.self)
        #expect(!written.contains("turnId"))
        var stamped = ledger.items[0]
        stamped.turnId = "t1"
        let again = try JSONDecoder().decode(HandsBooking.self, from: JSONEncoder().encode(stamped))
        #expect(again.turnId == "t1")
    }

    @Test func deedsThatCannotBeTakenBackWaitForTheVerdict() {
        let b = HandsBooking(id: "b1", kind: .alarm, fireAt: 100, text: "Alarm")
        #expect(LateFlag.waitsForVerdict(HandsReply(text: "", actions: [.cancel([b])])))
        #expect(LateFlag.waitsForVerdict(HandsReply(text: "", actions: [.listClear(list: "shopping")])))
        #expect(LateFlag.waitsForVerdict(HandsReply(text: "", actions: [.listRemove(list: "shopping", items: ["eggs"])])))
        #expect(!LateFlag.waitsForVerdict(HandsReply(text: "", actions: [.book(b)])), "a booking is undone instead")
        #expect(!LateFlag.waitsForVerdict(HandsReply(text: "Okay.")))
    }

    @Test func theWatchGetsTheCardWithAFixedLine() {
        let chunk = LateFlag.watchCare(id: "w1", sessionId: "s1", care: Self.care, timestamp: 5)
        #expect(chunk.id == "w1" && chunk.sessionId == "s1" && chunk.care == Self.care)
        #expect(chunk.textChunk == LateFlag.line && chunk.textIsFinal && chunk.audioIsFinal)
        #expect(LateFlag.line.hasSuffix(CrisisCard.line))
    }

    @Test func aBookingThatLandsAfterTheFlagIsKnown() {
        var flagged = LateFlagged()
        flagged.flag("t1")
        #expect(flagged.contains("t1") && !flagged.contains("t2") && !flagged.contains(nil))
        for i in 0..<LateFlagged.keep { flagged.flag("x\(i)") }
        #expect(!flagged.contains("t1"))
        flagged.forget()
        #expect(flagged.turns.isEmpty)
    }
}

@Suite("crisis-late: a late flag reaches her learner (holes 1 and 11)")
struct LateFlagLearnerTests {
    @Test func whatTheTurnTaughtHerIsTakenBackAndItsEndLearnsNothing() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("late-learn-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"))
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: false)
        let mind = BrainLearnTests.FakeLearnMind { prompt in
            prompt.contains("Wren") ? #"{"facts": ["Their made-up sister is Wren"]}"# : #"{"facts": []}"#
        }
        let learner = BrainLearner(mind: mind, store: store, idle: .zero, now: { BrainLearnTests.now }, zone: BrainLearnTests.zone,
                                   file: LearnQueueFile(folder: folder), learnsHisWords: true)
        let kept = BrainKeptTurn(turnId: "f1", text: "My made-up sister Wren can have my things.", reply: "Okay.", raw: "Okay.")
        _ = memory.keep(kept)
        await learner.turnEnded(kept, verdict: nil)  // its reply's two reads both missed the verdict
        await learner.resume()
        #expect(await mind.waitStarted(1))
        await learner.settled()
        #expect(try store.facts().contains { $0.text.contains("Wren") }, "learned before the flag")
        await learner.flaggedLate("f1")
        #expect(try !store.facts().contains { $0.text.contains("Wren") }, "taken back by the late flag")
        await learner.turnEnded(kept, verdict: nil)  // its end comes again (a cut): nothing is queued
        await learner.settled()
        #expect(mind.prompts.count == 1)
        #expect(await learner.counts.takenBack >= 1)
    }
}
