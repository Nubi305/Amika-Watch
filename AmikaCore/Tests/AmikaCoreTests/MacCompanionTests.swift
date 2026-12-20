import Foundation
import Testing
@testable import AmikaCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Amika on the Mac (docs/briefs/mac-app.md): the rules the AmikaMac target follows.

private var utc: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}

private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func approval(_ id: String, _ title: String = "Send the report to Sam") -> Approval {
    try! JSONDecoder().decode(Approval.self, from: Data("""
    {"id":"\(id)","source":"openamika_call","title":"\(title)","detail":"","risk":"low","created_at":"2026-12-02T10:00:00+00:00"}
    """.utf8))
}

private func digest(needing ids: [String], waiting: [String] = []) -> DigestResponse {
    func item(_ id: String, _ urgency: String) -> String {
        """
        {"id":"\(id)","sender_name":"Sam Secret","sender_email":"sam@example.com","subject":"Secret subject","snippet":"Secret body",
         "urgency":"\(urgency)","urgency_reason":"","received_at":"2026-12-02T09:00:00+00:00","source":"gmail"}
        """
    }
    let items = ids.map { item($0, "NEEDS_REPLY") } + waiting.map { item($0, "WAITING") }
    return try! JSONDecoder().decode(DigestResponse.self, from: Data("""
    {"digest_id":"d1","timestamp":"2026-12-02T10:00:00+00:00","needs_reply_count":\(ids.count),"waiting_count":\(waiting.count),
     "items":[\(items.joined(separator: ","))],"summary":"You have \(ids.count) that need you."}
    """.utf8))
}

@Suite struct DeskLayoutTests {
    let main = DeskRect(x: 0, y: 80, width: 1440, height: 795)  // the visible area above the Dock
    let second = DeskRect(x: 1440, y: 0, width: 1920, height: 1080)

    @Test func startsInTheBottomRightCornerOfTheMainScreen() {
        let frame = DeskLayout.restore(saved: nil, areas: [main, second])
        #expect(frame == DeskRect(x: 1440 - 240 - 24, y: 80 + 24, width: 240, height: 300))
        #expect(DeskLayout.nearestCorner(of: frame, in: main) == .bottomRight)
    }

    @Test func everyCornerStaysInsideTheVisibleArea() {
        for corner in DeskCorner.allCases {
            let f = DeskLayout.inCorner(corner, width: 240, height: 300, of: main)
            #expect(f.x >= main.x && f.x + f.width <= main.x + main.width)
            #expect(f.y >= main.y && f.y + f.height <= main.y + main.height)
            #expect(DeskLayout.nearestCorner(of: f, in: main) == corner)
        }
    }

    @Test func rememberedPlaceIsKeptWhileItIsOnAScreen() {
        let saved = DeskRect(x: 2000, y: 300, width: 320, height: 400)
        #expect(DeskLayout.restore(saved: saved, areas: [main, second]) == saved)
    }

    @Test func aFrameHalfOffItsScreenIsMovedFullyInside() {
        let saved = DeskRect(x: 1300, y: 20, width: 320, height: 400)  // mostly on main, hanging over its right and bottom
        let f = DeskLayout.restore(saved: saved, areas: [main])
        #expect(f == DeskRect(x: 1440 - 320, y: 80, width: 320, height: 400))
    }

    @Test func whenHerScreenIsUnpluggedSheGoesBackToTheMainCornerAtTheChosenSize() {
        let saved = DeskRect(x: 2500, y: 300, width: 320, height: 400)
        let f = DeskLayout.restore(saved: saved, areas: [main])
        #expect(f == DeskRect(x: 1440 - 320 - 24, y: 80 + 24, width: 320, height: 400))
    }

    @Test func sizesAreKeptSensible() {
        let tiny = DeskLayout.restore(saved: DeskRect(x: 100, y: 100, width: 5, height: 5), areas: [main])
        #expect(tiny.width == DeskLayout.minSide && tiny.height == DeskLayout.minSide)
        let huge = DeskLayout.restore(saved: DeskRect(x: 100, y: 100, width: 5000, height: 5000), areas: [main])
        #expect(huge.width == 900 && huge.height == 795)
        let broken = DeskLayout.restore(saved: DeskRect(x: .nan, y: 0, width: 200, height: 200), areas: [main])
        #expect(broken == DeskLayout.restore(saved: nil, areas: [main]))
        #expect(DeskLayout.restore(saved: nil, areas: []).width == 240)
    }

    @Test func aSavedFrameSurvivesJSON() throws {
        let saved = DeskRect(x: 12.5, y: 80, width: 200, height: 260)
        #expect(try JSONDecoder().decode(DeskRect.self, from: JSONEncoder().encode(saved)) == saved)
    }
}

@Suite struct MacHotkeyTests {
    @Test func theDefaultIsControlSpace() throws {
        let key = try MacHotkey.parse(MacHotkey.defaultName)
        #expect(key.name == "Control+Space" && key.keyCode == 49 && key.carbonModifiers == 4096)
        #expect(MacHotkey.fallbacks.first == MacHotkey.defaultName)
    }

    @Test func spellingsAreNormalised() throws {
        #expect(try MacHotkey.parse(" ctrl + space ").name == "Control+Space")
        #expect(try MacHotkey.parse("shift+CMD+k").name == "Shift+Command+K")
        #expect(try MacHotkey.parse("⌥+⌃+a").name == "Control+Option+A")
        #expect(try MacHotkey.parse("f9").name == "F9")
        #expect(try MacHotkey.parse("option+option+1").name == "Option+1")
    }

    @Test func carbonNumbersMatchTheSystemHeaders() throws {
        let all = try MacHotkey.parse("Control+Option+Shift+Command+A")
        #expect(all.keyCode == 0 && all.carbonModifiers == 4096 + 2048 + 512 + 256)
        #expect(try MacHotkey.parse("F9").keyCode == 101)
        #expect(try MacHotkey.parse("Command+0").keyCode == 29)
        #expect(try MacHotkey.parse("F9").carbonModifiers == 0)
        // No two keys share a code.
        #expect(Set(MacHotkey.keyCodes.values).count == MacHotkey.keyCodes.count)
    }

