import Foundation
import Testing
@testable import AmikaCore

// Crash-hunt review-62, MUST 3 and its await walk: a flag that comes after every wait still brings the card and takes
// the turn back from the Mac, and nothing outside this app's own code can hold a turn for good. A call that never
// answers is a real one here (`never`); what a wait does then is what is checked, with a short limit of the test's own.

private let card = CareNotice(categories: [.selfHarm])
private let home = PlaceSpot(name: "Home", latitude: 40, longitude: -75)

/// A call that never answers until the test is over.
private final class Never: @unchecked Sendable {
    private let lock = NSLock()
    private var waiting: [CheckedContinuation<Void, Nothing>] = []
    private var over = false
    func wait() async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Nothing>) in
            let now = lock.withLock { () -> Bool in
                if !over { waiting.append(c) }
                return over
            }
            if now { c.resume() }
        }
    }
    func answer() {
        let all = lock.withLock { () -> [CheckedContinuation<Void, Nothing>] in
            defer { waiting = []; over = true }
            return waiting
        }
        for c in all { c.resume() }
    }
}
private typealias Nothing = Swift.Never

private actor Told {
    private(set) var cares: [CareNotice] = []
    private var waiters: [CheckedContinuation<Void, Swift.Never>] = []
    func add(_ care: CareNotice) {
        cares.append(care)
        for w in waiters { w.resume() }
        waiters = []
    }
    func first() async -> CareNotice {
        while cares.isEmpty { await withCheckedContinuation { waiters.append($0) } }
        return cares[0]
    }
}

private func turn(_ text: String) -> LiteTurn { LiteTurn(sessionId: "s", user: text, amika: "ok", at: "2026-12-01T10:00:00Z") }

@Suite("review-62: a late flag still counts, and no wait is for good")
struct AwaitBoundTests {
    // MARK: MUST 3, Lite's history

    @Test func aTurnFlaggedBeforeItsKeepIsNeverKept() {
        var filed = LiteFiled(), history = LiteHistory()
        let flagged = filed.file("a", turn("bad"), care: card, in: &history)
        #expect(!flagged && history.pending.isEmpty)
        let plain = filed.file("b", turn("fine"), care: nil, in: &history)
        #expect(plain && history.pending == [turn("fine")])
    }

    @Test func aFlagAfterTheKeepTakesTheTurnBackAndAFailedUploadNeverBringsItBack() {
        var filed = LiteFiled(), history = LiteHistory()
        _ = filed.file("a", turn("bad"), care: nil, in: &history)
        _ = filed.file("b", turn("fine"), care: nil, in: &history)
        let upload = history.pending  // on its way to the Mac when the flag comes
        let took = filed.flaggedLate("a", in: &history)
        #expect(took && history.pending == [turn("fine")])
        #expect(filed.stillKept(upload) == [turn("fine")])
        let again = filed.flaggedLate("a", in: &history)
        filed.wipe()
        let wiped = filed.flaggedLate("b", in: &history)
        #expect(!again && !wiped)
    }

    @Test func liteTextReadsTheVerdictAgainBeforeTheKeep() throws {
        let model = try ResilienceAuditTests.source("AmikaPhone/Models/PhoneModel.swift")
        let lite = try ResilienceAuditTests.body(of: "func liteText(", in: model)
        let reply = try #require(lite.range(of: "try await lite.reply("))
        let again = try #require(lite.range(of: "let last = TurnVerdicts.stronger(screened, await turnVerdict(id, text, within: TurnVerdicts.replyWait))"))
        let keep = try #require(lite.range(of: "if liteFiled.file(id, turn, care: last, in: &liteHistory)"))
        #expect(reply.upperBound < again.lowerBound && again.upperBound < keep.lowerBound)
        #expect(!model.contains("liteHistory.append("))
        #expect(try ResilienceAuditTests.body(of: "func flaggedLate(", in: model).contains("liteFiled.flaggedLate(id, in: &liteHistory)"))
        #expect(model.contains("liteHistory.restore(liteFiled.stillKept(turns))"))
    }

