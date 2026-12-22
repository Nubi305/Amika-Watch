import Foundation
import Testing
@testable import AmikaCore

// v1.5 approvals and helper jobs (docs/V15_DESIGN.md sections 2, 3).

@Suite("ApprovalHold: hold 0.8 s to approve, tap x to deny (#27)")
struct ApprovalHoldTests {
    func shown(at t: TimeInterval = 100) -> ApprovalHold {
        var hold = ApprovalHold()
        _ = hold.handle(.show(at: t))
        return hold
    }

    @Test func holdingForTheFullRingApprovesExactlyOnce() {
        var hold = shown()
        #expect(hold.handle(.pressDown(at: 101)) == .ringStarted)
        #expect(hold.handle(.tick(at: 101.4)) == .none)
        #expect(abs(hold.progress(at: 101.4) - 0.5) < 0.001)
        #expect(hold.handle(.tick(at: 101.8)) == .approve)
        #expect(hold.phase == .approved && hold.isDecided)
        // Everything after is ignored: no second approve, no deny, no timeout.
        for event: ApprovalHold.Event in [.tick(at: 102), .pressUp(at: 102), .pressDown(at: 103), .tick(at: 104),
                                          .tapDeny(at: 105), .show(at: 106), .tick(at: 200)] {
            #expect(hold.handle(event) == .none)
        }
        #expect(hold.phase == .approved)
    }

    @Test func releasingEarlyDoesNothing() {
        var hold = shown()
        _ = hold.handle(.pressDown(at: 101))
        #expect(hold.handle(.pressUp(at: 101.79)) == .ringCancelled)
        #expect(hold.phase == .shown(at: 100) && !hold.isDecided)
        #expect(hold.progress(at: 102) == 0)
        // A new full hold still works.
        _ = hold.handle(.pressDown(at: 102))
        #expect(hold.handle(.tick(at: 102.8)) == .approve)
    }

    @Test func releaseAfterTheRingFilledCountsWhenTheTickWasLate() {
        var hold = shown()
        _ = hold.handle(.pressDown(at: 101))
        #expect(hold.handle(.pressUp(at: 101.9)) == .approve)
        #expect(hold.handle(.pressUp(at: 101.9)) == .none)
    }

    @Test func tapXDeniesOnce() {
        var hold = shown()
        #expect(hold.handle(.tapDeny(at: 101)) == .deny)
        #expect(hold.handle(.tapDeny(at: 101.1)) == .none)
        #expect(hold.handle(.pressDown(at: 102)) == .none)
        #expect(hold.handle(.tick(at: 103)) == .none)
        #expect(hold.phase == .denied)
    }

    @Test func tapXWhileHoldingDenies() {
        var hold = shown()
        _ = hold.handle(.pressDown(at: 101))
        #expect(hold.handle(.tapDeny(at: 101.2)) == .deny)
        #expect(hold.handle(.tick(at: 102)) == .none)
    }

    @Test func duplicatePressAndShowEventsAreIdempotent() {
        var hold = shown()
        #expect(hold.handle(.show(at: 105)) == .none)
        #expect(hold.phase == .shown(at: 100))
        _ = hold.handle(.pressDown(at: 101))
        #expect(hold.handle(.pressDown(at: 101.5)) == .none)  // keeps the first press time
        #expect(hold.handle(.tick(at: 101.8)) == .approve)
    }

    @Test func cardLeavesAfterTenSecondsButNeverDecides() {
        var hold = shown()
        #expect(hold.handle(.tick(at: 109.9)) == .none)
        #expect(hold.handle(.tick(at: 110)) == .leave)
        #expect(hold.phase == .timedOut && !hold.isDecided && !hold.isOnScreen)
        #expect(hold.handle(.pressDown(at: 111)) == .none)
        #expect(hold.handle(.tick(at: 1_000)) == .none)
        // It can be shown again later; still nothing decided.
        #expect(hold.handle(.show(at: 2_000)) == .none)
        #expect(hold.isOnScreen)
    }

    @Test func cardTimeoutCanBeLongerForSlowSimulators() {
        var hold = ApprovalHold(cardTimeout: 600)
        _ = hold.handle(.show(at: 0))
        #expect(hold.handle(.tick(at: 30)) == .none && hold.isOnScreen)
        #expect(hold.handle(.tick(at: 600)) == .leave)
    }

