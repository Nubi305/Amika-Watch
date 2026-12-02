import Foundation

// Helper jobs (docs/V15_DESIGN.md section 3; steal list #9, #10, #25 stop/steer, #32, #8 helpers row).
// Mirrors amika-watch-bridge/bridge/jobs.py.

public enum JobState: String, Codable, Sendable, CaseIterable {
    case running, waiting, done, failed

    /// An unknown state is shown as running (still going, nothing to do), never as done.
    public init(from decoder: Decoder) throws {
        self = JobState(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .running
    }

    public var title: String {
        switch self {
        case .running: "Running"
        case .waiting: "Waiting for you"
        case .done: "Done"
        case .failed: "Failed"
        }
    }

    public var isFinished: Bool { self == .done || self == .failed }
}

public struct Job: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var server: String
    public var task: String
    public var state: JobState
    public var step: String
    public var started: String?
    public var updated: String?
    public var result: String?
    public var error: String?
    public var needsYou: Bool
    /// The helper's question when it waits for an answer (an approval comes through /approvals instead).
    public var question: String?

    enum CodingKeys: String, CodingKey {
        case id, server, task, state, step, started, updated, result, error, question
        case needsYou = "needs_you"
    }

    public init(id: String, server: String, task: String, state: JobState, step: String = "", started: String? = nil,
                updated: String? = nil, result: String? = nil, error: String? = nil, needsYou: Bool = false, question: String? = nil) {
        self.id = id
        self.server = server
        self.task = task
        self.state = state
        self.step = step
        self.started = started
        self.updated = updated
        self.result = result
        self.error = error
        self.needsYou = needsYou
        self.question = question
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        server = try c.decode(String.self, forKey: .server)
        task = try c.decodeIfPresent(String.self, forKey: .task) ?? ""
        state = try c.decode(JobState.self, forKey: .state)
        step = try c.decodeIfPresent(String.self, forKey: .step) ?? ""
        started = try c.decodeIfPresent(String.self, forKey: .started)
        updated = try c.decodeIfPresent(String.self, forKey: .updated)
        result = try c.decodeIfPresent(String.self, forKey: .result)
        error = try c.decodeIfPresent(String.self, forKey: .error)
        needsYou = try c.decodeIfPresent(Bool.self, forKey: .needsYou) ?? false
        question = try c.decodeIfPresent(String.self, forKey: .question)
    }

    /// Unique across helpers (two helpers may both have a job "1").
    public var key: String { "\(server)/\(id)" }
}

public struct Helper: Codable, Sendable, Equatable, Identifiable {
    public var name: String
    public var enabled: Bool
    public var connected: Bool
    public var kind: String

    public var id: String { name }

    public init(name: String, enabled: Bool, connected: Bool, kind: String = "agent") {
        self.name = name
        self.enabled = enabled
        self.connected = connected
        self.kind = kind
    }

    /// The helpers row dot (#8): ready, off, or switched on but not answering.
    public var status: String {
        if !enabled { return "off" }
        return connected ? "ready" : "not connected"
    }
}

public struct JobsResponse: Codable, Sendable, Equatable {
    public var jobs: [Job]
    public var helpers: [Helper]
    public var openamika: String

    public init(jobs: [Job], helpers: [Helper] = [], openamika: String = "up") {
        self.jobs = jobs
        self.helpers = helpers
        self.openamika = openamika
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        jobs = try c.decode([Job].self, forKey: .jobs)
        helpers = try c.decodeIfPresent([Helper].self, forKey: .helpers) ?? []
        openamika = try c.decodeIfPresent(String.self, forKey: .openamika) ?? "up"
    }

    enum CodingKeys: String, CodingKey { case jobs, helpers, openamika }
}

public struct JobAnswerRequest: Codable, Sendable, Equatable {
    public var text: String

    public init(text: String) {
        self.text = text
    }
}

/// POST /jobs/stop and /jobs/answer: the job named in the body, so any character in its names survives.
public struct JobActionRequest: Codable, Sendable, Equatable {
    public var server: String
    public var job: String
    public var text: String

    public init(server: String, job: String, text: String = "") {
        self.server = server
        self.job = job
        self.text = text
    }
}

/// The iPhone's Sparks board: four columns in a fixed order, newest first in each.
public struct JobsBoard: Sendable, Equatable {
    public struct Column: Sendable, Equatable, Identifiable {
        public var state: JobState
        public var jobs: [Job]
        public var id: String { state.rawValue }
        public var title: String { state.title }
    }

    public var columns: [Column]

    public init(_ jobs: [Job]) {
        columns = JobState.allCases.map { state in
            Column(state: state, jobs: jobs.filter { $0.state == state }.sorted { ($0.updated ?? "") > ($1.updated ?? "") })
        }
    }

    public func column(_ state: JobState) -> [Job] {
        columns.first { $0.state == state }?.jobs ?? []
    }
}

/// The Watch line "3 jobs, 1 needs you" and the job its Stop button acts on.
public struct JobsSummary: Sendable, Equatable {
    public var active: Int
    public var needsYou: Int
    /// The job a Stop on the Watch stops: the one that needs you first, else the most recently updated running one.
    public var current: Job?

    public init(active: Int = 0, needsYou: Int = 0, current: Job? = nil) {
        self.active = active
        self.needsYou = needsYou
        self.current = current
    }

    public init(_ jobs: [Job]) {
        let open = jobs.filter { !$0.state.isFinished }
        active = open.count
        needsYou = open.filter(\.needsYou).count
        let newest = open.sorted { ($0.updated ?? "") > ($1.updated ?? "") }
        current = newest.first(where: \.needsYou) ?? newest.first
    }

    public var line: String {
        if active == 0 { return "No jobs running" }
        let jobs = active == 1 ? "1 job" : "\(active) jobs"
        return needsYou == 0 ? jobs : "\(jobs), \(needsYou) needs you"
    }
}
