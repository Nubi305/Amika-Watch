import Foundation

// Approvals inbox (docs/V15_DESIGN.md section 2; steal list #3, #27). Mirrors amika-watch-bridge/bridge/approvals.py.
// The rule everywhere: never auto-approve. Only the user's completed hold (or an explicit Approve) approves.

public enum ApprovalSource: String, Codable, Sendable, CaseIterable {
    case bridge
    case openamikaCall = "openamika_call"
    case openamikaJob = "openamika_job"
}

public enum ApprovalRisk: String, Codable, Sendable {
    case low, high

    /// An unknown value is treated as high: the safer reading.
    public init(from decoder: Decoder) throws {
        self = ApprovalRisk(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .high
    }
}

public struct Approval: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var source: ApprovalSource
    public var title: String
    public var detail: String
    public var server: String?
    public var job: String?
    public var risk: ApprovalRisk
    public var createdAt: String
    public var expiresAt: String?

    enum CodingKeys: String, CodingKey {
        case id, source, title, detail, server, job, risk
        case createdAt = "created_at", expiresAt = "expires_at"
    }

    public init(id: String, source: ApprovalSource, title: String, detail: String, server: String? = nil, job: String? = nil,
                risk: ApprovalRisk = .high, createdAt: String, expiresAt: String? = nil) {
        self.id = id
        self.source = source
        self.title = title
        self.detail = detail
        self.server = server
        self.job = job
        self.risk = risk
        self.createdAt = createdAt
        self.expiresAt = expiresAt
    }
}

public struct ApprovalsResponse: Codable, Sendable, Equatable {
    public var approvals: [Approval]
    /// "up", "down" or "mock". With the brain down, Bridge-made approvals are still listed.
    public var openamika: String

    public init(approvals: [Approval], openamika: String = "up") {
        self.approvals = approvals
        self.openamika = openamika
    }
}

public enum ApprovalChoice: String, Codable, Sendable {
    case approve, deny
}

public struct ApprovalDecisionRequest: Codable, Sendable, Equatable {
    public var decision: ApprovalChoice
    public var text: String?

    public init(decision: ApprovalChoice, text: String? = nil) {
        self.decision = decision
        self.text = text
    }

    /// `text` is always written (null when absent), as the Bridge's fixture has it.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(decision, forKey: .decision)
        try c.encode(text, forKey: .text)
    }

    enum CodingKeys: String, CodingKey { case decision, text }
}

/// The answer to an approval decision or a job action: `{ok, result, error}`.
public struct ActionResult: Codable, Sendable, Equatable {
    public var ok: Bool
    public var result: String
    public var error: String

    public init(ok: Bool, result: String = "", error: String = "") {
        self.ok = ok
        self.result = result
        self.error = error
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decode(Bool.self, forKey: .ok)
        result = try c.decodeIfPresent(String.self, forKey: .result) ?? ""
        error = try c.decodeIfPresent(String.self, forKey: .error) ?? ""
    }

    enum CodingKeys: String, CodingKey { case ok, result, error }

    /// 404/409 mean someone already decided it (or it expired): the card can go, nothing to retry.
    public var alreadyHandled: Bool { error == "unknown_approval" || error == "already_decided" }

    /// The decision reached its target: it went through, someone else already decided, or the approved tool ran and
    /// failed (`tool_failed`, the call is used up). Anything else (not sent, 502, 409 iot_not_accepted) leaves the
    /// approval pending, so the user can decide again.
    public var decisionLanded: Bool { ok || alreadyHandled || error == "tool_failed" }
}

// MARK: - Hold to approve (#27)

/// The Watch approval card's gesture: hold 0.8 s to approve (a ring fills, haptic on completion), tap × to deny.
/// Releasing early does nothing. The card leaves the screen after 10 s with no decision, and the approval stays
/// pending. Every event after a decision is ignored, so a decision is reported exactly once. Time is passed in,
/// so this is tested without a clock.
public struct ApprovalHold: Sendable, Equatable {
    public static let holdDuration: TimeInterval = 0.8
    public static let cardTimeout: TimeInterval = 10
    /// A finger that slides this far off where it came down is no longer holding (points).
    public static let maximumDistance: Double = 30

    /// The finger slid away: the view sends `pressUp`, which cancels a ring that has not filled.
    public static func slidAway(dx: Double, dy: Double) -> Bool {
        (dx * dx + dy * dy).squareRoot() > maximumDistance
    }