    @Test func holdingPastTheTimeoutStillNeedsTheFullHold() {
        var hold = shown()
        _ = hold.handle(.pressDown(at: 109.5))
        #expect(hold.handle(.tick(at: 110.1)) == .none)  // no timeout while the finger is down
        #expect(hold.handle(.tick(at: 110.3)) == .approve)
    }

    @Test func neverAutoApproves() {
        // No event sequence without a press (or with only short presses) ever approves.
        var hold = shown()
        var effects: [ApprovalHold.Effect] = []
        var t: TimeInterval = 100
        for i in 0..<200 {
            t += 0.25
            effects.append(hold.handle(.tick(at: t)))
            if i % 3 == 0 {
                effects.append(hold.handle(.pressDown(at: t)))
                effects.append(hold.handle(.pressUp(at: t + 0.5)))
            }
            if case .timedOut = hold.phase { effects.append(hold.handle(.show(at: t))) }
        }
        #expect(!effects.contains(.approve) && !effects.contains(.deny))
    }

    @Test func hiddenCardIgnoresPresses() {
        var hold = ApprovalHold()
        #expect(hold.handle(.pressDown(at: 1)) == .none)
        #expect(hold.handle(.tick(at: 5)) == .none)
        #expect(hold.handle(.tapDeny(at: 5)) == .none)
        #expect(hold.phase == .hidden)
    }
}

@Suite("Approval queue and summary")
struct ApprovalQueueTests {
    static func approval(_ id: String, risk: ApprovalRisk = .high) -> Approval {
        Approval(id: id, source: .openamikaCall, title: "t", detail: "d", risk: risk, createdAt: "2026-12-01T15:00:00-05:00")
    }

    @Test func nextCardSkipsDecidedAndTimedOutButTheyStayCounted() {
        var queue = ApprovalQueue(pending: [Self.approval("a"), Self.approval("b"), Self.approval("c", risk: .low)])
        #expect(queue.nextCard?.id == "a")
        queue.markLeftScreen("a")
        #expect(queue.nextCard?.id == "b")
        #expect(ApprovalsSummary(queue).pendingCount == 3)  // a timed out but stays pending
        queue.markDecided("b")
        #expect(queue.nextCard?.id == "c")
        #expect(ApprovalsSummary(queue) == ApprovalsSummary(pendingCount: 2, highRiskCount: 1))
        // A stale list from the iPhone still holding b does not bring b back.
        queue.update([Self.approval("a"), Self.approval("b"), Self.approval("c")])
        #expect(queue.open.map(\.id) == ["a", "c"])
        // Once the list confirms b is gone, the local marks are forgotten.
        queue.update([Self.approval("a")])
        #expect(queue.decidedHere.isEmpty && queue.leftScreen == ["a"] && queue.nextCard == nil)
        queue.remove("a")
        #expect(queue.open.isEmpty)
    }

    /// Review B1: a decision that did not land must not hide a still-pending approval for good.
    @Test func aFailedDecisionBringsTheApprovalBack() {
        let x = Self.approval("x")
        var queue = ApprovalQueue(pending: [x])
        queue.markDecided("x")
        queue.update([x])  // a list from before the decision reached the Bridge: still hidden, no double card
        #expect(queue.open.isEmpty)
        // Not sent (iPhone out of range), 502 openamika_down / brain_refused, 409 iot_not_accepted: still pending.
        for failure in [ActionResult(ok: false, error: "not sent"), ActionResult(ok: false, error: "openamika_down"),
                        ActionResult(ok: false, error: "iot_not_accepted")] {
            queue.markDecided("x")
            queue.markLeftScreen("x")
            let landedFailure = queue.settle("x", failure)
            #expect(!landedFailure)
            #expect(queue.open.map(\.id) == ["x"] && queue.nextCard?.id == "x")
            #expect(ApprovalsSummary(queue).pendingCount == 1)
            queue.update([x])  // and the next list keeps it open
            #expect(queue.nextCard?.id == "x")
        }
        // Landed: gone now, whether it went through, someone else decided, or the approved tool ran and failed.
        for landed in [ActionResult(ok: true, result: "Sent."), ActionResult(ok: false, error: "already_decided"),
                       ActionResult(ok: false, error: "unknown_approval"), ActionResult(ok: false, error: "tool_failed")] {
            queue.update([x])
            queue.markDecided("x")
            let didLand = queue.settle("x", landed)
            #expect(didLand)
            #expect(queue.open.isEmpty && ApprovalsSummary(queue).pendingCount == 0)
        }
    }

