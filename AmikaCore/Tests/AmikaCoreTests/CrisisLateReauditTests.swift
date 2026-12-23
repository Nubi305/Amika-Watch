import Foundation
import Testing
@testable import AmikaCore

// crisis-late, the Fable auditor's re-audit of 127ae0376: its seven leftovers. Made-up words only (D-009); fixed
// clocks (R-024); waits poll for their event or are bounded (R-97200), and a test that checks the bound gives a short
// one. The model screen is not in the repo: a fake verdict stands in for it.

/// Counts the intent door's calls (the turn the intent would start).
@MainActor
final class ReauditDoor {
    var calls = 0
    func door(_ text: String) async -> IntentTurnStart? {
        calls += 1
        return IntentTurnStart(screen: .clear) { nil }
    }
}

@Suite("crisis-late: the Fable re-audit's leftovers (items 1 to 7)")
struct CrisisLateReauditTests {
    static let care = CareNotice(categories: [.selfHarm], sources: ["user"])
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static func source(_ path: String) throws -> String {
        try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8)
    }

    // MARK: item 1: no turn id fails closed

    @Test func aDeedWithNoTurnIdIsNotCleared() async {
        let clear: @Sendable (String, String) async -> CareNotice? = { _, _ in nil }
        // before: `guard waits, let turnId, let fullVerdict else { return .go }`: no turn id let the deed run
        #expect(await LateFlag.verdictClears(waits: true, turnId: nil, words: ["text Sam goodbye"], verdict: clear) == .unfinished)
        #expect(await LateFlag.verdictClears(waits: true, turnId: "t1", words: ["text Sam goodbye"], verdict: nil) == .unfinished)
        #expect(await LateFlag.verdictClears(waits: false, turnId: nil, words: ["set a timer"], verdict: nil) == .go)
        #expect(await LateFlag.verdictClears(waits: true, turnId: "t1", words: ["text Sam hello"], within: 600, verdict: clear) == .go)
        #expect(await LateFlag.verdictClears(waits: true, turnId: "t1", words: ["text Sam hello"], within: 600,
                                             verdict: { _, _ in Self.care }) == .flagged)
        // and the home write: no verdict to wait on, nothing is written
        #expect(await LateFlag.homeFlag(flagged: false, waits: true, nil) == .unfinished)
        #expect(await LateFlag.homeFlag(flagged: false, waits: false, nil) == .go)
    }

    @Test func theIPhoneFailsClosedWithNoTurnId() throws {
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(!hands.contains("guard waits, let turnId, let fullVerdict else { return .go }"))
        #expect(!hands.contains("homeWaits && turnId != nil && full != nil"))
        #expect(hands.contains("switch await LateFlag.homeFlag(flagged: flagged, waits: homeWaits, homeVerdict) {"))
    }

    // MARK: item 2: the screens before a Siri ask-back, a memory Fix and a share are bounded

    @Test func aScreenWithNoAnswerInTimeIsUnfinished() async {
        let never = LateGate()
        #expect(await LateFlag.screened(within: 0.05) { await never.wait(); return nil } == .unfinished)
        await never.open()
        #expect(await LateFlag.screened(within: 600) { Self.care } == .read(Self.care))
        #expect(await LateFlag.screened(within: 600) { nil } == .read(nil))
    }

    @MainActor
    @Test func siriAsksBackNothingWhenTheScreenDoesNotAnswer() async {
        let never = LateGate(), door = ReauditDoor()
        // "remember that" with an order in it is asked back: screened first; no answer in time, nothing is asked
        let answer = await IntentDoor.run(.remember, words: "remind me at 4pm to call Sam", door: { await door.door($0) },
                                          card: { _ in nil }, screen: { _ in await never.wait(); return nil }, within: 0.05)
        await never.open()
        #expect(answer == IntentDoor.couldNotFinish && answer.spoken == LateFlag.couldNotFinish && door.calls == 0)
        // cut words with no answer in time: no turn is started
        let long = String(repeating: "made-up filler. ", count: 140) + "call Sam later", still = LateGate()
        let cut = await IntentDoor.run(.tell, words: long, door: { await door.door($0) }, card: { _ in nil },
                                       screen: { _ in await still.wait(); return nil }, within: 0.05)
        await still.open()
        #expect(cut == IntentDoor.couldNotFinish && door.calls == 0)
    }

    @MainActor
    @Test func siriEndingTheIntentStartsNothingAfterIt() async {
        let reached = LateGate(), release = LateGate(), door = ReauditDoor()
        let long = String(repeating: "made-up filler. ", count: 140) + "call Sam later"
        let run = Task { @MainActor in
            await IntentDoor.run(.tell, words: long, door: { await door.door($0) }, card: { _ in nil },
                                 screen: { _ in await reached.open(); await release.wait(); return nil }, within: 600)
        }
        await reached.wait()
        run.cancel()  // Siri's own limit came while the screen read
        await release.open()
        #expect(await run.value == IntentDoor.couldNotFinish)
        #expect(door.calls == 0, "nothing finishes after Siri's limit")
    }

    @Test func theFixAndTheShareAreBounded() throws {
        let memory = try Self.source("AmikaPhone/Views/MemoryViews.swift")
        #expect(memory.contains("if let screen = await PhoneIntentDoor.model?.boundedScreen(text) {"))
        #expect(memory.contains("self?.landed(.unfinished, entry: entry, model: model)"))
        #expect(!memory.contains("PhoneIntentDoor.model?.intentScreen(text)"))
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains(": await LateFlag.screened { [weak self] in await self?.turnVerdict(shareId, words) }"))
        #expect(model.contains("chat.append(ChatLine(fromAmika: true, text: LateFlag.couldNotRead, at: Date(), turnId: shareId))"))
        #expect(model.contains("await LateFlag.screened { [weak self] in await self?.intentScreen(text) }"))
        let place = try Self.source("AmikaPhone/Services/PhonePlaceReminders.swift")
        #expect(place.contains("switch await model.boundedScreen(place) {"))
        #expect(!place.contains("PhoneIntentDoor.model?.intentScreen(place)"))
    }

    // MARK: the delta audit's SHOULD 2: a bounded read that times out keeps the card the turn holds

    @MainActor
    @Test func aTimedOutReadKeepsTheCarriedCard() async {
        let stall = LateGate()
        let verdicts = TurnVerdicts { _ in await stall.wait(); return nil }
        verdicts.carry("t1", "a made-up line the phrases miss", Self.care)
        // other words of the same turn; the screen stalls past the bound, and the phrases find nothing in them
        #expect(CrisisBackstop.care(forUserText: "and post the blue envelope", cardEnabled: true) == nil)
        let read = await verdicts.verdict("t1", "and post the blue envelope", within: 0.05)
        // before: the phrase verdict alone (nil), dropping the card the turn already held
        #expect(read?.showsCard == true)
        // a turn with no card carried still gets the phrase verdict
        #expect(await verdicts.verdict("t2", "and post the blue envelope", within: 0.05) == nil)
        await stall.open()
    }

    // MARK: item 3: what rang before the flag leaves the Lock Screen too

    @Test func aReminderThatRangIsTakenOffTheLockScreen() throws {
        let rang = HandsBooking(id: "r1", kind: .reminder, fireAt: 100, text: "Call Sam", turnId: "t1")
        let pending = HandsBooking(id: "r2", kind: .timer, fireAt: 9_000, text: "Timer", turnId: "t1")
        let other = HandsBooking(id: "r3", kind: .reminder, fireAt: 100, text: "Water the plants", turnId: "t0")
        let encoder = JSONEncoder()
        let json = "{\"items\":[\(String(decoding: try encoder.encode(pending), as: UTF8.self))],\"fired\":["
            + String(decoding: try encoder.encode(rang), as: UTF8.self) + ","
            + String(decoding: try encoder.encode(other), as: UTF8.self) + "]}"
        let ledger = try JSONDecoder().decode(HandsLedger.self, from: Data(json.utf8))
        #expect(ledger.firedItems.map(\.id) == ["r1", "r3"])
        let ids = LateFlag.notificationIds(turn: "t1", ledger: ledger)
        // before: ledger.items only, so the one that rang kept its words on the Lock Screen
        #expect(Set(rang.allNotificationIds).isSubset(of: Set(ids)))
        #expect(Set(pending.allNotificationIds).isSubset(of: Set(ids)))
        #expect(Set(other.allNotificationIds).isDisjoint(with: Set(ids)))
        // a place reminder's, by the turns it carries
        #expect(LateFlag.turns(turnId: "t2", startedBy: "t1") == ["t2", "t1"])
        #expect(LateFlag.delivered(turn: "t1", [("amika.place.p1", ["t2", "t1"]), ("amika.place.p2", ["t0"]), ("x", [])])
                == ["amika.place.p1"])
        #expect(LateFlag.placeNotificationId("p1") == "amika.place.p1")
    }

    @Test func aRungPlaceReminderCarriesItsTurns() async throws {
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.contains("let delivered = await center.deliveredNotifications()"))
        #expect(hands.contains("+ undo.placeReminders.map(LateFlag.placeNotificationId))"))
        let place = try Self.source("AmikaPhone/Services/PhonePlaceReminders.swift")
        #expect(place.contains("if !fire.turns.isEmpty { content.userInfo = [LateFlag.turnKey: fire.turns] }"))
        #expect(place.contains("UNNotificationRequest(identifier: LateFlag.placeNotificationId(fire.id),"))
        let core = try Self.source("AmikaCore/Sources/AmikaCore/PlaceReminders.swift")
        #expect(core.contains("turns: LateFlag.turns(turnId: watch.order.turnId, startedBy: watch.order.startedBy))"))
    }

    // MARK: item 4: iOS refuses an alarm cancel

    @Test func sheNeverSaysSheStoppedWhatIOSKept() {
        let one = LateFlag.line(undone: true, refused: [.alarm])
        #expect(!one.contains("I've stopped"))
        #expect(one.hasPrefix("I couldn't stop the alarm I set just now. You can turn it off in the Clock app."))
        #expect(one.hasSuffix(CrisisCard.line))
        #expect(LateFlag.line(undone: true, refused: [.alarm, .alarm]).hasPrefix("I couldn't stop the alarms I set just now."))
        #expect(LateFlag.line(undone: true, refused: [.alarm, .timer]).hasPrefix("I couldn't stop some of what I set just now."))
        #expect(LateFlag.line(undone: true, refused: []) == LateFlag.line)
        #expect(LateFlag.line(undone: false, refused: []) == LateFlag.lineNothingUndone)
        let watch = LateFlag.watchCare(id: "t1", sessionId: "s", care: Self.care, timestamp: 0, undone: true, refused: [.alarm])
        #expect(watch.textChunk == one)
    }

    @Test func theRefusedCancelReachesHerLines() throws {
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.contains("let refusedBookings = undo.bookings.isEmpty ? [] : await cancel(undo.bookings)"))
        // batch59: remind-me's dates, habits and notes count as taken back too; `undid` starts with !undo.isEmpty
        // (pinned in CrisisLateWaitTests), so the refused kinds still go back with the same flag
        #expect(hands.contains("let undid = !undo.isEmpty || datesGone || habitsGone || notesGone"))
        #expect(hands.contains("return (undid, kinds)"))
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("let (undone, refused) = await PhoneHands.shared.undo(turn: id)"))
        #expect(model.contains("let line = LateFlag.line(undone: undone, refused: refused)"))
        #expect(model.contains("undone: undone, refused: refused)))"))
    }

    // MARK: item 5: the Watch's replay and its earlier notification

    @Test func theWatchKeepsNoFirstLine() throws {
        #expect(BackgroundReply.identifier(turn: "t1") == BackgroundReply.identifierPrefix + "t1")
        var replay = ReplyReplay()
        replay.finish(text: "Okay. I'll remind you at 4.", now: 0)
        replay.clear()
        #expect(replay.text.isEmpty && !replay.isAvailable(now: 1))
        let watch = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let late = try #require(watch.range(of: "fileprivate func applyLate(_ step: ReplyReceiver.Step) {"))
        let body = watch[late.upperBound...].prefix(600)
        #expect(body.contains("replay.clear()"))
        #expect(body.contains("lateNotification(late.line, turnId: late.turnId)"))
        #expect(watch.contains("center.removeDeliveredNotifications(withIdentifiers: [id])"))
        #expect(watch.contains("identifier: BackgroundReply.identifier(turn: turnId ?? talkId)"))
    }

    // MARK: item 6: a plain place search waits

    @Test func aPlainPlaceSearchWaits() throws {
        let read = try #require(HandsPlaces.read("where is the nearest pharmacy"))
        guard case .ask(let ask) = read else { Issue.record("not a place ask"); return }
        let reply = HandsReply(text: "", actions: [.places(ask)])
        #expect(LateFlag.waitsForVerdict(reply), "Maps is asked and her line reads back where it is")
        #expect(HandsFullScreen.irreversible(reply))
        #expect(!LateFlag.waitsForVerdict(HandsReply(text: "", actions: [.weather(WeatherAsk(kind: .general))])))
    }

    // MARK: item 7: a slot-composed order is also the turn's that started it

    @Test func anOrderTheSlotComposedIsTheStartingTurnsToo() throws {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var slot = HandsSlot()
        slot.began()
        _ = slot.turn("set an alarm", now: t0)  // turn 1: a bare order; she asks the time
        slot.began()
        let answer = slot.turn("7am", now: t0.addingTimeInterval(10))  // turn 2 answers
        let read = try #require(answer)
        let startedBy = LateFlag.startedBy(heard: "7am", said: read.text, previous: "t1", turn: "t2")
        #expect(startedBy == "t1")
        #expect(LateFlag.startedBy(heard: "set an alarm for 7am", said: "set an alarm for 7am", previous: "t1", turn: "t2") == nil)
        #expect(LateFlag.startedBy(heard: "7am", said: nil, previous: "t1", turn: "t2") == nil)

        let alarm = HandsBooking(id: "a1", kind: .alarm, fireAt: 9_000, text: "Alarm")
        let stamped = LateFlag.stamped(HandsReply(text: "Okay.", actions: [.book(alarm)]), turn: "t2", startedBy: startedBy)
        guard case .book(let booked)? = stamped.actions.first else { Issue.record("no booking"); return }
        #expect(booked.turnId == "t2" && booked.startedBy == "t1")
        var ledger = HandsLedger(items: [booked])
        // turn 1's flag lands after turn 2 booked: the alarm is undone (before: it carried turn 2's id only)
        #expect(LateFlag.undo(turn: "t1", ledger: ledger, places: []).bookings == [booked])
        #expect(LateFlag.undo(turn: "t2", ledger: ledger, places: []).bookings == [booked])
        #expect(LateFlag.notificationIds(turn: "t1", ledger: ledger) == booked.allNotificationIds)
        #expect(ledger.forget(turn: "t1") == ["a1"] && ledger.items.isEmpty)
        // a place reminder too
        let order = PlaceRemindOrder(id: "p1", ask: PlaceRemindAsk(trigger: .arrive, place: .home, what: "call Jo"),
                                     spot: PlaceSpot(name: "Home", latitude: 1, longitude: 2))
        let placed = LateFlag.stamped(HandsReply(text: "Okay.", actions: [.placeRemind(order)]), turn: "t2", startedBy: "t1")
        guard case .placeRemind(let set)? = placed.actions.first else { Issue.record("no order"); return }
        #expect(LateFlag.undo(turn: "t1", ledger: HandsLedger(), places: [set]).placeReminders == ["p1"])
        // an older ledger reads as before, and nil is not written
        let plain = String(decoding: try JSONEncoder().encode(alarm), as: UTF8.self)
        #expect(!plain.contains("startedBy"))
        #expect(try JSONDecoder().decode(HandsBooking.self, from: Data(plain.utf8)).startedBy == nil)
    }

    @Test func theIPhoneStampsTheStartingTurn() throws {
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.contains("let startedBy = LateFlag.startedBy(heard: text, said: read?.1, previous: lastReadTurn, turn: turnId)"))
        #expect(hands.contains("reply = LateFlag.stamped(reply, turn: turnId, startedBy: startedBy)"))
        #expect(hands.contains("if lateFlagged.contains(booking.turnId) || lateFlagged.contains(booking.startedBy) {"))
        #expect(hands.contains("else if lateFlagged.contains(order.turnId) || lateFlagged.contains(order.startedBy) {"))
    }
}
