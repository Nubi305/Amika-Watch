// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import Foundation
import Observation
import SwiftUI
import AmikaCore

/// The iPhone side of approvals and helper jobs (docs/V15_DESIGN.md sections 2, 3): fetches from the Bridge, relays
/// the Watch's decisions and Stop, and pushes the open list and the jobs line to the Watch. Logic is AmikaCore's.
@MainActor
@Observable
final class SparksModel {
    static let shared = SparksModel()

    private(set) var approvals: [Approval] = []
    private(set) var jobs: [Job] = []
    private(set) var helpers: [Helper] = []
    private(set) var openamika = "-"
    private(set) var error: String?
    private(set) var note: String?
    private(set) var busy: Set<String> = []

    /// `-AmikaUITest`: seeded approvals, jobs and helpers; no Bridge.
    let uiTestMode = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
    private weak var phone: PhoneModel?

    init() {
        if uiTestMode { seed() }
    }

    /// Delete All (red team re-review note 5): nothing of the Bridge's approvals, jobs or helpers stays on screen.
    func wipe() {
        approvals = []
        jobs = []
        helpers = []
        error = nil
        note = nil
        busy = []
    }

    var board: JobsBoard { JobsBoard(jobs) }
    var summary: ApprovalsSummary { ApprovalsSummary(approvals) }
    var jobsSummary: JobsSummary { JobsSummary(jobs) }

    func attach(_ phone: PhoneModel) {
        self.phone = phone
    }

    private func client() throws -> BridgeClient {
        guard let phone else { throw BridgeError.unreachable("not ready") }
        return try phone.client()
    }

    // MARK: - Bridge

    /// Returns whether the approvals list was read (watch-link step 9: a failed read never says an approval is gone).
    @discardableResult
    func refresh() async -> Bool {
        guard !uiTestMode else { return true }
        var read = false
        do {
            let client = try client()
            // Written only on a change (swiftui-pro round 2): this runs every 30 s from Home, and an @Observable write
            // re-renders Home's helpers row even when the value is equal.
            let a = try await client.approvals()
            if approvals != a.approvals { approvals = a.approvals }
            if openamika != a.openamika { openamika = a.openamika }
            read = true
            let j = try await client.jobs()
            if jobs != j.jobs { jobs = j.jobs }
            if helpers != j.helpers { helpers = j.helpers }
            if error != nil { error = nil }
        } catch let e as BridgeError {
            if error != e.userMessage { error = e.userMessage }
        } catch {
            if self.error != "Couldn't load approvals" { self.error = "Couldn't load approvals" }
        }
        // To the Watch only when what it shows changed: with no Mac every 30 s sent the same empty list. The Watch asks
        // for the list itself (approvals_request) whenever its home appears; a decision still pushes at once (send).
        let shown = WatchApprovalsShown(approvals: approvals, jobs: jobsSummary)
        if shown != lastPushed { pushToWatch() }
        return read
    }

    /// What the last push to the Watch held.
    @ObservationIgnored private var lastPushed: WatchApprovalsShown?
    /// watch-link: each approval (or job stop) from the Watch runs once (AmikaCore ActionOnce).
    @ObservationIgnored private var once = ActionOnce()

    func decide(_ approval: Approval, _ choice: ApprovalChoice) async -> ActionResult {
        busy.insert(approval.id)
        defer { busy.remove(approval.id) }
        let result: ActionResult
        if uiTestMode {
            result = ActionResult(ok: true, result: choice == .approve ? "Approved" : "Denied")
        } else {
            do {
                result = try await client().decide(approvalId: approval.id, choice)
            } catch let e as BridgeError {
                result = ActionResult(ok: false, error: e.userMessage)
            } catch {
                result = ActionResult(ok: false, error: "not sent")
            }
        }
        if result.decisionLanded { approvals.removeAll { $0.id == approval.id } }  // else still pending: stays listed
        note = result.ok ? (result.result.isEmpty ? "Done" : result.result) : (result.alreadyHandled ? "Already handled" : result.error)
        if !uiTestMode { await refresh() }
        return result
    }

    func stop(_ job: Job) async -> ActionResult {
        await jobAction(job) { try await $0.stopJob(server: job.server, job: job.id) }
    }

    func answer(_ job: Job, text: String) async -> ActionResult {
        await jobAction(job) { try await $0.answerJob(server: job.server, job: job.id, text: text) }
    }