    @Test func summaryBadge() {
        #expect(ApprovalsSummary(pendingCount: 0).badge == nil)
        #expect(ApprovalsSummary(pendingCount: 3).badge == "3")
        #expect(ApprovalsSummary(pendingCount: 12).badge == "9+")
        #expect(ApprovalsSummary(pendingCount: 1).spoken == "1 thing to approve")
        #expect(ApprovalsSummary(pendingCount: 2).spoken == "2 things to approve")
        #expect(ApprovalsSummary([]).spoken == "Nothing to approve")
    }

    @Test func summaryIsCodableForTheComplication() throws {
        let data = try JSONEncoder().encode(ApprovalsSummary(pendingCount: 2, highRiskCount: 1))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Int])
        #expect(object == ["pending_count": 2, "high_risk_count": 1])
        #expect(try JSONDecoder().decode(ApprovalsSummary.self, from: data).pendingCount == 2)
    }
}

@Suite("Approvals and jobs contract (shared fixtures)")
struct ApprovalsContractTests {
    @Test func decodesApprovals() throws {
        let response = try JSONDecoder().decode(ApprovalsResponse.self, from: try fixture("approvals_response.json"))
        #expect(response.openamika == "mock")
        #expect(response.approvals.map(\.source) == [.openamikaCall, .openamikaJob])
        let call = response.approvals[0]
        #expect(call.id == "oc-mock01.f0575fe7b8e8e804" && call.title == "Let Amika run gmail send_email?" && call.risk == .high)
        #expect(call.server == "gmail" && call.job == nil && call.expiresAt == nil)
        #expect(response.approvals[1].job == "j-ok")
    }

    @Test func decodesJobs() throws {
        let response = try JSONDecoder().decode(JobsResponse.self, from: try fixture("jobs_response.json"))
        #expect(Set(response.jobs.map(\.state)) == Set(JobState.allCases))
        #expect(response.helpers.map(\.name) == ["hermes", "nanomuse"])
        #expect(response.helpers[1].status == "not connected")
        let waiting = try #require(response.jobs.first { $0.state == .waiting })
        #expect(waiting.needsYou && waiting.server == "hermes")
    }

    @Test func decodesActionResults() throws {
        let ok = try JSONDecoder().decode(ActionResult.self, from: try fixture("action_result.json"))
        #expect(ok.ok && ok.error.isEmpty && !ok.alreadyHandled)
        let gone = try JSONDecoder().decode(ActionResult.self, from: try fixture("action_result_unknown.json"))
        #expect(!gone.ok && gone.alreadyHandled)
    }

    @Test func requestBodiesMatchTheBridge() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let decision = try jsonObject(try encoder.encode(ApprovalDecisionRequest(decision: .approve)))
        #expect(decision == (try jsonObject(try fixture("approval_decision_request.json"))))
        let answer = try jsonObject(try encoder.encode(JobAnswerRequest(text: "Rome")))
        #expect(answer == (try jsonObject(try fixture("job_answer_request.json"))))
    }

    /// Review N8: stop and answer name the job in the body (a "/" in a job id survives).
    @Test func jobActionBodyMatchesTheBridge() throws {
        let body = try jsonObject(try JSONEncoder().encode(JobActionRequest(server: "hermes", job: "j-q", text: "Rome")))
        #expect(body == (try jsonObject(try fixture("job_action_request.json"))))
        let slash = try JSONDecoder().decode(JobActionRequest.self, from: try JSONEncoder().encode(JobActionRequest(server: "h", job: "a/b")))
        #expect(slash.job == "a/b" && slash.text.isEmpty)
    }

    @Test func decisionLanded() {
        #expect(ActionResult(ok: true).decisionLanded)
        #expect(ActionResult(ok: false, error: "already_decided").decisionLanded)
        #expect(ActionResult(ok: false, error: "tool_failed").decisionLanded)
        for pending in ["openamika_down", "brain_refused", "iot_not_accepted", "handler_failed", "send_failed", "not sent"] {
            #expect(!ActionResult(ok: false, error: pending).decisionLanded)
        }
    }

    @Test func unknownStatesAndRisksReadSafely() throws {
        let json = #"{"jobs":[{"id":"x","server":"s","task":"t","state":"exploded","needs_you":false}]}"#
        let response = try JSONDecoder().decode(JobsResponse.self, from: Data(json.utf8))
        #expect(response.jobs[0].state == .running && response.helpers.isEmpty && response.openamika == "up")
        let approval = #"{"id":"a","source":"bridge","title":"t","detail":"d","risk":"medium","created_at":"x"}"#
        #expect(try JSONDecoder().decode(Approval.self, from: Data(approval.utf8)).risk == .high)
    }
}

