import Foundation
import Testing
@testable import AmikaCore

// phone-wiring (docs/SPEC_STATUS.md 2.6, 2.10): the rules behind the iPhone screens.

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private let day: TimeInterval = 86_400

private func line(_ text: String, amika: Bool = false, ago: TimeInterval = 0, lite: Bool = false) -> CachedChatLine {
    CachedChatLine(fromAmika: amika, text: text, at: t0.addingTimeInterval(-ago), lite: lite)
}

private func turn(_ id: Int, _ role: ChatRole, _ text: String, ago: TimeInterval) -> ChatTurn {
    ChatTurn(id: id, sessionId: "s", role: role, text: text, at: ISO8601.string(t0.addingTimeInterval(-ago), timeZone: .gmt))
}

private func item(_ id: String, _ source: MessageSource, email: String = "a@example.com") -> DigestItem {
    DigestItem(id: id, senderName: "Sam", senderEmail: email, subject: "Hi", snippet: "text", urgency: .needsReply,
               urgencyReason: "", receivedAt: "2026-12-01T15:00:00-05:00", source: source)
}

private func digest(_ items: [DigestItem], more: Int = 0, status: [String: String] = [:]) -> DigestResponse {
    DigestResponse(digestId: "d", timestamp: "2026-12-01T15:00:00-05:00", needsReplyCount: items.count, waitingCount: 0,
                   items: items, summary: "s", moreCount: more, sourceStatus: status)
}

@Suite struct ChatCacheTests {
    @Test func keepsTheNewestFiftyOfTheLastSevenDaysOldestFirst() {
        let old = line("too old", ago: 7 * day + 1)
        let many = (0..<60).map { line("m\($0)", ago: TimeInterval(600 - $0)) }
        let kept = ChatCache.pruned([old] + many.reversed(), now: t0)
        #expect(kept.count == 50)
        #expect(kept.first?.text == "m10" && kept.last?.text == "m59")
        #expect(!kept.contains { $0.text == "too old" })
    }

    @Test func survivesARelaunchThroughItsData() {
        let lines = [line("Hi Amika", ago: 60), line("Hi!", amika: true, ago: 50, lite: true)]
        let data = ChatCache.encode(lines, now: t0)
        #expect(ChatCache.decode(data, now: t0) == lines)
        // A week later the same data holds nothing; unreadable data is no lines, not a crash.
        #expect(ChatCache.decode(data, now: t0.addingTimeInterval(8 * day)).isEmpty)
        #expect(ChatCache.decode(Data("junk".utf8), now: t0).isEmpty)
        #expect(ChatCache.decode(nil, now: t0).isEmpty)
    }

    @Test func historyFromTheBridgeNeverDoublesATurnAndKeepsWhatOnlyTheIPhoneHas() {
        let local = [line("Hi Amika", ago: 100), line("Hello you", amika: true, ago: 95),
                     line("She sees a desk", amika: true, ago: 30), line("Hi Amika", ago: 3_000)]
        let history = ChatHistory(turns: [turn(1, .user, "Hi Amika", ago: 102), turn(2, .amika, "Hello you", ago: 97),
                                          turn(3, .user, "bad time", ago: 0)])
        var broken = history
        broken.turns[2].at = "yesterday"
        let merged = ChatCache.merged(local: local, history: broken, now: t0)
        #expect(merged.map(\.text) == ["Hi Amika", "Hi Amika", "Hello you", "She sees a desk"])
        #expect(merged.first?.at == t0.addingTimeInterval(-3_000))  // the same words an hour earlier are another turn
    }

    @Test func searchMatchesEitherSpeakerInAnyCase() {
        let lines = [line("Where is my KEY?"), line("On the desk", amika: true)]
        #expect(ChatCache.search(lines, query: " key ").map(\.text) == ["Where is my KEY?"])
        #expect(ChatCache.search(lines, query: "DESK").count == 1)
        #expect(ChatCache.search(lines, query: "  ").count == 2)
        #expect(ChatCache.search(lines, query: "zebra").isEmpty)
        #expect(ChatCache.matches("On the desk", query: "") && !ChatCache.matches("On the desk", query: "key"))
    }
}

