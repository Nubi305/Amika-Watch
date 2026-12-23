import Foundation
import Testing
@testable import AmikaCore

@Suite("v1.5 alerts, scheduled tasks and notification actions")
struct AlertsTests {
    // MARK: contract fixtures (amika-watch-bridge tests/test_contract.py)

    @Test func decodesAlertsFixture() throws {
        let response = try JSONDecoder().decode(AlertsResponse.self, from: try fixture("alerts_response.json"))
        #expect(response.alerts.count == 2 && !response.quietHours && !response.focus)
        let item = response.alerts[0]
        #expect(item.kind == .notify && item.category == NotificationCatalog.digestItem)
        #expect(item.data == ["thread_id": "mock-g-1", "source": "gmail"] && item.deepLink == "amika://digest/mock-g-1")
        #expect(response.alerts[1].kind == .call && response.alerts[1].data["server"] == "hermes")
    }

    @Test func decodesScheduledTaskFixtures() throws {
        let tasks = try JSONDecoder().decode(ScheduledTasksResponse.self, from: try fixture("scheduled_tasks_response.json")).tasks
        #expect(tasks.map(\.id) == ["builtin-hourly", "builtin-daily-summary", "st-fixture"])
        #expect(!tasks[0].editable && tasks[0].runsOn == "devices" && tasks[1].editable && tasks[2].deliver == .call)
        let run = try JSONDecoder().decode(ScheduledTaskRun.self, from: try fixture("scheduled_task_run_response.json"))
        #expect(run.ok && run.delivery?.channels == ["app": "queued"] && run.delivery?.kind == .passive)  // the summary: the devices ring it (wrist part 5)
    }

    @Test func encodesTheRequestsTheBridgeAccepts() throws {
        let create = ScheduledTaskCreate(cron: "0 8 * * 1-5", prompt: "Remind me to stretch", deliver: .call)
        #expect(try jsonObject(JSONEncoder().encode(create)) == jsonObject(fixture("scheduled_task_create_request.json")))
        let update = ScheduledTaskUpdate(enabled: false)
        #expect(try jsonObject(JSONEncoder().encode(update)) == jsonObject(fixture("scheduled_task_update_request.json")))
        let focus = FocusReport(focus: true, until: "2026-12-01T16:00:00-05:00")
        #expect(try jsonObject(JSONEncoder().encode(focus)) == jsonObject(fixture("alerts_focus_request.json")))
    }

