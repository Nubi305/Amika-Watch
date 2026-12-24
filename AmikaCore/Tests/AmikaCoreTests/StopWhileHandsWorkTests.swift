import Foundation
import Testing
@testable import AmikaCore

// Crash-hunt: Stop while her hands work ends the turn for them at once; a late answer goes nowhere, a deed not begun is
// not done, and one already done is said. And the calendar and contacts reads leave the main thread.

/// Work that waits until the test lets it go.
@MainActor private final class Gate {
    private var waiting: CheckedContinuation<Void, Never>?
    private var open = false
    var reached = false
    func wait() async { reached = true; if !open { await withCheckedContinuation { waiting = $0 } } }
    func go() { open = true; waiting?.resume(); waiting = nil }
}

@MainActor private func until(_ done: () -> Bool) async {
    let end = ContinuousClock.now + .seconds(600)
    while !done(), ContinuousClock.now < end { try? await Task.sleep(for: .milliseconds(5)) }
}

@Suite("Stop while her hands work")
@MainActor
struct StopWhileHandsWorkTests {
    @Test func stopLetsTheTurnGoWhileItsWorkRunsOn() async {
        let turns = TurnsAtWork(), calendar = Gate()
        var shown: [String] = [], over = false
        let caller = Task { @MainActor in
            await turns.run("a") {
                await calendar.wait()
                if !turns.isStopped("a") { shown.append("late answer") }
            }
            over = true
        }
        await until { calendar.reached }
        #expect(turns.current == "a" && !over)
        turns.stop("a")
        await caller.value  // the calendar has not answered: the turn is over for them all the same
        #expect(over && turns.current == nil && turns.isRunning("a"))
        calendar.go()
        await until { !turns.isRunning("a") }
        #expect(shown.isEmpty)
    }

    @Test func aTurnNobodyStopsIsWaitedForAndKnowsItsId() async {
        let turns = TurnsAtWork()
        var said: String?
        await turns.run("a") {
            try? await Task.sleep(for: .milliseconds(20))
            said = await Task { TurnAtWork.id }.value  // an errand's own task still knows the turn
        }
        #expect(said == "a" && TurnAtWork.id == nil)
        #expect(!turns.isRunning("a") && turns.current == nil && !turns.isStopped("a"))
    }

    @Test func theNextTurnsHandsWaitForTheStoppedOneButNotForGood() async {
        let turns = TurnsAtWork(), calendar = Gate()
        let first = Task { @MainActor in await turns.run("a") { await calendar.wait() } }
        await until { calendar.reached }
        turns.stop("a")
        await first.value
        let gaveUp = await turns.olderEnded(than: "b", within: 0.1)
        #expect(!gaveUp)
        let own = await turns.olderEnded(than: "a", within: 0.1)
        #expect(own)  // a turn never waits for itself
        let waits = Task { @MainActor in await turns.olderEnded(than: "b", within: 600) }
        calendar.go()
        let ended = await waits.value
        #expect(ended && !turns.isRunning("a"))
    }

    @Test func whatWasDoneIsSaidOnceAndOnlyIfItChangedSomething() {
        var done = HandsDone()
        done.record("a", "Okay. I'll remind you at 6 PM to call Sam.")
        #expect(done.take("b") == nil)
        #expect(done.take("a")?.said == "I'd already done that when you pressed Stop. Okay. I'll remind you at 6 PM to call Sam.")
        #expect(done.take("a") == nil)
        done.record("c", "I set the timer, but not the alarm.", plain: true)
        #expect(done.take("c")?.said == "I set the timer, but not the alarm.")
        #expect(HandsDone.changes(HandsReply(text: "x", actions: [.listClear(list: "shopping")]), answered: nil))
        #expect(HandsDone.changes(HandsReply(text: "x", actions: [.music(.pause)]), answered: nil))
        #expect(!HandsDone.changes(HandsReply(text: "Next on your calendar: dentist."), answered: nil))
        #expect(!HandsDone.changes(HandsReply(text: "x", actions: [.askCalendar]), answered: nil))
    }