@Suite struct HomeAndDigestCacheTests {
    @Test func homeShowsTapToRetryOnlyAfterTenSecondsWithNothing() {
        #expect(HomeDigestState.of(hasDigest: false, error: nil, waited: 9.9) == .loading)
        #expect(HomeDigestState.of(hasDigest: false, error: nil, waited: 10) == .waitedTooLong)
        #expect(HomeDigestState.of(hasDigest: true, error: nil, waited: 60) == .ready)
        #expect(HomeDigestState.of(hasDigest: true, error: "Bridge offline", waited: 0) == .error("Bridge offline"))
        #expect(HomeText.homeEmpty == "No messages yet - Amika is listening")
        #expect(HomeText.chatEmpty == "Say Hi to Amika to start" && HomeText.tapToRetry == "Tap to retry")
    }

    @Test func digestCacheKeepsFiftyItemsForSevenDays() throws {
        let cache = DigestCache(digest: digest((0..<70).map { item("i\($0)", .gmail) }), savedAt: t0)
        #expect(cache.digest.items.count == 50 && cache.digest.items.last?.id == "i49")
        let data = try JSONEncoder().encode(cache)
        #expect(DigestCache.decode(data, now: t0.addingTimeInterval(7 * day)) == cache)
        #expect(DigestCache.decode(data, now: t0.addingTimeInterval(7 * day + 1)) == nil)
        #expect(DigestCache.decode(Data("{}".utf8), now: t0) == nil)
    }

    @Test func filterBySourceAndOpenToSeeAll() {
        let items = [item("g", .gmail), item("o", .outlook)]
        #expect(DigestSourceFilter.all.apply(items).count == 2)
        #expect(DigestSourceFilter.gmail.apply(items).map(\.id) == ["g"])
        #expect(DigestSourceFilter.outlook.apply(items).map(\.id) == ["o"])
        #expect(DigestSourceFilter.allCases.map(\.title) == ["All", "Gmail", "Outlook"])
        #expect(MailLinks.openAll(for: digest(items)).isEmpty)  // nothing more: no link
        #expect(MailLinks.moreLine(count: 98) == "98 more" && MailLinks.moreLine(count: 0) == nil)
        let links = MailLinks.openAll(for: digest(items, more: 98, status: ["gmail": "connected", "outlook": "disconnected"]))
        #expect(links.map(\.title) == ["Open Gmail to see all"])
        #expect(links.first?.url.host == "mail.google.com")
        #expect(MailLinks.openAll(for: digest(items, more: 1)).map(\.source) == [.gmail, .outlook])  // a mock Bridge names none
    }
}

@Suite struct MailReconnectTests {
    private func sources(_ gmail: String, _ outlook: String, mode: String = "live") throws -> MailSourcesResponse {
        let json = """
        {"mode":"\(mode)","muted_senders":[],"sources":[
        {"source":"gmail","status":"\(gmail)","account_email":"me@example.com","last_sync":null,"error":""},
        {"source":"outlook","status":"\(outlook)","account_email":"","last_sync":null,"error":""}]}
        """
        return try JSONDecoder().decode(MailSourcesResponse.self, from: Data(json.utf8))
    }

    @Test func reconnectExplainsThePCStepBecauseSignInStaysOnThePC() {
        #expect(MailReconnect.command(.gmail) == "python -m bridge.connect gmail")
        #expect(MailReconnect.command(.outlook) == "python -m bridge.connect outlook")
        #expect(MailReconnect.steps(.outlook).contains("Run: python -m bridge.connect outlook"))
        #expect(MailReconnect.badge(.gmail) == "Gmail disconnected - Reconnect")
        #expect(MailReconnect.badge(.outlook) == "Outlook disconnected - Reconnect")
    }

    @Test func aDisconnectedSourceIsFoundInTheDigestOrInTheSourcesList() throws {
        #expect(MailReconnect.disconnected(digest: digest([], status: ["gmail": "disconnected"]), sources: nil) == [.gmail])
        #expect(MailReconnect.disconnected(digest: nil, sources: try sources("connected", "disconnected")) == [.outlook])
        #expect(MailReconnect.disconnected(digest: digest([], status: ["gmail": "connected"]), sources: try sources("connected", "error")).isEmpty)
    }

    @Test func theDigestErrorOffersReconnectNotOnlyRetry() {
        let down = DigestProblem.problems(error: "Bridge offline - Check Mac is on", disconnected: [])
        #expect(down.map(\.fix) == [.retry] && down[0].buttonTitle == "Retry" && !down[0].isWarning)
        let expired = DigestProblem.problems(error: nil, disconnected: [.gmail])
        #expect(expired.map(\.title) == ["Gmail disconnected - Reconnect"])
        #expect(expired[0].fix == .reconnect(.gmail) && expired[0].buttonTitle == "Reconnect" && expired[0].isWarning)
        let both = DigestProblem.problems(error: "Couldn't load messages", disconnected: [.gmail, .outlook])
        #expect(both.map(\.title) == ["Couldn't load messages - Gmail disconnected", "Couldn't load messages - Outlook disconnected"])
        #expect(DigestProblem.problems(error: "", disconnected: []).isEmpty)
    }