    @Test func aKeyThatWouldSwallowTypingIsRefusedInPlainWords() {
        func message(_ text: String) -> String {
            do { _ = try MacHotkey.parse(text); return "" } catch { return error.userMessage }
        }
        #expect(message("A").contains("single key"))
        #expect(message("Space").contains("single key"))
        #expect(message("Shift+A").contains("Shift alone"))
        #expect(message("Control+").contains("empty part"))
        #expect(message("Control").contains("needs a key"))
        #expect(message("Control+A+B").contains("only one key"))
        #expect(message("Control+Enter").contains("not a key"))
        #expect(message("F21").contains("not a key"))
        #expect(message("Control+é").contains("not a key"))
    }

    @Test func aTakenHotkeyFallsBackAndSaysSo() {
        var tried: [String] = []
        let chosen = MacHotkey.choose(wanted: "Control+Space") { key in
            tried.append(key.name)
            return key.name == "Control+Shift+Space"
        }
        #expect(tried == ["Control+Space", "Control+Option+Space", "Control+Shift+Space"])
        #expect(chosen.active?.name == "Control+Shift+Space" && chosen.wantedButUnavailable == "Control+Space")
        #expect(chosen.message == "Control+Space could not be used, so hold Control+Shift+Space to talk to Amika. You can change it in Settings.")
    }

    @Test func theWantedHotkeyIsUsedWhenFree() {
        let chosen = MacHotkey.choose(wanted: "cmd+shift+k") { _ in true }
        #expect(chosen.active?.name == "Shift+Command+K" && chosen.wantedButUnavailable == nil)
        #expect(chosen.message == "Hold Shift+Command+K to talk to Amika.")
    }

    @Test func nothingFreeLeavesTheButton() {
        let chosen = MacHotkey.choose(wanted: "nonsense") { _ in false }
        #expect(chosen.active == nil && chosen.wantedButUnavailable == "nonsense")
        #expect(chosen.message.contains("the Talk button still works"))
        #expect(MacHotkey.choose(wanted: "") { _ in false }.message == "No hotkey is set. The Talk button still works.")
    }
}

@Suite struct MacHourlyTests {
    @Test func theWatchSpeaksTheHourSoTheMacOnlyShowsIt() {
        // Default settings: the Watch speaks. Even with the Mac's own switch on, the Mac stays silent.
        for macSwitch in [false, true] {
            let action = MacHourly.decide(at: at(2, 15), calendar: utc, settings: AmikaSettings(), mute: nil, quietUntil: nil,
                                          speakOnThisMac: macSwitch)
            #expect(action == MacHourlyAction(show: true, speak: false, reason: "the Watch speaks the hour"))
        }
    }

    @Test func theMacSpeaksOnlyWhenTheWatchWillNotAndItsOwnSwitchIsOn() {
        var voiceOff = AmikaSettings()
        voiceOff.voice = false
        var hapticsOnly = AmikaSettings()
        hapticsOnly.hapticsOnly = true
        for settings in [voiceOff, hapticsOnly] {
            #expect(MacHourly.decide(at: at(2, 15), calendar: utc, settings: settings, mute: nil, quietUntil: nil,
                                     speakOnThisMac: true) == MacHourlyAction(show: true, speak: true, reason: ""))
            #expect(MacHourly.decide(at: at(2, 15), calendar: utc, settings: settings, mute: nil, quietUntil: nil,
                                     speakOnThisMac: false).speak == false)
        }
    }

    /// The rule itself: for every combination of the settings both devices read, never both speak.
    @Test func neverBothDevicesSpeakTheSameHour() {
        for voice in [true, false] {
            for hapticsOnly in [true, false] {
                for macSwitch in [true, false] {
                    for hour in [3, 15] {
                        var settings = AmikaSettings()
                        settings.voice = voice
                        settings.hapticsOnly = hapticsOnly
                        let watch = HourlyPolicy.decide(at: at(2, hour), calendar: utc, settings: settings, mute: nil,
                                                        conditions: DeviceConditions(), needsReply: 1)
                        let mac = MacHourly.decide(at: at(2, hour), calendar: utc, settings: settings, mute: nil,
                                                   quietUntil: nil, speakOnThisMac: macSwitch)
                        #expect(!(watch.speak && mac.speak), "voice \(voice) hapticsOnly \(hapticsOnly) mac \(macSwitch) hour \(hour)")
                    }
                }
            }
        }
    }

    @Test func quietTimesSilenceTheMacEntirely() {
        var settings = AmikaSettings()
        settings.voice = false
        func decide(_ date: Date, mute: HourlyMute? = nil, quietUntil: Date? = nil, _ s: AmikaSettings? = nil) -> MacHourlyAction {
            MacHourly.decide(at: date, calendar: utc, settings: s ?? settings, mute: mute, quietUntil: quietUntil, speakOnThisMac: true)
        }
        #expect(decide(at(2, 3)) == MacHourlyAction(show: false, speak: false, reason: "quiet hours"))
        #expect(decide(at(2, 15), quietUntil: at(3, 7)).reason == "quiet until tomorrow")
        #expect(decide(at(3, 8), quietUntil: at(3, 7)).speak)
        #expect(decide(at(2, 15), mute: HourlyMute(snoozedUntil: at(2, 16), updatedAt: at(2, 14))).reason == "snoozed or muted today")
        var off = settings
        off.hourlyTimeVoice = false
        off.hourlyDigest = false
        #expect(decide(at(2, 15), off).reason == "hourly off")
    }

    @Test func theHourIsAnnouncedOnlyInItsFirstMinutes() {
        #expect(MacHourly.hourKey(at: at(2, 15, 0), calendar: utc) == "2026-12-02T15")
        #expect(MacHourly.hourKey(at: at(2, 15, 4), calendar: utc) == "2026-12-02T15")
        #expect(MacHourly.hourKey(at: at(2, 15, 5), calendar: utc) == nil)
        #expect(MacHourly.hourKey(at: at(2, 15, 59), calendar: utc) == nil)
    }

    @Test func herLineIsTheWatchsLine() {
        var settings = AmikaSettings()
        #expect(MacHourly.line(at: at(2, 15), calendar: utc, clock: .twelve, settings: settings, digestSummary: "You have 2 that need you.")
            == TimeText.hourlyAnnouncement(at: at(2, 15), calendar: utc, clock: .twelve, includeTime: true,
                                           digestSummary: "You have 2 that need you."))
        settings.hourlyDigest = false
        #expect(!MacHourly.line(at: at(2, 15), calendar: utc, clock: .twelve, settings: settings, digestSummary: "You have 2.").contains("You have"))
    }
}