    @Test func clientCallsTheAlertEndpoints() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("alerts_response.json")),
                                       HTTPResponse(status: 200, body: Data(#"{"ok":true,"focus":true}"#.utf8)),
                                       HTTPResponse(status: 200, body: try fixture("scheduled_tasks_response.json")),
                                       HTTPResponse(status: 401)])
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "K", transport: transport)
        _ = try await client.alerts(since: "2026-12-01T20:00:00.000000+00:00")
        try await client.reportFocus(FocusReport(focus: true))
        _ = try await client.scheduledTasks()
        await #expect(throws: BridgeError.self) { try await client.deleteScheduledTask(id: "st-1") }
        let urls = transport.sent.map { "\($0.method) \($0.url.absoluteString)" }
        #expect(urls == ["GET http://192.168.1.10:8000/alerts?limit=50&since=2026-12-01T20:00:00.000000%2B00:00",
                         "POST http://192.168.1.10:8000/alerts/focus", "GET http://192.168.1.10:8000/scheduled-tasks",
                         "DELETE http://192.168.1.10:8000/scheduled-tasks/st-1"])
    }

    // MARK: cursor

    @Test func cursorPostsEachAlertOnceAndMovesSince() {
        let a = BridgeAlert(id: "a", kind: .notify, title: "t", body: "b", createdAt: "2026-12-01T20:00:00.000000+00:00")
        let b = BridgeAlert(id: "b", kind: .call, title: "t", body: "b", createdAt: "2026-12-01T20:00:00.000001+00:00")
        var cursor = AlertsCursor()
        #expect(cursor.take([a]).map(\.id) == ["a"] && cursor.since == a.createdAt)
        #expect(cursor.take([a, b]).map(\.id) == ["b"] && cursor.since == b.createdAt)
        #expect(cursor.take([a, b]).isEmpty && cursor.take([]).isEmpty && cursor.since == b.createdAt)
        for i in 0..<(AlertsCursor.rememberedIds + 5) {
            _ = cursor.take([BridgeAlert(id: "x\(i)", kind: .passive, title: "t", body: "b", createdAt: "2026-12-02T00:00:00.000000+00:00")])
        }
        #expect(cursor.shown.count == AlertsCursor.rememberedIds)
    }

    @Test func cursorStartsAtNowWhenNothingWasFetched() {
        var cursor = AlertsCursor()
        cursor.startIfNeeded(at: Date(timeIntervalSince1970: 1_796_155_200.25))
        #expect(cursor.since == "2026-12-01T20:00:00.250000+00:00")
        cursor.startIfNeeded(at: Date(timeIntervalSince1970: 0))
        #expect(cursor.since == "2026-12-01T20:00:00.250000+00:00")  // only once
        let later = BridgeAlert(id: "n", kind: .notify, title: "t", body: "b", createdAt: "2026-12-01T20:00:01.000000+00:00")
        #expect(cursor.take([later]).map(\.id) == ["n"] && cursor.since == later.createdAt)
    }

    // MARK: catalog

    @Test func oneCatalogHoldsEveryCategoryOnce() {
        let ids = NotificationCatalog.all.map(\.identifier)
        #expect(Set(ids).count == ids.count)
        #expect(ids == ["amika.hourly", "amika-digest-item", "amika-approval", "amika-job", "amika-idea", "amika-look",
                       "amika-needs-you-reminder", "amika-habit", "amika-leave", "amika.first", "amika.herMessages.held",
                       "amika.herMessages.due"])
        let actionIds = NotificationCatalog.all.flatMap { $0.actions.map(\.identifier) }
        #expect(Set(actionIds).count == actionIds.count)
    }

    @Test func catalogReusesTheHourlyAndApprovalPiecesDefinitions() throws {
        let hourly = try #require(NotificationCatalog.category(HourlyNotification.categoryIdentifier))
        #expect(hourly.actions.map(\.identifier) == HourlyNotificationAction.allCases.map(\.rawValue))
        #expect(hourly.actions.map(\.title) == ["Open Digest", "Snooze 1h", "Mute Hourly Today"])
        #expect(hourly.actions[0].opensApp && hourly.actions[2].destructive)
        let approval = try #require(NotificationCatalog.category(ApprovalNotification.category))
        #expect(approval.actions.map(\.identifier) == [ApprovalNotification.approveAction, ApprovalNotification.denyAction])
        #expect(approval.actions[0].authenticationRequired && !approval.actions[1].authenticationRequired)
        #expect(!approval.actions[0].opensApp)  // works from the Lock Screen and the Watch without opening the app
    }

    @Test func replyIsATextInputThatWorksWithoutOpeningTheApp() throws {
        let digest = try #require(NotificationCatalog.category(NotificationCatalog.digestItem))
        #expect(digest.actions.map(\.title) == ["Reply", "Mark Done"])
        #expect(digest.actions[0].textInputButton == "Send" && !digest.actions[0].opensApp && !digest.actions[1].opensApp)
        #expect(NotificationCatalog.category(NotificationCatalog.job)?.actions.map(\.title) == ["Hear Result", "Open"])
        #expect(NotificationCatalog.category(NotificationCatalog.idea)?.actions.map(\.title) == ["Open"])
        #expect(NotificationCatalog.category(NotificationCatalog.look)?.actions.first?.opensApp == true)
    }

    // MARK: routing

    @Test func routesHourlyActionsToTheHourlyPiece() {
        let hourly = HourlyNotification.categoryIdentifier
        #expect(NotificationRouter.route(category: hourly, action: "amika.hourly.snooze_1h", userInfo: [:]) == .hourly(.snooze1h))
        #expect(NotificationRouter.route(category: hourly, action: "amika.hourly.mute_today", userInfo: [:]) == .hourly(.muteToday))
        #expect(NotificationRouter.route(category: hourly, action: SystemNotificationAction.tap, userInfo: [:]) == .hourly(.openDigest))
        #expect(NotificationRouter.route(category: hourly, action: SystemNotificationAction.dismiss, userInfo: [:]) == .ignore)
        #expect(NotificationRouter.route(category: hourly, action: "nope", userInfo: [:]) == .ignore)
    }

    @Test func routesApprovals() {
        let info = ["approval_id": "oc-1"]
        let cat = ApprovalNotification.category
        #expect(NotificationRouter.route(category: cat, action: ApprovalNotification.approveAction, userInfo: info) == .approval(id: "oc-1", .approve))
        #expect(NotificationRouter.route(category: cat, action: ApprovalNotification.denyAction, userInfo: info) == .approval(id: "oc-1", .deny))
        #expect(NotificationRouter.route(category: cat, action: ApprovalNotification.approveAction, userInfo: [:]) == .ignore)
        #expect(NotificationRouter.route(category: cat, action: SystemNotificationAction.tap, userInfo: info) == .open(deepLink: "amika://approvals"))
    }

    @Test func routesDigestReplyAndDone() {
        let info = ["thread_id": "mock-g-1", "source": "gmail", "deep_link": "amika://digest/mock-g-1"]
        let cat = NotificationCatalog.digestItem
        #expect(NotificationRouter.route(category: cat, action: NotificationCatalog.reply, userInfo: info, text: "  Yes, 7 works. ")
                == .reply(threadId: "mock-g-1", source: .gmail, text: "Yes, 7 works."))
        #expect(NotificationRouter.route(category: cat, action: NotificationCatalog.reply, userInfo: info, text: "   ") == .ignore)
        #expect(NotificationRouter.route(category: cat, action: NotificationCatalog.markDone, userInfo: info) == .markDone(threadId: "mock-g-1", source: .gmail))
        #expect(NotificationRouter.route(category: cat, action: NotificationCatalog.markDone, userInfo: ["thread_id": "x", "source": "icq"]) == .ignore)
        #expect(NotificationRouter.route(category: cat, action: SystemNotificationAction.tap, userInfo: info) == .open(deepLink: "amika://digest/mock-g-1"))
    }

    @Test func routesJobsIdeasLookAndPlainAlerts() {
        let job = ["server": "hermes", "job": "j-1"]
        #expect(NotificationRouter.route(category: NotificationCatalog.job, action: NotificationCatalog.hearResult, userInfo: job)
                == .hearJobResult(server: "hermes", job: "j-1"))
        #expect(NotificationRouter.route(category: NotificationCatalog.job, action: NotificationCatalog.hearResult, userInfo: [:])
                == .open(deepLink: "amika://sparks"))
        #expect(NotificationRouter.route(category: NotificationCatalog.job, action: NotificationCatalog.openJob, userInfo: job) == .open(deepLink: "amika://sparks"))
        #expect(NotificationRouter.route(category: NotificationCatalog.idea, action: NotificationCatalog.openIdea, userInfo: [:]) == .open(deepLink: "amika://ideas"))
        #expect(NotificationRouter.route(category: NotificationCatalog.look, action: SystemNotificationAction.tap, userInfo: ["look_id": "L1"]) == .look(id: "L1"))
        #expect(NotificationRouter.route(category: NotificationCatalog.look, action: NotificationCatalog.letLook, userInfo: ["look_id": "L1"]) == .look(id: "L1"))
        #expect(NotificationRouter.route(category: NotificationCatalog.look, action: SystemNotificationAction.tap, userInfo: [:]) == .ignore)
        #expect(NotificationRouter.route(category: "", action: SystemNotificationAction.tap, userInfo: ["deep_link": "amika://chat"]) == .open(deepLink: "amika://chat"))
        #expect(NotificationRouter.route(category: "", action: SystemNotificationAction.tap, userInfo: ["deep_link": "https://x"]) == .open(deepLink: "amika://home"))
    }

    // MARK: presentation

    @Test func alertKindsMapToInterruptionLevelsAndCategories() {
        let call = AlertNotificationContent(BridgeAlert(id: "a1", kind: .call, title: "Hermes is done", body: "Ready.", deepLink: "amika://sparks",
                                                        category: "amika-job", data: ["server": "hermes", "job": "j-1"], createdAt: "x"))
        #expect(call.identifier == "amika-alert-a1" && call.interruption == .timeSensitive && call.playsSound)
        #expect(call.categoryIdentifier == "amika-job" && call.threadIdentifier == "amika-alerts")
        #expect(call.userInfo == ["server": "hermes", "job": "j-1", "deep_link": "amika://sparks", "alert_id": "a1"])
        let passive = AlertNotificationContent(BridgeAlert(id: "a2", kind: .passive, title: "t", body: "b", category: "amika-nope", createdAt: "x"))
        #expect(passive.interruption == .passive && !passive.playsSound && passive.categoryIdentifier == "")
        #expect(AlertNotificationContent(BridgeAlert(id: "a3", kind: .notify, title: "t", body: "b", createdAt: "x")).interruption == .active)
    }

    // MARK: Look while locked

    @Test func pendingLookIsAnsweredOnlyWhileFresh() {
        let look = PendingLook(id: "L1", camera: .front, requestedAt: 1000)
        #expect(look.side == .front && look.notificationIdentifier == "amika-look-L1")
        #expect(PendingLook.take(look, tappedId: "L1", now: 1005) == look)
        #expect(PendingLook.take(look, tappedId: nil, now: 1000 + PendingLook.lifetime) == look)  // opened from the app icon
        #expect(PendingLook.take(look, tappedId: "L2", now: 1005) == nil)
        #expect(PendingLook.take(look, tappedId: "L1", now: 1000 + PendingLook.lifetime + 1) == nil)
        #expect(PendingLook.take(look, tappedId: "L1", now: 990) == nil)  // a clock that went back
        #expect(PendingLook.take(nil, tappedId: "L1", now: 1005) == nil)
        let reply = LookAnswer(id: "L1", description: PendingLook.watchHint, timestamp: 1, photoTaken: false, error: PendingLook.awaitingTapError)
        #expect(PendingLook.isWaitingForTap(reply))
        #expect(!PendingLook.isWaitingForTap(LookAnswer(id: "L1", description: "x", timestamp: 1, photoTaken: false, error: "camera")))
        let saved = try? JSONDecoder().decode(PendingLook.self, from: JSONEncoder().encode(look))
        #expect(saved == look)
    }
}