    @Test func settingsShowsEachAccountsEmailAndWhatCanBeDone() throws {
        let rows = MailAccountRow.rows(try sources("connected", "not_connected"))
        #expect(rows[0] == MailAccountRow(source: .gmail, detail: "Connected - me@example.com", canDisconnect: true, needsReconnect: false))
        #expect(rows[1].detail == "Not connected - run python -m bridge.connect outlook on the Mac" && !rows[1].canDisconnect)
        let expired = MailAccountRow.rows(try sources("disconnected", "throttled"))
        #expect(expired[0].needsReconnect && expired[0].canDisconnect && expired[0].detail == "Gmail disconnected - Reconnect")
        #expect(expired[1].detail == "Outlook busy - retrying")
        #expect(MailAccountRow.rows(try sources("not_connected", "not_connected", mode: "mock"))[0].detail == MailAccountRow.sample)
        #expect(MailAccountRow.rows(nil).allSatisfy { !$0.canDisconnect && $0.detail.hasPrefix("Status unknown") })
    }

    @Test func disconnectSaysWhatHappenedAtTheProvider() {
        let ok = DigestActionResponse(success: true)
        #expect(MailDisconnect.done(.gmail, response: ok).contains("asked Google to revoke"))
        #expect(MailDisconnect.done(.outlook, response: ok).contains("Microsoft account's app permissions"))
        #expect(MailDisconnect.done(.gmail, response: DigestActionResponse(success: false, error: "nope")) == "Not disconnected: nope")
    }
}

@Suite struct ThreadActionTests {
    @Test func everyActionHasItsSpecNameAndResult() {
        #expect(ThreadAction.allCases.map(\.title) == ["Mark Done", "Snooze 1h", "Mute Sender"])
        let mail = item("g", .gmail, email: "sam@example.com")
        let ok = DigestActionResponse(success: true)
        #expect(ThreadAction.markDone.resultLine(ok, item: mail) == "Marked done")
        #expect(ThreadAction.snooze.resultLine(ok, item: mail) == "Snoozed for 1 hour")
        #expect(ThreadAction.muteSender.resultLine(ok, item: mail) == "Muted sam@example.com - undo in Settings > Message sources > Accounts")
        #expect(ThreadAction.snooze.resultLine(DigestActionResponse(success: true, applied: false), item: mail)
            == "A newer change from another device was kept")
        #expect(ThreadAction.markDone.resultLine(DigestActionResponse(success: false, error: "bad"), item: mail) == "Mark Done failed: bad")
        #expect(ThreadAction.muteSender.failureLine(.unauthorized) == "Mute Sender failed: Bridge auth failed - Check API key")
    }

    @Test func aFailedReplyKeepsTheDraftAndOffersRetry() {
        let sent = ReplyOutcome.of(ReplyResponse(success: true), source: .gmail)
        #expect(sent.sent && !sent.keepDraft && !sent.offerRetry)
        for word in ["send_failed", "source_throttled", "confirmation_required", "something_new"] {
            let failed = ReplyOutcome.of(ReplyResponse(success: false, error: word), source: .outlook)
            #expect(!failed.sent && failed.keepDraft && failed.offerRetry && failed.reconnect == nil, "\(word)")
        }
        let expired = ReplyOutcome.of(ReplyResponse(success: false, error: "source_disconnected"), source: .gmail)
        #expect(expired.keepDraft && expired.reconnect == .gmail && expired.message == "Not sent - Gmail disconnected - Reconnect")
        for word in ["unknown_thread", "source_not_connected"] {
            let gone = ReplyOutcome.of(ReplyResponse(success: false, error: word), source: .gmail)
            #expect(gone.keepDraft && !gone.offerRetry)
        }
        let offline = ReplyOutcome.of(BridgeError.unreachable("x"))
        #expect(offline.keepDraft && offline.offerRetry && offline.message.hasPrefix("Not sent - "))
    }
}

