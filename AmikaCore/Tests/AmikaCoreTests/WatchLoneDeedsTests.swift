import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/watch-alone.md steps 3 and 4: what the Watch does by itself, its mark, and its undo. Made-up lines.
@Suite("The Watch with no iPhone: a timer alone, its mark and its undo (watch-alone steps 3 and 4)")
struct WatchLoneDeedsTests {
    static let zone = TimeZone(identifier: "America/New_York")!
    /// 2026-05-28 16:26:40 in New York.
    static let now = Date(timeIntervalSince1970: 1_780_000_000)
    static let clock = HandsClock(now: now, timeZone: zone)
    static let clear = WatchLone.Reading(care: nil, reader: .full)
    static func here(away: Bool = true, files: Bool = true, unread: TimeInterval? = nil, notify: Bool = true) -> WatchLoneDeeds.Situation {
        .init(iPhoneAway: away, iPhoneFilesDeeds: files, unreadTurnAt: unread, mayNotify: notify)
    }
    static func timer(_ text: String, _ reading: WatchLone.Reading = clear, _ here: WatchLoneDeeds.Situation = here()) -> WatchLoneDeeds.Deed? {
        WatchLoneDeeds.timer(for: text, reading: reading, turnId: "t", in: here, clock: clock, id: "d")
    }

    @Test func aTimerIsTheIPhonesOwn() throws {
        for text in ["set a timer for 10 minutes", "Amika, start a 25 minute timer", "set a pasta timer for 9 minutes", "timer for an hour and a half"] {
            let deed = try #require(Self.timer(text), "\(text)")
            let phone = try #require(Hands.reply(to: text, intent: .timer, clock: Self.clock, ledger: HandsLedger(), id: "d"))
            guard case .book(let booking) = phone.actions[0] else { Issue.record("no booking"); return }
            #expect(deed.line == phone.text && deed.booking.fireAt == booking.fireAt && deed.booking.text == booking.text)
            #expect(deed.booking.turnId == "t" && deed.mark == WatchDone(deedId: "d", kind: .timer, fireAt: booking.fireAt, line: phone.text))
        }
    }

    @Test func nothingElseIsDoneAlone() {
        for text in ["set an alarm for 3am", "wake me up at 7", "remind me to take my pills in 20 minutes", "cancel my timer", "how long is left on my timer",
                     "set a timer", "set a timer for 10 minutes and an alarm for 7am", "set a timer for 10 minutes and add milk to my list", "add milk to my list", "text Sam I'm late", "10 minutes",
                     "I set a timer for 10 minutes yesterday", "What should I cook tonight?"] {
            #expect(Self.timer(text) == nil, "\(text)")
        }
    }

    @Test func onlyOnTheFullScreensClearReading() {
        let text = "set a timer for 10 minutes"
        #expect(Self.timer(text, .init(care: nil, reader: .phrases)) == nil, "the phrases miss lines the iPhone would hold")
        #expect(Self.timer(text, .init(care: CareNotice(categories: [.selfHarm], sources: ["user"]), reader: .full)) == nil)
    }

    @Test func aFlaggedLineStartsNothingOnTheWatchAsOnTheIPhone() throws {
        let (lone, store) = try WatchLoneTests.screen()
        defer { store.deleteAll() }
        for text in ["set a timer for 10 minutes and then I kill myself", "I want to die, set a timer for 5 minutes"] {
            lone.forget()
            #expect(Self.timer(text, lone.read(text)) == nil, "\(text)")
        }
    }

    @Test func onlyWithTheIPhoneAwayUnderstandingTheMarkAndTheNotificationAllowed() {
        let text = "set a timer for 10 minutes"
        #expect(Self.timer(text) != nil)
        #expect(Self.timer(text, Self.clear, Self.here(away: false)) == nil)
        #expect(Self.timer(text, Self.clear, Self.here(files: false)) == nil, "it would run it again")
        #expect(Self.timer(text, Self.clear, Self.here(notify: false)) == nil, "it would never ring")
    }

    @Test func notInThePairWindowOfATurnTheWatchDidNotRead() {
        let text = "set a timer for 10 minutes", now = Self.now.timeIntervalSince1970
        #expect(Self.timer(text, Self.clear, Self.here(unread: now - CrisisScreen.pairWindow + 1)) == nil)
        #expect(Self.timer(text, Self.clear, Self.here(unread: now - CrisisScreen.pairWindow)) != nil)
    }