@Suite("Fetched alerts posted late (lead review of heart)")
struct AlertPostingPolicyTests {
    // 2026-12-02T04:00:00Z = 23:00 in New York, heart's bedtime "quiet hours are starting" (quiet_exempt, notify).
    let bedtime = BridgeAlert(id: "al-b", kind: .notify, title: "Amika", body: "Quiet hours are starting",
                              createdAt: "2026-12-02T04:00:00.000001+00:00")
    let at2300 = Date(timeIntervalSince1970: 1_796_184_000)

    @Test func parsesTheBridgesStamps() {
        #expect(AlertPostingPolicy.parse("2026-12-02T04:00:00.000001+00:00")?.timeIntervalSince1970 == 1_796_184_000.000001)
        #expect(AlertPostingPolicy.parse("2026-12-02T04:00:00+00:00") == at2300)
        #expect(AlertPostingPolicy.parse("yesterday") == nil)
    }

    @Test func onTimePostsAsItCameEvenInQuietHours() {
        #expect(AlertPostingPolicy.kind(for: bedtime, now: at2300.addingTimeInterval(60), quietHours: true) == .notify)
    }

    @Test func fetchedAt0140InQuietHoursItIsPassive() {
        let at0140 = at2300.addingTimeInterval(2 * 3600 + 40 * 60)
        #expect(AlertPostingPolicy.kind(for: bedtime, now: at0140, quietHours: true) == .passive)
        #expect(AlertPostingPolicy.kind(for: bedtime, now: at0140, quietHours: false) == .notify)  // late, but not quiet
    }