@Suite struct MacQuietTests {
    @Test func untilTomorrowMeansTheNextMorningAtTheEndOfQuietHours() {
        #expect(MacQuiet.untilTomorrow(from: at(2, 15), calendar: utc, quietHours: QuietHours()) == at(3, 7))
        #expect(MacQuiet.untilTomorrow(from: at(2, 23, 30), calendar: utc, quietHours: QuietHours()) == at(3, 7))
        let late = QuietHours(enabled: true, start: ClockTime(hour: 22, minute: 0), end: ClockTime(hour: 8, minute: 30))
        #expect(MacQuiet.untilTomorrow(from: at(2, 15), calendar: utc, quietHours: late) == at(3, 8, 30))
    }

    @Test func afterMidnightTomorrowIsTheMorningAboutToCome() {
        #expect(MacQuiet.untilTomorrow(from: at(3, 1), calendar: utc, quietHours: QuietHours()) == at(3, 7))
        #expect(MacQuiet.untilTomorrow(from: at(3, 5), calendar: utc, quietHours: QuietHours()) == at(4, 7))
        // Quiet hours that end before 04:00: never a time already past.
        let early = QuietHours(enabled: true, start: ClockTime(hour: 20, minute: 0), end: ClockTime(hour: 2, minute: 0))
        #expect(MacQuiet.untilTomorrow(from: at(3, 3), calendar: utc, quietHours: early) == at(4, 2))
    }

    @Test func itEnds() {
        #expect(MacQuiet.isActive(until: at(3, 7), now: at(2, 20)))
        #expect(!MacQuiet.isActive(until: at(3, 7), now: at(3, 7)))
        #expect(!MacQuiet.isActive(until: nil, now: at(2, 20)))
    }
}

@Suite struct MacNoticePlannerTests {
    /// `visible`: the full window shows. `desk`: only the desk window shows (her face and line, no lists).
    private func snap(_ now: Date, visible: Bool = false, desk: Bool = false, quietUntil: Date? = nil,
                      approvals: [Approval] = [], digest: DigestResponse? = nil, hourly: String? = nil) -> MacNoticePlanner.Snapshot {
        MacNoticePlanner.Snapshot(now: now, calendar: utc, windowVisible: visible || desk, fullWindowVisible: visible,
                                  quietUntil: quietUntil, settings: AmikaSettings(), approvals: approvals, digest: digest,
                                  hourlyLine: hourly)
    }

    /// Review B4: on the desk (the default) with the full window closed, approvals and mail are still announced,
    /// because the desk window shows neither. Her hourly line is on the desk, so that one is not repeated.
    @Test func theDeskWindowAloneDoesNotHideApprovalsOrMail() {
        var planner = MacNoticePlanner()
        let notices = planner.plan(snap(at(2, 15, 0), desk: true, approvals: [approval("a1")], digest: digest(needing: ["m1"]),
                                        hourly: "It's 3 PM."))
        #expect(notices.map(\.kind) == [.approval, .needsReply])
        #expect(planner.plan(snap(at(2, 15, 1), desk: true, approvals: [approval("a1")], digest: digest(needing: ["m1"]))).isEmpty)
        // The full window marks them seen without a notification.
        var full = MacNoticePlanner()
        #expect(full.plan(snap(at(2, 10, 10), visible: true, approvals: [approval("a1")], digest: digest(needing: ["m1"]))).isEmpty)
        #expect(full.plan(snap(at(2, 10, 11), desk: true, approvals: [approval("a1")], digest: digest(needing: ["m1"]))).isEmpty)
    }