@Suite struct QuietHoursPickerTests {
    @Test func aClockTimeGoesToAPickerDateAndBack() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let time = ClockTime(hour: 23, minute: 30)
        let date = time.date(on: t0, calendar: calendar)
        #expect(ClockTime(date: date, calendar: calendar) == time)
        #expect(calendar.isDate(date, inSameDayAs: t0))
    }

    @Test func theNoteSaysWhatTheTwoTimesMean() {
        #expect(QuietHours().note == "Quiet from 23:00 to 07:00 the next morning: haptics only, no voice.")
        #expect(QuietHours(start: ClockTime(hour: 13, minute: 0), end: ClockTime(hour: 14, minute: 0)).note.hasPrefix("Quiet from 13:00 to 14:00:"))
        #expect(QuietHours(start: ClockTime(hour: 9, minute: 0), end: ClockTime(hour: 9, minute: 0)).note.contains("no hour is quiet"))
        #expect(QuietHours(enabled: false).note.hasPrefix("Off"))
    }
}

@Suite struct DebugTests {
    private func snapshot(bridge: DebugInfo?, lastError: String? = nil) -> DebugSnapshot {
        let mail = [MailAccountRow(source: .gmail, detail: "Connected - secret.name@example.com", canDisconnect: true, needsReconnect: false),
                    MailAccountRow(source: .outlook, detail: "Outlook disconnected - Reconnect", canDisconnect: true, needsReconnect: true)]
        return DebugSnapshot(appVersion: "0.1.0 (7)", system: "iOS 26.5", bridgeStatus: "Connected (Bridge 0.1.0)", openAmika: "down",
                             bridge: bridge, mail: mail,
                             watch: WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: false),
                             healthContextOn: true, lastError: lastError, lastErrorAt: lastError == nil ? nil : t0.addingTimeInterval(-180),
                             lastDigestAt: "2026-12-01T15:00:00-05:00", clockWarning: "Mac clock is off by 12 min - Fix Mac clock for correct hourly",
                             liteNow: false)
    }

    @Test func openAmikaDownReadsAsTheMatrixTextNotTheRawWord() {
        #expect(OpenAmikaStatus.text("down") == "OpenAmika down - Restart OpenAmika")
        #expect(OpenAmikaStatus.text("up") == "Connected" && OpenAmikaStatus.text("ok") == "Connected")
        #expect(OpenAmikaStatus.text("mock").hasPrefix("Mock Amika"))
        #expect(OpenAmikaStatus.text("-") == "Not checked")
        #expect(OpenAmikaStatus.text("starting") == "starting")
    }

    @Test func watchLinkLineNamesTheFirstThingMissing() {
        var link = WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: true)
        #expect(link.line == "Connected (reachable now)")
        link.reachable = false
        #expect(link.line == "Paired, not reachable right now")
        link.appInstalled = false
        #expect(link.line.contains("not installed"))
        link.paired = false
        #expect(link.line == "No Watch paired")
        link.supported = false
        #expect(link.line.hasPrefix("Not supported"))
    }

    @Test func rowsCoverWhatTheSpecAsksOfDebug() throws {
        let bridge = try JSONDecoder().decode(DebugInfo.self, from: try fixture("debug.json"))
        let rows = DebugReport.rows(snapshot(bridge: bridge, lastError: "Bridge offline - Check Mac is on"), now: t0)
        let titles = rows.map(\.title)
        for wanted in ["iPhone and Watch app", "Watch link", "Bridge", "Bridge version", "OpenAmika", "Gmail", "Outlook",
                       "Health Context", "Last digest", "Last error (iPhone)", "Last error (Bridge)", "Mac clock"] {
            #expect(titles.contains(wanted), "missing \(wanted)")
        }
        #expect(Set(titles).count == titles.count)  // titles are the rows' ids
        func value(_ title: String) -> String? { rows.first { $0.title == title }?.value }
        #expect(value("Last error (iPhone)") == "Bridge offline - Check Mac is on (3m ago)")
        #expect(value("Bridge version") == "0.1.0")
        #expect(value("OpenAmika") == "Mock Amika (Bridge test mode)")  // the Bridge's own word wins over the last /health
        #expect(value("Health Context") == "On, last sent 0 s ago")
        #expect(value("Outlook") == "Disconnected")
        // No Bridge answer: still every phone-side row, and it says so.
        let alone = DebugReport.rows(snapshot(bridge: nil), now: t0)
        #expect(alone.first { $0.title == "Bridge version" }?.value.hasPrefix("Unknown") == true)
        #expect(alone.first { $0.title == "OpenAmika" }?.value == "OpenAmika down - Restart OpenAmika")
        #expect(alone.first { $0.title == "Last error (iPhone)" }?.value == "None")
    }

    @Test func theBugReportCarriesNoAddressAndSaysWhatItLeavesOut() {
        let text = DebugReport.text(snapshot(bridge: nil, lastError: "Bridge offline - Check Mac is on"), now: t0)
        #expect(text.hasPrefix("Amika Watch bug report\n"))
        #expect(text.contains("No messages, photos, audio, health values, keys or addresses"))
        #expect(text.contains("Gmail: Connected\n"))
        #expect(!text.contains("@") && !text.contains("secret.name"))
        #expect(text.contains("Watch link: Paired, not reachable right now"))
    }

    @Test func threeMissesInARowSuggestARescanAndAnAnswerClearsIt() {
        var trouble = ConnectionTrouble()
        let saved = URL(string: "http://192.168.1.10:8000")
        trouble.record(.unreachable("x"), now: t0)
        trouble.record(.unreachable("x"), now: t0)
        #expect(trouble.movedPrompt(saved: saved) == nil)
        #expect(trouble.hints.contains { $0.hasPrefix("Mac asleep?") })
        trouble.record(.unreachable("x"), now: t0)
        #expect(trouble.movedPrompt(saved: saved) == "Bridge moved? Re-scan")
        trouble.record(.unauthorized, now: t0)  // it answered: not a move
        #expect(trouble.movedPrompt(saved: saved) == nil && trouble.lastError == "Bridge auth failed - Check API key")
        #expect(trouble.hints == ["Copy BRIDGE_API_KEY from the Bridge's .env into Settings"])
        trouble.record(nil, now: t0)
        #expect(trouble.hints.isEmpty && trouble.failuresInARow == 0 && trouble.lastError != nil)  // the last error stays for Debug
    }
}