    @Test func expiredAlertsArePostedPassiveUsingTheBridgesExpiryOrTheDefaultWindow() {
        var call = BridgeAlert(id: "al-c", kind: .call, title: "Approval", body: "x", createdAt: "2026-12-02T04:00:00.000001+00:00")
        #expect(AlertPostingPolicy.kind(for: call, now: at2300.addingTimeInterval(29 * 60), quietHours: false) == .call)
        // Lead decision: late is passive, never dropped.
        #expect(AlertPostingPolicy.kind(for: call, now: at2300.addingTimeInterval(31 * 60), quietHours: false) == .passive)
        call.expiresAt = "2026-12-02T04:05:00.000000+00:00"
        #expect(AlertPostingPolicy.kind(for: call, now: at2300.addingTimeInterval(6 * 60), quietHours: false) == .passive)
        #expect(AlertPostingPolicy.kind(for: bedtime, now: at2300.addingTimeInterval(7 * 3600), quietHours: false) == .passive)
        // The window comes from the requested kind: a call lowered to notify at night still expires after 30 min.
        let lowered = BridgeAlert(id: "al-l", kind: .notify, requestedKind: .call, title: "t", body: "b",
                                  createdAt: "2026-12-02T04:00:00.000001+00:00")
        #expect(AlertPostingPolicy.kind(for: lowered, now: at2300.addingTimeInterval(31 * 60), quietHours: false) == .passive)
    }

