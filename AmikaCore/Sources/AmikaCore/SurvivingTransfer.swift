import Foundation

// Her mind's transfer that survived the app (review-56 M1). iOS keeps a background download going while the app is
// gone, so a new run first looks for one and waits for it rather than start a second. But a session's network rules
// are fixed when it is made: a transfer still alive in the Wi-Fi-only session can never use cellular. Before this,
// "Download on cellular" after a relaunch (or over an older build whose Wi-Fi-only task was still alive) adopted that
// task: "Downloading her mind", then "Nothing has come in for a while" on 5G. Now, once cellular is allowed, a live
// Wi-Fi-only task is cancelled with its resume data and the transfer goes on in the cellular session from there.
// Plain logic over a protocol, tested on Linux with a fake; the app's BackgroundModelTransport is the real one.

/// One of the transport's two background sessions.
public enum MindSession: String, Sendable, Equatable, CaseIterable {
    /// Wi-Fi only (the default).
    case wifi
    /// May use cellular, once they allowed it.
    case cellular
}

/// What a transport needs from its sessions to decide.
public protocol MindSessions: Sendable {
    /// Whether the session has a transfer running or suspended now (one that survived a relaunch, or this run's).
    func hasLiveTask(_ session: MindSession) async -> Bool
    /// Cancels the session's transfers; the running one's resume data when iOS gives some.
    func cancelLive(_ session: MindSession) async -> Data?
}

public enum SurvivingTransfer {
    /// What to do before a transfer starts.
    public struct Plan: Sendable, Equatable {
        /// Wait for this session's live transfer instead of starting one; nil: start `request`.
        public var adopt: MindSession?
        /// The request to start when nothing is adopted: the given one, or the cancelled Wi-Fi transfer's resume data.
        public var request: ModelRequest
        /// Sessions whose live transfers were cancelled.
        public var cancelled: [MindSession]
    }

    /// - `allowsCellular`: the consent on record allows cellular for this download.
    /// Without cellular: a live transfer in either session is adopted (Wi-Fi first), as before. With cellular: only the
    /// cellular session's is; a live Wi-Fi-only one is cancelled, and its resume data (when iOS gave some and the
    /// request is a fresh one) carries the bytes so far into the cellular session. A resume or a range keeps its own
    /// bytes (the fetcher's file on disk), so nothing is counted twice.
    public static func plan(_ request: ModelRequest, allowsCellular: Bool, sessions: MindSessions) async -> Plan {
        guard allowsCellular else {
            for session in [MindSession.wifi, .cellular] {
                if await sessions.hasLiveTask(session) { return Plan(adopt: session, request: request, cancelled: []) }
            }
            return Plan(adopt: nil, request: request, cancelled: [])
        }
        var next = request
        var cancelled: [MindSession] = []
        if await sessions.hasLiveTask(.wifi) {
            let data = await sessions.cancelLive(.wifi)
            cancelled.append(.wifi)
            if let data, !data.isEmpty, case .fresh(let url) = request { next = .resume(data, url) }
        }
        if await sessions.hasLiveTask(.cellular) { return Plan(adopt: .cellular, request: next, cancelled: cancelled) }
        return Plan(adopt: nil, request: next, cancelled: cancelled)
    }
}
