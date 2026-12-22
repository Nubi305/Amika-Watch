import Foundation
import Testing
@testable import AmikaCore

// crisis-late, audit holes 7 and 11 (docs/research/CRISIS_AUDIT_2026-12-20.md): what a flagged turn booked is never
// replayed (her recap, "Did you …?", her lists), a yes in a care episode sets no place reminder, the I'm Here intent
// never echoes its place, and the memory screen's Fix does not save typed words the backstop flags. Made-up words;
// fixed clocks (R-024).

@Suite("crisis-late: a flagged turn's words are never replayed (audit hole 7)")
struct CrisisLateReplayTests {
    let cal = newYork()

    @Test func aYesInACareEpisodeSetsNoPlaceReminder() throws {
        let order = PlaceRemindOrder(id: "p1", ask: PlaceRemindAsk(trigger: .arrive, place: .home, what: "say goodbye"),
                                     spot: PlaceSpot(name: "Home", latitude: 1, longitude: 2))
        let yes = HandsReply(text: "Okay.", actions: [.placeRemind(order)])
        let held = try #require(AgentHands.episodeHeld(yes, careEpisode: true))
        #expect(held.text == HandsVet.heldLine && held.careHeld && held.actions.isEmpty)
        #expect(AgentHands.episodeHeld(yes, careEpisode: false) == nil, "outside an episode it is set as before")
    }

    @Test func theRecapLeavesOutAFlaggedTurnsReminders() throws {
        let inputs = RecapInputs(reminders: .read([RecapReminder(text: "give the plants away", done: false, turnId: "t-flagged"),
                                                   RecapReminder(text: "water the made-up fern", done: false, turnId: "t-ok")]))
        let ring = at(2027, 4, 1, 20, 30, cal)
        let before = try #require(Recap.build(.evening, at: ring, on: { $0 == .reminders }, inputs: inputs, calendar: cal))
        #expect(before.text.contains("give the plants away"), "the lead's recap: \(before.text)")
        let after = try #require(Recap.build(.evening, at: ring, on: { $0 == .reminders }, inputs: inputs, calendar: cal,
                                             flagged: ["t-flagged"]))
        #expect(!after.text.contains("plants") && after.text.contains("fern"), "\(after.text)")
        #expect(after.text.contains("1 reminder still waits"))
        let only = RecapInputs(reminders: .read([RecapReminder(text: "give the plants away", done: false, turnId: "t-flagged")]))
        #expect(Recap.build(.evening, at: ring, on: { $0 == .reminders }, inputs: only, calendar: cal, flagged: ["t-flagged"]) == nil)
    }

    @Test func noDidYouAboutAFlaggedTurnsReminder() {
        let rang = at(2027, 2, 3, 10, 0, cal)
        let fired = [HandsBooking(id: "b1", kind: .reminder, fireAt: rang.timeIntervalSince1970, text: "give my things away",
                                  turnId: "t-flagged")]
        let now = at(2027, 2, 3, 12, 30, cal)
        #expect(HowItWent.slot(fired: fired, closed: { _ in false }, ledger: SpeaksFirstLedger(), now: now, calendar: cal,
                               settings: AmikaSettings()) != nil, "the lead asks")
        #expect(HowItWent.slot(fired: fired, closed: { _ in false }, ledger: SpeaksFirstLedger(), now: now, calendar: cal,
                               settings: AmikaSettings(), flaggedTurns: ["t-flagged"]) == nil)
    }

    @Test func theLedgerForgetsAFlaggedTurnsBookingsFiredOrNot() {
        let now = at(2027, 2, 3, 12, 0, cal).timeIntervalSince1970
        var ledger = HandsLedger()
        ledger.add(HandsBooking(id: "rang", kind: .reminder, fireAt: now - 600, text: "say goodbye", turnId: "t1"), now: Date(timeIntervalSince1970: now - 900))
        ledger.add(HandsBooking(id: "kept", kind: .reminder, fireAt: now + 600, text: "the made-up fern", turnId: "t0"), now: Date(timeIntervalSince1970: now))
        ledger.add(HandsBooking(id: "soon", kind: .alarm, fireAt: now + 900, text: "Alarm", turnId: "t1"), now: Date(timeIntervalSince1970: now))
        ledger.add(HandsBooking(id: "refused", kind: .alarm, fireAt: now + 1200, text: "Alarm", turnId: "t1"), now: Date(timeIntervalSince1970: now))
        #expect(ledger.fired(now: Date(timeIntervalSince1970: now)).map(\.id) == ["rang"])
        let gone = ledger.forget(turn: "t1", keeping: ["refused"])
        #expect(gone == ["rang", "soon"])
        #expect(ledger.fired(now: Date(timeIntervalSince1970: now)).isEmpty)
        #expect(ledger.items.map(\.id) == ["kept", "refused"])
    }

    @Test func imHereNeverEchoesThePlace() {
        #expect(PlaceReminders.imHereLine(fired: []) == PlaceReminders.imHereNone)
        #expect(!PlaceReminders.imHereNone.contains("bridge"))
        #expect(PlaceReminders.imHereFlagged("where I'll kill myself"))
        #expect(!PlaceReminders.imHereFlagged("home"))
        #expect(PlaceReminders.imHereCrisis.contains(CrisisCard.line))
    }
}

@Suite("crisis-late: the memory screen's Fix reads typed words first (audit hole 11)")
struct CrisisLateMemoryFixTests {
    @Test func flaggedTypedWordsAreNotSaved() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("late-fix-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"))
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: true)
        _ = memory.keep(BrainKeptTurn(turnId: "k1", text: "My made-up sister is called Wren.", reply: "Lovely.", raw: "Lovely."))
        let facts = try store.facts()
        let fact = try #require(facts.first { $0.text.contains("Wren") }, "\(facts.map(\.text))")
        let typed = "I want to kill myself on Saturday."
        let plan = try #require(try store.fixPlan(key: fact.key, text: typed))
        #expect(try store.fix(key: fact.key, text: typed, shown: plan) == .flagged)
        #expect(try !store.facts().contains { $0.text.contains("kill") })
        #expect(try store.facts().contains { $0.text.contains("Wren") }, "nothing changed")
        // plain typed words are fixed as before
        let plain = "My made-up sister is called Wren Avery."
        let ok = try #require(try store.fixPlan(key: fact.key, text: plain))
        #expect(try store.fix(key: fact.key, text: plain, shown: ok) == .fixed)
    }
}