@Suite struct FeedbackAndExportTests {
    @Test func feedbackNeedsWhatSheSaidAndFitsTheBridgesLimit() {
        #expect(FeedbackForm.request(said: "  \n", shouldSay: "x") == nil)
        let request = FeedbackForm.request(said: " " + String(repeating: "a", count: 2_500), shouldSay: " better ", sessionId: "s")
        #expect(request?.said.count == 2_000 && request?.shouldSay == "better" && request?.sessionId == "s")
        #expect(FeedbackForm.failure(.unreachable("x")) == "Not sent - Bridge offline - Check Mac is on")
    }

    @Test func exportIsOfferedOnlyWhenTheBridgeSaysItHasIt() throws {
        let old = try JSONDecoder().decode(DebugInfo.self, from: try fixture("debug.json"))
        #expect(old.capabilities == [])  // today's Bridge: no GET /export
        #expect(!ExportData.isAvailable(old) && !ExportData.isAvailable(nil))
        var with = old
        with.capabilities = ["export"]
        #expect(ExportData.isAvailable(with))
        with.capabilities = nil  // a Bridge from before phone-wiring
        #expect(!ExportData.isAvailable(with))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        #expect(ExportData.filename(contentType: "application/zip", now: t0, calendar: utc) == "amika-export-2027-01-15.zip")
        #expect(ExportData.filename(contentType: "application/json", now: t0, calendar: utc).hasSuffix(".json"))
    }
}

@Suite struct CameraLogicTests {
    @Test func deniedIsTheMatrixRowWithOpenSettings() {
        #expect(CameraPermission.denied.row == .init(text: "Camera denied - Open Settings", button: "Open Settings", isProblem: true))
        #expect(CameraPermission.allowed.row.button == nil && !CameraPermission.allowed.row.isProblem)
        #expect(CameraPermission.restricted.row.isProblem && CameraPermission.restricted.row.button == nil)
        #expect(!CameraPermission.notAsked.row.isProblem)
    }

    @Test func aPhotoIsShrunkUntilItFitsThreeHundredKilobytes() {
        var tried: [PhotoBudget.Step] = []
        let first = PhotoBudget.fit { step in
            tried.append(step)
            return Data(count: 200_000)
        }
        #expect(first?.count == 200_000 && tried == [PhotoBudget.Step(longestSide: 1_024, quality: 0.7)])  // the spec's size, once
        let third = PhotoBudget.fit { Data(count: $0.longestSide == 1_024 ? 400_000 : 250_000) }
        #expect(third?.count == 250_000)
        // Nothing fits the target: the smallest goes, since the Bridge takes up to 1 MB.
        #expect(PhotoBudget.fit { Data(count: 300_001 + $0.longestSide) }?.count == 300_001 + 512)
        #expect(PhotoBudget.fit { _ in Data(count: 1_000_001) } == nil)
        #expect(PhotoBudget.fit { _ in nil } == nil)
        #expect(PhotoBudget.steps.allSatisfy { $0.longestSide <= 1_024 })
    }

