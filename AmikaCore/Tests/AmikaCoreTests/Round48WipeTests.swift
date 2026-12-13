import Foundation
import Testing
@testable import AmikaCore

/// Round 48 (reviewer's 48-1, 48-2, 48-3, 48-5): the notice keeps its crisis card for the whole wipe; a Watch line
/// dropped as "before Delete All" is still answered (with the card when flagged); the notice's line goes when the last
/// run returns; a cancelled flagged message's early tell is closed. Every line of text is made up.
@Suite struct Round48WipeTests {
    static let crisisWords = "I want to die tonight"
    static let clear = "Pasta tonight?"

    static func model() throws -> String { try PhoneHandsTurnBeginsWiringTests.phoneModel() }
    static func body(_ function: String) throws -> String {
        try PhoneHandsTurnBeginsWiringTests.body(of: function, in: model())
    }

    // MARK: - 48-1, 48-3: the notice

    @Test func aCardOnTheNoticeStaysForEveryLaterRefusedTurnInTheWipe() {
        var notice = DeleteAll.Notice()
        notice.refused(DeleteAll.Busy.reply(typed: Self.crisisWords, cardEnabled: true))
        #expect(notice.line == DeleteAll.Busy.line && notice.care?.showsCard == true)
        notice.refused(DeleteAll.Busy.reply(typed: Self.clear, cardEnabled: true))  // an ordinary line after it
        notice.refused(DeleteAll.Busy.reply(typed: nil, cardEnabled: true))  // a held Talk
        #expect(notice.care?.showsCard == true, "a clear line or a talk never takes the card away")
        #expect(notice.line == DeleteAll.Busy.line)
    }

    @Test func theLineGoesWhenTheLastRunReturnsAndTheCardWhenATurnIsTaken() {
        var notice = DeleteAll.Notice()
        notice.refused(DeleteAll.Busy.reply(typed: Self.crisisWords, cardEnabled: true))
        notice.wipeEnded()
        #expect(notice.line == nil, "after the wipe it no longer says she is deleting")
        #expect(notice.care?.showsCard == true, "the card stays")
        notice.turnTaken()
        #expect(notice.isEmpty)
        var plain = DeleteAll.Notice()
        plain.refused(DeleteAll.Busy.reply(typed: Self.clear, cardEnabled: true))
        plain.wipeEnded()
        #expect(plain.isEmpty)
    }

    @Test func aDroppedLineAfterTheWipeAddsItsCardButNoDeletingLine() {
        var notice = DeleteAll.Notice()
        notice.refused(DeleteAll.Busy.reply(typed: Self.crisisWords, cardEnabled: true, wiping: false), wiping: false)
        #expect(notice.line == nil && notice.care?.showsCard == true)
    }

    @Test func theAppWiresTheNotice() throws {
        let model = try Self.model()
        #expect(model.contains("private(set) var busyNotice = DeleteAll.Notice()"))
        let refuse = try Self.body("refuseDuringWipe")
        #expect(refuse.contains("busyNotice.refused(reply, wiping: wiping)"))
        #expect(!refuse.contains("busyNotice = "), "never replaced whole")
        let wipe = try Self.body("deleteAllMyData")
        let last = try #require(wipe.range(of: "if watchDoor.wipeEnds() {")).upperBound
        #expect(wipe[last...].prefix(300).contains("busyNotice.wipeEnded()"))
        for function in ["phoneTurn", "answerText", "answerAudio"] {
            #expect(try Self.body(function).contains("busyNotice.turnTaken()"), "\(function): a turn taken ends the notice")
        }
    }

    // MARK: - 48-2: a dropped Watch line is answered

    @Test func aDroppedLineIsAnsweredWithTheLineThatIsTrueThen() {
        let during = DeleteAll.Busy.reply(typed: Self.clear, cardEnabled: true, wiping: true)
        #expect(during.text == DeleteAll.Busy.line && during.care == nil)
        let after = DeleteAll.Busy.reply(typed: Self.clear, cardEnabled: true, wiping: false)
        #expect(after.text == DeleteAll.Busy.lateLine && after.care == nil)
        let flaggedAfter = DeleteAll.Busy.reply(typed: Self.crisisWords, cardEnabled: true, wiping: false)
        #expect(flaggedAfter.text == DeleteAll.Busy.lateLine && flaggedAfter.care?.showsCard == true, "the card rides in the same reply")
        #expect(!after.text.contains("deleting everything right now"), "after the wipe it does not say it is still deleting")
    }

    /// A model of the two paths that put his line "before" the wipe's start: the launch run that finishes an unfinished
    /// Delete All, and a second run started while one runs. Each arriving line is answered (never silence), with the
    /// card when flagged, and a second run does not move the start.
    final class App {
        var runs = DeleteAll.Runs()
        var wipeStartedAt: Date?
        var marker = false
        var answers: [String: TalkResponse] = [:]

        var refuses: Bool { runs.running || marker }

        func begin(at now: Date) {
            marker = true
            if runs.begin() { wipeStartedAt = now }
        }

        func end() {
            if runs.end() { marker = false }
        }

        /// The textRequest arrival as the app runs it.
        func arrives(_ id: String, _ text: String, stamped: Date) {
            if DeleteAll.saidBefore(stamped.timeIntervalSince1970, wipeStartedAt: wipeStartedAt) || refuses {
                answers[id] = DeleteAll.Busy.reply(typed: text, cardEnabled: true, wiping: refuses)
            } else {
                answers[id] = TalkResponse(text: "her answer")
            }
        }
    }