    /// Stop reads the care a turn was told with, whichever tell gave it: its own screen's, the one as its words entered
    /// Send's queue (its own screen is not told again), or a Watch turn's.
    @Test func aStopFindsTheFlagHoweverItWasTold() {
        let care = CareNotice(categories: [.selfHarm])
        var reports = TurnDoor.Reports()
        _ = reports.beforeQueue("queued", .typed, text: "a made-up line", cardEnabled: true, carried: care)
        reports.begin("queued", .typed)
        #expect(reports.tell("queued", .flagged(care)) == nil)
        #expect(reports.flaggedCare("queued") == care)
        reports.begin("watch", .watch)
        #expect(reports.flaggedCare("watch") == nil)
        _ = reports.tell("watch", .flagged(care))
        #expect(reports.flaggedCare("watch") == care)
        reports.begin("plain", .typed)
        _ = reports.tell("plain", .clear)
        #expect(reports.flaggedCare("plain") == nil && reports.flaggedCare("nobody") == nil)
    }

    // MARK: the app's wiring, read from its source (it compiles on a Mac only)

    @Test func theAppEndsTheTurnAtOnceAndKeepsTheCard() throws {
        let model = try ResilienceAuditTests.source("AmikaPhone/Models/PhoneModel.swift")
        let stop = try ResilienceAuditTests.body(of: "func stopAmika()", in: model)
        #expect(stop.contains("else { return stopBeforeHerWords() }"))
        #expect(stop.contains("streaming.markStopped()"))  // her words' own Stop is as it was
        let early = try ResilienceAuditTests.body(of: "private func stopBeforeHerWords()", in: model)
        for part in ["guard streaming.isWorking, let id = turnsAtWork.current else { return }", "streaming.working(false)",
                     "PhonePresence.shared.stopped()", "PhoneTalkVoice.shared.stop(turnId: id)", "petCancelled()",
                     "stopAtWork(id)", "TurnStages.mark(\"stop-tapped\")", "TurnStages.mark(\"stop-shown\")"] {
            #expect(early.contains(part), "\(part)")
        }
        // own check, MUST 1 and 2: the flag may have been told as the words entered Send's queue, or belong to a Watch
        // turn: every Stop before her words asks what the turn was told, never what this turn's own screen delivered
        let stops = try ResilienceAuditTests.body(of: "private func stopAtWork(", in: model)
        for part in ["turnsAtWork.stop(id)", "reports.flaggedCare(id)", "await lateCard(id, care, first: false", "lite.stop()"] {
            #expect(stops.contains(part), "\(part)")
        }
        #expect(model.components(separatedBy: "turnsAtWork.stop(").count == 2, "a Stop that does not ask for the card")
        #expect(model.contains("if PhoneHands.shared.isWorking(id) { stopAtWork(id) }"))
        // R-022: a stopped turn's screen still brings the card, and spoken words are still screened
        let deliver = try ResilienceAuditTests.body(of: "private func deliver(", in: model)
        #expect(deliver.contains("first: told.first && !turnsAtWork.isStopped(id)"))
        for name in ["private func flaggedLate(", "private func lateCard("] {
            let body = try ResilienceAuditTests.body(of: name, in: model)
            #expect(body.contains("!wiped(id)") && !body.contains("gone(id)"), "\(name)")
        }
        #expect(model.components(separatedBy: "await screenStopped(id, ").count == 4)
        // both doors of a turn let go on Stop, and Chat shows thinking with Stop from the start
        #expect(model.components(separatedBy: "await turnsAtWork.run(").count == 4)
        let turn = try ResilienceAuditTests.body(of: "private func phoneTurn(text: String?, pcm: Data?, id: String", in: model)
        #expect(turn.contains("if turnsAtWork.current == id { streaming.working(true) }"))
        #expect(turn.contains("stoppedEnds(id)"))
        // a recording Stop came before is heard for its screen all the same
        #expect(turn.contains("if let pcm, turnsAtWork.isStopped(id), !wiped(id), !reports.told(id) {"))
        let steps = try ResilienceAuditTests.body(of: "private func phoneTurnSteps(", in: model)
        // no stream starts for a stopped turn
        let seeded = try #require(steps.range(of: "await streaming.run(Self.uiTestStream()")).lowerBound
        #expect(steps[..<seeded].hasSuffix("""
            guard !gone(id) else { return }  // Stop while the hands worked: no stream for a stopped turn
                        let (relay, _) = 
            """))
        #expect(model.contains("guard !gone(id) else { brain.untimed(id); return true }  // Stop meanwhile"))
        #expect(model.contains("stoppedFlag(id, order.verdict)"))
        let waits = try #require(steps.range(of: "await turnsAtWork.olderEnded(than: id, within: AwaitBound.olderTurn)")).lowerBound
        #expect(waits < (try #require(steps.range(of: "PhoneHands.shared.turnBegins()"))).lowerBound)
    }

    @Test func everyDeedAsksForStopJustBeforeItIsDone() throws {
        let hands = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneHands.swift")
        let clears = try ResilienceAuditTests.body(of: "private func verdictClears(", in: hands)
        #expect(clears.contains("return isStopped(turnId) ? .flagged : cleared"))
        let line = try ResilienceAuditTests.body(of: "func line(for text: String, choice: BrainChoice", in: hands)
        var rest = line[...]
        var deeds = 0
        while let act = rest.range(of: "= await act(") {
            let before = rest[..<act.lowerBound]
            let check = try #require(before.range(of: "await waitsCleared(", options: .backwards))
            #expect(before[check.upperBound...].components(separatedBy: "await ").count == 1, "an await between Stop's check and the deed")
            rest = rest[act.upperBound...]
            deeds += 1
        }
        #expect(deeds == 3)
        // no permission prompt of iOS's after Stop
        let asks = try #require(line.range(of: "calendar.requestAccess()")).lowerBound
        #expect(line[..<asks].contains("if isStopped(turnId) { return nil }  // Stop while it was read"))
        let home = try #require(line.range(of: "await PhoneHome.shared.turn(")).lowerBound
        #expect(line[..<home].contains("if isStopped(turnId) { return nil }  // Stop: their home is not touched"))
        let compose = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneCompose.swift")
        // the sheet, the call prompt, and (reach) the text handed to the Watch after the name was looked up
        #expect(compose.components(separatedBy: "guard !PhoneHands.shared.stoppedHere else").count == 4)
        let handed = try #require(compose.range(of: "PhoneReach.shared.wrist(message:"))
        #expect(compose[..<handed.lowerBound].contains("guard !PhoneHands.shared.stoppedHere else { return .failed(HandsCompose.cannotText) }"))
        // reach step 3: she opens Maps never, so nothing is opened after Stop; and no button is left after it
        let reach = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneReach.swift")
        #expect(!reach.contains("openInMaps(") && !reach.contains("UIApplication.shared.open("))
        let offer = try #require(reach.range(of: "buttons.set(button, turn: turn)")).lowerBound
        #expect(reach[..<offer].contains("guard let turn = TurnAtWork.id, !PhoneHands.shared.stoppedHere, !PhoneIntentDoor.deleting else { return }"))
        #expect(reach.contains("guard !PhoneHands.shared.stoppedHere else { return .failed(Reach.wayStopped) }  // Stop: no button after it"))
        #expect(try ResilienceAuditTests.source("AmikaPhone/Services/PhoneMusic.swift").contains("guard !PhoneHands.shared.stoppedHere else"))
    }
}

@Suite("The calendar and contacts are read off the main thread")
struct OffMainReadTests {
    @Test @MainActor func aSlowReadLeavesTheMainThreadAndIsBounded() async {
        let onMain = await OffMain.read(within: 600) { Thread.isMainThread }
        #expect(onMain == false)
        let hold = DispatchSemaphore(value: 0)
        let late = await OffMain.read(within: 0.1) { () -> Int in hold.wait(); return 1 }
        #expect(late == nil)
        hold.signal()
        let nothing: String?? = await OffMain.read(within: 600) { () -> String? in nil }
        #expect(nothing == .some(nil))  // an answer of nothing is not "no answer in time"
    }

    /// crash-shield's watch pings main and calls 2 s without an answer a stall, 8 s a hang. While a turn waits on one
    /// of the limits here main still answers, so none of them is a freeze to it: the work below can end only because
    /// main answered while its caller, on main, was waiting.
    @Test @MainActor func aWaitWithALimitIsNoFreezeToTheHangWatch() async {
        let answered = DispatchSemaphore(value: 0)
        let read = await OffMain.read(within: 600) { () -> Bool in
            DispatchQueue.main.async { answered.signal() }  // as PhoneHangWatch asks
            return answered.wait(timeout: .now() + 600) == .success
        }
        #expect(read == true)
        let turn = await Deadline.value(within: 600) { () -> Bool in
            await withCheckedContinuation { done in DispatchQueue.main.async { done.resume(returning: true) } }
        }
        #expect(turn == true)
        // The one wait that does hold main (llama.cpp off the GPU as the app leaves the front) is never a hang.
        var dog = HangWatchdog()
        let most = dog.observe(late: MindPolicy().resignWaitSeconds)
        #expect(most == nil || most == .stall(seconds: MindPolicy().resignWaitSeconds))
        #expect(MindPolicy().resignWaitSeconds < HangWatchdog.hangAfter)
    }

    /// The app reads off main for the calendar intent alone: no half of a two-part ask reads their calendar.
    @Test func aTwoPartAskNeverReadsTheCalendar() {
        #expect(!Hands.splitTools.contains(.calendar))
        #expect(Hands.twoParts("Set a timer for 10 minutes and what's on my calendar today?") == nil)
    }

    @Test func noPersonalReadRunsOnTheMainThread() throws {
        var bare: [String] = []
        for (path, number, text) in ResilienceAuditTests.codeLines() {
            // EventKit's query itself, Contacts' own reads, and any call of the synchronous source outside its off-main read
            for call in ["source.events(from:", "calendar.events(from:", "calendarSource.events(from:"] where text.contains(call) {
                bare.append("\(path):\(number)")
            }
        }
        #expect(bare.isEmpty, "\(bare)")
        let write = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneCalendarWrite.swift")
        #expect(write.contains("await OffMain.read(within: AwaitBound.personalRead) { self.save(draft) }"))
        let compose = try ResilienceAuditTests.body(of: "static func lookUp(", in: ResilienceAuditTests.source("AmikaPhone/Services/PhoneCompose.swift"))
        #expect(try #require(compose.range(of: "OffMain.read(")).lowerBound < (try #require(compose.range(of: "unifiedContacts("))).lowerBound)
        let days = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneBirthdays.swift")
        #expect(days.contains("await OffMain.read(within: AwaitBound.personalRead) { birthdays() }"))
        #expect(try ResilienceAuditTests.body(of: "private nonisolated static func birthdays()", in: days).contains("enumerateContacts("))
        // no answer in time never withdraws what is booked
        let pass = try ResilienceAuditTests.body(of: "static func pass(", in: days)
        #expect(pass.contains("guard let found = await contacts(), !PhoneIntentDoor.deleting, on else { return }"))
        let hands = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.contains("await OffMain.read(within: AwaitBound.personalRead, make) ?? HandsReply(text: HandsLine.calendarSlow)"))
    }
}