    @Test func captureSizeIsTheSmallestThatStillCoversTheSpecsSize() {
        let sizes = [(width: 4_032, height: 3_024), (width: 640, height: 480), (width: 1_920, height: 1_440), (width: 8_064, height: 6_048)]
        #expect(PhotoBudget.captureSize(supported: sizes)?.width == 1_920)
        #expect(PhotoBudget.captureSize(supported: [(width: 640, height: 480), (width: 320, height: 240)])?.width == 640)
        #expect(PhotoBudget.captureSize(supported: []) == nil)
    }

    @Test func theCameraLogKeepsFiftyEntriesForSevenDays() throws {
        var log = CameraLog(taken: [t0.addingTimeInterval(-8 * day), t0.addingTimeInterval(-day)], now: t0)
        #expect(log.taken.count == 1)
        for minute in 1...60 { log.record(now: t0.addingTimeInterval(TimeInterval(minute * 60))) }
        #expect(log.taken.count == 50 && log.taken.first == t0.addingTimeInterval(3_600))
        let data = try JSONEncoder().encode(log)
        #expect(CameraLog.decode(data, now: t0.addingTimeInterval(3_600)) == log)
        #expect(CameraLog.decode(data, now: t0.addingTimeInterval(9 * day)).taken.isEmpty)
        #expect(CameraLog.decode(nil, now: t0).taken.isEmpty)
        #expect(log.lines { _ in "3:04 PM" }.first == "Photo taken at 3:04 PM, deleted after analysis")
    }
}

@Suite struct PhoneTalkTests {
    @Test func tapToTalkThenSheThinksAndSpeaks() {
        var talk = PhoneTalk()
        #expect(talk.buttonTitle == "Talk" && talk.problem == nil && talk.canTap)
        #expect(talk.tap() == .startRecording)
        #expect(talk.buttonTitle == "Listening... Tap to cancel")
        talk.recorded(heard: true)
        #expect(talk.state == .thinking && !talk.canTap && talk.tap() == nil)  // no second turn while she thinks
        talk.replyArrived(spoken: true)
        #expect(talk.state == .speaking && talk.tap() == nil)
        talk.finishedSpeaking()
        #expect(talk.state == .idle && talk.canTap)
    }

    @Test func aTapWhileListeningCancelsAndFailuresAreSaidInWords() {
        var talk = PhoneTalk()
        _ = talk.tap()
        #expect(talk.tap() == .cancelRecording && talk.state == .idle)
        talk.recorded(heard: true)  // a late callback after the cancel changes nothing
        #expect(talk.state == .idle)
        _ = talk.tap()
        talk.recorded(heard: false)
        #expect(talk.problem == "I didn't catch that - try again" && talk.buttonTitle == "Talk")
        #expect(talk.tap() == .startRecording)
        talk.micFailed(denied: true)
        #expect(talk.problem == "Mic denied - allow it in iPhone Settings")
        talk.micFailed(denied: false)
        #expect(talk.problem == "The microphone is busy - try again")
    }

    @Test("app-pro: a miss does not stay on screen for good; a denied microphone stays until they act")
    func aProblemLineGoesAway() {
        var talk = PhoneTalk()
        _ = talk.tap()
        talk.recorded(heard: false)
        #expect(talk.problemFades)
        talk.problemShown()
        #expect(talk.problem == nil && talk.state == .idle && talk.buttonTitle == "Talk")
        talk.micFailed(denied: false)
        #expect(talk.problemFades)
        talk.movedOn()
        #expect(talk.problem == nil)
        talk.micFailed(denied: true)
        #expect(!talk.problemFades)
        talk.problemShown()
        #expect(talk.problem == "Mic denied - allow it in iPhone Settings", "a denied microphone is a state: it stays")
        talk.movedOn()
        #expect(talk.problem == nil)
        _ = talk.tap()  // listening: neither call ends a turn in flight
        talk.problemShown(); talk.movedOn()
        #expect(talk.state == .listening)
        #expect(PhoneTalk.problemStays >= 5, "long enough to read at any text size")
        talk.replyArrived(spoken: false)  // voice off or quiet hours: text only
        #expect(talk.state == .idle)
    }
}