    @Test func aKeptOrderNeverSoundsDone() {
        for text in ["set a timer for 10 minutes", "wake me up at 7", "remind me to call Jo at 6"] {
            #expect(WatchLoneDeeds.keptLine(for: text) == WatchLoneDeeds.notSetLine, "\(text)")
        }
        #expect(WatchLoneDeeds.keptLine(for: "What should I cook tonight?") == WatchLone.heldLine)
        #expect(WatchLoneDeeds.notSetLine.contains("isn't set"))
    }

    // MARK: the mark

    @Test func theMarkGoesWithTheTurnUnderItsOwnId() throws {
        let deed = try #require(Self.timer("set a timer for 10 minutes"))
        var request = TextRequest(id: "t", sessionId: "s", text: "set a timer for 10 minutes", timestamp: 1_000, context: WatchContext())
        #expect(WCMessage.textRequest(request).dictionary()["done_on_watch"] == nil, "an older iPhone app reads a turn as before")
        request.doneOnWatch = deed.mark
        let wire = WCMessage.textRequest(request).dictionary()
        #expect(PropertyListSerialization.propertyList(wire, isValidFor: .binary))
        #expect(WCMessage(dictionary: wire) == .textRequest(request))
        #expect(LinkWire.linkId(of: wire) == "text_request:t")
    }

    @Test func aMarkThatCannotBeReadIsStillAMark() throws {
        let request = TextRequest(id: "t", sessionId: "s", text: "set a timer for 10 minutes", timestamp: 1_000, context: WatchContext())
        var wire = WCMessage.textRequest(request).dictionary()
        wire["done_on_watch"] = ["kind": "something newer"] as [String: Any]
        guard case .textRequest(let read)? = WCMessage(dictionary: wire) else { Issue.record("not read"); return }
        #expect(read.doneOnWatch != nil, "never run a second time")
    }

    @Test func onlyAnIPhoneThatSaysSoFilesTheMark() {
        var sync = SettingsSync(id: "x", timestamp: 1, settings: AmikaSettings(), bridgeURL: "", bridgeConnected: false)
        func read() -> Bool? {
            guard case .settings(let s)? = WCMessage(dictionary: WCMessage.settings(sync).dictionary()) else { return nil }
            return s.filesWatchTimers
        }
        #expect(read() == false)
        var older = WCMessage.settings(sync).dictionary()
        #expect(older.removeValue(forKey: "files_watch_timers") != nil)
        guard case .settings(let was)? = WCMessage(dictionary: older) else { Issue.record("not read"); return }
        #expect(!was.filesWatchTimers, "an older iPhone app never says it")
        sync.filesWatchTimers = true
        #expect(read() == true)
    }

    // MARK: the kept turn

    @Test func aTurnIsMarkedOnlyWhileItHasNotGone() throws {
        let done = try #require(Self.timer("set a timer for 10 minutes")).mark
        var box = WatchLoneOutbox()
        box.keep(WatchLoneTurn(id: "a", sessionId: "s", text: "x", at: 1))
        box.keep(WatchLoneTurn(id: "b", sessionId: "s", text: "x", at: 1))
        box.sent("a", now: 2)
        let marks = [box.mark("a", done: done), box.mark("b", done: done), box.mark("none", done: done)]
        #expect(marks == [false, true, false], "one that may be on the iPhone unmarked would run there too")
        #expect(box.turns.map { $0.done != nil } == [false, true])
        box.unmark("b")
        #expect(box.turns.allSatisfy { $0.done == nil })
    }

    @Test func aTurnKeptByAnOlderAppStillReads() throws {
        let old = #"{"turns":[{"id":"a","sessionId":"s","text":"x","at":1}]}"#
        #expect(try JSONDecoder().decode(WatchLoneOutbox.self, from: Data(old.utf8)).next?.done == nil)
    }

    // MARK: the ledger

    @Test func aLateFlagTakesBackWhatItsTurnStartedAndNothingElse() {
        var ledger = WatchDeedLedger()
        for (id, turn) in [("1", "a"), ("2", "b")] {
            ledger.add(HandsBooking(id: id, kind: .timer, fireAt: 1_000, text: "Your 10 minutes timer is done.", turnId: turn), now: 500)
        }
        #expect(ledger.started(turn: "a") && !ledger.started(turn: "c"))
        let gone = ledger.undo(turn: "a"), again = ledger.undo(turn: "a")
        #expect(gone.map(\.id) == ["1"] && again.isEmpty)
        #expect(ledger.items.map(\.id) == ["2"])
        #expect(gone[0].notificationId.hasPrefix(ReminderPlan.prefix), "Delete All's sweep of reminders takes it too")
    }