@Suite("Jobs board and summary")
struct JobsBoardTests {
    static func job(_ id: String, _ state: JobState, updated: String, needsYou: Bool = false, server: String = "hermes") -> Job {
        Job(id: id, server: server, task: "task \(id)", state: state, updated: updated, needsYou: needsYou)
    }

    @Test func boardHasFourColumnsInOrderNewestFirst() {
        let board = JobsBoard([Self.job("a", .running, updated: "1"), Self.job("b", .done, updated: "2"),
                               Self.job("c", .running, updated: "3"), Self.job("d", .waiting, updated: "4", needsYou: true)])
        #expect(board.columns.map(\.title) == ["Running", "Waiting for you", "Done", "Failed"])
        #expect(board.column(.running).map(\.id) == ["c", "a"])
        #expect(board.column(.failed).isEmpty)
    }

    @Test func summaryLineAndTheJobStopActsOn() {
        let jobs = [Self.job("a", .running, updated: "5"), Self.job("b", .waiting, updated: "1", needsYou: true),
                    Self.job("c", .running, updated: "3"), Self.job("d", .done, updated: "9")]
        let summary = JobsSummary(jobs)
        #expect(summary.line == "3 jobs, 1 needs you")
        #expect(summary.current?.id == "b")  // the one that needs you first
        let noNeeds = JobsSummary([Self.job("a", .running, updated: "5"), Self.job("c", .running, updated: "7")])
        #expect(noNeeds.line == "2 jobs" && noNeeds.current?.id == "c")
        #expect(JobsSummary([Self.job("x", .running, updated: "1")]).line == "1 job")
        #expect(JobsSummary([]).line == "No jobs running" && JobsSummary([]).current == nil)
    }

    @Test func jobKeyIsUniqueAcrossHelpers() {
        #expect(Self.job("1", .running, updated: "", server: "a").key != Self.job("1", .running, updated: "", server: "b").key)
    }
}

@Suite("BridgeClient approvals and jobs")
struct ApprovalsClientTests {
    let base = URL(string: "http://192.168.1.10:8000")!

    @Test func listsAndDecides() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("approvals_response.json")),
                                       HTTPResponse(status: 200, body: try fixture("action_result.json")),
                                       HTTPResponse(status: 404, body: try fixture("action_result_unknown.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        #expect(try await client.approvals().approvals.count == 2)
        #expect(try await client.decide(approvalId: "oc-mock01.f0575fe7b8e8e804", .approve).ok)
        let gone = try await client.decide(approvalId: "oc-mock01.f0575fe7b8e8e804", .deny)
        #expect(!gone.ok && gone.alreadyHandled)
        #expect(transport.sent.map(\.url.absoluteString) == ["http://192.168.1.10:8000/approvals",
                                                             "http://192.168.1.10:8000/approvals/oc-mock01.f0575fe7b8e8e804",
                                                             "http://192.168.1.10:8000/approvals/oc-mock01.f0575fe7b8e8e804"])
        #expect(transport.sent.allSatisfy { $0.headers["X-API-Key"] == "KEY" })
        let body = try jsonObject(try #require(transport.sent[2].body))
        #expect(body["decision"] as? String == "deny")
    }

    @Test func jobsStopAndAnswerUseEncodedPaths() async throws {
        let ok = HTTPResponse(status: 200, body: try fixture("action_result.json"))
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("jobs_response.json")), ok, ok])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        #expect(try await client.jobs().jobs.count == 4)
        _ = try await client.stopJob(server: "hermes", job: "j/1 x")
        _ = try await client.answerJob(server: "hermes", job: "j-ok", text: "Rome")
        // Review N8: a "%2F" in the path never reached the brain (the router decodes it first), so the names go in the
        // body of POST /jobs/stop and /jobs/answer, where a "/" survives.
        #expect(transport.sent[1].url.absoluteString == "http://192.168.1.10:8000/jobs/stop")
        #expect(transport.sent[2].url.absoluteString == "http://192.168.1.10:8000/jobs/answer")
        let stop = try jsonObject(try #require(transport.sent[1].body))
        #expect(stop["server"] as? String == "hermes" && stop["job"] as? String == "j/1 x")
        let answer = try jsonObject(try #require(transport.sent[2].body))
        #expect(answer["job"] as? String == "j-ok" && answer["text"] as? String == "Rome")
        #expect(BridgeClient.pathSegment("oj-a_b.c") == "oj-a_b.c")  // approval ids still go in the path
    }

    @Test func authAndServerErrorsThrow() async throws {
        let client = try BridgeClient(baseURL: base, apiKey: "K", transport: FakeTransport([HTTPResponse(status: 401), HTTPResponse(status: 500)]))
        await #expect(throws: BridgeError.unauthorized) { try await client.approvals() }
        await #expect(throws: BridgeError.badStatus(500)) { try await client.jobs() }
    }
}