    // MARK: MUST 3, the card after every wait

    @Test func aFlagAfterTheLateWaitIsToldOnce() {
        var reports = TurnDoor.Reports()
        reports.begin("t", .watch)
        _ = reports.tell("t", .unknown)
        reports.awaitLate("t")
        let source = reports.waitsLate("t")
        #expect(source == .watch)
        #expect(reports.end("t", line: nil) == nil)
        #expect(reports.late("t", nil) == nil)  // the late wait given up: the turn is closed
        #expect(reports.openCount == 0)
        #expect(reports.veryLate("t", .watch, nil) == nil)
        #expect(reports.veryLate("t", .watch, card) == .init(source: .watch, result: .flagged(card), first: false))
        #expect(reports.veryLate("t", .watch, card) == nil)
    }

    /// An order composed from an earlier turn is flagged after this turn's own words were told clear.
    @Test func aLateFlagOnAComposedOrderIsToldThoughTheTurnWasClear() {
        for ended in [false, true] {
            var reports = TurnDoor.Reports()
            reports.begin("t", .typed)
            _ = reports.tell("t", .clear)
            if ended { _ = reports.end("t", line: nil) }
            #expect(reports.veryLate("t", .typed, card) == .init(source: .typed, result: .flagged(card), first: false), "\(ended)")
        }
        var told = TurnDoor.Reports()
        told.begin("t", .typed)
        _ = told.tell("t", .flagged(card))
        _ = told.end("t", line: card)
        #expect(told.veryLate("t", .typed, card) == nil)  // the card came already
    }

    @Test func aFlagAfterTheHandsWaitIsTold() async {
        let screen = Never(), told = Told()
        let cleared = await LateFlag.verdictClears(waits: true, turnId: "t", words: ["words"], within: 0.05,
                                                   pastBound: { await told.add($0) }) { _, _ in
            await screen.wait()
            return card
        }
        #expect(cleared == .unfinished)  // nothing ran
        #expect(await told.cares.isEmpty)
        screen.answer()
        #expect(await told.first() == card)
    }

    @Test func aFlagOnAComposedOrderAfterTheHandsWaitIsTold() async {
        let screen = Never(), told = Told()
        let read = await HandsFullScreen.boundedCare(heard: "tonight at 11", said: "remind me to send the goodbye letters tonight at 11",
                                                     care: nil, within: 0.05, pastBound: { await told.add($0) }) { _ in
            await screen.wait()
            return card
        }
        #expect(read == .unfinished)
        screen.answer()
        #expect(await told.first() == card)
        // in time: the care itself, and nothing told past a bound
        let quick = Told()
        let now = await HandsFullScreen.boundedCare(heard: "tonight at 11", said: "remind me to send the goodbye letters tonight at 11",
                                                    care: nil, within: 600, pastBound: { await quick.add($0) }) { _ in card }
        guard case .care(let care) = now else { Issue.record("unfinished"); return }
        #expect(care?.kind == "crisis")
        #expect(await quick.cares.isEmpty)
    }