    public enum Phase: Sendable, Equatable {
        case hidden
        case shown(at: TimeInterval)
        case holding(since: TimeInterval, shownAt: TimeInterval)
        case approved
        case denied
        /// Left the screen with no decision; the approval stays pending in the inbox.
        case timedOut
    }

    public enum Event: Sendable, Equatable {
        case show(at: TimeInterval)
        case pressDown(at: TimeInterval)
        case pressUp(at: TimeInterval)
        case tick(at: TimeInterval)
        case tapDeny(at: TimeInterval)
    }

    public enum Effect: Sendable, Equatable {
        case none
        case ringStarted
        case ringCancelled
        /// Send approve. Emitted at most once per card.
        case approve
        /// Send deny. Emitted at most once per card.
        case deny
        /// Hide the card; send nothing.
        case leave
    }

    public private(set) var phase: Phase = .hidden
    /// How long an undecided card stays on screen (10 s; UI tests on slow simulators pass a longer one).
    public let cardTimeout: TimeInterval

    public init(cardTimeout: TimeInterval = ApprovalHold.cardTimeout) {
        self.cardTimeout = cardTimeout
    }

    /// 1 ms of slack for floating-point time (101.8 - 101 is 0.7999…).
    static func filled(since: TimeInterval, at: TimeInterval) -> Bool {
        at - since >= holdDuration - 0.001
    }

    public var isDecided: Bool { phase == .approved || phase == .denied }

    public var isOnScreen: Bool {
        switch phase {
        case .shown, .holding: true
        default: false
        }
    }

    /// 0...1, how full the ring is.
    public func progress(at now: TimeInterval) -> Double {
        switch phase {
        case .holding(let since, _): min(1, max(0, (now - since) / Self.holdDuration))
        case .approved: 1
        default: 0
        }
    }

    public mutating func handle(_ event: Event) -> Effect {
        switch (phase, event) {
        case (.hidden, .show(let at)), (.timedOut, .show(let at)):
            phase = .shown(at: at)
            return .none
        case (.shown(let shownAt), .pressDown(let at)):
            phase = .holding(since: at, shownAt: shownAt)
            return .ringStarted
        case (.holding(let since, let shownAt), .pressUp(let at)):
            // Released after the ring filled (a late tick) counts; before it does nothing.
            if Self.filled(since: since, at: at) { phase = .approved; return .approve }
            phase = .shown(at: shownAt)
            return .ringCancelled
        case (.holding(let since, _), .tick(let at)):
            if Self.filled(since: since, at: at) { phase = .approved; return .approve }
            return .none
        case (.shown(let shownAt), .tick(let at)):
            if at - shownAt >= cardTimeout { phase = .timedOut; return .leave }
            return .none
        case (.shown, .tapDeny), (.holding, .tapDeny):
            phase = .denied
            return .deny
        default:
            // Decided, hidden or timed out: duplicate and late events do nothing.
            return .none
        }
    }
}

// MARK: - Which card the Watch shows

/// The Watch's view of the inbox: the pending list from the iPhone, minus what was decided on this Watch (until the
/// next list confirms it is gone) and minus cards that timed out on screen (they stay in the inbox count).
public struct ApprovalQueue: Sendable, Equatable {
    public private(set) var pending: [Approval] = []
    public private(set) var decidedHere: Set<String> = []
    public private(set) var leftScreen: Set<String> = []

    public init(pending: [Approval] = []) {
        self.pending = pending
    }

    public mutating func update(_ approvals: [Approval]) {
        pending = approvals
        let ids = Set(approvals.map(\.id))
        decidedHere.formIntersection(ids)
        leftScreen.formIntersection(ids)
    }

    public mutating func markDecided(_ id: String) {
        decidedHere.insert(id)
    }

    public mutating func markLeftScreen(_ id: String) {
        leftScreen.insert(id)
    }

    /// The decision did not land (the iPhone was out of range, or the Bridge or brain refused it): the approval is
    /// still pending, so it is open again, counts in the badge, and its card can come back for a retry.
    public mutating func decisionFailed(_ id: String) {
        decidedHere.remove(id)
        leftScreen.remove(id)
    }

    /// Applies the answer to a decision made here. Returns whether the decision landed (see `ActionResult.decisionLanded`).
    @discardableResult
    public mutating func settle(_ id: String, _ result: ActionResult) -> Bool {
        if result.decisionLanded {
            remove(id)
            return true
        }
        decisionFailed(id)
        return false
    }