    private func jobAction(_ job: Job, _ call: (BridgeClient) async throws -> ActionResult) async -> ActionResult {
        busy.insert(job.key)
        defer { busy.remove(job.key) }
        let result: ActionResult
        if uiTestMode {
            result = ActionResult(ok: true, result: "Done")
        } else {
            do {
                result = try await call(try client())
            } catch let e as BridgeError {
                result = ActionResult(ok: false, error: e.userMessage)
            } catch {
                result = ActionResult(ok: false, error: "not sent")
            }
        }
        note = result.ok ? (result.result.isEmpty ? "Done" : result.result) : result.error
        if !uiTestMode { await refresh() }
        return result
    }

    // MARK: - Watch relay (called from PhoneModel.handle)

    func handle(_ message: WCMessage) {
        switch message {
        case .approvalsRequest:
            Task { await refresh() }
        case .approvalDecision(let ask):
            // watch-link: an approval runs once, whatever arrives (two taps, a repeat): AmikaCore ActionOnce.
            guard let key = ActionOnce.key(for: message), beginOnce(key, requestId: ask.id, target: ask.approvalId) else { return }
            Task {
                // watch-link step 2: the approval covers only the card the Watch showed. Read it again now; anything
                // changed (or gone) voids the decision, and the Watch shows the new card.
                var listRead = true
                if ask.cardSeal != nil, !uiTestMode { listRead = await refresh() }
                switch ApprovalSeal.check(seal: ask.cardSeal, current: approvals.first { $0.id == ask.approvalId }, listRead: listRead) {
                case .changed:
                    answer(key, landed: false, ActionResultPush(id: ask.id, timestamp: now, target: ask.approvalId, ok: false,
                                                                error: ApprovalSeal.cardChanged))
                    return
                case .gone:  // watch-link step 8: decided elsewhere or expired: "Already handled" on the Watch
                    answer(key, landed: true, ActionResultPush(id: ask.id, timestamp: now, target: ask.approvalId, ok: false,
                                                               error: ApprovalSeal.goneError))
                    return
                case .unchecked:  // watch-link step 9: the list could not be read: not decided, may be decided again
                    answer(key, landed: false, ActionResultPush(id: ask.id, timestamp: now, target: ask.approvalId, ok: false,
                                                                error: ApprovalSeal.uncheckedError))
                    return
                case .matches, .unsealed:
                    break
                }
                let approval = approvals.first { $0.id == ask.approvalId }
                    ?? Approval(id: ask.approvalId, source: .bridge, title: "", detail: "", createdAt: "")
                let result = await decide(approval, ask.decision)
                PhoneNeedsYou.shared.refresh()  // needs-you: a decision from the Watch leaves the iPhone's list at once
                answer(key, landed: result.decisionLanded,
                       ActionResultPush(id: ask.id, timestamp: now, target: ask.approvalId, ok: result.ok, result: result.result,
                                        error: result.error))
            }
        case .jobStop(let ask):
            guard let key = ActionOnce.key(for: message), beginOnce(key, requestId: ask.id, target: Job(id: ask.job, server: ask.server, task: "", state: .running).key) else { return }
            Task {
                let job = jobs.first { $0.server == ask.server && $0.id == ask.job }
                    ?? Job(id: ask.job, server: ask.server, task: "", state: .running)
                let result = await stop(job)
                answer(key, landed: result.ok, ActionResultPush(id: ask.id, timestamp: now, target: job.key, ok: result.ok,
                                                                result: result.result, error: result.error))
            }
        default:
            break
        }
    }

    /// watch-link: true when this decision runs now. One already on its way answers nothing (its own result comes);
    /// one that already landed is answered "already decided", so the Watch's second request is not left waiting.
    private func beginOnce(_ key: String, requestId: String, target: String) -> Bool {
        switch once.begin(key) {
        case .run:
            return true
        case .inFlight:
            once.wait(key, requestId: requestId)  // watch-link step 8: answered with the first one's result
            return false
        case .alreadyLanded:
            send(ActionResultPush(id: requestId, timestamp: now, target: target, ok: false, error: "already_decided"))
            return false
        }
    }

    /// The decision (or stop) finished: its result goes to its request and to each that waited on it.
    private func answer(_ key: String, landed: Bool, _ result: ActionResultPush) {
        for waiter in once.finish(key, landed: landed) {
            var copy = result
            copy.id = waiter
            send(copy)
        }
        send(result)
    }

    private func send(_ result: ActionResultPush) {
        PhoneConnectivityManager.shared.sendOrQueue(.actionResult(result))
        pushToWatch()
    }