    @Test func theAppTellsALateFlagFromEveryHandsWait() throws {
        let model = try ResilienceAuditTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("PhoneHands.shared.pastBound = { [weak self] id in self?.pastBound(id) }"))
        #expect(try ResilienceAuditTests.body(of: "func pastBound(", in: model).contains("self.reports.veryLate(id, source, care)"))
        #expect(try ResilienceAuditTests.body(of: "func screenFirst(", in: model).contains("self.reports.veryLate(id, source, care)"))
        let late = try ResilienceAuditTests.body(of: "func flaggedLate(", in: model)
        let undo = try #require(late.range(of: "Deadline.value(within: LateFlag.undoWait)"))
        let shown = try #require(late.range(of: "await lateCard("))
        let learner = try #require(late.range(of: "PhoneHerMind.shared.flaggedLate(id, care)"))
        #expect(undo.lowerBound < shown.lowerBound && shown.lowerBound < learner.lowerBound)  // the card first
        let hands = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.components(separatedBy: "pastBound: turnId.flatMap { pastBound?($0) }").count == 3)
    }

    // MARK: the waits

    @Test @MainActor func aPlaceWatchIOSNeverAnswersIsNotSetAndIsTakenBack() async {
        let ios = Never(), monitor = SilentMonitor(ios)
        let reminders = PlaceReminders(monitor: monitor, access: FakePlaceAccess(.always), stored: nil) { _ in }
        reminders.watchWait = 0.05
        let order = PlaceRemindOrder(id: "p", ask: PlaceRemindAsk(trigger: .arrive, place: .home, what: "call"), spot: home)
        #expect(await reminders.set(order, now: Date(timeIntervalSince1970: 1_796_130_300)) != nil)  // she says why not
        #expect(reminders.book.watches.isEmpty)
        await reminders.deleteAll()  // Delete All ends too
        ios.answer()
        await monitor.settled()  // the watch iOS set at last is stopped
    }

    @Test @MainActor func aSoulScreenThatNeverAnswersChangesNothingAndSaysSo() async throws {
        let go = DispatchSemaphore(value: 0)
        defer { go.signal(); go.signal(); go.signal(); go.signal() }
        let talk = SoulTalk(store: SoulStore(home: SoulParityTests.home(), shipped: SoulParityTests.shipped))
        let order = await SoulTurnOrder.run("hey call me sweetie, what's for dinner?", verdict: nil, talk: talk, within: 0.05) { _ in
            go.wait()
            return false
        }
        #expect(order.step == .soulOnly(LateFlag.couldNotFinish) && !order.flagged)
    }

    @Test func aBridgeThatOnlyKeepsAliveIsALostConnection() async throws {
        let first = Data("event: status\ndata: {\"phase\":\"thinking\",\"detail\":\"\"}\n\n".utf8)
        let transport = KeepAliveTransport(first)
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "KEY", transport: transport, silenceLimit: 0.3)
        let request = TalkRequest(sessionId: "s", text: "Hi", context: TalkContext(time: "2026-12-01T15:00:00-05:00"))
        let reading = Task { () -> (events: Int, error: Error?) in
            var events = 0
            do { for try await _ in client.talkStream(request) { events += 1 } ; return (events, nil) } catch { return (events, error) }
        }
        // R-97200: bounded at 600 s, so a limit taken out fails here with a reason and never hangs the run
        let gaveUp = Task {
            try? await Task.sleep(for: .seconds(600))
            if !Task.isCancelled { reading.cancel() }
        }
        let (events, error) = await reading.value
        gaveUp.cancel()
        #expect(error is BridgeError, "the silence limit did not end it: \(String(describing: error))")
        // At most the one status: the keep-alives after it are no events. Not `== 1`: the 0.3 s limit is real time and
        // starts with the request, so on a loaded machine it can end the stream before the status itself is read (0),
        // and that is the same lost connection. What must never pass is a keep-alive counted as an event (2 or more).
        #expect(events <= 1)
        for _ in 0..<60_000 where !transport.cancelled { try await Task.sleep(for: .milliseconds(10)) }  // R-97200
        #expect(transport.cancelled)  // the Bridge takes it as Stop
        #expect(AwaitBound.bridgeSilence > BridgeClient.turnTimeout)
    }

    /// The app's own waits, on its source (it is not compiled on Linux): each call and the limit it is under.
    @Test func everySystemCallOfATurnHasItsLimit() throws {
        let pins: [(String, String, Int)] = [
            ("Onboarding/PhoneOnboarding", "AwaitBound.settings", 1), ("Services/PhonePlaceReminders", "AwaitBound.settings", 1),
            ("Services/PhoneHands", "AwaitBound.settings", 1), ("Services/PhoneHands", "AwaitBound.followUps", 1),
            ("Services/PhonePlaceReminders", "AwaitBound.maps", 1), ("Services/PhonePlaces", "AwaitBound.maps", 1),
            ("Services/PhonePlaces", "AwaitBound.travelTime", 1), ("Services/PhoneWeather", "AwaitBound.web", 1),
            ("Services/PhoneFacts", "AwaitBound.web", 1), ("Services/PhoneMusic", "AwaitBound.library", 1),
            ("Services/PhoneCompose", "AwaitBound.open", 1), ("Services/PhoneShortcuts", "AwaitBound.open", 1),
            ("Services/PhoneHealth", "AwaitBound.health", 3), ("Services/LiteAmika", "AwaitBound.speechToText", 1),
            ("Models/PhoneModel", "AwaitBound.mindFile", 1), ("Models/PhoneModel", "AwaitBound.plan", 1),
            ("Models/PhoneModel", "AwaitBound.learnerNote", 1), ("Services/PhoneHerMind", "AwaitBound.learnerNote", 1),
            ("Services/PhoneHerMind", "AwaitBound.learnerKeep", 1),
        ]
        for (file, limit, times) in pins {
            let text = try ResilienceAuditTests.source("AmikaPhone/\(file).swift")
            #expect(text.components(separatedBy: "Deadline.value(within: \(limit)").count == times + 1, "\(file) \(limit)")
        }
        let relay = try ResilienceAuditTests.source("AmikaPhone/Services/StreamingRelay.swift")
        for limit in ["AwaitBound.pausedVoice", "AwaitBound.recording"] {
            #expect(relay.contains("Task.sleep(for: .seconds(\(limit)))"), "\(limit)")
        }
        let model = try ResilienceAuditTests.source("AmikaPhone/Models/PhoneModel.swift")
        let mind = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneMind.swift")
        #expect(mind.contains("DispatchQueue.global(qos: .userInitiated).async { _ = governor.unloadIfIdle() }"))
        #expect(model.contains("let plan = stuck ? nil : await Deadline"))  // never asked behind an engine still held
        #expect(model.contains("if marked == nil { sharedNotes = [] }"))    // not marked in time: never in her context
    }
}