@Suite("WatchConnectivity approvals and job stop")
struct ApprovalsWCTests {
    static let all: [WCMessage] = [
        .approvalsRequest(id: "r", timestamp: 1),
        .approvalsPush(ApprovalsPush(id: "p", timestamp: 2, approvals: [
            Approval(id: "oc-1", source: .openamikaCall, title: "Let Amika run gmail send_email?", detail: "to: sam",
                     server: "gmail", risk: .high, createdAt: "2026-12-01T15:00:00-05:00"),
            Approval(id: "br-2", source: .bridge, title: "Send?", detail: "Yes", risk: .low, createdAt: "x", expiresAt: "y"),
        ], jobs: JobsSummary(active: 3, needsYou: 1, current: Job(id: "j1", server: "hermes", task: "Book", state: .running)))),
        .approvalsPush(ApprovalsPush(id: "p2", timestamp: 3, approvals: [])),
        .approvalDecision(ApprovalDecisionAsk(id: "d", timestamp: 4, approvalId: "oc-1", decision: .approve)),
        .approvalDecision(ApprovalDecisionAsk(id: "d2", timestamp: 5, approvalId: "br-2", decision: .deny)),
        .jobStop(JobStopAsk(id: "s", timestamp: 6, server: "hermes", job: "j1")),
        .actionResult(ActionResultPush(id: "d", timestamp: 7, target: "oc-1", ok: false, result: "", error: "unknown_approval")),
    ]

    @Test(arguments: all)
    func roundTrips(message: WCMessage) {
        let d = message.dictionary()
        #expect(d["type"] as? String == message.type && d["protocol_version"] as? Int == 1)
        #expect(d["id"] is String && d["timestamp"] is TimeInterval)
        #expect(WCMessage(dictionary: d) == message)
        #expect(message.fitsInSendMessage())
    }

    @Test func pushCarriesTheJobsLine() throws {
        guard case .approvalsPush(let push) = Self.all[1] else { Issue.record("not a push"); return }
        #expect(push.jobs.line == "3 jobs, 1 needs you" && push.jobs.current?.key == "hermes/j1")
        #expect(ApprovalsSummary(push.approvals).pendingCount == 2)
    }

    @Test func badFieldsAreRejectedNotGuessed() {
        #expect(WCMessage(dictionary: ["type": "approval_decision", "id": "x", "approval_id": "a", "decision": "maybe"]) == nil)
        #expect(WCMessage(dictionary: ["type": "approval_decision", "id": "x", "decision": "approve"]) == nil)
        #expect(WCMessage(dictionary: ["type": "job_stop", "id": "x", "server": "s"]) == nil)
        #expect(WCMessage(dictionary: ["type": "approvals_push", "id": "x"]) == nil)
        // A bad approval inside a push is skipped, the rest kept.
        let push = WCMessage(dictionary: ["type": "approvals_push", "id": "x", "approvals": [["id": "a"], ["id": "b", "source": "bridge"]]])
        guard case .approvalsPush(let p)? = push else { Issue.record("not decoded"); return }
        #expect(p.approvals.map(\.id) == ["b"] && p.approvals[0].risk == .high)
    }

    @Test func approvalNotificationCategory() {
        #expect(ApprovalNotification.category == "amika-approval")
    }
}