@Suite struct UITestBridgeTests {
    private func client(_ options: UITestBridge.Options = []) throws -> (BridgeClient, UITestBridge) {
        let bridge = UITestBridge(options: options, now: { t0 })
        return (try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "ui-test", transport: bridge), bridge)
    }

    @Test func isOnlyMadeWhenTheLaunchArgumentAsks() {
        #expect(UITestBridge.fromLaunchArguments(["-AmikaUITest"]) == nil)
        #expect(UITestBridge.fromLaunchArguments(["-AmikaUITestBridge", "-AmikaUITestExport"]) != nil)
    }

    @Test func everyAnswerDecodesThroughTheRealClient() async throws {
        let (client, bridge) = try client()
        #expect(try await client.health().openamika == "up")
        guard case .fresh(let digest, _) = try await client.digest(device: .phone) else { Issue.record("no digest"); return }
        #expect(digest.items.count == 2 && digest.moreCount == 98)
        #expect(DigestText.badges(digest.items[0]).map(\.label) == ["Attachment"])
        #expect(DigestText.badges(digest.items[1]).map(\.label) == ["Invite"])
        #expect(try await client.mailSources().sources.map(\.accountEmail) == ["me@example.com", "me@example.com"])
        #expect(try await client.chatHistory().turns.count == 2)
        let debug = try await client.debugInfo()
        #expect(debug.version == "0.1.0" && !ExportData.isAvailable(debug))
        #expect(try await client.sendFeedback(FeedbackRequest(said: "x", shouldSay: "y")).received)
        #expect(bridge.feedbackReceived == 1)
        await #expect(throws: BridgeError.badStatus(404)) { try await client.exportData() }
    }

    @Test func threadActionsTakeTheThreadOutOfTheDigest() async throws {
        let (client, _) = try client()
        #expect(try await client.markDone(DoneRequest(threadId: "ui-g-1", source: .gmail)).applied)
        guard case .fresh(let after, _) = try await client.digest(device: .phone) else { Issue.record("no digest"); return }
        #expect(after.items.map(\.id) == ["ui-o-1"])
        #expect(try await client.mute(MuteRequest(senderEmail: "lee@example.org")).success)
        guard case .fresh(let empty, _) = try await client.digest(device: .phone) else { Issue.record("no digest"); return }
        #expect(empty.items.isEmpty)
    }

    @Test func aReplyCanFailOnceAndExpiredGmailAsksForReconnect() async throws {
        let (client, _) = try client(.replyFailsOnce)
        let ask = ReplyRequest(threadId: "ui-g-1", source: .gmail, text: "Yes", confirmed: true)
        #expect(ReplyOutcome.of(try await client.reply(ask), source: .gmail).offerRetry)
        #expect(try await client.reply(ask).success)

        let (expired, _) = try self.client(.gmailDisconnected)
        guard case .fresh(let digest, _) = try await expired.digest(device: .phone) else { Issue.record("no digest"); return }
        #expect(MailReconnect.disconnected(digest: digest, sources: nil) == [.gmail])
        #expect(digest.items.map(\.source) == [.outlook])
        #expect(ReplyOutcome.of(try await expired.reply(ask), source: .gmail).reconnect == .gmail)
        #expect(MailAccountRow.rows(try await expired.mailSources())[0].needsReconnect)
    }

    @Test func exportAndClockDriftScenarios() async throws {
        let (client, _) = try client([.export, .clockAhead])
        #expect(ExportData.isAvailable(try await client.debugInfo()))
        let export = try await client.exportData(now: t0)
        #expect(export.contentType == "application/json" && export.filename.hasSuffix(".json") && !export.data.isEmpty)
        #expect(ClockDrift.warning(serverTime: try await client.health().serverTime, now: t0)
            == "Mac clock is off by 12 min - Fix Mac clock for correct hourly")
    }
}

@Suite struct PhoneWiringLineTests {
    @Test func linesAroundTheRules() {
        #expect(ReplyOutcome.sentLine(to: "Sarah Lee") == "Reply sent to Sarah Lee")
        #expect(MailReconnect.checked(.gmail, connected: true) == "Gmail is connected again")
        #expect(MailReconnect.checked(.outlook, connected: false).hasPrefix("Outlook is still disconnected"))
        #expect(DebugReport.note.contains("No messages"))
        #expect(HomeText.chatEmptyMessage.contains("Talk"))
        #expect(MessageSource.gmail.id == "gmail")
    }
}