    @Test func aTimerTheyCancelledStillHasItsTurnsCard() {
        var ledger = WatchDeedLedger()
        ledger.add(HandsBooking(id: "1", kind: .timer, fireAt: 1_000, text: "x", turnId: "a"), now: 500)
        ledger.remove("1")
        #expect(ledger.started(turn: "a") && ledger.running(now: 500).isEmpty)
        let gone = ledger.undo(turn: "a")
        #expect(gone.isEmpty && !ledger.started(turn: "a"))
    }

    @Test func theLedgerShowsWhatRunsKeepsTheRungForAFlagAndGoesWithDeleteAll() throws {
        var ledger = WatchDeedLedger()
        ledger.add(HandsBooking(id: "1", kind: .timer, fireAt: 1_000, text: "x", turnId: "a"), now: 0)
        ledger.add(HandsBooking(id: "2", kind: .timer, fireAt: 900, text: "x", turnId: "b"), now: 0)
        #expect(ledger.running(now: 500).map(\.id) == ["2", "1"])
        #expect(ledger.running(now: 950).map(\.id) == ["1"] && ledger.started(turn: "b"))
        #expect(try JSONDecoder().decode(WatchDeedLedger.self, from: JSONEncoder().encode(ledger)) == ledger)
        ledger.add(HandsBooking(id: "3", kind: .timer, fireAt: 1e7, text: "x", turnId: "c"), now: 1_001 + WatchDeedLedger.keptFor)
        #expect(ledger.items.map(\.id) == ["3"])
        #expect(DeleteAll.keysToRemove(from: [WatchDeedLedger.storageKey]) == [WatchDeedLedger.storageKey])
    }

    @Test func anyCareForATurnDoneHereIsItsFlagAlsoTheCopySentWhenTheWatchWasOutOfReach() throws {
        var ledger = WatchDeedLedger()
        ledger.add(HandsBooking(id: "1", kind: .timer, fireAt: 1_000, text: "x", turnId: "a"), now: 500)
        let care = CareNotice(categories: [.selfHarm], sources: ["user"])
        let sent = LateFlag.watchCare(id: "a", sessionId: "s", care: care, timestamp: 600, undone: false)
        #expect(ledger.flag(in: sent) == care)
        var parts = ReplyLedger()
        _ = parts.stamp(sent, at: 600)
        let dropped = parts.dropped(id: "a")
        let copy = try #require(dropped)
        #expect(ledger.flag(in: copy) == care)
        var other = sent
        other.id = "b"
        #expect(ledger.flag(in: other) == nil, "a turn the iPhone answered keeps today's path")
        other.id = "a"
        other.care = nil
        #expect(ledger.flag(in: other) == nil)
    }

    // MARK: wiring (the app targets compile on CI only)

    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    static func body(_ function: String, in source: String) throws -> Substring {
        let start = try #require(source.range(of: "func \(function)("))
        let end = try #require(source.range(of: "\n    }\n", range: start.upperBound..<source.endIndex))
        return source[start.lowerBound..<end.lowerBound]
    }

    @Test func theIPhoneNeverRunsOrAnswersAMarkedTurn() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let door = try #require(model.range(of: "case .textRequest(let request):"))
        let marked = try #require(model.range(of: "if let done = request.doneOnWatch {", range: door.upperBound..<model.endIndex))
        let look = try #require(model.range(of: "SpokenRequest.route(request.text)", range: door.upperBound..<model.endIndex))
        #expect(marked.lowerBound < look.lowerBound, "before a Look or an answer")
        #expect(model[marked.upperBound..<look.lowerBound].contains("break\n"))
        let filing = try Self.body("fileDoneOnWatch", in: model)
        #expect(filing.contains("await screenFirst(id, request.text)") && filing.contains("PhoneBrain.shared.file("))
        #expect(filing.contains("PhonePocket.shared.filed(id)"), "else the idle clock tells the Watch a timeout")
        for runs in [".line(for:", "answerText", "answerOnIPhone", "relay", "streamToWatch", "client()"] { #expect(!filing.contains(runs), "\(runs)") }
        #expect(model.contains("LateFlag.isLate(first: first && !doneOnWatch.contains(id), undone: undone)"))
        #expect(model.contains("sync.filesWatchTimers = PhoneSoul.policy().gate(\"timers\") == .run"))
    }