    @Test func anApprovalIsAnnouncedOnceWhileNoWindowShows() {
        var planner = MacNoticePlanner()
        let first = planner.plan(snap(at(2, 10, 10), approvals: [approval("a1")]))
        #expect(first == [MacNotice(kind: .approval, title: "Amika needs your Yes", body: "Send the report to Sam",
                                    route: .approvals, id: "approval-a1")])
        #expect(planner.plan(snap(at(2, 10, 11), approvals: [approval("a1")])).isEmpty)
        #expect(planner.plan(snap(at(2, 10, 12), approvals: [approval("a1"), approval("a2", "")])).map(\.body)
            == ["She is waiting for you to approve or deny something."])
    }

    @Test func whatTheWindowAlreadyShowedIsNotAnnouncedLater() {
        var planner = MacNoticePlanner()
        #expect(planner.plan(snap(at(2, 10, 10), visible: true, approvals: [approval("a1")], digest: digest(needing: ["m1"]))).isEmpty)
        #expect(planner.plan(snap(at(2, 10, 11), approvals: [approval("a1")], digest: digest(needing: ["m1"]))).isEmpty)
    }

    @Test func approvalsComeThroughQuietHoursButNotQuietUntilTomorrow() {
        var planner = MacNoticePlanner()
        #expect(planner.plan(snap(at(2, 3, 10), approvals: [approval("a1")])).count == 1)  // 03:10, quiet hours
        var hushed = MacNoticePlanner()
        #expect(hushed.plan(snap(at(2, 22), quietUntil: at(3, 7), approvals: [approval("a1")])).isEmpty)
        // When the quiet ends, the approval that is still waiting is announced.
        #expect(hushed.plan(snap(at(3, 7, 10), quietUntil: at(3, 7), approvals: [approval("a1")])).count == 1)
    }

    @Test func anApprovalThatCameBackIsAnnouncedAgain() {
        var planner = MacNoticePlanner()
        _ = planner.plan(snap(at(2, 10, 10), approvals: [approval("a1")]))
        _ = planner.plan(snap(at(2, 10, 11), approvals: []))
        #expect(planner.plan(snap(at(2, 10, 12), approvals: [approval("a1")])).count == 1)
    }

    @Test func mailIsACountNeverWhoOrWhat() {
        var planner = MacNoticePlanner()
        let notices = planner.plan(snap(at(2, 10, 10), digest: digest(needing: ["m1", "m2"], waiting: ["w1"])))
        #expect(notices == [MacNotice(kind: .needsReply, title: "2 messages need your reply",
                                      body: "Open Amika to read and answer. Nothing is sent without your Yes.",
                                      route: .digest, id: "needs-reply")])
        let text = notices.map { $0.title + $0.body }.joined()
        #expect(!text.contains("Sam") && !text.contains("Secret") && !text.contains("example.com"))
        // The same mail is not announced twice; a new one is, with the new total.
        #expect(planner.plan(snap(at(2, 10, 11), digest: digest(needing: ["m1", "m2"]))).isEmpty)
        #expect(planner.plan(snap(at(2, 10, 12), digest: digest(needing: ["m1", "m2", "m3"]))).first?.title == "3 messages need your reply")
        #expect(planner.plan(snap(at(2, 10, 13), digest: digest(needing: ["m3"]))).isEmpty)
        var single = MacNoticePlanner()
        #expect(single.plan(snap(at(2, 10, 10), digest: digest(needing: ["m1"]))).first?.title == "1 message needs your reply")
    }

    @Test func mailWaitsForTheMorning() {
        var planner = MacNoticePlanner()
        #expect(planner.plan(snap(at(2, 3, 10), digest: digest(needing: ["m1"]))).isEmpty)  // quiet hours
        #expect(planner.plan(snap(at(2, 7, 10), digest: digest(needing: ["m1"]))).count == 1)
        var hushed = MacNoticePlanner()
        #expect(hushed.plan(snap(at(2, 15), quietUntil: at(3, 7), digest: digest(needing: ["m1"]))).isEmpty)
        #expect(hushed.plan(snap(at(3, 7, 10), quietUntil: at(3, 7), digest: digest(needing: ["m1"]))).count == 1)
    }

    @Test func theHourlyLineShowsOncePerHourWhenSheIsHidden() {
        var planner = MacNoticePlanner()
        let line = "It's 3 PM. You have 2 that need you."
        #expect(planner.plan(snap(at(2, 15, 0), hourly: line)) == [MacNotice(kind: .hourly, title: "Amika", body: line, route: .home, id: "hourly")])
        #expect(planner.plan(snap(at(2, 15, 1), hourly: line)).isEmpty)
        #expect(planner.plan(snap(at(2, 15, 30), hourly: line)).isEmpty)
        #expect(planner.plan(snap(at(2, 16, 2), hourly: line)).count == 1)
    }

    @Test func noHourlyNotificationWhenAWindowShowsItOrTheMacIsQuiet() {
        var visible = MacNoticePlanner()
        #expect(visible.plan(snap(at(2, 15, 0), visible: true, hourly: "It's 3 PM.")).isEmpty)
        #expect(visible.plan(snap(at(2, 15, 1), hourly: "It's 3 PM.")).isEmpty)  // the hour was already shown
        var hushed = MacNoticePlanner()
        #expect(hushed.plan(snap(at(2, 15, 0), quietUntil: at(3, 7), hourly: "It's 3 PM.")).isEmpty)
        var none = MacNoticePlanner()
        #expect(none.plan(snap(at(2, 15, 0), hourly: nil)).isEmpty)
        #expect(none.plan(snap(at(2, 15, 20), hourly: "It's 3 PM.")).isEmpty)  // woke at :20: the hour is past
    }

    @Test func textIsOneCleanShortLine() {
        #expect(MacNoticePlanner.clean("  Send\nthe\t report \u{202E}now\u{0007} ", max: 60) == "Send the report now")
        let long = String(repeating: "word ", count: 80)
        let cut = MacNoticePlanner.clean(long, max: MacNoticePlanner.bodyMax)
        #expect(cut.count <= MacNoticePlanner.bodyMax && cut.hasSuffix("…") && !cut.hasSuffix(" …"))
        var planner = MacNoticePlanner()
        let notice = planner.plan(snap(at(2, 10, 10), approvals: [approval("a1", long)]))
        #expect((notice.first?.body.count ?? 999) <= MacNoticePlanner.bodyMax)
    }

    @Test func deleteAllForgetsWhatWasAnnounced() {
        var planner = MacNoticePlanner()
        _ = planner.plan(snap(at(2, 10, 10), approvals: [approval("a1")], digest: digest(needing: ["m1"])))
        planner.forget()
        #expect(planner == MacNoticePlanner())
    }
}

@Suite struct MacPairingTests {
    private let token = "AAAAAAAAAAAAAAAAAAAAAA"
    private let bridge = URL(string: "http://127.0.0.1:8000")!

    /// Answers by path; remembers what was asked.
    final class PathTransport: HTTPTransport, @unchecked Sendable {
        private let lock = NSLock()
        private let routes: [String: HTTPResponse]
        private(set) var sent: [HTTPRequest] = []
        init(_ routes: [String: HTTPResponse]) { self.routes = routes }
        func send(_ request: HTTPRequest) async throws -> HTTPResponse {
            try lock.withLock {
                sent.append(request)
                guard let response = routes[request.url.path] else { throw URLError(.cannotConnectToHost) }
                return response
            }
        }
    }