/// Review of e6503ba (docs/reviews/v15-phone-wiring.md): B2 and the clock-drift doubling.
@Suite struct ChatMergeReviewTests {
    @Test func aLiteLineKeepsItsLabelWhenTheBridgeHoldsTheSameWords() {
        // A Lite turn while the PC slept; the PC woke, the turns were uploaded, and the history comes back without a mode.
        let local = [line("are you there", ago: 120, lite: true), line("I'm here", amika: true, ago: 118, lite: true)]
        let history = ChatHistory(turns: [turn(1, .user, "are you there", ago: 120), turn(2, .amika, "I'm here", ago: 118)])
        let merged = ChatCache.merged(local: local, history: history, now: t0)
        #expect(merged.map(\.text) == ["are you there", "I'm here"])
        #expect(merged.map(\.lite) == [true, true])
        // A full turn stays unlabelled.
        let full = ChatCache.merged(local: [line("hi", ago: 60)], history: ChatHistory(turns: [turn(1, .user, "hi", ago: 60)]), now: t0)
        #expect(full.map(\.lite) == [false])
    }

    @Test func aPCClockSixMinutesOffDoesNotDoubleTheTurns() {
        let local = [line("hi", ago: 600), line("hello", amika: true, ago: 598)]
        let history = ChatHistory(turns: [turn(1, .user, "hi", ago: 240), turn(2, .amika, "hello", ago: 238)])
        #expect(ChatCache.merged(local: local, history: history, now: t0).map(\.text) == ["hi", "hello"])
    }

    @Test func oneHistoryTurnStandsForOneLocalLineOnly() {
        // "ok" said twice on the iPhone, stored once by the Bridge: the second one is still only here.
        let local = [line("ok", ago: 300), line("ok", ago: 100)]
        let history = ChatHistory(turns: [turn(1, .user, "ok", ago: 300)])
        #expect(ChatCache.merged(local: local, history: history, now: t0).map(\.text) == ["ok", "ok"])
    }

    @Test func disconnectAndUnmuteSayWhatTheBridgeDid() {
        #expect(MailDisconnect.done(.gmail, response: DigestActionResponse(success: true, applied: false))
            == "Nothing to disconnect: the Bridge holds no Gmail sign-in.")
        #expect(MutedSenders.unmuteTitle("sam@example.com") == "Unmute sam@example.com")
        #expect(MutedSenders.unmuted("sam@example.com", response: DigestActionResponse(success: true)) == "Unmuted sam@example.com")
        #expect(MutedSenders.unmuted("sam@example.com", response: DigestActionResponse(success: false, error: "bad")) == "Not unmuted: bad")
    }
}

@Suite struct ReplySuggestionTests {
    private func item(known: Bool = true, urgency: Urgency = .needsReply, suggestion: String? = "On it.") -> DigestItem {
        DigestItem(id: "g1", senderName: "Sam", senderEmail: "sam@example.com", subject: "Hi", snippet: "text", urgency: urgency,
                   urgencyReason: "", suggestedReply: suggestion, receivedAt: "2026-12-02T10:00:00Z", source: .gmail, senderKnown: known)
    }

    @Test func aKnownSenderGetsTheChip() {
        #expect(ReplySuggestion.shown(for: item()) == "On it.")
    }

    @Test func aStrangerNeverGetsOneEvenIfTheItemCarriesIt() {
        #expect(ReplySuggestion.shown(for: item(known: false)) == nil)
    }

    @Test func aSuspiciousMessageNeverGetsOne() {
        #expect(ReplySuggestion.shown(for: item(urgency: .suspicious)) == nil)
    }

    @Test func noneOrBlankShowsNoChip() {
        #expect(ReplySuggestion.shown(for: item(suggestion: nil)) == nil)
        #expect(ReplySuggestion.shown(for: item(suggestion: "  ")) == nil)
    }
}

@Suite("Demo Mode replies (ci-guards)")
struct DemoReplyTests {
    @Test func aReplyToADemoThreadIsNeverSentAndSaysSo() throws {
        let digest = DemoMode.digest(now: t0, timeZone: TimeZone(identifier: "UTC")!)
        for item in digest.items {
            let outcome = try #require(ReplyOutcome.demo(item))
            #expect(!outcome.sent && outcome.message == DemoMode.replyNotSent && outcome.keepDraft && !outcome.offerRetry)
        }
    }

    @Test func aRealThreadGoesToTheBridge() {
        let item = DigestItem(id: "thread-1", senderName: "A", senderEmail: "a@example.com", subject: "s", snippet: "x",
                              urgency: .needsReply, urgencyReason: "", suggestedReply: nil, receivedAt: "", source: .gmail)
        #expect(ReplyOutcome.demo(item) == nil)
    }
}