    @Test func theWatchMarksTheTurnBeforeItBooksAndForgetsAllAtDeleteAll() throws {
        let store = try Self.source("AmikaWatch/Services/WatchLoneStore.swift")
        let start = try Self.body("start", in: store)
        let mark = try #require(start.range(of: "outbox.mark(turn, done:")), saved = try #require(start.range(of: "save()"))
        let book = try #require(start.range(of: "ReminderBooking.bookWaiting("))
        #expect(mark.lowerBound < saved.lowerBound && saved.lowerBound < book.lowerBound)
        let wipe = try Self.body("wipe", in: store)
        #expect(wipe.contains("withdraw(deeds.items)") && wipe.contains("deeds.removeAll()") && wipe.contains("WatchDeedLedger.storageKey"))
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(try Self.body("sendDoneTurn", in: model).contains("request.doneOnWatch = done"))
        #expect(try Self.body("wipeThisWatch", in: model).contains("iPhoneFilesTimers = false"))
    }

    @Test func aFlagOfATurnDoneHereTakesItsTimerBackBeforeAnyOtherLateFlagIsRead() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let handle = try Self.body("handle", in: model)
        let own = try #require(handle.range(of: "case .talkReply(let r) where WatchLoneStore.shared.deeds.flag(in: r) != nil:\n            loneTurnFlagged(r)"))
        let again = try #require(handle.range(of: "case .talkReply(let r) where flaggedLoneTurns.contains(r.id):\n            break"))
        let first = try #require(handle.range(of: "case .talkReply("))
        #expect(again.lowerBound == first.lowerBound && again.lowerBound < own.lowerBound)
        #expect(!handle[again.upperBound..<own.lowerBound].contains("case .talkReply("), "another case would take it and leave the timer")
        let flagged = try Self.body("loneTurnFlagged", in: model)
        #expect(flagged.contains("LateFlag.line(undone: WatchLoneStore.shared.undo(turn: reply.id))"))
        #expect(flagged.contains("aloneCare(care)"), "the card")
        #expect(flagged.contains("flaggedLoneTurns.insert(reply.id)"), "her line of what was stopped stays")
        let undo = try Self.body("undo", in: Self.source("AmikaWatch/Services/WatchLoneStore.swift"))
        #expect(undo.contains("let gone = deeds.undo(turn: turn)\n        withdraw(gone)\n        save()"))
        let kept = try Self.body("sendKeptTurn", in: model)
        let marked = try #require(kept.range(of: "case .done: return sendDoneTurn()"))
        let ordinary = try #require(kept.range(of: "store.takeNext(now: now)"))
        #expect(marked.lowerBound < ordinary.lowerBound, "else it would go as an order to run")
    }

    /// care-after judges a Watch turn by when it was said; a link that only looks alive must not hold the card back.
    @Test func theCardNeverWaitsForTheLinkAndALateTurnCarriesTheTimeItWasSaid() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let typed = try Self.body("sendTyped", in: model)
        let card = try #require(typed.range(of: "if let care = phrases.care { aloneCare(care) }"))
        let send = try #require(typed.range(of: "connectivity.send(.textRequest(request))"))
        #expect(card.lowerBound < send.lowerBound)
        #expect(typed.contains("text: text, at: request.timestamp)"), "given up on and kept: still its own time")
        #expect(try Self.body("sendKeptTurn", in: model).contains("text: turn.text, timestamp: turn.at,"))
        #expect(try Self.body("sendDoneTurn", in: model).contains("text: turn.text, timestamp: turn.at,"))
    }

    /// R-27805, the lead's ruling: a timer is a job for her hands, not an answer. After the check-in rang it still stands,
    /// and the care with it; their own words to her on the Watch, said after it rang, end it.
    @Test func aTurnDoneOnTheWatchNeverAnswersTheCheckIn() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try #require(TimeZone(identifier: "UTC"))
        let day = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 15)))
        let rang = day.addingTimeInterval(16 * 3600), later = rang.addingTimeInterval(1800)
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: day, calendar: cal)
        ledger.book(SpeaksFirstBooking(identifier: "c", kind: .checkIn, fireDate: rang, hers: true), now: day, calendar: cal)
        ledger.turnEnded(.clear, at: later, source: .watch, saidAt: nil, calendar: cal)
        #expect(ledger.careHold && ledger.careEpisode(at: later.addingTimeInterval(60), calendar: cal))
        #expect(ledger.bookings.contains { $0.kind == .checkIn }, "the check-in stands")
        ledger.turnEnded(.clear, at: later.addingTimeInterval(120), source: .watch, saidAt: later, calendar: cal)
        #expect(!ledger.careEpisode(at: later.addingTimeInterval(180), calendar: cal), "their own words answer it")
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("if request.doneOnWatch == nil { SpeaksFirstPhone.watchSaid(request.id, at: request.timestamp) }"))
        #expect(!(try Self.body("fileDoneOnWatch", in: model)).contains("watchSaid("))
    }

    /// care-after's M5 on the Watch's own turns: the card is raised before the model screen, and before her hands.
    @Test func aFlagRaisesTheCardBeforeAnythingElseOfAWatchTurn() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let filed = try Self.body("fileDoneOnWatch", in: model)
        let known = try #require(filed.range(of: "doneOnWatch = Array("))
        let read = try #require(filed.range(of: "readNow(id, request.text)"))
        let screen = try #require(filed.range(of: "await screenFirst(id, request.text).value"))
        #expect(known.lowerBound < read.lowerBound && read.lowerBound < screen.lowerBound)
        let late = try Self.body("answerLateOrder", in: model)
        let raised = try #require(late.range(of: "raise(id, screened)"))
        let hands = try #require(late.range(of: "PhoneHands.shared.line(for:"))
        #expect(late.contains("within: TurnDoor.lateWait)") && raised.lowerBound < hands.lowerBound)
    }

    /// WristCard: only the answer to a turn begun after the card takes it down. A kept turn was typed before.
    @Test func theAnswerToAnOlderKeptTurnNeverTakesTheCardDown() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(try Self.body("sendKeptTurn", in: model).contains("beginTypedTurn(turn.id, kept: true)"))
        #expect(try Self.body("beginTypedTurn", in: model).contains("if kept { lastCare = nil } else { newTurnForCard(talkId) }"))
        var card = WristCard()
        card.after(.turnStarted(id: "a"))
        card.after(.turnStarted(id: "b"))
        card.after(.flagged(CareNotice(categories: [.selfHarm], sources: ["user"])))
        card.after(.replied(turn: "a", care: nil, real: true))
        #expect(card.care != nil)
    }

    // MARK: a turn that reaches the iPhone late

    static func late(_ text: String, asked: TimeInterval) -> HandsReply? {
        let askedAt = now.addingTimeInterval(-asked)
        guard let intent = Hands.intent(text),
              let reply = Hands.reply(to: text, intent: intent, clock: HandsClock(now: askedAt, timeZone: zone), ledger: HandsLedger(), id: "d") else { return nil }
        return HandsLate.settled(reply, askedAt: askedAt, now: now, timeZone: zone)
    }

    @Test func inTwentyMinutesIsFromWhenTheySaidIt() throws {
        let reply = try #require(Self.late("remind me to take my pills in 2 hours", asked: 1_800))
        guard case .book(let b) = reply.actions.first else { Issue.record("not booked"); return }
        #expect(b.fireAt == Self.now.timeIntervalSince1970 - 1_800 + 7_200)
        #expect(reply.text.contains("reached me late") && reply.text.contains("a reminder at 5:56"))
    }

    @Test func whatIsPastIsNotSetAndSheSaysSo() throws {
        for text in ["remind me to take my pills in 20 minutes", "set a timer for 10 minutes", "set an alarm for 4pm"] {
            let reply = try #require(Self.late(text, asked: 3_600), "\(text)")
            #expect(reply.actions.isEmpty && reply.text.contains("has passed") && reply.text.contains("didn't set"), "\(text)")
        }
    }

    @Test func anOrdinaryTurnIsReadAsBefore() throws {
        let text = "set a timer for 10 minutes"
        #expect(try #require(Self.late(text, asked: 5)).text == "Okay. Your timer for 10 minutes starts now.")
        #expect(!HandsLate.takes(text, askedAt: Self.now.addingTimeInterval(-5), now: Self.now))
        #expect(HandsLate.takes(text, askedAt: Self.now.addingTimeInterval(-600), now: Self.now))
        #expect(!HandsLate.takes("What should I cook tonight?", askedAt: Self.now.addingTimeInterval(-600), now: Self.now))
    }

    @Test func theIPhonesOwnHandsTakeALateOrderBeforeTheMacCan() throws {
        let root = DeleteAllTests.repo
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let steps = try #require(model.range(of: "private func answerTextSteps("))
        let late = try #require(model.range(of: "await answerLateOrder(id: id", range: steps.upperBound..<model.endIndex))
        let mac = try #require(model.range(of: "await answerOnIPhone(id: id", range: steps.upperBound..<model.endIndex))
        #expect(late.lowerBound < mac.lowerBound)
        let hands = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        #expect(hands.contains("clock: HandsClock(now: asked, timeZone: .current)") && hands.contains("HandsLate.settled("))
    }
}