    /// The Bridge said it is already handled: drop it now.
    public mutating func remove(_ id: String) {
        pending.removeAll { $0.id == id }
        decidedHere.remove(id)
        leftScreen.remove(id)
    }

    /// Still waiting for the user (what the inbox and the badge count).
    public var open: [Approval] { pending.filter { !decidedHere.contains($0.id) } }

    /// The next card to put on screen: the oldest open one that has not timed out on screen.
    public var nextCard: Approval? { open.first { !leftScreen.contains($0.id) } }
}

/// What the complication and badges read: the pending-approvals count (docs/V15_DESIGN.md section 2).
public struct ApprovalsSummary: Sendable, Equatable, Codable {
    public var pendingCount: Int
    public var highRiskCount: Int

    enum CodingKeys: String, CodingKey {
        case pendingCount = "pending_count", highRiskCount = "high_risk_count"
    }

    public init(pendingCount: Int = 0, highRiskCount: Int = 0) {
        self.pendingCount = pendingCount
        self.highRiskCount = highRiskCount
    }

    public init(_ approvals: [Approval]) {
        self.init(pendingCount: approvals.count, highRiskCount: approvals.filter { $0.risk == .high }.count)
    }

    public init(_ queue: ApprovalQueue) {
        self.init(queue.open)
    }

    /// The complication badge: nil at zero (no badge), "9+" past nine.
    public var badge: String? {
        switch pendingCount {
        case ...0: nil
        case 1...9: String(pendingCount)
        default: "9+"
        }
    }

    public var spoken: String {
        switch pendingCount {
        case ...0: "Nothing to approve"
        case 1: "1 thing to approve"
        default: "\(pendingCount) things to approve"
        }
    }
}

/// Notification category for approvals (docs/V15_DESIGN.md section 9).
public enum ApprovalNotification {
    public static let category = "amika-approval"
    public static let approveAction = "amika-approval.approve"
    public static let denyAction = "amika-approval.deny"
}

// MARK: - WatchConnectivity payloads (approvals_request, approvals_push, approval_decision, job_stop, action_result)

/// iPhone -> Watch: the open approvals plus the jobs line, after every fetch.
public struct ApprovalsPush: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var approvals: [Approval]
    public var jobsActive: Int
    public var jobsNeedsYou: Int
    public var currentJobServer: String?
    public var currentJobId: String?
    public var currentJobTask: String?

    public init(id: String, timestamp: TimeInterval, approvals: [Approval], jobs: JobsSummary = JobsSummary()) {
        self.id = id
        self.timestamp = timestamp
        self.approvals = approvals
        self.jobsActive = jobs.active
        self.jobsNeedsYou = jobs.needsYou
        self.currentJobServer = jobs.current?.server
        self.currentJobId = jobs.current?.id
        self.currentJobTask = jobs.current?.task
    }

    /// What the Watch knows of the jobs (no full list crosses to the Watch).
    public var jobs: JobsSummary {
        var current: Job?
        if let server = currentJobServer, let job = currentJobId {
            current = Job(id: job, server: server, task: currentJobTask ?? "", state: .running)
        }
        return JobsSummary(active: jobsActive, needsYou: jobsNeedsYou, current: current)
    }
}

/// Watch -> iPhone: the user's decision on one approval.
public struct ApprovalDecisionAsk: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var approvalId: String
    public var decision: ApprovalChoice
    /// watch-link step 2: ApprovalSeal of the card the user saw. The iPhone decides only while it still matches; nil
    /// from an older Watch app.
    public var cardSeal: String?

    public init(id: String, timestamp: TimeInterval, approvalId: String, decision: ApprovalChoice, cardSeal: String? = nil) {
        self.id = id
        self.timestamp = timestamp
        self.approvalId = approvalId
        self.decision = decision
        self.cardSeal = cardSeal
    }
}

/// Watch -> iPhone: stop one helper job (#25).
public struct JobStopAsk: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var server: String
    public var job: String

    public init(id: String, timestamp: TimeInterval, server: String, job: String) {
        self.id = id
        self.timestamp = timestamp
        self.server = server
        self.job = job
    }
}

/// iPhone -> Watch: how an approval_decision or job_stop went. `id` is the request's id; `target` the approval id or
/// "server/job".
public struct ActionResultPush: Sendable, Equatable {
    public var id: String
    public var timestamp: TimeInterval
    public var target: String
    public var ok: Bool
    public var result: String
    public var error: String

