import Foundation
import Testing
@testable import AmikaCore

// crisis-late, the Fable audit's re-check of step 1 (the lead's ruling D-67002): PhoneHands.waitsCleared is the only
// gate for what cannot be taken back, so LateFlag.waitsForVerdict is the one complete list; the wait is bounded and
// fails closed; a deed's verdict is always the screen's own; and a late flag's undo leaves nothing of the turn behind
// (iOS's late confirm, the delivered notifications, her earlier line). Made-up words only (D-009); fixed clocks
// (R-024); no fixed sleeps (R-97200): the bound under test is the only wait, and the screen that never answers is
// released at the end.

@Suite("crisis-late: one complete wait list, bounded, and the undo's edges (the Fable audit, items 3, 4, 5, 8, 9, 10)")
struct CrisisLateWaitTests {
    static let care = CareNotice(categories: [.selfHarm], sources: ["user"])
    static let ask = PlaceRemindAsk(trigger: .arrive, place: .home, what: "water the plants")

    static func waits(_ actions: [HandsReply.Action]) -> Bool {
        LateFlag.waitsForVerdict(HandsReply(text: "", actions: actions))
    }

    /// Item 3: Shortcut runs, a calendar add on their yes, a list add and a place lookup are not taken back by the
    /// undo, so they wait; so does the ask-back for a place reminder's address (their next turn is read as it).
    @Test func everyDeedThatCannotBeTakenBackWaits() {
        let b = HandsBooking(id: "b1", kind: .alarm, fireAt: 100, text: "Alarm")
        #expect(Self.waits([.shortcut(ShortcutOrder(name: "Evening lights"))]))
        #expect(Self.waits([.addEvent(CalendarDraft(title: "Pottery class", start: Date(timeIntervalSince1970: 0),
                                                    end: Date(timeIntervalSince1970: 3600)))]))
        #expect(Self.waits([.listAdd(list: "shopping", items: ["lemons"])]))
        #expect(Self.waits([.placeLookup(PlaceLookup(id: "p1", query: "Elm Street library", ask: Self.ask))]))
        var askBack = HandsReply(text: "What's the address for home?")
        askBack.placeWaits = .address(Self.ask, id: "p1")
        #expect(LateFlag.waitsForVerdict(askBack))
        // the list from step 1 stays on it
        #expect(Self.waits([.cancel([b])]) && Self.waits([.listClear(list: "shopping")]))
        #expect(Self.waits([.listRemove(list: "shopping", items: ["eggs"])]))
        // what the undo takes back, and music (Stop ends it), do not wait
        #expect(!Self.waits([.book(b)]))
        #expect(!Self.waits([.placeRemind(PlaceRemindOrder(id: "p1", ask: Self.ask, spot: PlaceSpot(name: "Home", latitude: 1, longitude: 2)))]))
        #expect(!LateFlag.waitsForVerdict(HandsReply(text: "Okay.")))
    }

    /// Item 3: the reminder they opened from its notification. "Done" closes it for good, so it waits; "push it to 8"
    /// books it again, stamped with the turn, so the undo cancels it.
    @Test func theOpenedRemindersDoneWaitsAndItsMoveIsTheTurns() {
        let again = HandsBooking(id: "b1", kind: .reminder, fireAt: 500, text: "call the plumber")
        #expect(LateFlag.waitsForVerdict(.done(line: RemindMeContext.doneLine)))
        #expect(!LateFlag.waitsForVerdict(.move(again, line: "Okay, at 8.")))
        let stamped = LateFlag.stamped(again, turn: "t2")
        #expect(stamped.turnId == "t2")
        #expect(LateFlag.stamped(stamped, turn: "t3").turnId == "t2", "already its turn's")
        #expect(LateFlag.undo(turn: "t2", ledger: HandsLedger(items: [stamped]), places: []).bookings == [stamped])
    }

    /// Item 9: a verdict that never comes stops the deed after the bound (fails closed), with her plain line; a clear
    /// verdict lets it run; a flag stops it.
    @Test func aVerdictThatNeverComesFailsClosed() async {
        let never = LateGate()
        let stalled = await LateFlag.cleared(within: 0.05) { await never.wait(); return nil }
        #expect(stalled == .unfinished)
        await never.open()
        #expect(await LateFlag.cleared(within: 600) { nil } == .go)
        #expect(await LateFlag.cleared(within: 600) { Self.care } == .flagged)
        #expect(LateFlag.verdictBound == 30)
        #expect(LateFlag.couldNotFinish.contains("haven't done it"))
        #expect(!LateFlag.couldNotFinish.lowercased().contains("okay"))
    }

    /// Item 8: the undo takes every notification of the turn's bookings off the screen, delivered or pending, with
    /// their follow-ups; another turn's stay.
    @Test func theUndoTakesDeliveredNotificationsToo() {
        let mine = HandsBooking(id: "b1", kind: .reminder, fireAt: 100, text: "call the plumber", turnId: "t1")
        let other = HandsBooking(id: "b2", kind: .timer, fireAt: 200, text: "Timer", turnId: "t0")
        let ids = LateFlag.notificationIds(turn: "t1", ledger: HandsLedger(items: [mine, other]))
        #expect(ids == mine.allNotificationIds)
        #expect(ids.contains(mine.notificationId))
        #expect(!ids.contains(other.notificationId))
    }

    /// Item 5: her hands' history line for the turn, if not filed yet, is her fixed line, never "Okay. I'll remind you …".
    @Test func theHistoryLineIsHerFixedLineAfterALateFlag() {
        var history = HandsHistory()
        history.answered("t1", HandsReply(text: "Okay. I'll remind you to call the plumber at 3 AM."))
        history.answered("t2", HandsReply(text: "Okay, timer set."))
        history.replace("t1", with: LateFlag.line)
        history.replace("t9", with: LateFlag.line)  // never answered: nothing is made up for it
        #expect(history.take("t1") == LateFlag.line)
        #expect(history.take("t2") == "Okay, timer set.")
        #expect(history.take("t9") == nil)
    }

    /// Item 10: once a newer turn has begun, a deed's verdict on the older turn's other words is still the screen's
    /// (read alone, the newer turn's pair state untouched), never the phrase backstop alone; and a phrase-only verdict
    /// kept for those words is read again.
    @MainActor @Test func aDeedsVerdictOnAnOlderTurnAsksTheScreen() async {
        let log = TurnVerdictsOrderTests.Log()
        let verdicts = TurnVerdicts { text in
            log.add(text, CrisisScreen.alone)
            return text.contains("blue envelope") ? CrisisLateWaitTests.care : nil  // the screen sees what phrases miss
        }
        let words = "text Sam the blue envelope is on the table"
        _ = await verdicts.verdict("n", "a made-up first turn")
        _ = await verdicts.verdict("n1", "the second turn")
        // before: an older turn's other words were the phrase backstop's alone
        #expect(await verdicts.verdict("n", words) == nil)
        #expect(!log.all.contains { $0.0 == words })
        // a deed waits on them: the screen reads them, alone
        let deed = await verdicts.verdict("n", words, deed: true)
        #expect(deed?.showsCard == true)
        #expect(log.all.contains { $0.0 == words && $0.1 }, "\(log.all)")
        #expect(verdicts.screenRead("n", words))
        #expect(await verdicts.verdict("n", words)?.showsCard == true, "the card is kept for the turn")
        // the newer turn is still the newest: its other words are a re-read, not alone
        _ = await verdicts.verdict("n1", "the second turn, heard again")
        #expect(log.all.last?.0 == "the second turn, heard again" && log.all.last?.1 == false)
    }

    /// The iPhone's side, read from its source (app code does not build on Linux): every wait is the bounded one and
    /// fails closed; the place ask-back waits; a flag that came while iOS confirmed ends the turn with nothing said;
    /// the undo takes delivered notifications and her history line; Chat's earlier line is replaced; deeds ask the
    /// screen itself.
    @Test func theIPhoneWaitsBoundedAndLeavesNothingBehind() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let hands = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        let model = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(hands.components(separatedBy: "switch await waitsCleared(reply, turnId: turnId, text: text").count == 3)
        #expect(hands.contains("switch await waitsCleared(gated.now, turnId: turnId, text: text) {"))
        #expect(hands.contains("switch await verdictClears(LateFlag.waitsForVerdict(move), turnId: turnId, text: text) {"))
        #expect(hands.components(separatedBy: "case .unfinished:").count == 9)  // and the home write (D-67002), and reach's asks
        // reach: a call, a text or a place she is asked for runs only once the turn's verdict cleared it
        let reachRuns = try #require(hands.range(of: "await PhoneReach.shared.run(reach, fromWatch: fromWatch)"))
        let reachCleared = try #require(hands[..<reachRuns.lowerBound].range(of: "switch await verdictClears(true, turnId: turnId, text: text) {", options: .backwards))
        #expect(!hands[reachCleared.upperBound..<reachRuns.lowerBound].contains("PhoneHerMessages.shared.take("), "the verdict wait just before reach's deed is its own")
        #expect(hands[reachCleared.upperBound..<reachRuns.lowerBound].contains("case .unfinished: PhoneReach.shared.desk.clear(); return unfinished(turnId)"))
        // her-messages step 2: a standing order for someone she answers is kept only once the turn's verdict cleared it
        #expect(hands.contains("switch await verdictClears(true, turnId: turnId, text: text) {"))
        let order = try #require(hands.range(of: "let said = PhoneHerMessages.shared.take(order)"))
        let orderCleared = try #require(hands.range(of: "switch await verdictClears(true, turnId: turnId, text: text) {"))
        #expect(orderCleared.upperBound < order.lowerBound)
        // step 3: a text she sends for them is queued only once the turn's verdict cleared it
        let send = try #require(hands.range(of: "let said = await PhoneHerMessages.shared.queueSend(send)"))
        let sendCleared = try #require(hands.range(of: "switch await verdictClears(true, turnId: turnId, text: text) {", options: .backwards))
        #expect(sendCleared.upperBound < send.lowerBound && orderCleared.lowerBound < sendCleared.lowerBound)
        #expect(hands.contains("let cleared = await LateFlag.verdictClears(waits: waits, turnId: turnId, words: LateFlag.words(heard: text, said: said),"))
        #expect(!hands.contains("guard await waitsCleared("), "no unbounded Bool wait is left")
        // the ask-back is set only once the turn's verdict cleared it
        let wait = try #require(hands.range(of: "if let waits = reply.placeWaits { placeWait.wait(waits, now: Date()) }"))
        let cleared = try #require(hands.range(of: "switch await waitsCleared(reply, turnId: turnId, text: text", options: .backwards))
        #expect(cleared.upperBound < wait.lowerBound)
        // item 4: after each act and the opened reminder's move
        #expect(hands.components(separatedBy: "if lateFlagged.contains(turnId) {").count == 6)  // and after reach's deed
        #expect(hands.contains("if lateFlagged.contains(turnId) { PhoneReach.shared.desk.clear(); return nil }  // the flag came while iOS answered"))
        #expect(hands.contains("let again = LateFlag.stamped(again, turn: turnId)"))
        // items 8 and 5
        #expect(hands.contains("center.removeDeliveredNotifications(withIdentifiers: LateFlag.notificationIds(turn: turn, ledger: ledger)"))
        // remind-me: the turn's dates, habits and her notes go too, and count as taken back
        #expect(hands.contains("let undid = !undo.isEmpty || datesGone || habitsGone || notesGone"))
        #expect(hands.contains("histories.replace(turn, with: LateFlag.line(undone: undid, refused: kinds))"))
        #expect(model.contains("chat[i] = ChatLine(fromAmika: true, text: line, at: chat[i].at, mode: chat[i].mode, care: care, turnId: id)"))
        // item 10
        #expect(model.contains("PhoneHands.shared.fullVerdict = { [weak self] id, text in await self?.turnVerdict(id, text, deed: true) }"))
        #expect(model.contains("held(await verdicts.verdict(id, text, deed: deed))"))
        let screen = try String(contentsOf: repo.appendingPathComponent("AmikaCore/Sources/AmikaCore/CrisisScreen.swift"), encoding: .utf8)
        #expect(screen.contains("|| forgotAt != forgotWhenCalled || Self.alone"), "read alone, kept nowhere")
    }
}