    @Test func theFixtureCarriesExpiresAt() throws {
        let response = try JSONDecoder().decode(AlertsResponse.self, from: try fixture("alerts_response.json"))
        #expect(response.alerts.allSatisfy { $0.expiresAt != nil })
    }
}

@Suite("Deep links and the review's notification rules")
struct DeepLinkTests {
    @Test func linksSelectTheirTab() {
        #expect(DeepLink.tab(for: "amika://chat") == .chat)
        #expect(DeepLink.tab(for: "amika://digest/mock-g-1") == .digest)
        #expect(DeepLink.tab(for: "amika://look") == .camera)
        #expect(DeepLink.tab(for: "amika://pair?v=1&t=x") == .settings)
        for link in ["amika://home", "amika://sparks", "amika://approvals", "amika://ideas", "amika://moment/bedtime",
                     "amika://journal", "amika://nowhere"] {
            #expect(DeepLink.tab(for: link) == .amika)
        }
        #expect(DeepLink.tab(for: "https://example.com/chat") == nil)
        #expect(PhoneTab.allCases.map(\.rawValue) == ["amika", "chat", "digest", "camera", "settings"])
    }

    @Test func replyAndApproveNeedAuthenticationButDenyDoesNot() throws {
        let digest = try #require(NotificationCatalog.all.first { $0.identifier == NotificationCatalog.digestItem })
        #expect(digest.actions.first { $0.identifier == NotificationCatalog.reply }?.authenticationRequired == true)
        #expect(digest.actions.first { $0.identifier == NotificationCatalog.markDone }?.authenticationRequired == false)
        let approval = try #require(NotificationCatalog.all.first { $0.identifier == ApprovalNotification.category })
        #expect(approval.actions.first { $0.identifier == ApprovalNotification.approveAction }?.authenticationRequired == true)
        #expect(approval.actions.first { $0.identifier == ApprovalNotification.denyAction }?.authenticationRequired == false)
    }
}