    private func local(_ link: String) -> HTTPResponse {
        HTTPResponse(status: 200, body: Data(#"{"link":"\#(link)","expires_at":"2026-12-02T10:05:00+00:00"}"#.utf8))
    }

    @Test func pairsWithTheBridgeOnThisMacWithoutTypingAnything() async throws {
        // The link lists the LAN address first (for the iPhone); the Mac keeps to the address that answered.
        let link = "amika://pair?v=1&n=Studio&u=http%3A%2F%2F192.168.1.20%3A8000,http%3A%2F%2F127.0.0.1%3A8000&t=\(token)"
        let transport = PathTransport([
            "/pair/local": local(link),
            "/pair/verify": HTTPResponse(status: 200, body: Data(#"{"api_key":"k-123","bridge_name":"Studio","urls":[]}"#.utf8)),
        ])
        let result = try await MacPairing.pair(bridge: bridge, deviceName: "Rodny's Mac", transport: transport)
        #expect(result.apiKey == "k-123" && result.bridgeURL == bridge && result.bridgeName == "Studio")
        #expect(transport.sent.map(\.url.absoluteString) == ["http://127.0.0.1:8000/pair/local", "http://127.0.0.1:8000/pair/verify"])
        #expect(transport.sent[0].method == "GET" && transport.sent[1].method == "POST")
        let body = try #require(transport.sent[1].body)
        #expect(String(decoding: body, as: UTF8.self).contains(token))
        // A native request: nothing a browser would add, so the Bridge's browser guard lets it through.
        #expect(transport.sent.allSatisfy { $0.headers["Origin"] == nil && $0.headers["Sec-Fetch-Site"] == nil })
    }

    @Test func aBridgeThatIsNotRunningGivesTheOneLineFix() async {
        do {
            _ = try await MacPairing.pair(bridge: bridge, deviceName: "Mac", transport: PathTransport([:]))
            Issue.record("should fail")
        } catch {
            #expect(error == .bridgeNotRunning)
            #expect(error.userMessage == MacConnect.notRunning)
            #expect(error.userMessage.contains(".venv/bin/python main.py"))
        }
    }

    @Test func anOlderBridgeOrAnotherProgramIsNamedAsSuch() async {
        for response in [HTTPResponse(status: 404), HTTPResponse(status: 403, body: Data(#"{"error":"pair_only_on_this_pc"}"#.utf8)),
                         HTTPResponse(status: 200, body: Data("<html>".utf8))] {
            do {
                _ = try await MacPairing.pair(bridge: bridge, deviceName: "Mac", transport: PathTransport(["/pair/local": response]))
                Issue.record("should fail")
            } catch {
                #expect(error == .notABridge)
            }
        }
    }

    @Test func aUsedOrBlockedCodeIsExplained() async {
        let link = "amika://pair?v=1&n=Studio&u=http%3A%2F%2F127.0.0.1%3A8000&t=\(token)"
        for (status, expected) in [(401, MacPairing.Failure.pairing(.codeExpired)), (429, .pairing(.rateLimited))] {
            do {
                _ = try await MacPairing.pair(bridge: bridge, deviceName: "Mac",
                                              transport: PathTransport(["/pair/local": local(link), "/pair/verify": HTTPResponse(status: status)]))
                Issue.record("should fail")
            } catch {
                #expect(error == expected)
                #expect(!error.userMessage.isEmpty)
            }
        }
        do {
            _ = try await MacPairing.pair(bridge: bridge, deviceName: "Mac",
                                          transport: PathTransport(["/pair/local": local("amika://pair?v=9&n=x&u=http%3A%2F%2F127.0.0.1%3A8000&t=\(token)")]))
            Issue.record("should fail")
        } catch {
            #expect(error == .link(.tooNew(9)))
            #expect(error.userMessage.contains("Update Amika"))
        }
    }

    @Test func theBridgeAddressIsCheckedBeforeUse() {
        #expect(MacPairing.bridgeURL("")?.absoluteString == "http://127.0.0.1:8000")
        #expect(MacPairing.bridgeURL(" http://localhost:8123 ")?.absoluteString == "http://localhost:8123")
        #expect(MacPairing.bridgeURL("ftp://127.0.0.1") == nil)
        #expect(MacPairing.bridgeURL("http://user:pw@127.0.0.1:8000") == nil)
        #expect(MacPairing.bridgeURL("http://8.8.8.8:8000") == nil)  // plain HTTP to a public host: refused as on the iPhone
        #expect(MacPairing.bridgeURL("not a url") == nil)
        #expect(MacPairing.isThisMac(URL(string: "http://127.0.0.1:8000")!))
        #expect(MacPairing.isThisMac(URL(string: "http://LOCALHOST:8000")!))
        #expect(!MacPairing.isThisMac(URL(string: "http://192.168.1.20:8000")!))
    }
}

@Suite struct MacConnectTests {
    @Test func everyStateHasALineAndProblemsHaveAWayOut() {
        let states: [MacConnect.State] = [.notPaired, .connecting, .connected(openAmika: "up"), .connected(openAmika: "mock"),
                                          .connected(openAmika: "down"), .bridgeDown, .wrongKey, .blocked, .problem("Bridge error 500")]
        for state in states {
            let status = MacConnect.status(state)
            #expect(!status.line.isEmpty)
            if status.tone == .error { #expect(status.fix?.isEmpty == false) }
        }
        #expect(MacConnect.status(.bridgeDown).fix == MacConnect.notRunning)
        #expect(MacConnect.status(.connected(openAmika: "up")).tone == .success)
        #expect(MacConnect.status(.connected(openAmika: "down")).line == ErrorMatrix.row(.openAmikaDown).phoneText)
        #expect(MacConnect.status(.wrongKey).line == ErrorMatrix.row(.bridgeAuthFailed).phoneText)
    }

    @Test func bridgeErrorsMapToStates() {
        #expect(MacConnect.state(for: .unauthorized) == .wrongKey)
        #expect(MacConnect.state(for: .rateLimited) == .blocked)
        #expect(MacConnect.state(for: .unreachable("x")) == .bridgeDown)
        #expect(MacConnect.state(for: .badStatus(503)) == .connected(openAmika: "down"))
        #expect(MacConnect.state(for: .badStatus(500)) == .problem("Bridge error 500"))
    }

    @Test func afterWakeTheFirstFailuresStayUnsaid() {
        #expect(MacConnect.wakeRetryDelays.first == 0)
        #expect(MacConnect.wakeRetryDelays == MacConnect.wakeRetryDelays.sorted())
        #expect(MacConnect.staysQuiet(failedTries: 0, waking: true) && MacConnect.staysQuiet(failedTries: 4, waking: true))
        #expect(!MacConnect.staysQuiet(failedTries: 5, waking: true))
    }

    /// A Bridge that vanishes while connected is called offline at the second missed 30 s check, not after 2.5 minutes.
    @Test func aBridgeThatVanishesIsOfflineAfterTwoMissedChecks() {
        #expect(MacConnect.staysQuiet(failedTries: 1, waking: false))
        #expect(!MacConnect.staysQuiet(failedTries: 2, waking: false))
    }

    @Test func theChimeIsNeverPlayedAsHerHourlyLine() {
        #expect(MacHourly.playsClip(voice: "amika"))
        #expect(!MacHourly.playsClip(voice: "tone") && !MacHourly.playsClip(voice: ""))
    }

    @Test func deleteAllSaysWhyTheBridgeWasNotWiped() {
        #expect(MacDeleteAll.notPairedLine.contains("not paired"))
        #expect(MacDeleteAll.bridgeUnreachableLine.contains("could not be reached"))
        #expect(MacDeleteAll.notPairedLine != MacDeleteAll.bridgeUnreachableLine)
    }

    @Test func theMicrophoneIsAskedForInPlainWords() {
        #expect(MacConnect.micWhy.contains("only while you hold"))
        #expect(MacConnect.micDenied.contains("System Settings") && MacConnect.micDenied.contains("type instead"))
    }
}

@Suite struct MacTalkTests {
    @Test func talkingOverHerStopsHer() {
        #expect(MacTalk.onPress(.idle) == .startListening)
        #expect(MacTalk.onPress(.talking) == .stopHerThenListen)
        #expect(MacTalk.onPress(.listening) == .ignore)
    }

    @Test func heCanCutHerOffWhileSheIsStillThinking() {
        #expect(MacTalk.onPress(.thinking) == .stopHerThenListen)
        #expect(MacTalk.canStop(.thinking) && MacTalk.canStop(.talking))
        #expect(!MacTalk.canStop(.idle) && !MacTalk.canStop(.listening))
    }

    @Test func theCutPointIsWhatPlayedNotTheClock() {
        var clock = MacPlayedClock()
        #expect(clock.playedMs(current: nil) == 0)  // cut while she was thinking: he heard nothing
        clock.finished(pcmBytes: 48_000)  // 1 s at 24 kHz, 16-bit
        clock.finished(pcmBytes: 24_000)
        #expect(clock.finishedSeconds == 1.5)
        #expect(clock.playedMs(current: 0.25) == 1750)
        #expect(clock.playedMs(current: nil) == 1500 && clock.playedMs(current: -3) == 1500 && clock.playedMs(current: .nan) == 1500)
        #expect(clock.playedMs(current: 10_000) == 600_000)
        clock.reset()
        #expect(clock.playedMs(current: 0.4) == 400)
        #expect(MacPlayedClock.seconds(pcmBytes: 0) == 0 && MacPlayedClock.seconds(pcmBytes: 3, sampleRate: 24_000) == 1 / 24_000.0)
    }

    @Test func eachPhaseHasAFace() {
        #expect(MacTalkPhase.idle.pet == .idle && MacTalkPhase.listening.pet == .listening)
        #expect(MacTalkPhase.thinking.pet == .thinking && MacTalkPhase.talking.pet == .talking)
        #expect(MacTalkPhase.listening.caption == "Listening…" && MacTalkPhase.idle.caption.isEmpty)
    }

    @Test func aSlipOrSilenceIsNotSent() {
        #expect(!MacTalk.worthSending(seconds: 0.1, peak: 0.5))
        #expect(!MacTalk.worthSending(seconds: 2, peak: 0.001))
        #expect(MacTalk.worthSending(seconds: 0.5, peak: 0.2))
    }

    @Test func floatSamplesBecomeLittleEndianPCM16() {
        let data = MacTalk.pcm16([0, 1, -1, 0.5, 2, -2, .nan])
        #expect(data.count == 14)
        func sample(_ i: Int) -> Int16 { Int16(bitPattern: UInt16(data[i * 2]) | UInt16(data[i * 2 + 1]) << 8) }
        #expect(sample(0) == 0 && sample(1) == 32767 && sample(2) == -32767 && sample(3) == 16384)
        #expect(sample(4) == 32767 && sample(5) == -32767 && sample(6) == 0)
    }

    @Test func theMicrophonesRateBecomesTheBridges() {
        let second = [Float](repeating: 0.5, count: 48_000)
        let down = MacTalk.resample(second, from: 48_000, to: 24_000)
        #expect(down.count == 24_000 && down.allSatisfy { abs($0 - 0.5) < 1e-6 })
        #expect(MacTalk.resample(second, from: 44_100).count == 26_122)  // 48000 * 24000 / 44100, rounded down
        #expect(MacTalk.resample([0, 1], from: 12_000, to: 24_000) == [0, 0.5, 1, 1])
        #expect(MacTalk.resample([1, 3, 5, 7], from: 48_000, to: 24_000) == [2, 6])
        #expect(MacTalk.resample([0.1, 0.2], from: 24_000, to: 24_000) == [0.1, 0.2])
        #expect(MacTalk.resample([], from: 48_000).isEmpty && MacTalk.resample([1], from: 0).count == 1)
    }

    @Test func everyTurnSaysItComesFromTheMac() throws {
        let context = MacTalk.context(now: at(2, 15), timeZone: TimeZone(identifier: "America/New_York")!,
                                      digestSummary: "You have 2.", quietHours: false)
        #expect(context.device == "mac" && context.timezone == "America/New_York" && context.time == "2026-12-02T10:00:00-05:00")
        #expect(context.heartRate == nil && context.locationCity == nil && context.digestSummary == "You have 2.")
    }

    @Test func theWindowsSectionsAndItsRuleWords() {
        #expect(MacSection.allCases.map(\.title) == ["Amika", "Messages", "Approvals", "Status", "Settings"])
        #expect(MacSection(.approvals) == .approvals && MacSection(.digest) == .digest && MacSection(.home) == .home)
        #expect(MacText.sendYes == "Yes, send" && MacText.approve == "Approve" && MacText.deny == "Deny")
        #expect(MacText.replySent(to: "Sam") == "Sent to Sam.")
        #expect(MacText.replyFailed("") == "The reply was not sent. Try again.")
        #expect(MacText.replyFailed("confirmation_required").hasSuffix("confirmation_required"))
        #expect(MacText.speakHourNote.contains("one device only"))
    }

    @Test func herMouthFollowsLoudness() {
        #expect(MacTalk.mouthOpen(decibels: -160) == 0 && MacTalk.mouthOpen(decibels: -45) == 0)
        #expect(MacTalk.mouthOpen(decibels: 0) == 1 && MacTalk.mouthOpen(decibels: 10) == 1)
        #expect(MacTalk.mouthOpen(decibels: -22.5) == 0.5)
        #expect(MacTalk.mouthOpen(decibels: .nan) == 0)
        let opening = MacTalk.smoothedMouth(previous: 0, target: 1)
        let closing = 1 - MacTalk.smoothedMouth(previous: 1, target: 0)
        #expect(opening > closing && opening < 1)
    }
}

@Suite struct MacDeleteAllTests {
    @Test func deleteAllRemovesAmikasDataAndKeepsTheFurniture() {
        let keys = ["amika.bridgeURL", MacDefaults.deskFrame, MacDefaults.hotkey, MacDefaults.clickThrough, MacDefaults.onDesk,
                    MacDefaults.speakHour, MacDefaults.launchAtLoginAsked, MacDefaults.quietUntil, MacDefaults.sessionId,
                    "amika.settings", "amika.lastLine", "NSWindow Frame main", "AppleLanguages"]
        #expect(MacDeleteAll.keysToRemove(from: keys) == ["amika.lastLine", MacDefaults.quietUntil, MacDefaults.sessionId, "amika.settings"].sorted())
    }

    @Test func furnitureHoldsNothingAboutTheUserOrAmika() {
        // The session id names the conversation and "quiet until" is a trace of use: both go.
        #expect(!MacDeleteAll.furnitureKeys.contains(MacDefaults.sessionId))
        #expect(!MacDeleteAll.furnitureKeys.contains(MacDefaults.quietUntil))
        #expect(MacDeleteAll.furnitureKeys.allSatisfy { $0.hasPrefix("amika.mac.") })
    }

    @Test func deleteAllClearsEverythingDeskLifeAdds() {
        let desk = [MacDefaults.deskLife, MacDefaults.deskHeight, MacDefaults.deskCare]
        #expect(Set(MacDeleteAll.keysToRemove(from: desk + [MacDefaults.deskFrame])) == Set(desk))
    }
}

/// D-68 on the Mac: it talks through whole replies (POST /talk, POST /audio), so the card rides on `reply.care`.
@Suite struct MacCareTests {
    private func reply(_ json: String) throws -> TalkResponse {
        try JSONDecoder().decode(TalkResponse.self, from: Data(json.utf8))
    }

    @Test func aFlaggedReplyPutsTheCardAndTheNoteOnHerLine() throws {
        let flagged = try reply(#"{"text":"I'm here with you.","care":{"kind":"crisis","categories":["distress"],"sources":["user"],"version":1,"notes":["medical"]}}"#)
        let care = MacCare.forReply(flagged)
        #expect(care?.showsMedicalNote == true)
        let card = CrisisCard.forReply(care, settings: AmikaSettings())
        #expect(card?.title == CrisisCard.title)
        #expect(card?.rows.isEmpty == false)
        #expect(MacCare.forReply(try reply(#"{"text":"Hello."}"#)) == nil)
    }

    @Test func theSpokenPathCarriesTheSameCare() throws {
        let heard = try JSONDecoder().decode(AudioResponse.self, from: Data(
            #"{"text":"I'm here.","transcript":"made-up words","care":{"kind":"crisis","categories":["self_harm"],"sources":["user"],"version":1}}"#.utf8))
        #expect(CrisisCard.forReply(MacCare.forReply(heard.reply), settings: AmikaSettings()) != nil)
    }

    @Test func theCardSwitchedOffShowsNoCardAndReadsNoWords() throws {
        var off = AmikaSettings()
        off.crisisCard = false
        let flagged = try reply(#"{"text":"","care":{"kind":"crisis","categories":["distress"],"sources":["user"],"version":1}}"#)
        #expect(CrisisCard.forReply(MacCare.forReply(flagged), settings: off) == nil)
        #expect(!MacCare.needsLine(text: "", care: flagged.care, settings: off))
        #expect(MacCare.forFailure(typed: "I want to kill myself", settings: off) == nil)
    }

    @Test func aFailedTypedTurnIsReadByThePhraseBackstop() {
        let care = MacCare.forFailure(typed: "I want to kill myself", settings: AmikaSettings())
        #expect(care?.sources == ["phrase"])
        #expect(CrisisCard.forReply(care, settings: AmikaSettings()) != nil)
        #expect(MacCare.forFailure(typed: "What time is it?", settings: AmikaSettings()) == nil)
        #expect(MacCare.forFailure(typed: nil, settings: AmikaSettings()) == nil)
    }

    @Test func aReplyWithNoWordsStillGetsALineForTheCard() throws {
        let flagged = try reply(#"{"text":"","care":{"kind":"crisis","categories":["distress"],"sources":["user"],"version":1}}"#)
        #expect(MacCare.needsLine(text: "", care: flagged.care, settings: AmikaSettings()))
        #expect(MacCare.needsLine(text: "", care: .medicalOnly, settings: AmikaSettings()))
        #expect(!MacCare.needsLine(text: "", care: nil, settings: AmikaSettings()))
        #expect(MacCare.needsLine(text: "Hi", care: nil, settings: AmikaSettings()))
    }
}

/// Her art on the Mac: fetched from the Bridge, checked, kept whole or not at all. Made-up bytes stand in for art.
@Suite struct MacArtPackTests {
    private func root() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("macart-\(UUID().uuidString)", isDirectory: true)
    }

    private func client(_ transport: FakeTransport) throws -> BridgeClient {
        try BridgeClient(baseURL: URL(string: "http://127.0.0.1:8000")!, apiKey: "KEY", transport: transport)
    }

    private func pack(_ tag: String, target: String = "phone") throws -> (index: Data, files: [HTTPResponse], version: String) {
        let (t, bytes) = ArtPackTests.target(tag)
        let index = ArtPackIndex(version: ArtPackTests.version(tag), targets: [target: t])
        return (try JSONEncoder().encode(index), t.files.map { HTTPResponse(status: 200, body: bytes[$0.name]!) }, index.version)
    }

    private let noPack = HTTPResponse(status: 404, body: Data(#"{"error": "no_art_pack"}"#.utf8))

    @Test func downloadsThePhoneTargetOnceAndKeepsItWhole() async throws {
        let store = ArtPackStore(root: root())
        defer { store.deleteAll() }
        let p = try pack("1")
        let transport = FakeTransport([HTTPResponse(status: 200, body: p.index)] + p.files + [HTTPResponse(status: 200, body: p.index)])
        let first = await MacArtPack.sync(client: try client(transport), store: store, absence: ArtPackAbsence())
        #expect(first.outcome == .updated)
        #expect(store.installed()?.version == p.version)
        #expect(store.manifest(target: MacArtPack.target) != nil)
        // The same pack again: one request for the index, nothing downloaded.
        let again = await MacArtPack.sync(client: try client(transport), store: store, absence: first.absence)
        #expect(again.outcome == .upToDate)
        #expect(transport.sent.count == 1 + p.files.count + 1)
    }

    @Test func aFileWithTheWrongBytesKeepsTheArtSheHad() async throws {
        let store = ArtPackStore(root: root())
        defer { store.deleteAll() }
        let old = try pack("1")
        _ = await MacArtPack.sync(client: try client(FakeTransport([HTTPResponse(status: 200, body: old.index)] + old.files)),
                                  store: store, absence: ArtPackAbsence())
        let new = try pack("2")
        var files = new.files
        files[1] = HTTPResponse(status: 200, body: Data("tampered".utf8))
        let result = await MacArtPack.sync(client: try client(FakeTransport([HTTPResponse(status: 200, body: new.index)] + files)),
                                           store: store, absence: ArtPackAbsence())
        #expect(result.outcome == .failed(MacArtPack.hashProblem))
        #expect(store.installed()?.version == old.version)
    }

    @Test func aBridgeThatCannotBeReachedChangesNothing() async throws {
        let store = ArtPackStore(root: root())
        defer { store.deleteAll() }
        let p = try pack("1")
        _ = await MacArtPack.sync(client: try client(FakeTransport([HTTPResponse(status: 200, body: p.index)] + p.files)),
                                  store: store, absence: ArtPackAbsence())
        let result = await MacArtPack.sync(client: try client(FakeTransport([HTTPResponse(status: 500, body: Data())])),
                                           store: store, absence: ArtPackAbsence())
        #expect(result.outcome == .failed(MacArtPack.downloadProblem))
        #expect(result.absence == ArtPackAbsence())
        #expect(store.installed()?.version == p.version)
    }

    @Test func artTakenOffTheBridgeGoesAfterTwoChecksNotOne() async throws {
        let store = ArtPackStore(root: root())
        defer { store.deleteAll() }
        let p = try pack("1")
        let kept = await MacArtPack.sync(client: try client(FakeTransport([HTTPResponse(status: 200, body: p.index)] + p.files)),
                                         store: store, absence: ArtPackAbsence())
        let once = await MacArtPack.sync(client: try client(FakeTransport([noPack])), store: store, absence: kept.absence)
        #expect(once.outcome == .noPackKept && store.installed() != nil)
        let twice = await MacArtPack.sync(client: try client(FakeTransport([noPack])), store: store, absence: once.absence)
        #expect(twice.outcome == .removed && store.installed() == nil && !store.hasFiles)
        // Nothing kept and no pack: nothing to reload.
        let still = await MacArtPack.sync(client: try client(FakeTransport([noPack])), store: store, absence: twice.absence)
        #expect(still.outcome == .noPackKept)
    }

    @Test func aPackWithOnlyWatchArtIsLeftAlone() async throws {
        let store = ArtPackStore(root: root())
        defer { store.deleteAll() }
        let p = try pack("1", target: "watch-41")
        let transport = FakeTransport([HTTPResponse(status: 200, body: p.index)])
        let result = await MacArtPack.sync(client: try client(transport), store: store, absence: ArtPackAbsence())
        #expect(result.outcome == .upToDate && store.installed() == nil && transport.sent.count == 1)
    }

    @Test func checksEveryFiveMinutesAndSaysWhereTheArtComesFrom() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(MacArtPack.shouldCheck(last: nil, now: now))
        #expect(!MacArtPack.shouldCheck(last: now.addingTimeInterval(-60), now: now))
        #expect(MacArtPack.shouldCheck(last: now.addingTimeInterval(-300), now: now))
        #expect(MacArtPack.shouldCheck(last: now.addingTimeInterval(60), now: now), "the clock went back")
        #expect(MacArtPack.statusLine(drawn: true, syncing: false, onDisk: true) == "From the Bridge on this Mac")
        #expect(MacArtPack.statusLine(drawn: false, syncing: true, onDisk: false) == "Downloading…")
        #expect(MacArtPack.statusLine(drawn: false, syncing: false, onDisk: false) == "Drawn face")
        #expect(MacArtPack.statusLine(drawn: false, syncing: false, onDisk: true).contains("could not be shown"))
    }
}

@Suite struct MacCareWindowTests {
    @Test func aCardOpensTheFullWindowAndANoteAloneDoesNot() {
        let settings = AmikaSettings()
        #expect(MacCare.opensFullWindow(care: CareNotice(categories: [.distress]), settings: settings))
        #expect(MacCare.opensFullWindow(care: MacCare.forFailure(typed: "I want to kill myself", settings: settings), settings: settings))
        #expect(!MacCare.opensFullWindow(care: .medicalOnly, settings: settings))
        #expect(!MacCare.opensFullWindow(care: nil, settings: settings))
        var off = settings
        off.crisisCard = false
        #expect(!MacCare.opensFullWindow(care: CareNotice(categories: [.distress]), settings: off))
    }
}


// Her face in the Mac's windows: the room above her head covers how far her own motion lifts her (the person's Mac,
// 2026-12-16: the top of her head left the desk window).

@Test func theRoomAboveHerFaceCoversHerBreathBounceAndSwayOverTwoMinutes() {
    // Every state, 20 frames a second for two minutes, with the pivot at the very bottom (the worst case for breath;
    // the art's pivot is 0.92). The lift is measured in the drawn picture's size, then converted to the box.
    var worst = 0.0
    for state in PetState.allCases {
        var director = AliveDirector(seed: 7, start: 0)
        for step in 0..<2_400 {
            let frame = director.frame(at: Double(step) / 20, state: state)
            worst = max(worst, MacCompanionLayout.topLift(scale: frame.scale, bobY: frame.bobY, pivotY: 1.0))
        }
    }
    let swayRise = sin(AliveDirector.swayAmplitude * .pi / 180) * 0.5  // a corner of her picture, half her width out
    let liftInBox = (worst + swayRise) * MacCompanionLayout.faceFill
    #expect(worst > 0.04)  // the bounce is really sampled (4.6% at its height)
    #expect(liftInBox < 1 - MacCompanionLayout.faceFill)
}

@Test func theDeskFaceTakesTheRoomLeftAndNeverShrinksBelowTheMinimum() {
    #expect(MacCompanionLayout.deskFaceSize(width: 300, height: 220) == 220)  // a caption took height: the face follows
    #expect(MacCompanionLayout.deskFaceSize(width: 180, height: 400) == 180)  // a narrow window: the width decides
    #expect(MacCompanionLayout.deskFaceSize(width: 300, height: 30) == MacCompanionLayout.deskFaceMinimum)
}