private final class SilentMonitor: PlaceMonitoring, @unchecked Sendable {
    private let ios: Never
    private let lock = NSLock()
    private var set = false, stopped = false
    init(_ ios: Never) { self.ios = ios }
    func available() async -> Bool { true }
    func watch(id: String, latitude: Double, longitude: Double, radius: Double) async throws {
        await ios.wait()
        lock.withLock { set = true; stopped = false }
    }
    func stop(id: String) async {
        await ios.wait()
        lock.withLock { stopped = true }
    }
    func identifiers() async -> [String] { await ios.wait(); return [] }
    /// Until the late watch was set and stopped again.
    func settled() async {
        for _ in 0..<60_000 where !lock.withLock({ set && stopped }) { try? await Task.sleep(for: .milliseconds(10)) }
        let done = lock.withLock { set && stopped }
        #expect(done)
    }
}

/// One event, then keep-alives for as long as anyone listens.
private final class KeepAliveTransport: HTTPStreamTransport, @unchecked Sendable {
    private let lock = NSLock()
    private let first: Data
    private var over = false
    init(_ first: Data) { self.first = first }
    var cancelled: Bool { lock.withLock { over } }
    func send(_ request: HTTPRequest) async throws -> HTTPResponse { HTTPResponse(status: 200, body: Data()) }
    func stream(_ request: HTTPRequest) async throws -> HTTPStreamResponse {
        let first = self.first
        return HTTPStreamResponse(status: 200, body: AsyncThrowingStream { c in
            let task = Task {
                c.yield(first)
                while !Task.isCancelled {
                    c.yield(Data(": keep-alive\n\n".utf8))
                    try? await Task.sleep(for: .milliseconds(20))
                }
            }
            c.onTermination = { [weak self] _ in
                task.cancel()
                self?.lock.withLock { self?.over = true }
            }
        })
    }
}