    /// Only while the Watch is reachable (review N11): a queued transferUserInfo per 30 s refresh would replay in a
    /// burst later. The Watch asks for the list (approvals_request) whenever its home appears.
    func pushToWatch() {
        lastPushed = WatchApprovalsShown(approvals: approvals, jobs: jobsSummary)
        PhoneConnectivityManager.shared.send(.approvalsPush(ApprovalsPush(id: UUID().uuidString, timestamp: now,
                                                                                approvals: approvals, jobs: jobsSummary)))
    }

    private func seed() {
        openamika = "mock"
        approvals = [
            Approval(id: "oc-ui1", source: .openamikaCall, title: "Let Amika run gmail send_email?",
                     detail: "to: sam@example.com, body: 7 works for me.", server: "gmail", createdAt: "2026-12-01T15:00:00-05:00"),
            Approval(id: "oj-hermes-j-ok-ap1", source: .openamikaJob, title: "hermes asks: OK to go on?",
                     detail: "Book Luigi's, 7pm, 2 people?", server: "hermes", job: "j-ok", createdAt: "2026-12-01T14:59:30-05:00"),
        ]
        jobs = [
            Job(id: "j-run", server: "hermes", task: "Find three quiet cafes near the office", state: .running, step: "Reading reviews",
                updated: "2026-12-01T14:59:50-05:00"),
            Job(id: "j-ok", server: "hermes", task: "Book a table for two at 7pm", state: .waiting, step: "Ready to book",
                updated: "2026-12-01T14:59:30-05:00", needsYou: true),
            Job(id: "j-q", server: "hermes", task: "Plan the weekend", state: .waiting, updated: "2026-12-01T14:58:00-05:00",
                needsYou: true, question: "Which city?"),
            Job(id: "j-done", server: "nanomuse", task: "Summarise today's notes", state: .done,
                updated: "2026-12-01T14:10:00-05:00", result: "Three notes: groceries, call mom, gym."),
            Job(id: "j-fail", server: "hermes", task: "Check the train times", state: .failed,
                updated: "2026-12-01T13:00:00-05:00", error: "The site did not answer."),
        ]
        helpers = [Helper(name: "hermes", enabled: true, connected: true), Helper(name: "nanomuse", enabled: true, connected: false)]
    }

    private var now: TimeInterval { Date().timeIntervalSince1970 }
}

/// The Sparks board (#9, #10, #32): Running / Waiting for you / Done / Failed.
struct SparksView: View {
    @Bindable var sparks: SparksModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let error = sparks.error { Text(error).foregroundStyle(.orange) }
                    if let note = sparks.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                    ForEach(sparks.board.columns) { column in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(column.title) (\(column.jobs.count))")
                                .font(.headline)
                                .accessibilityIdentifier("column-\(column.state.rawValue)")
                            if column.jobs.isEmpty {
                                Text("Nothing here").font(.footnote).foregroundStyle(.secondary)
                            }
                            ForEach(column.jobs, id: \.key) { job in
                                JobCard(sparks: sparks, job: job)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Sparks")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .refreshable { await sparks.refresh() }
            .task { await sparks.refresh() }
        }
    }
}

struct JobCard: View {
    @Bindable var sparks: SparksModel
    let job: Job
    @State private var answer = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(job.server).font(.caption).foregroundStyle(.secondary)
            Text(job.task).font(.body)
            if !job.step.isEmpty && !job.state.isFinished { Text(job.step).font(.footnote).foregroundStyle(.secondary) }
            if let result = job.result { Text(result).font(.footnote) }
            if let error = job.error { Text(error).font(.footnote).foregroundStyle(.red) }
            if let question = job.question {
                Text(question).font(.footnote.bold())
                HStack {
                    TextField("Your answer", text: $answer).textFieldStyle(.roundedBorder)
                    Button("Send") { Task { _ = await sparks.answer(job, text: answer); answer = "" } }
                        .disabled(answer.trimmingCharacters(in: .whitespaces).isEmpty || sparks.busy.contains(job.key))
                }
            }
            if !job.state.isFinished {
                Button("Stop", role: .destructive) { Task { _ = await sparks.stop(job) } }
                    .buttonStyle(.bordered)
                    .disabled(sparks.busy.contains(job.key))
                    .accessibilityLabel("Stop \(job.task)")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
    }
}

/// What a push to the Watch shows: the approvals and the jobs line (swiftui-pro round 2: pushed only when it changes).
private struct WatchApprovalsShown: Equatable {
    let approvals: [Approval]
    let jobs: JobsSummary
}