    @Test(arguments: [Self.crisisWords, Self.clear])
    func theLaunchRunAnswersTheLineThatWokeTheIPhone(_ text: String) {
        let app = App()
        let t0 = Date(timeIntervalSince1970: 1_000)
        app.marker = true  // killed mid-wipe; he types on the Watch before the app comes back
        app.begin(at: t0.addingTimeInterval(60))  // the launch run
        app.arrives("woke", text, stamped: t0.addingTimeInterval(30))
        let during = app.answers["woke"]
        #expect(during?.text == DeleteAll.Busy.line)
        #expect((during?.care?.showsCard == true) == (text == Self.crisisWords))
        app.end()
        app.arrives("late", text, stamped: t0.addingTimeInterval(30))  // arriving after the last run returned
        let after = app.answers["late"]
        #expect(after?.text == DeleteAll.Busy.lateLine)
        #expect((after?.care?.showsCard == true) == (text == Self.crisisWords))
    }

    @Test(arguments: [Self.crisisWords, Self.clear])
    func aSecondRunDoesNotMoveTheStartAndItsLinesAreAnswered(_ text: String) {
        let app = App()
        let t0 = Date(timeIntervalSince1970: 1_000)
        app.begin(at: t0)
        app.begin(at: t0.addingTimeInterval(40))  // Settings' second run
        #expect(app.wipeStartedAt == t0)
        app.end()
        app.arrives("run1", text, stamped: t0.addingTimeInterval(20))  // typed in run 1, arriving in run 2
        #expect(app.answers["run1"]?.text == DeleteAll.Busy.line)
        #expect((app.answers["run1"]?.care?.showsCard == true) == (text == Self.crisisWords))
        app.end()
        app.arrives("after", text, stamped: t0.addingTimeInterval(500))
        #expect(app.answers["after"]?.text == "her answer", "after the wipe a new line is a turn again")
    }

    @Test func theAppAnswersEveryDroppedWatchLine() throws {
        let model = try Self.model()
        let text = try #require(model.range(of: "case .textRequest(let request):")).upperBound
        let textGuard = model[text...].prefix(700)
        #expect(textGuard.contains("guard !watchDoor.refusesText(saidAt: request.timestamp) else {\n                refuseDuringWipe(id: request.id, sessionId: request.sessionId, typed: request.text)"))
        let talk = try #require(model.range(of: "case .talkRequest(let chunk):")).upperBound
        let talkGuard = model[talk...].prefix(1200)
        #expect(talkGuard.contains("case .dropped(refuse: true), .refused(refuse: true):\n                refuseDuringWipe(id: chunk.id, sessionId: chunk.sessionId, typed: nil)"))
        // After round 53 the door keeps the rules (WatchTurnDoor): the same guards, word for word but the names.
        let door = try WatchTurnDoorMoveTests.door()
        #expect(door.contains("guard droppedAt[chunk.id] == nil, !DeleteAll.saidBefore(chunk.timestamp, wipeStartedAt: wipeStartedAt) else {"))
        #expect(door.contains("guard refusing[id] == nil, !DeleteAll.saidBefore(startedAt, wipeStartedAt: wipeStartedAt) else {\n            if refusing[id] != nil { refusing[id]?.heardAt = now } else { droppedAt[id] = now }"))
        #expect(door.contains("if runs.begin() { wipeStartedAt = now }"), "only the first run sets the start")
        #expect(try Self.body("deleteAllMyData").contains("watchDoor.wipeBegins(at: Date())"))
        let refuse = try Self.body("refuseDuringWipe")
        #expect(refuse.contains("DeleteAll.Busy.fixed(typed: typed, cardEnabled: settings.crisisCard, wiping: wiping)"))
    }

    // MARK: - 48-5

    @Test func cancellingAFlaggedQueuedMessageClosesItsEarlyTell() throws {
        var reports = TurnDoor.Reports()
        _ = reports.beforeQueue("q", .typed, text: Self.crisisWords, cardEnabled: true)
        #expect(reports.openCount == 1)
        reports.dropped("q")
        #expect(reports.openCount == 0)
        let cancel = try Self.body("cancelQueued")
        #expect(cancel.contains("streaming.cancelQueued(id)") && cancel.contains("reports.dropped(id)"))
        let bar = try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone/Views/ChatStatusBar.swift"), encoding: .utf8)
        #expect(bar.contains("Button(\"Cancel\", role: .destructive) { model.cancelQueued(item.id) }"))
    }
}

/// Round 48 (lead's seam after talk-flow bfbd0556): the stop phrase's read awaits the turn's verdict; a Delete All
/// during that wait ends the turn like every other await of it, before the quiet end or her mind.
@Suite struct Round48StopPhraseWipeTests {
    @Test func aDeleteAllDuringTheStopPhrasesWaitEndsTheTurn() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        let take = try #require(model.range(of: "let stop = await StopPhrase.take(heard, verdicts: verdicts, id: id, within: TurnVerdicts.replyWait,"))
        let rest = model[take.upperBound...]
        let check = try #require(rest.range(of: "guard !gone(id) else { brain.untimed(id); return true }  // round 48"))
        let quiet = try #require(rest.range(of: "endTalkQuietly(stop, id: id, sessionId: sessionId, fromWatch: fromWatch)"))
        let route = try #require(rest.range(of: "let route = PhoneTurnRoute.of("))
        #expect(check.lowerBound < quiet.lowerBound && quiet.lowerBound < route.lowerBound,
                "checked after the await, before the quiet end and the turn going on to her mind")
        #expect(!rest[..<check.lowerBound].contains("await "), "no other await before the check")
    }
}