    public init(id: String, timestamp: TimeInterval, target: String, ok: Bool, result: String = "", error: String = "") {
        self.id = id
        self.timestamp = timestamp
        self.target = target
        self.ok = ok
        self.result = result
        self.error = error
    }
}

extension Approval {
    var wcDictionary: [String: Any] {
        var d: [String: Any] = ["id": id, "source": source.rawValue, "title": title, "detail": detail, "risk": risk.rawValue,
                                "created_at": createdAt]
        if let server { d["server"] = server }
        if let job { d["job"] = job }
        if let expiresAt { d["expires_at"] = expiresAt }
        return d
    }

    init?(wc d: [String: Any]) {
        let r = Reader(d)
        guard let id = r.string("id"), let source = ApprovalSource(rawValue: r.string("source") ?? "") else { return nil }
        self.init(id: id, source: source, title: r.string("title") ?? "", detail: r.string("detail") ?? "",
                  server: r.string("server"), job: r.string("job"), risk: ApprovalRisk(rawValue: r.string("risk") ?? "") ?? .high,
                  createdAt: r.string("created_at") ?? "", expiresAt: r.string("expires_at"))
    }
}

extension WCMessage {
    /// Fields of the approvals/jobs messages (called from `dictionary()`).
    func approvalsDictionary() -> [String: Any]? {
        switch self {
        case .approvalsRequest(let id, let timestamp):
            return ["id": id, "timestamp": timestamp]
        case .approvalsPush(let m):
            var d: [String: Any] = ["id": m.id, "timestamp": m.timestamp, "approvals": m.approvals.map(\.wcDictionary),
                                    "jobs_active": m.jobsActive, "jobs_needs_you": m.jobsNeedsYou]
            if let v = m.currentJobServer { d["current_job_server"] = v }
            if let v = m.currentJobId { d["current_job_id"] = v }
            if let v = m.currentJobTask { d["current_job_task"] = v }
            return d
        case .approvalDecision(let m):
            var d: [String: Any] = ["id": m.id, "timestamp": m.timestamp, "approval_id": m.approvalId, "decision": m.decision.rawValue]
            if let seal = m.cardSeal { d["card_seal"] = seal }
            return d
        case .jobStop(let m):
            return ["id": m.id, "timestamp": m.timestamp, "server": m.server, "job": m.job]
        case .actionResult(let m):
            return ["id": m.id, "timestamp": m.timestamp, "target": m.target, "ok": m.ok, "result": m.result, "error": m.error]
        default:
            return nil
        }
    }

    /// Decodes the approvals/jobs messages (called from `init?(dictionary:)`). `.some(nil)` = right type, bad fields.
    static func approvalsMessage(type: String, _ d: [String: Any]) -> WCMessage?? {
        let r = Reader(d)
        let id = r.string("id") ?? ""
        let ts = r.double("timestamp") ?? 0
        switch type {
        case "approvals_request":
            return .some(.approvalsRequest(id: id, timestamp: ts))
        case "approvals_push":
            guard let list = d["approvals"] as? [[String: Any]] else { return .some(nil) }
            var push = ApprovalsPush(id: id, timestamp: ts, approvals: list.compactMap(Approval.init(wc:)))
            push.jobsActive = r.int("jobs_active") ?? 0
            push.jobsNeedsYou = r.int("jobs_needs_you") ?? 0
            push.currentJobServer = r.string("current_job_server")
            push.currentJobId = r.string("current_job_id")
            push.currentJobTask = r.string("current_job_task")
            return .some(.approvalsPush(push))
        case "approval_decision":
            guard let approval = r.string("approval_id"), let decision = ApprovalChoice(rawValue: r.string("decision") ?? "") else {
                return .some(nil)
            }
            return .some(.approvalDecision(ApprovalDecisionAsk(id: id, timestamp: ts, approvalId: approval, decision: decision,
                                                               cardSeal: r.string("card_seal"))))
        case "job_stop":
            guard let server = r.string("server"), let job = r.string("job") else { return .some(nil) }
            return .some(.jobStop(JobStopAsk(id: id, timestamp: ts, server: server, job: job)))
        case "action_result":
            return .some(.actionResult(ActionResultPush(id: id, timestamp: ts, target: r.string("target") ?? "",
                                                        ok: r.bool("ok") ?? false, result: r.string("result") ?? "",
                                                        error: r.string("error") ?? "")))
        default:
            return nil
        }
    }
}
